import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/application/zar_backup_manager.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/application/zar_phase_a2_store.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/zar_domain_backup_codec.dart';
import 'package:flutter_app/data/zar_domain_repository.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/backup/backup_file_service.dart';
import 'package:flutter_app/features/backup/backup_screen.dart';

/// UI-path closure: BackupScreen export → independent restore → drain once
/// without duplicating the same idempotency key.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
    'BackupScreen creates v11 JSON; independent restore keeps pending; sync once',
    (tester) async {
      const ws = 'wsx0hutqseq4xdub3';
      final now = DateTime.utc(2026, 12, 8, 10);
      final packDir = Directory(
        'docs/stabilization/review-pack-p4-final-closure',
      )..createSync(recursive: true);

      final src = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(src.close);
      final acct = ZarPersistentAccountingRepository(
        db: src,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      acct.bootstrapLab(
        cashboxIds: const ['main', 'cashbox-main'],
        actorId: 'u-ui',
      );

      const eventId = 'aev-ui-offline-1';
      const idem = 'qa:n-ui-v11:trade';
      src.rawDatabase.execute(
        '''
INSERT INTO zar_acct_events(
  event_id, workspace_id, idempotency_key, payload_fingerprint, economic_type,
  effective_at, created_at, actor_id, payload_json, sync_status)
VALUES (?, ?, ?, 'fp-ui', 'tradeAgreement', ?, ?, 'u-ui', '{}', 'provisional')
''',
        [eventId, ws, idem, now.toIso8601String(), now.toIso8601String()],
      );
      src.rawDatabase.execute(
        '''
INSERT INTO zar_acct_obligations(
  obligation_id, workspace_id, event_id, person_id, direction, asset_identity_key,
  opened_quantity, remaining_quantity, opened_at, is_open, payload_json)
VALUES ('obl-ui-1', ?, ?, 'person1', 'receive', 'XAU', '10', '10', ?, 1, '{}')
''',
        [ws, eventId, now.toIso8601String()],
      );
      src.rawDatabase.execute(
        '''
INSERT INTO zar_sync_outbox_entries
(id, entity_type, entity_id, op, payload_json, base_revision, attempts, status, created_at_micros, updated_at_micros)
VALUES (?, 'accounting_event', ?, 'post', '{"economicType":"tradeAgreement"}', 0, 0, 'pending', 1, 1)
''',
        [idem, eventId],
      );
      src.rawDatabase.execute(
        '''
INSERT INTO zar_people(id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('person1', 'طرف حساب آزمایشی', 0, 1, 1, 'u-ui')
''',
      );

      final people = [
        ZarPerson(
          id: 'person1',
          displayName: 'طرف حساب آزمایشی',
          createdAt: now,
          updatedAt: now,
          createdBy: 'u-ui',
        ),
      ];
      final repo = InMemoryZarDomainRepository(people: people);
      final store = ZarPhaseA2Store(
        repository: repo,
        bridge: ZarLegacyPresentationBridge(businessId: ws, userId: 'u-ui'),
      );
      await store.refresh();

      String? savedJson;
      final files = _CaptureBackupFiles(
        onSave: (name, contents) {
          savedJson = contents;
          File('${packDir.path}/ui-path-v11-backup.json')
              .writeAsStringSync(contents);
          File('${packDir.path}/ui-path-v11-backup-name.txt')
              .writeAsStringSync(name);
          return true;
        },
      );

      final manager = ZarBackupManager(
        repository: repo,
        store: store,
        businessId: ws,
        reconcileRemindersAfterRestore: () async {},
        accountingDb: src,
        requireAccountingComplete: true,
        loadLocalSnapshotForBackup: repo.loadCompleteSnapshot,
        clock: () => now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: BackupScreen(manager: manager, files: files),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('ساخت و ذخیره نسخه پشتیبان'));
      await tester.tap(find.text('ساخت و ذخیره نسخه پشتیبان'));
      await tester.pumpAndSettle();

      expect(savedJson, isNotNull);
      expect(savedJson, contains('"exportVersion": 11'));
      expect(savedJson, contains('"accountingComplete": true'));
      expect(savedJson, contains(idem));
      expect(savedJson, isNot(contains('"password"')));
      expect(find.textContaining('حسابداری: کامل'), findsOneWidget);
      expect(find.textContaining('صف همگام‌سازی pending'), findsOneWidget);

      final dst = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(dst.close);
      final dstRepo = InMemoryZarDomainRepository();
      final dstStore = ZarPhaseA2Store(
        repository: dstRepo,
        bridge: ZarLegacyPresentationBridge(businessId: ws, userId: 'u-ui'),
      );
      final restoreManager = ZarBackupManager(
        repository: dstRepo,
        store: dstStore,
        businessId: ws,
        reconcileRemindersAfterRestore: () async {},
        accountingDb: dst,
        requireAccountingComplete: true,
        clock: () => now,
      );
      final preview = restoreManager.preview(savedJson!);
      expect(preview.accountingComplete, isTrue);
      expect(preview.pendingOutboxCount, 1);
      await restoreManager.restore(preview);

      final before = dst.exportBackup(ws);
      final beforeEvents = ((before['events'] as Map)['rows'] as List).length;
      final beforeOutbox = ((before['ops'] as Map)['syncOutbox'] as List)
          .where((r) => (r as Map)['id'] == idem)
          .length;
      expect(beforeOutbox, 1);

      final serverSeen = <String>{};
      void syncOnce() {
        final rows = dst.rawDatabase.select(
          "SELECT id, entity_id, status FROM zar_sync_outbox_entries WHERE status = 'pending'",
        );
        for (final row in rows) {
          final key = row['id'] as String;
          expect(
            serverSeen.contains(key),
            isFalse,
            reason: 'duplicate drain of $key',
          );
          serverSeen.add(key);
          dst.rawDatabase.execute(
            "UPDATE zar_sync_outbox_entries SET status = 'acked', updated_at_micros = 2 WHERE id = ?",
            [key],
          );
          dst.rawDatabase.execute(
            "UPDATE zar_acct_events SET sync_status = 'acked' WHERE event_id = ?",
            [row['entity_id']],
          );
        }
      }

      syncOnce();
      syncOnce();

      final after = dst.exportBackup(ws);
      final afterEvents = ((after['events'] as Map)['rows'] as List)
          .where((r) => (r as Map)['idempotency_key'] == idem)
          .length;
      expect(afterEvents, 1);
      expect(beforeEvents, greaterThanOrEqualTo(1));
      expect(serverSeen, {idem});

      final obligations = ((after['obligations'] as Map)['rows'] as List);
      expect(
        obligations.any(
          (r) =>
              (r as Map)['obligation_id'] == 'obl-ui-1' &&
              r['remaining_quantity'] == '10',
        ),
        isTrue,
      );

      final v10 = jsonEncode({
        'app': 'ZAR+',
        'format': 'domain-backup',
        'exportVersion': 10,
        'businessId': ws,
        'generatedAt': now.toIso8601String(),
        'people': <Object?>[],
        'deals': <Object?>[],
        'settlements': <Object?>[],
        'coinTypes': <Object?>[],
        'currencyTypes': <Object?>[],
        'cashboxes': [
          {
            'id': 'main',
            'name': 'صندوق اصلی',
            'archived': false,
            'createdAt': now.toIso8601String(),
            'updatedAt': now.toIso8601String(),
            'createdBy': 'u-ui',
          },
        ],
        'periods': <Object?>[],
        'paymentAllocations': <Object?>[],
        'cashEntries': <Object?>[],
      });
      expect(
        () => restoreManager.preview(v10),
        throwsA(isA<FormatException>()),
      );
      final v10Decoded = const ZarDomainBackupCodec().decodeJson(v10);
      expect(v10Decoded.accountingComplete, isFalse);
      expect(
        v10Decoded.compatibilityNote,
        contains('not a complete accounting'),
      );
    },
  );
}

class _CaptureBackupFiles implements BackupFileService {
  _CaptureBackupFiles({required this.onSave});

  final bool Function(String name, String contents) onSave;

  @override
  Future<bool> saveJson({
    required String fileName,
    required String contents,
  }) async =>
      onSave(fileName, contents);

  @override
  Future<void> shareJson({
    required String fileName,
    required String contents,
  }) async {}

  @override
  Future<bool> saveCsv({
    required String fileName,
    required String contents,
  }) async =>
      false;

  @override
  Future<void> shareCsv({
    required String fileName,
    required String contents,
  }) async {}

  @override
  Future<String?> pickJson() async => null;
}
