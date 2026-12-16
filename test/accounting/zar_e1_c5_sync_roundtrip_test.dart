import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Offline outbox to disposable PocketBase and back.
/// When the lab file is absent, CI still requires the marker written by the
/// live run. E1-C5 stays NOT ACCEPTED.
void main() {
  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  test('provisional command, ack, replay, conflict, and locked rejection', () async {
    final labPath = Platform.environment['ZAR_C5_SYNC_LAB']?.trim() ?? '';
    final require =
        Platform.environment['ZAR_C5_REQUIRE_SERVER_SNAPSHOT'] == '1';
    if (labPath.isEmpty) {
      if (require) {
        final marker = File('build/e1-c5/sync-result.json');
        expect(marker.existsSync(), isTrue, reason: 'sync round trip was not executed');
        final body = jsonDecode(marker.readAsStringSync()) as Map;
        expect(body['status'], 'PASS');
        expect(body['rejectedNotConfirmed'], isTrue);
        expect(body['conflictNotConfirmed'], isTrue);
        return;
      }
      markTestSkipped('server sync lab not requested in this invocation');
      return;
    }
    await _live(labPath);
  });
}

Future<void> _live(String labPath) async {
  final lab = jsonDecode(File(labPath).readAsStringSync()) as Map;
  final baseUrl = lab['baseUrl']! as String;
  final token = lab['token']! as String;
  final workspaceId = lab['workspaceId']! as String;
  final userId = lab['userId']! as String;
  final at = DateTime.utc(2026, 8, 1, 8);
  final db = await ZarAccountingSqlite.openUnifiedMemory();
  addTearDown(db.close);
  final repo = ZarPersistentAccountingRepository(
    db: db,
    workspaceId: workspaceId,
    enqueueOutbox: true,
  );
  repo.bootstrapLab(
    cashboxIds: const ['cashbox-a', 'cashbox-b'],
    actorId: userId,
  );
  const key = 'sync-open';
  repo.post(
    ZarPostAccountingCommand(
      workspaceId: workspaceId,
      idempotencyKey: key,
      actorId: userId,
      economicType: ZarSettlementEconomicType.opening,
      effectiveAt: at,
      payload: const {'amountToman': '1000000', 'cashboxId': 'cashbox-a'},
    ),
  );
  final client = ZarPocketBaseClient(baseUrl: baseUrl);
  client.authToken = token;
  final remote = ZarPocketBaseRepository(
    client: client,
    workspaceId: workspaceId,
    businessId: workspaceId,
  );
  final local = ZarLocalRepository(db.local!);
  Future<void> drain(ZarPersistentAccountingRepository accounting) async {
    final cloud = ZarCloudOfflineRepository(
      remote: remote,
      local: local,
      outbox: ZarSyncOutbox(db.local!),
      accounting: accounting.db,
      onAccountingSnapshotApplied: accounting.rehydrateFromSqlite,
    );
    await cloud.drainOutbox();
  }

  await drain(repo);
  final snap = await remote.fetchAccountingSnapshot();
  repo.db.applyServerAccountingSnapshot(snap, workspaceId: workspaceId);
  repo.rehydrateFromSqlite();
  final reports = ZarAccountingReports(repo.memoryStore);
  expect(reports.cashOnHandToman(), BigInt.from(1000000));
  expect(repo.memoryStore.events.length, 1);
  expect(reports.profitAndLoss().completeness, ZarReportCompleteness.complete);
  await drain(repo);
  expect(repo.memoryStore.events.length, 1);

  final replay = await remote.syncAccountingPost({
    'schemaVersion': 'acct-cmd-v1',
    'workspaceId': workspaceId,
    'economicType': 'opening',
    'effectiveAt': at.toIso8601String(),
    'payload': {'amountToman': '1000000', 'cashboxId': 'cashbox-a'},
    'idempotencyKey': key,
    'actorId': userId,
  });
  expect(replay['replayed'], isTrue);
  final afterReplay = await remote.fetchAccountingSnapshot();
  expect((afterReplay['events'] as List).length, 1);

  await client.requestJson(
    'POST',
    '/api/zar/period/lock',
    body: {
      'workspaceId': workspaceId,
      'id': lab['periodId'],
      'label': 'e1-c5',
      'startsAt': lab['startsAt'],
      'endsAt': lab['endsAt'],
      'locked': true,
    },
  );
  repo.post(
    ZarPostAccountingCommand(
      workspaceId: workspaceId,
      idempotencyKey: 'sync-late',
      actorId: userId,
      economicType: ZarSettlementEconomicType.expense,
      effectiveAt: at.add(const Duration(hours: 1)),
      payload: const {'amountToman': '100', 'cashboxId': 'cashbox-a'},
    ),
  );
  await drain(repo);
  repo.rehydrateFromSqlite();
  final afterReject = ZarAccountingReports(repo.memoryStore);
  expect(afterReject.cashOnHandToman(), BigInt.from(1000000));
  expect(afterReject.profitAndLoss().operatingExpenses, BigInt.zero);
  expect(
    afterReject.profitAndLoss().completeness,
    ZarReportCompleteness.incomplete,
  );

  final db2 = await ZarAccountingSqlite.openUnifiedMemory();
  addTearDown(db2.close);
  final repo2 = ZarPersistentAccountingRepository(
    db: db2,
    workspaceId: workspaceId,
    enqueueOutbox: true,
  );
  repo2.bootstrapLab(
    cashboxIds: const ['cashbox-a', 'cashbox-b'],
    actorId: userId,
  );
  repo2.post(
    ZarPostAccountingCommand(
      workspaceId: workspaceId,
      idempotencyKey: key,
      actorId: userId,
      economicType: ZarSettlementEconomicType.opening,
      effectiveAt: at,
      payload: const {'amountToman': '2000000', 'cashboxId': 'cashbox-a'},
    ),
  );
  final cloud2 = ZarCloudOfflineRepository(
    remote: remote,
    local: ZarLocalRepository(db2.local!),
    outbox: ZarSyncOutbox(db2.local!),
    accounting: db2,
  );
  await cloud2.drainOutbox();
  repo2.rehydrateFromSqlite();
  final conflictCash = ZarAccountingReports(repo2.memoryStore).cashOnHandToman();
  expect(conflictCash == null || conflictCash == BigInt.zero, isTrue);
  final server = await remote.fetchAccountingSnapshot();
  expect((server['events'] as List).length, 1);
  final serverPayload = ((server['events'] as List).first as Map)['data'];
  final amount = (serverPayload as Map)['payload'];
  expect((amount as Map)['amountToman'], '1000000');

  final marker = File('build/e1-c5/sync-result.json');
  marker.parent.createSync(recursive: true);
  marker.writeAsStringSync(
    jsonEncode({
      'status': 'PASS',
      'rejectedNotConfirmed': true,
      'conflictNotConfirmed': true,
      'replayed': true,
      'confirmedCash': '1000000',
    }),
  );
}
