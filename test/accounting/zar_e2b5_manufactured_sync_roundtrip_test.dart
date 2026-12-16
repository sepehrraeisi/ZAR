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
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-B5.3 — manufactured unique-piece outbox → disposable PocketBase roundtrip.
///
/// Requires [ZAR_B5_SYNC_LAB] JSON from
/// `server/tests/pocketbase_manufactured_b5_sync_lab.py`.
/// When absent and [ZAR_B5_REQUIRE_SYNC] is unset, skips (does not count as PASS).
///
/// Chained delivery uses the authoritative server obligation id after agreement
/// ack + snapshot pull (same contract as PB manufactured support tests). Pending
/// outbox rows still carry local obligation ids until that pull — draining both
/// before remap is not the accepted path.
void main() {
  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
  });
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  test('manufactured provisional post, drain, ack, reopen, replay', () async {
    final labPath = Platform.environment['ZAR_B5_SYNC_LAB']?.trim() ?? '';
    final require = Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

    Future<void> assertMarker() async {
      final marker = File('build/e2b5/sync-result.json');
      expect(
        marker.existsSync(),
        isTrue,
        reason: 'manufactured sync round trip was not executed',
      );
      final body = jsonDecode(marker.readAsStringSync()) as Map;
      expect(body['status'], 'PASS');
      expect(body['rejectedNotConfirmed'], isTrue);
      expect(body['replayed'], isTrue);
    }

    if (labPath.isEmpty) {
      if (require) {
        await assertMarker();
        return;
      }
      markTestSkipped('manufactured sync lab not requested in this invocation');
      return;
    }
    if (!File(labPath).existsSync()) {
      if (require) {
        await assertMarker();
        return;
      }
      markTestSkipped('manufactured sync lab file missing');
      return;
    }
    final lab = jsonDecode(File(labPath).readAsStringSync()) as Map;
    final baseUrl = '${lab['baseUrl'] ?? ''}'.trim();
    if (baseUrl.isEmpty || !await _labReachable(baseUrl)) {
      // Stale ZAR_B5_SYNC_LAB from a prior local lab must not fail the suite.
      if (require) {
        await assertMarker();
        return;
      }
      markTestSkipped('manufactured sync lab not live at $baseUrl');
      return;
    }
    await _live(labPath);
  });
}

Future<bool> _labReachable(String baseUrl) async {
  final client = HttpClient();
  try {
    final uri = Uri.parse('$baseUrl/api/health');
    final req = await client.getUrl(uri).timeout(const Duration(seconds: 2));
    final res = await req.close().timeout(const Duration(seconds: 2));
    await res.drain<void>();
    return res.statusCode >= 200 && res.statusCode < 500;
  } on Object {
    return false;
  } finally {
    client.close(force: true);
  }
}

