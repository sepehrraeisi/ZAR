import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/application/zar_backup_manager.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/application/zar_phase_a2_store.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/data/zar_domain_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/accounting/zar_canonical_live_writer.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';

/// Real lab PB: v11 backup → independent restore → drainOutbox (HTTP) once.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final baseUrl =
      Platform.environment['ZAR_LAB_BASE']?.trim().isNotEmpty == true
      ? Platform.environment['ZAR_LAB_BASE']!.trim()
      : 'http://127.0.0.1:18090';
  final email = Platform.environment['ZAR_LAB_EMAIL']?.trim() ?? '';
  final password = Platform.environment['ZAR_LAB_PASSWORD']?.trim() ?? '';
  final workspaceId =
      Platform.environment['ZAR_LAB_WORKSPACE']?.trim().isNotEmpty == true
      ? Platform.environment['ZAR_LAB_WORKSPACE']!.trim()
      : 'wsx0hutqseq4xdub3';

  test(
    'v11 JSON backup restores pending; real drainOutbox syncs once without dup',
    () async {
      if (email.isEmpty || password.isEmpty) {
        markTestSkipped(
          'Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain.',
        );
        return;
      }
      // Some flutter_test runs install a mock HttpClient that returns empty 400s
      // to localhost. Force the real IO client for lab PocketBase traffic.
      final previousOverrides = HttpOverrides.current;
      HttpOverrides.global = _RealHttpOverrides();
      addTearDown(() {
        HttpOverrides.global = previousOverrides;
      });

      final authClient = ZarPocketBaseClient(baseUrl: baseUrl);
      late final String actorId;
      try {
        final auth = await authClient.authWithPassword(
          'users',
          identity: email,
          password: password,
        );
        actorId = auth.record['id']! as String;
        authClient.authToken = auth.token;
      } catch (error) {
        markTestSkipped(
          'Lab PocketBase auth failed at $baseUrl ($email): $error',
        );
        return;
      }

      final idem =
          'qa:n-v11-live-drain-${DateTime.now().toUtc().microsecondsSinceEpoch}';
      final now = DateTime.utc(2026, 6, 23, 13);

      final src = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(src.close);
      final srcLocal = ZarLocalRepository(src.local!);
      await srcLocal.ensureReady();
      await srcLocal.savePerson(
        ZarPerson(
          id: 'person1',
          displayName: 'Lab Counterparty',
          createdAt: now,
          updatedAt: now,
          createdBy: actorId,
        ),
      );

      final acct = ZarPersistentAccountingRepository(
        db: src,
        workspaceId: workspaceId,
        enqueueOutbox: true,
      );
      acct.bootstrapLab(
        cashboxIds: const ['main', 'cashbox-main'],
        actorId: actorId,
      );
      final writer = ZarCanonicalLiveWriter(acct);
      final receipt = writer.postTradeAgreement(
        personId: 'person1',
        side: 'sell',
        asset: ZarAssetIdentity.gold(fineness: '875'),
        quantity: '1',
        amountToman: BigInt.from(1000),
        actorId: actorId,
        effectiveAt: now,
        tradeId: 'live-drain-trade',
        idempotencyKey: idem,
      );
      expect(receipt.replayed, isFalse);

      final pendingBefore = src.rawDatabase.select(
        "SELECT id, status FROM zar_sync_outbox_entries WHERE id = ?",
        [idem],
      );
      expect(pendingBefore, hasLength(1));
      expect(pendingBefore.single['status'], ZarSyncOutbox.statusPending);

      final store = ZarPhaseA2Store(
        repository: srcLocal,
        bridge: ZarLegacyPresentationBridge(
          businessId: workspaceId,
          userId: actorId,
        ),
      );
      await store.refresh();
      final manager = ZarBackupManager(
        repository: srcLocal,
        store: store,
        businessId: workspaceId,
        reconcileRemindersAfterRestore: () async {},
        accountingDb: src,
        requireAccountingComplete: true,
        loadLocalSnapshotForBackup: srcLocal.loadCompleteSnapshot,
        clock: () => DateTime.utc(2026, 12, 8, 14),
      );
      final json = await manager.createJson();
      expect(json, contains('"exportVersion": 11'));
      expect(json, contains('"accountingComplete": true'));
      expect(json, contains(idem));
      final pack = Directory(
        'docs/stabilization/review-pack-p4-final-closure',
      )..createSync(recursive: true);
      File('${pack.path}/live-drain-v11-backup.json').writeAsStringSync(json);

      // Independent environment B.
      final dst = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(dst.close);
      final dstLocal = ZarLocalRepository(dst.local!);
      await dstLocal.ensureReady();
      final restoreManager = ZarBackupManager(
        repository: dstLocal,
        store: ZarPhaseA2Store(
          repository: dstLocal,
          bridge: ZarLegacyPresentationBridge(
            businessId: workspaceId,
            userId: actorId,
          ),
        ),
        businessId: workspaceId,
        reconcileRemindersAfterRestore: () async {},
        accountingDb: dst,
        requireAccountingComplete: true,
        requireOwnerConfirmation: true,
        clock: () => DateTime.utc(2026, 12, 8, 14),
      );
      expect(
        () => restoreManager.restore(restoreManager.preview(json)),
        throwsA(isA<ZarCloudRestoreException>()),
      );
      await restoreManager.restore(
        restoreManager.preview(json),
        confirmationSecret: password,
      );

      final pendingRestored = dst.rawDatabase.select(
        "SELECT id, status FROM zar_sync_outbox_entries WHERE id = ?",
        [idem],
      );
      expect(pendingRestored, hasLength(1));
      expect(pendingRestored.single['status'], ZarSyncOutbox.statusPending);

      final remote = ZarPocketBaseRepository(
        client: authClient,
        workspaceId: workspaceId,
        businessId: workspaceId,
      );
      final cloud = ZarCloudOfflineRepository(
        remote: remote,
        local: dstLocal,
        outbox: ZarSyncOutbox(dst.local!),
        accounting: dst,
      );

      Future<int> serverEventCount() async {
        final snap = await remote.fetchAccountingSnapshot();
        final events = (snap['events'] as List?) ?? const [];
        return events.where((raw) {
          if (raw is! Map) return false;
          final key = raw['idempotencyKey'] ??
              (raw['data'] is Map
                  ? (raw['data'] as Map)['idempotencyKey']
                  : null);
          return key == idem;
        }).length;
      }

      final beforeServer = await serverEventCount();
      expect(beforeServer, 0);

      await cloud.drainOutbox();
      final afterFirst = await serverEventCount();
      expect(afterFirst, 1);
      expect(
        dst.rawDatabase
            .select(
              "SELECT id FROM zar_sync_outbox_entries WHERE id = ? AND status = ?",
              [idem, ZarSyncOutbox.statusPending],
            )
            .isEmpty,
        isTrue,
      );

      await cloud.drainOutbox();
      final afterSecond = await serverEventCount();
      expect(afterSecond, 1, reason: 'second drain must not duplicate');

      File('${pack.path}/live-drain-evidence.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'idempotencyKey': idem,
          'actorId': actorId,
          'beforeServer': beforeServer,
          'afterFirstDrain': afterFirst,
          'afterSecondDrain': afterSecond,
          'backupExportVersion': 11,
        }),
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

class _RealHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)..idleTimeout = const Duration(seconds: 15);
  }
}