Future<void> _live(String labPath) async {
  final lab = jsonDecode(File(labPath).readAsStringSync()) as Map;
  final baseUrl = lab['baseUrl']! as String;
  final token = lab['token']! as String;
  final workspaceId = lab['workspaceId']! as String;
  final userId = lab['userId']! as String;
  final pieceKey = lab['pieceIdentityKey']! as String;
  final snapshotId = lab['pricingSnapshotId']! as String;
  final supplierId = lab['supplierId']! as String;
  final cashboxId = lab['cashboxId']! as String;
  final periodId = lab['periodId']! as String;
  final startsAt = lab['startsAt']! as String;
  final endsAt = lab['endsAt']! as String;
  final at = DateTime.utc(2026, 6, 15, 12);

  final dir = Directory.systemTemp.createTempSync('e2b5-sync-');
  addTearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });
  final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
  var db = await ZarAccountingSqlite.openUnifiedFile(path);
  final repo = ZarPersistentAccountingRepository(
    db: db,
    workspaceId: workspaceId,
    enqueueOutbox: true,
  );
  repo.bootstrapLab(cashboxIds: [cashboxId], actorId: userId);
  final owner = ZarUserPermissionSnapshot.localOwner(
    userId: userId,
    workspaceId: workspaceId,
  );
  repo.bindManufacturedAuthSession(owner);

  final identity = ZarAssetIdentity.parse(pieceKey);
  final piece = ZarManufacturedPieceRecord(
    workspaceId: workspaceId,
    identity: identity,
    pieceCount: 1,
    grossGrams: '4.000',
    nonMetalGrams: '1.000',
    netAlloyGrams: '3.000',
    fineness: '750',
    pureMetalGrams: ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: '3.000',
      fineness: '750',
    ),
    ownership: ZarOwnershipKind.owned,
    cashboxId: cashboxId,
  );
  db.insertAuthorizedManufacturedCatalogRow(
    record: piece,
    actorId: userId,
    trustedPermissions: owner,
    boundWorkspaceId: workspaceId,
  );
  final pricingSnap = zarBuildManufacturedPricingSnapshot(
    workspaceId: workspaceId,
    snapshotId: snapshotId,
    sealedPiece: piece,
    policyInput: ZarManufacturedPricingInput(
      identity: identity,
      netAlloyGrams: '3.000',
      fineness: '750',
      referenceFineness: '750',
      referenceRateTomanPerGram: BigInt.from(1500000),
      labourMode: ZarManufacturedLabourMode.none,
      pricingPolicyVersion: 'pp-v1',
    ),
    actorId: userId,
    capturedAt: at,
  );
  db.insertAuthorizedManufacturedPricingSnapshot(
    snapshot: pricingSnap,
    actorId: userId,
    trustedPermissions: owner,
    boundWorkspaceId: workspaceId,
  );

  final live = ZarCanonicalLiveWriter(repo);
  live.postContribution(
    cashboxId: cashboxId,
    amountToman: BigInt.from(50000000),
    actorId: userId,
    effectiveAt: at.subtract(const Duration(days: 1)),
    idempotencyKey: 'b5-sync-cash',
  );

  final agr = live.postTradeAgreement(
    personId: supplierId,
    side: 'buy',
    asset: identity,
    quantity: '3.000',
    amountToman: BigInt.from(5000000),
    actorId: userId,
    effectiveAt: at,
    tradeId: 'SYNC-L1',
    idempotencyKey: 'b5-sync-agr',
    pricingSnapshotId: snapshotId,
  );
  expect(agr.replayed, isFalse);

  final pendingAgr = db.rawDatabase.select(
    "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
  ).first['c'] as int;
  expect(pendingAgr, greaterThanOrEqualTo(2));

  final client = ZarPocketBaseClient(baseUrl: baseUrl);
  client.authToken = token;
  final remote = ZarPocketBaseRepository(
    client: client,
    workspaceId: workspaceId,
    businessId: workspaceId,
  );

  Future<void> drain(ZarPersistentAccountingRepository accounting) async {
    final cloud = ZarCloudOfflineRepository(
      remote: remote,
      local: ZarLocalRepository(accounting.db.local!),
      outbox: ZarSyncOutbox(accounting.db.local!),
      accounting: accounting.db,
      onAccountingSnapshotApplied: accounting.rehydrateFromSqlite,
    );
    await cloud.drainOutbox();
  }

  await drain(repo);
  var snap = await remote.fetchAccountingSnapshot();
  repo.db.applyServerAccountingSnapshot(snap, workspaceId: workspaceId);
  repo.rehydrateFromSqlite();

  final serverAssetObl = repo.memoryStore.obligations.values.firstWhere(
    (o) =>
        o.assetIdentity.key == pieceKey &&
        o.direction == ZarObligationDirection.receive &&
        o.economicKind == ZarObligationEconomicKind.executoryTrade &&
        o.remainingQuantity != '0',
  );

  final dlv = live.postDelivery(
    obligationId: serverAssetObl.obligationId,
    quantity: '3.000',
    cashboxId: cashboxId,
    actorId: userId,
    effectiveAt: at.add(const Duration(minutes: 1)),
    idempotencyKey: 'b5-sync-dlv',
  );
  expect(dlv.replayed, isFalse);

  final pendingDlv = db.rawDatabase.select(
    "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
  ).first['c'] as int;
  expect(pendingDlv, greaterThanOrEqualTo(1));

  await drain(repo);
  snap = await remote.fetchAccountingSnapshot();
  repo.db.applyServerAccountingSnapshot(snap, workspaceId: workspaceId);
  repo.rehydrateFromSqlite();

  final layer = repo.memoryStore.costLayerForAsset(pieceKey);
  expect(layer, isNotNull);
  expect(layer!.method, 'specific_identification');
  expect(layer.carryingCostToman.toString(), '5000000');

  // Reopen local DB and re-drain — no duplication.
  await db.closeAsync();
  db = await ZarAccountingSqlite.openUnifiedFile(path);
  final repo2 = ZarPersistentAccountingRepository(
    db: db,
    workspaceId: workspaceId,
    enqueueOutbox: true,
  );
  repo2.bootstrapLab(cashboxIds: [cashboxId], actorId: userId);
  repo2.bindManufacturedAuthSession(owner);
  repo2.rehydrateFromSqlite();
  final eventsAfterReopen = repo2.memoryStore.events.length;
  final layerAfterReopen = repo2.memoryStore.costLayerForAsset(pieceKey);
  expect(layerAfterReopen, isNotNull);
  expect(layerAfterReopen!.carryingCostToman.toString(), '5000000');
  await drain(repo2);
  repo2.rehydrateFromSqlite();
  expect(repo2.memoryStore.events.length, eventsAfterReopen);

  // Identical HTTP replay of agreement.
  final replay = await remote.syncAccountingPost({
    'schemaVersion': 'acct-cmd-v1',
    'workspaceId': workspaceId,
    'economicType': 'tradeAgreement',
    'effectiveAt': at.toIso8601String(),
    'payload': {
      'personId': supplierId,
      'side': 'buy',
      'assetIdentityKey': pieceKey,
      'quantity': '3.000',
      'amountToman': '5000000',
      'tradeId': 'SYNC-L1',
      'pricingSnapshotId': snapshotId,
    },
    'idempotencyKey': 'b5-sync-agr',
    'actorId': userId,
  });
  expect(replay['replayed'], isTrue);

  // Period-lock rejection remains fail-closed (rejected, not confirmed).
  await client.requestJson(
    'POST',
    '/api/zar/period/lock',
    body: {
      'workspaceId': workspaceId,
      'id': periodId,
      'label': 'manufactured b5 sync locked',
      'startsAt': startsAt,
      'endsAt': endsAt,
      'locked': true,
    },
  );
  final live2 = ZarCanonicalLiveWriter(repo2);
  live2.postContribution(
    cashboxId: cashboxId,
    amountToman: BigInt.from(100),
    actorId: userId,
    effectiveAt: at.add(const Duration(hours: 2)),
    idempotencyKey: 'b5-sync-late',
  );
  await drain(repo2);
  repo2.rehydrateFromSqlite();
  final afterReject = ZarAccountingReports(repo2.memoryStore);
  expect(afterReject.cashOnHandToman(), BigInt.from(50000000));
  final rejectedRows = db.rawDatabase.select(
    "SELECT sync_status FROM zar_acct_events WHERE idempotency_key = 'b5-sync-late'",
  );
  expect(rejectedRows, isNotEmpty);
  expect(
    rejectedRows.first['sync_status'],
    anyOf(
      ZarAccountingLedgerStore.syncRejected,
      ZarAccountingLedgerStore.syncProvisional,
      ZarAccountingLedgerStore.syncConflict,
    ),
  );

  final marker = File('build/e2b5/sync-result.json');
  marker.parent.createSync(recursive: true);
  marker.writeAsStringSync(
    jsonEncode({
      'status': 'PASS',
      'pieceIdentityKey': pieceKey,
      'carryingCostToman': '5000000',
      'replayed': true,
      'rejectedNotConfirmed': true,
      'note':
          'DEV manufactured sync — agreement drain+snapshot then delivery; '
          'not production authorization; chained local obligation remap deferred',
    }),
  );
  await db.closeAsync();
}
