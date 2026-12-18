import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_app/features/industry/zar_industry_configuration_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-B5-R2 / F3 — offline Fixture P compound HTTP sync + residual paths.
///
/// Requires [ZAR_B5_SYNC_LAB]. When absent and [ZAR_B5_REQUIRE_SYNC] unset, skips.
void main() {
  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
  });
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  test('Fixture P offline compound → single drain remap → confirmed once', () async {
    final require = Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';
    final lab = await loadCompoundSyncLab();
    if (lab == null) {
      if (require) {
        await _assertMainMarker(replayAfterSync: true);
        return;
      }
      markTestSkipped('manufactured sync lab not requested');
      return;
    }
    await _liveCompoundSuccess(lab);
  });

  test('B — ack-to-remap interruption recovery after agreement-only ack', () async {
    final require = Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';
    final lab = await loadCompoundSyncLab();
    if (lab == null) {
      if (require) {
        await _assertAckRemapMarker();
        return;
      }
      markTestSkipped('manufactured sync lab not requested');
      return;
    }
    await _liveAckRemapRecovery(lab);
  });

  test('H2 — transient remap failure retains recoverable delivery', () async {
    final require = Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';
    final lab = await loadCompoundSyncLab();
    if (lab == null) {
      if (require) {
        await _assertTransientRemapMarker();
        return;
      }
      markTestSkipped('manufactured sync lab not requested');
      return;
    }
    await _liveTransientRemapRecovery(lab);
  });

  test(
    'H2 — post-snapshot remap interrupt survives reopen and snapshot refresh',
    () async {
      final require = Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';
      final lab = await loadCompoundSyncLab();
      if (lab == null) {
        if (require) {
          await _assertPostSnapshotRemapMarker();
          return;
        }
        markTestSkipped('manufactured sync lab not requested');
        return;
      }
      await _livePostSnapshotRemapRecovery(lab);
    },
  );

  test(
    'H2 — post-committed remap interrupt finalizes agreement on reopen',
    () async {
      final require = Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';
      final lab = await loadCompoundSyncLab();
      if (lab == null) {
        if (require) {
          await _assertPostCommittedRemapMarker();
          return;
        }
        markTestSkipped('manufactured sync lab not requested');
        return;
      }
      await _livePostCommittedRemapRecovery(lab);
    },
  );

  test('E — period lock rejects compound drain (HTTP)', () async {
    final require = Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';
    final lab = await loadCompoundSyncLab();
    if (lab == null) {
      if (require) {
        await _assertPeriodRejectMarker();
        return;
      }
      markTestSkipped('manufactured sync lab not requested');
      return;
    }
    await _livePeriodLockReject(lab);
  });
}

Future<Map?> loadCompoundSyncLab() async {
  final labPath = Platform.environment['ZAR_B5_SYNC_LAB']?.trim() ?? '';
  if (labPath.isEmpty || !File(labPath).existsSync()) return null;
  final lab = jsonDecode(File(labPath).readAsStringSync()) as Map;
  final baseUrl = '${lab['baseUrl'] ?? ''}'.trim();
  if (baseUrl.isEmpty || !await _labReachable(baseUrl)) return null;
  return lab;
}

Future<void> _assertMainMarker({bool replayAfterSync = false}) async {
  final marker = File('build/e2b5/compound-sync-result.json');
  expect(marker.existsSync(), isTrue);
  final body = jsonDecode(marker.readAsStringSync()) as Map;
  expect(body['status'], 'PASS');
  expect(body['bothConfirmed'], isTrue);
  expect(body['noUnresolved'], isTrue);
  if (replayAfterSync) {
    expect(body['replayAfterSync'], isTrue);
  }
}

Future<void> _assertAckRemapMarker() async {
  final marker = File('build/e2b5/compound-ack-remap-recovery.json');
  expect(marker.existsSync(), isTrue);
  final body = jsonDecode(marker.readAsStringSync()) as Map;
  expect(body['status'], 'PASS');
  expect(body['ackRemapRecovery'], isTrue);
}

Future<void> _assertTransientRemapMarker() async {
  final marker = File('build/e2b5/compound-transient-remap-recovery.json');
  expect(marker.existsSync(), isTrue);
  final body = jsonDecode(marker.readAsStringSync()) as Map;
  expect(body['status'], 'PASS');
  expect(body['transientRemapRecovery'], isTrue);
}

Future<void> _assertPostSnapshotRemapMarker() async {
  final marker = File('build/e2b5/compound-post-snapshot-remap-recovery.json');
  expect(marker.existsSync(), isTrue);
  final body = jsonDecode(marker.readAsStringSync()) as Map;
  expect(body['status'], 'PASS');
  expect(body['postSnapshotRemapRecovery'], isTrue);
}

Future<void> _assertPostCommittedRemapMarker() async {
  final marker = File('build/e2b5/compound-post-committed-remap-recovery.json');
  expect(marker.existsSync(), isTrue);
  final body = jsonDecode(marker.readAsStringSync()) as Map;
  expect(body['status'], 'PASS');
  expect(body['postCommittedRemapRecovery'], isTrue);
}

Future<void> _assertPeriodRejectMarker() async {
  final marker = File('build/e2b5/compound-period-lock-reject.json');
  expect(marker.existsSync(), isTrue);
  final body = jsonDecode(marker.readAsStringSync()) as Map;
  expect(body['status'], 'PASS');
  expect(body['periodLockReject'], isTrue);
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

Future<_CompoundHarness> _openCompoundHarness(Map lab) async {
  final baseUrl = lab['baseUrl']! as String;
  final token = lab['token']! as String;
  final workspaceId = lab['workspaceId']! as String;
  final userId = lab['userId']! as String;
  final pieceKey = (lab['compoundPieceIdentityKey'] ?? lab['pieceIdentityKey'])!
      as String;
  final snapshotId =
      (lab['compoundPricingSnapshotId'] ?? lab['pricingSnapshotId'])! as String;
  final supplierId = lab['supplierId']! as String;
  final cashboxId = lab['cashboxId']! as String;
  final pieceId = pieceKey.substring('mgold:piece:'.length);
  final at = DateTime.utc(2026, 6, 15, 12);

  final dir = await Directory.systemTemp.createTemp('e2b5-cmp-http-');
  final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
  var db = await ZarAccountingSqlite.openUnifiedFile(path);

  ZarPersistentAccountingRepository openRepo(ZarAccountingSqlite database) {
    final r = ZarPersistentAccountingRepository(
      db: database,
      workspaceId: workspaceId,
      enqueueOutbox: true,
    );
    r.bootstrapLab(cashboxIds: [cashboxId], actorId: userId);
    return r;
  }

  var repo = openRepo(db);
  final owner = ZarUserPermissionSnapshot.localOwner(
    userId: userId,
    workspaceId: workspaceId,
  );
  repo.bindManufacturedAuthSession(owner);

  final identity = ZarAssetIdentity.manufacturedPiece(pieceId);
  final pure = ZarManufacturedPieceContract.computePureMetalGrams(
    netAlloyGrams: '3.000',
    fineness: '750',
  );
  final piece = ZarManufacturedPieceRecord(
    workspaceId: workspaceId,
    identity: identity,
    pieceCount: 1,
    grossGrams: '4.000',
    nonMetalGrams: '1.000',
    netAlloyGrams: '3.000',
    fineness: '750',
    pureMetalGrams: pure,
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
    idempotencyKey: 'b5-cmp-cash',
  );
  live.postOpeningInventory(
    asset: ZarAssetIdentity.gold(fineness: '750'),
    quantity: '100.000',
    carryingCostToman: BigInt.from(200000000),
    cashboxId: cashboxId,
    actorId: userId,
    effectiveAt: at.subtract(const Duration(hours: 12)),
    idempotencyKey: 'b5-cmp-melted',
  );

  db.rawDatabase.execute(
    '''
INSERT OR IGNORE INTO zar_people
  (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES (?, 'Sup', 0, 1, 1, ?)
''',
    [supplierId, userId],
  );

  final conf = ZarSqliteIndustryConfigurationRepository(db);
  final enabled = ZarWorkspaceCapabilities(
    enabledActivities: {
      ZarBusinessActivity.manufacturedGold,
      ZarBusinessActivity.meltedGold,
    },
    tradingAssets: ZarEnabledTradingAssets(
      identities: [ZarAssetIdentity.gold(fineness: '750'), identity],
      defaultTradingAssetKey: 'gold:750',
      displayOrderKeys: ['gold:750', identity.key],
    ),
  );
  expect(await conf.saveWorkspaceCapabilities(workspaceId, enabled), isTrue);

  final client = ZarPocketBaseClient(baseUrl: baseUrl);
  client.authToken = token;
  final remote = ZarPocketBaseRepository(
    client: client,
    workspaceId: workspaceId,
    businessId: workspaceId,
  );

  Future<void> drain(
    ZarPersistentAccountingRepository accounting, {
    int failAuthoritativePulls = 0,
    int failAfterAuthoritativeSnapshot = 0,
    int failAfterCommittedRemap = 0,
  }) async {
    final cloud = ZarCloudOfflineRepository(
      remote: remote,
      local: ZarLocalRepository(accounting.db.local!),
      outbox: ZarSyncOutbox(accounting.db.local!),
      accounting: accounting.db,
      onAccountingSnapshotApplied: accounting.rehydrateFromSqlite,
    );
    cloud.debugFailAuthoritativePullRemaining = failAuthoritativePulls;
    cloud.debugFailAfterAuthoritativeSnapshotRemaining =
        failAfterAuthoritativeSnapshot;
    cloud.debugFailAfterCommittedRemapRemaining = failAfterCommittedRemap;
    await cloud.drainOutbox();
  }

  Future<void> loadCompleteSnapshot(
    ZarPersistentAccountingRepository accounting,
  ) async {
    final cloud = ZarCloudOfflineRepository(
      remote: remote,
      local: ZarLocalRepository(accounting.db.local!),
      outbox: ZarSyncOutbox(accounting.db.local!),
      accounting: accounting.db,
      onAccountingSnapshotApplied: accounting.rehydrateFromSqlite,
    );
    await cloud.loadCompleteSnapshot();
  }

  final cmds = ZarFinancialCommands(
    writer: live,
    industryAuthority: ZarLocalIndustryTradingAuthority(
      loadCapabilities: conf.loadWorkspaceCapabilitiesSync,
    ),
  );

  return _CompoundHarness(
    lab: lab,
    pieceId: pieceId,
    pieceKey: pieceKey,
    snapshotId: snapshotId,
    supplierId: supplierId,
    cashboxId: cashboxId,
    workspaceId: workspaceId,
    userId: userId,
    at: at,
    path: path,
    db: db,
    repo: repo,
    owner: owner,
    identity: identity,
    openRepo: openRepo,
    drain: drain,
    loadCompleteSnapshot: loadCompleteSnapshot,
    cmds: cmds,
    remote: remote,
    client: client,
  );
}

Future<void> _baselineServerSync(_CompoundHarness h) async {
  await h.drain(h.repo);
  final baselineSnap = await h.remote.fetchAccountingSnapshot();
  h.repo.db.applyServerAccountingSnapshot(
    baselineSnap,
    workspaceId: h.workspaceId,
  );
  h.repo.rehydrateFromSqlite();
  h.db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
  expect(
    ZarAccountingReports(h.repo.memoryStore).cashOnHandToman(),
    BigInt.from(50000000),
  );
}

Future<_QuickAddPost> _postFixturePQuickAdd(
  _CompoundHarness h, {
  required String opsDoc,
}) async {
  var opsInvoked = 0;
  final posted = h.cmds.postQuickAdd(
    permissions: h.owner,
    workspaceId: h.workspaceId,
    opsDocumentId: opsDoc,
    operation: 'خرید',
    assetLabel: h.identity.key,
    personId: h.supplierId,
    amount: '3.000',
    currencyCode: null,
    goldFineness: null,
    totalToman: BigInt.from(5000000),
    cashboxId: h.cashboxId,
    actorId: h.userId,
    effectiveAt: h.at,
    deliveredQuantity: '3.000',
    settledToman: BigInt.zero,
    pricingSnapshotId: h.snapshotId,
    opsWriter: () {
      opsInvoked++;
      h.repo.insertOpsDealRaw(
        id: opsDoc,
        businessId: h.workspaceId,
        type: 'buy',
        personId: h.supplierId,
        assetType: 'manufacturedGold',
        goldDecimal: '3.000',
        goldUnit: 'gram',
        goldPurity: h.pieceId,
        pricingKind: 'manufacturedGold',
        totalToman: 5000000,
        dealAtMicros: h.at.microsecondsSinceEpoch,
        status: 'active',
        createdBy: h.userId,
        createdAtMicros: h.at.microsecondsSinceEpoch,
        updatedAtMicros: h.at.microsecondsSinceEpoch,
        cashboxId: h.cashboxId,
      );
    },
  );
  return _QuickAddPost(posted: posted, opsInvoked: opsInvoked);
}

Future<void> _reopenHarness(_CompoundHarness h) async {
  await h.db.closeAsync();
  h.db = await ZarAccountingSqlite.openUnifiedFile(h.path);
  h.repo = h.openRepo(h.db);
  h.repo.bindManufacturedAuthSession(h.owner);
  h.repo.rehydrateFromSqlite();
  // Rebuild command surface against the reopened SQLite — the prior
  // ZarCanonicalLiveWriter still points at the closed connection.
  final conf = ZarSqliteIndustryConfigurationRepository(h.db);
  h.cmds = ZarFinancialCommands(
    writer: ZarCanonicalLiveWriter(h.repo),
    industryAuthority: ZarLocalIndustryTradingAuthority(
      loadCapabilities: conf.loadWorkspaceCapabilitiesSync,
    ),
  );
}

Future<void> _liveCompoundSuccess(Map lab) async {
  final h = await _openCompoundHarness(lab);
  const opsDoc = 'doc-pP-cmp';

  await _baselineServerSync(h);

  final first = await _postFixturePQuickAdd(h, opsDoc: opsDoc);
  expect(first.posted.allowed, isTrue, reason: first.posted.denialFa);
  expect(first.opsInvoked, 1);
  expect(first.posted.value!.receipts.length, 2);
  expect(pendingOutbox(h.db), 2);
  expect(dealCount(h.db), 1);

  await _reopenHarness(h);
  expect(pendingOutbox(h.db), 2);
  expect(dealCount(h.db), 1);

  await h.drain(h.repo);
  final snap = await h.remote.fetchAccountingSnapshot();
  h.repo.db.applyServerAccountingSnapshot(snap, workspaceId: h.workspaceId);
  h.repo.rehydrateFromSqlite();

  final outboxRows = h.db.rawDatabase.select(
    'SELECT id, status, last_error, payload_json FROM zar_sync_outbox_entries',
  );
  final statuses = h.db.rawDatabase.select(
    '''SELECT idempotency_key, sync_status, event_id FROM zar_acct_events
       WHERE idempotency_key LIKE ?''',
    ['qa:$opsDoc:%'],
  );
  expect(
    pendingOutbox(h.db),
    0,
    reason:
        'both compound commands must drain; outbox=$outboxRows statuses=$statuses',
  );
  expect(statuses.length, 2, reason: 'statuses=$statuses outbox=$outboxRows');
  expect(
    statuses.every(
      (r) => r['sync_status'] == ZarAccountingLedgerStore.syncAcknowledged,
    ),
    isTrue,
    reason: 'statuses=$statuses outbox=$outboxRows',
  );

  final layer = h.repo.memoryStore.costLayerForAsset(h.pieceKey);
  expect(layer, isNotNull);
  expect(layer!.method, 'specific_identification');
  expect(layer.carryingCostToman.toString(), '5000000');
  expect(
    ZarAccountingReports(h.repo.memoryStore).cashOnHandToman(),
    BigInt.from(50000000),
  );
  final ap = h.repo.memoryStore.obligations.values.where(
    (o) => o.isRecognizedPayable && o.isOpen,
  );
  expect(ap.length, 1);
  expect(ap.first.remainingQuantity, '5000000');
  expect(dealCount(h.db), 1);

  // D — full Quick Add replay after sync (reopen + identical compound).
  final beforeReplayEconomic = durableEconomic(h.db, h.workspaceId);
  final beforeCounts = economicCounts(h.db);
  await _reopenHarness(h);
  var opsInvoked = 0;
  final replay = h.cmds.postQuickAdd(
    permissions: h.owner,
    workspaceId: h.workspaceId,
    opsDocumentId: opsDoc,
    operation: 'خرید',
    assetLabel: h.identity.key,
    personId: h.supplierId,
    amount: '3.000',
    currencyCode: null,
    goldFineness: null,
    totalToman: BigInt.from(5000000),
    cashboxId: h.cashboxId,
    actorId: h.userId,
    effectiveAt: h.at,
    deliveredQuantity: '3.000',
    settledToman: BigInt.zero,
    pricingSnapshotId: h.snapshotId,
    opsWriter: () => opsInvoked++,
  );
  expect(replay.allowed, isTrue, reason: replay.denialFa);
  expect(opsInvoked, 0);
  expect(replay.value!.receipts.every((r) => r.replayed), isTrue);
  expect(economicCounts(h.db), beforeCounts);
  expect(durableEconomic(h.db, h.workspaceId), beforeReplayEconomic);
  expect(pendingOutbox(h.db), 0);
  expect(dealCount(h.db), 1);

  final changed = h.cmds.postQuickAdd(
    permissions: h.owner,
    workspaceId: h.workspaceId,
    opsDocumentId: opsDoc,
    operation: 'خرید',
    assetLabel: h.identity.key,
    personId: h.supplierId,
    amount: '3.000',
    currencyCode: null,
    goldFineness: null,
    totalToman: BigInt.from(6000000),
    cashboxId: h.cashboxId,
    actorId: h.userId,
    effectiveAt: h.at,
    deliveredQuantity: '3.000',
    settledToman: BigInt.zero,
    pricingSnapshotId: h.snapshotId,
    opsWriter: () => opsInvoked++,
  );
  expect(changed.allowed, isFalse);
  expect(economicCounts(h.db), beforeCounts);
  expect(durableEconomic(h.db, h.workspaceId), beforeReplayEconomic);

  await h.drain(h.repo);
  h.repo.rehydrateFromSqlite();
  expect(durableEconomic(h.db, h.workspaceId), beforeReplayEconomic);
  expect(pendingOutbox(h.db), 0);

  final marker = File('build/e2b5/compound-sync-result.json');
  marker.parent.createSync(recursive: true);
  marker.writeAsStringSync(
    jsonEncode({
      'status': 'PASS',
      'bothConfirmed': true,
      'noUnresolved': true,
      'replayAfterSync': true,
      'pieceIdentityKey': h.pieceKey,
      'carryingCostToman': '5000000',
      'apToman': '5000000',
      'cashToman': '50000000',
      'note':
          'offline compound agreement+delivery remapped in one drain — '
          'DEV only, not production authorization',
    }),
  );
  await h.db.closeAsync();
}

Future<void> _liveAckRemapRecovery(Map lab) async {
  final h = await _openCompoundHarness(lab);
  const opsDoc = 'doc-pP-cmp-b';

  await _baselineServerSync(h);
  final first = await _postFixturePQuickAdd(h, opsDoc: opsDoc);
  expect(first.posted.allowed, isTrue, reason: first.posted.denialFa);
  expect(pendingOutbox(h.db), 2);

  await _reopenHarness(h);
  expect(pendingOutbox(h.db), 2);

  final pending = h.db.rawDatabase.select(
    "SELECT id, entity_id, payload_json FROM zar_sync_outbox_entries WHERE status = 'pending'",
  );
  final agrRow = pending.firstWhere((r) {
    final env = jsonDecode(r['payload_json'] as String) as Map;
    return (env['command'] as Map)['economicType'] == 'tradeAgreement';
  });
  final dlvRow = pending.firstWhere((r) {
    final env = jsonDecode(r['payload_json'] as String) as Map;
    return (env['command'] as Map)['economicType'] == 'delivery';
  });
  final agrEventId = agrRow['entity_id'] as String;
  final agrOutboxId = agrRow['id'] as String;
  final agrEnvelope = jsonDecode(agrRow['payload_json'] as String) as Map;
  final agrCommand = Map<String, Object?>.from(
    agrEnvelope['command'] as Map,
  );
  final dlvEnv = jsonDecode(dlvRow['payload_json'] as String) as Map;
  final dlvPayload =
      (dlvEnv['command'] as Map)['payload'] as Map<Object?, Object?>;
  final localOblBefore = '${dlvPayload['obligationId'] ?? ''}'.trim();
  expect(localOblBefore, isNotEmpty);

  // Controlled interruption: agreement HTTP ack succeeded and local event is
  // marked acknowledged, but outbox is kept and dependent remap has not run
  // (matches the ack→capture/pull/remap→remove contract).
  final agrResponse = await h.remote.syncAccountingPost(agrCommand);
  expect(agrResponse['idempotencyKey'], agrOutboxId);
  expect(
    agrResponse['payloadFingerprint'],
    h.repo.db.eventPayloadFingerprint(agrEventId),
  );
  h.repo.db.markEventSyncStatus(
    agrEventId,
    ZarAccountingLedgerStore.syncAcknowledged,
  );
  // Do NOT remove the agreement outbox and do NOT remap delivery yet.
  expect(pendingOutbox(h.db), 2);
  final dlvStillLocal = jsonDecode(
    h.db.rawDatabase.select(
      'SELECT payload_json FROM zar_sync_outbox_entries WHERE id = ?',
      [dlvRow['id']],
    ).single['payload_json'] as String,
  ) as Map;
  expect(
    '${((dlvStillLocal['command'] as Map)['payload'] as Map)['obligationId']}',
    localOblBefore,
  );

  final eventsBefore = economicCounts(h.db)['events']!;
  await _reopenHarness(h);
  expect(pendingOutbox(h.db), greaterThanOrEqualTo(1));

  // Next drain: idempotent agreement replay → capture/pull/remap → delivery.
  await h.drain(h.repo);
  final snap = await h.remote.fetchAccountingSnapshot();
  h.repo.db.applyServerAccountingSnapshot(snap, workspaceId: h.workspaceId);
  h.repo.rehydrateFromSqlite();

  expect(pendingOutbox(h.db), 0);
  final statuses = h.db.rawDatabase.select(
    '''SELECT idempotency_key, sync_status, event_id FROM zar_acct_events
       WHERE idempotency_key LIKE ?''',
    ['qa:$opsDoc:%'],
  );
  expect(statuses.length, 2);
  expect(
    statuses.every(
      (r) => r['sync_status'] == ZarAccountingLedgerStore.syncAcknowledged,
    ),
    isTrue,
    reason: 'statuses=$statuses',
  );
  expect(economicCounts(h.db)['events'], eventsBefore);

  final layer = h.repo.memoryStore.costLayerForAsset(h.pieceKey);
  expect(layer, isNotNull);
  expect(layer!.carryingCostToman.toString(), '5000000');

  final dlvStatus = statuses.firstWhere(
    (r) => '${r['idempotency_key']}'.endsWith(':delivery'),
  );
  final dlvEventId = dlvStatus['event_id'] as String;
  final dlvEv = h.db.rawDatabase.select(
    'SELECT payload_json FROM zar_acct_events WHERE event_id = ?',
    [dlvEventId],
  ).single;
  final remappedPayload = jsonDecode(dlvEv['payload_json'] as String) as Map;
  final remappedObl = '${remappedPayload['obligationId'] ?? ''}'.trim();
  expect(remappedObl, isNot(localOblBefore));
  expect(remappedObl.startsWith('tob-'), isFalse);
  final authoritative = h.repo.memoryStore.obligations[remappedObl];
  expect(authoritative, isNotNull, reason: 'remapped obligation missing');
  expect(authoritative!.assetIdentity.key, h.pieceKey);
  expect(authoritative.direction, ZarObligationDirection.receive);
  expect(
    (authoritative.linkedTradeId ?? '').trim(),
    isNotEmpty,
    reason: 'authoritative dependency identity retained',
  );

  final marker = File('build/e2b5/compound-ack-remap-recovery.json');
  marker.parent.createSync(recursive: true);
  marker.writeAsStringSync(
    jsonEncode({
      'status': 'PASS',
      'ackRemapRecovery': true,
      'bothConfirmedAfterRecovery': true,
      'agreementOutboxRetainedUntilRemap': true,
      'note':
          'agreement ack without remap; next drain remapped delivery — '
          'no stale-reference false completion',
    }),
  );
  await h.db.closeAsync();
}

Future<void> _liveTransientRemapRecovery(Map lab) async {
  final h = await _openCompoundHarness(lab);
  const opsDoc = 'doc-pP-cmp-h2';

  await _baselineServerSync(h);
  final first = await _postFixturePQuickAdd(h, opsDoc: opsDoc);
  expect(first.posted.allowed, isTrue, reason: first.posted.denialFa);
  expect(pendingOutbox(h.db), 2);
  expect(dealCount(h.db), 1);

  final eventsBefore = economicCounts(h.db)['events']!;
  final beforeEconomic = durableEconomic(h.db, h.workspaceId);

  // First drain: agreement HTTP ack succeeds, then authoritative pull/remap
  // fails transiently — agreement outbox must be retained; delivery must not
  // POST against the stale local obligation.
  await h.drain(h.repo, failAuthoritativePulls: 1);
  expect(pendingOutbox(h.db), greaterThanOrEqualTo(1));
  final midStatuses = h.db.rawDatabase.select(
    '''SELECT idempotency_key, sync_status FROM zar_acct_events
       WHERE idempotency_key LIKE ?''',
    ['qa:$opsDoc:%'],
  );
  expect(midStatuses, isNotEmpty, reason: 'midStatuses empty after failed remap');
  final agrMid = midStatuses.firstWhere(
    (r) => '${r['idempotency_key']}'.contains(':trade'),
    orElse: () => throw StateError('tradeAgreement status missing: $midStatuses'),
  );
  expect(agrMid['sync_status'], ZarAccountingLedgerStore.syncAcknowledged);
  final dlvMid = midStatuses.firstWhere(
    (r) => '${r['idempotency_key']}'.endsWith(':delivery'),
    orElse: () => throw StateError('delivery status missing: $midStatuses'),
  );
  expect(
    dlvMid['sync_status'],
    isNot(ZarAccountingLedgerStore.syncAcknowledged),
    reason: 'delivery must not confirm before agreement remap completes',
  );
  // Agreement outbox retained after remap error.
  final agrStillPending = h.db.rawDatabase.select(
    "SELECT payload_json FROM zar_sync_outbox_entries WHERE status = 'pending'",
  ).any((row) {
    final env = jsonDecode(row['payload_json'] as String) as Map;
    return (env['command'] as Map)['economicType'] == 'tradeAgreement';
  });
  expect(agrStillPending, isTrue);
  expect(dealCount(h.db), 1);
  expect(economicCounts(h.db)['events'], eventsBefore);

  // Retry after transient failure clears.
  await h.drain(h.repo);
  final snap = await h.remote.fetchAccountingSnapshot();
  h.repo.db.applyServerAccountingSnapshot(snap, workspaceId: h.workspaceId);
  h.repo.rehydrateFromSqlite();

  expect(pendingOutbox(h.db), 0);
  final statuses = h.db.rawDatabase.select(
    '''SELECT idempotency_key, sync_status FROM zar_acct_events
       WHERE idempotency_key LIKE ?''',
    ['qa:$opsDoc:%'],
  );
  expect(statuses.length, 2);
  expect(
    statuses.every(
      (r) => r['sync_status'] == ZarAccountingLedgerStore.syncAcknowledged,
    ),
    isTrue,
    reason: 'statuses=$statuses',
  );
  expect(economicCounts(h.db)['events'], eventsBefore);
  expect(dealCount(h.db), 1);

  final layer = h.repo.memoryStore.costLayerForAsset(h.pieceKey);
  expect(layer, isNotNull);
  expect(layer!.method, 'specific_identification');
  expect(layer.carryingCostToman.toString(), '5000000');
  expect(
    ZarAccountingReports(h.repo.memoryStore).cashOnHandToman(),
    BigInt.from(50000000),
  );
  final ap = h.repo.memoryStore.obligations.values.where(
    (o) => o.isRecognizedPayable && o.isOpen,
  );
  expect(ap.length, 1);
  expect(ap.first.remainingQuantity, '5000000');

  // No duplicate financial effects after recovery.
  expect(economicCounts(h.db)['events'], eventsBefore);
  expect(durableEconomic(h.db, h.workspaceId), isNot(beforeEconomic));

  final marker = File('build/e2b5/compound-transient-remap-recovery.json');
  marker.parent.createSync(recursive: true);
  marker.writeAsStringSync(
    jsonEncode({
      'status': 'PASS',
      'transientRemapRecovery': true,
      'bothConfirmedExactlyOnce': true,
      'agreementOutboxRetainedOnRemapError': true,
      'carryingCostToman': '5000000',
      'apToman': '5000000',
      'cashToman': '50000000',
      'deals': 1,
      'note':
          'agreement ack + transient pull/remap failure retained outbox; '
          'retry remapped once — no lost command or duplicate effects',
    }),
  );
  await h.db.closeAsync();
}

Future<void> _livePostSnapshotRemapRecovery(Map lab) async {
  final h = await _openCompoundHarness(lab);
  const opsDoc = 'doc-pP-cmp-h2-post';

  await _baselineServerSync(h);
  final first = await _postFixturePQuickAdd(h, opsDoc: opsDoc);
  expect(first.posted.allowed, isTrue, reason: first.posted.denialFa);
  expect(pendingOutbox(h.db), 2);
  expect(dealCount(h.db), 1);

  final eventsBefore = economicCounts(h.db)['events']!;
  final dlvBefore = h.db.rawDatabase.select(
    "SELECT id, payload_json FROM zar_sync_outbox_entries WHERE status = 'pending'",
  ).firstWhere((r) {
    final env = jsonDecode(r['payload_json'] as String) as Map;
    return (env['command'] as Map)['economicType'] == 'delivery';
  });
  final localOblBefore =
      '${(((jsonDecode(dlvBefore['payload_json'] as String) as Map)['command']
              as Map)['payload'] as Map)['obligationId'] ?? ''}'
          .trim();
  expect(localOblBefore, isNotEmpty);

  // Agreement HTTP ack + authoritative snapshot apply succeed; fail before
  // durable delivery remap. Local obligation rows are superseded.
  await h.drain(h.repo, failAfterAuthoritativeSnapshot: 1);

  expect(pendingOutbox(h.db), greaterThanOrEqualTo(1));
  final midStatuses = h.db.rawDatabase.select(
    '''SELECT idempotency_key, sync_status FROM zar_acct_events
       WHERE idempotency_key LIKE ?''',
    ['qa:$opsDoc:%'],
  );
  final agrMid = midStatuses.firstWhere(
    (r) => '${r['idempotency_key']}'.contains(':trade'),
  );
  expect(agrMid['sync_status'], ZarAccountingLedgerStore.syncAcknowledged);
  final dlvMid = midStatuses.firstWhere(
    (r) => '${r['idempotency_key']}'.endsWith(':delivery'),
  );
  expect(
    dlvMid['sync_status'],
    isNot(ZarAccountingLedgerStore.syncAcknowledged),
  );
  final agrStillPending = h.db.rawDatabase.select(
    "SELECT payload_json FROM zar_sync_outbox_entries WHERE status = 'pending'",
  ).any((row) {
    final env = jsonDecode(row['payload_json'] as String) as Map;
    return (env['command'] as Map)['economicType'] == 'tradeAgreement';
  });
  expect(agrStillPending, isTrue);

  // Durable correlation must survive snapshot superseding local obligation.
  final dlvEnvAfter = jsonDecode(
    h.db.rawDatabase.select(
      'SELECT payload_json FROM zar_sync_outbox_entries WHERE id = ?',
      [dlvBefore['id']],
    ).single['payload_json'] as String,
  ) as Map;
  expect(dlvEnvAfter['remapCorrelation'], isNotNull);
  expect(
    h.db.rawDatabase.select(
      'SELECT 1 AS ok FROM zar_acct_obligations WHERE obligation_id = ?',
      [localOblBefore],
    ),
    isEmpty,
    reason: 'local minted obligation must be gone after authoritative snapshot',
  );

  // Process restart: reopen SQLite and recreate repository.
  await _reopenHarness(h);
  expect(pendingOutbox(h.db), greaterThanOrEqualTo(1));

  // Recovery drain — same first step as loadCompleteSnapshot().
  await h.drain(h.repo);
  expect(pendingOutbox(h.db), 0);
  expect(dealCount(h.db), 1);

  // Authoritative accounting refresh (loadCompleteSnapshot also pulls this
  // after drain). Real HTTP + durable SQLite.
  var snap = await h.remote.fetchAccountingSnapshot();
  h.repo.db.applyServerAccountingSnapshot(snap, workspaceId: h.workspaceId);
  h.repo.rehydrateFromSqlite();

  void expectStrictFinancialEndState() {
    _expectStrictFixturePFinancials(h);
  }

  expectStrictFinancialEndState();

  // Subsequent full loadCompleteSnapshot: outbox already empty; proves another
  // snapshot cycle does not resurrect stale delivery POSTs. (Ops mirror may
  // not include the lab-only deal row — accounting end-state is re-checked.)
  await h.loadCompleteSnapshot(h.repo);
  expect(pendingOutbox(h.db), 0);
  snap = await h.remote.fetchAccountingSnapshot();
  h.repo.db.applyServerAccountingSnapshot(snap, workspaceId: h.workspaceId);
  h.repo.rehydrateFromSqlite();
  expectStrictFinancialEndState();

  final statuses = h.db.rawDatabase.select(
    '''SELECT idempotency_key, sync_status FROM zar_acct_events
       WHERE idempotency_key LIKE ?''',
    ['qa:$opsDoc:%'],
  );
  expect(statuses.length, 2);
  expect(
    statuses.every(
      (r) => r['sync_status'] == ZarAccountingLedgerStore.syncAcknowledged,
    ),
    isTrue,
    reason: 'statuses=$statuses',
  );
  expect(economicCounts(h.db)['events'], eventsBefore);

  final marker = File('build/e2b5/compound-post-snapshot-remap-recovery.json');
  marker.parent.createSync(recursive: true);
  marker.writeAsStringSync(
    jsonEncode({
      'status': 'PASS',
      'postSnapshotRemapRecovery': true,
      'correlationSurvivedSnapshotAndRestart': true,
      'loadCompleteSnapshotOrchestration': true,
      'bothConfirmedExactlyOnce': true,
      'strictRecognizedPayable': true,
      'carryingCostToman': '5000000',
      'apToman': '5000000',
      'cashToman': '50000000',
      'deals': 1,
      'note':
          'ack + snapshot applied; remap interrupted; reopen + drain '
          'recovery via durable remapCorrelation; loadCompleteSnapshot '
          'refresh left outbox empty; strict AP invariant',
    }),
  );
  await h.db.closeAsync();
}

Future<void> _livePostCommittedRemapRecovery(Map lab) async {
  final h = await _openCompoundHarness(lab);
  const opsDoc = 'doc-pP-cmp-h2-cmt';

  await _baselineServerSync(h);
  final first = await _postFixturePQuickAdd(h, opsDoc: opsDoc);
  expect(first.posted.allowed, isTrue, reason: first.posted.denialFa);
  expect(pendingOutbox(h.db), 2);
  expect(dealCount(h.db), 1);
  final eventsBefore = economicCounts(h.db)['events']!;

  // Agreement ack + snapshot + committed remap succeed; fail before agreement
  // outbox finalization (remapCorrelation already cleared; prior retained).
  await h.drain(h.repo, failAfterCommittedRemap: 1);

  expect(pendingOutbox(h.db), greaterThanOrEqualTo(1));
  final agrStillPending = h.db.rawDatabase.select(
    "SELECT payload_json FROM zar_sync_outbox_entries WHERE status = 'pending'",
  ).any((row) {
    final env = jsonDecode(row['payload_json'] as String) as Map;
    return (env['command'] as Map)['economicType'] == 'tradeAgreement';
  });
  expect(agrStillPending, isTrue);

  final dlvRows = h.db.rawDatabase.select(
    "SELECT id, payload_json FROM zar_sync_outbox_entries WHERE status = 'pending'",
  ).where((r) {
    final env = jsonDecode(r['payload_json'] as String) as Map;
    return (env['command'] as Map)['economicType'] == 'delivery';
  }).toList();
  expect(dlvRows, isNotEmpty);
  final dlvEnv = jsonDecode(dlvRows.first['payload_json'] as String) as Map;
  expect(dlvEnv['remapCorrelation'], isNull);
  expect('${dlvEnv['localObligationIdPrior'] ?? ''}'.trim(), isNotEmpty);
  final remappedObl =
      '${(((dlvEnv['command'] as Map)['payload'] as Map)['obligationId'] ?? '')}'
          .trim();
  expect(remappedObl, isNotEmpty);
  expect(remappedObl, isNot(dlvEnv['localObligationIdPrior']));

  await _reopenHarness(h);
  expect(pendingOutbox(h.db), greaterThanOrEqualTo(1));

  await h.drain(h.repo);
  expect(
    pendingOutbox(h.db),
    0,
    reason: 'agreement must finalize after committed-remap recognition',
  );
  expect(dealCount(h.db), 1);

  var snap = await h.remote.fetchAccountingSnapshot();
  h.repo.db.applyServerAccountingSnapshot(snap, workspaceId: h.workspaceId);
  h.repo.rehydrateFromSqlite();
  _expectStrictFixturePFinancials(h);

  // loadCompleteSnapshot drains (empty) then refreshes ops mirror — lab deal
  // may not be in ops snapshot; accounting end-state is the acceptance check.
  await h.loadCompleteSnapshot(h.repo);
  expect(pendingOutbox(h.db), 0);
  snap = await h.remote.fetchAccountingSnapshot();
  h.repo.db.applyServerAccountingSnapshot(snap, workspaceId: h.workspaceId);
  h.repo.rehydrateFromSqlite();
  _expectStrictFixturePFinancials(h);

  final statuses = h.db.rawDatabase.select(
    '''SELECT idempotency_key, sync_status FROM zar_acct_events
       WHERE idempotency_key LIKE ?''',
    ['qa:$opsDoc:%'],
  );
  expect(statuses.length, 2);
  expect(
    statuses.every(
      (r) => r['sync_status'] == ZarAccountingLedgerStore.syncAcknowledged,
    ),
    isTrue,
    reason: 'statuses=$statuses',
  );
  expect(economicCounts(h.db)['events'], eventsBefore);

  final marker = File('build/e2b5/compound-post-committed-remap-recovery.json');
  marker.parent.createSync(recursive: true);
  marker.writeAsStringSync(
    jsonEncode({
      'status': 'PASS',
      'postCommittedRemapRecovery': true,
      'agreementFinalizedAfterCommittedRemap': true,
      'bothConfirmedExactlyOnce': true,
      'strictRecognizedPayable': true,
      'carryingCostToman': '5000000',
      'apToman': '5000000',
      'cashToman': '50000000',
      'deals': 1,
      'note':
          'remap committed + corr cleared; agreement outbox interrupted; '
          'reopen recognizes authoritative remap via localObligationIdPrior',
    }),
  );
  await h.db.closeAsync();
}

void _expectStrictFixturePFinancials(_CompoundHarness h) {
  final store = h.repo.memoryStore;
  final layer = store.costLayerForAsset(h.pieceKey);
  expect(layer, isNotNull);
  expect(layer!.method, 'specific_identification');
  expect(layer.carryingCostToman.toString(), '5000000');
  expect(
    ZarAccountingReports(store).cashOnHandToman(),
    BigInt.from(50000000),
  );
  final ap = store.obligations.values
      .where((o) => o.isRecognizedPayable && o.isOpen)
      .toList();
  expect(
    ap.length,
    1,
    reason:
        'expected exactly one open recognized payable; kinds='
        '${store.obligations.values.map((o) => '${o.economicKind.name}/${o.direction.name}/${o.remainingQuantity}/${o.assetIdentity.key}').toList()}',
  );
  expect(ap.first.remainingQuantity, '5000000');
  final apGl =
      store.accountBalanceToman(store.requireRole('ap_control').accountId);
  expect(apGl.abs(), BigInt.from(5000000));
  final subledger = ap.fold<BigInt>(
    BigInt.zero,
    (sum, o) => sum + BigInt.parse(o.remainingQuantity),
  );
  expect(subledger, BigInt.from(5000000));
  expect(
    subledger,
    apGl.abs(),
    reason: 'recognized payable subledger must reconcile to AP control GL',
  );
}

Future<void> _livePeriodLockReject(Map lab) async {
  final h = await _openCompoundHarness(lab);
  const opsDoc = 'doc-pP-cmp-e';
  final periodId = '${lab['periodId'] ?? ''}'.trim();
  final startsAt = '${lab['startsAt'] ?? '2026-06-01T00:00:00.000Z'}';
  final endsAt = '${lab['endsAt'] ?? '2026-06-30T23:59:59.000Z'}';
  expect(periodId, isNotEmpty);

  await _baselineServerSync(h);

  await h.client.requestJson(
    'POST',
    '/api/zar/period/lock',
    body: {
      'workspaceId': h.workspaceId,
      'id': periodId,
      'label': 'b5 compound F3 locked',
      'startsAt': startsAt,
      'endsAt': endsAt,
      'locked': true,
    },
  );

  final first = await _postFixturePQuickAdd(h, opsDoc: opsDoc);
  expect(first.posted.allowed, isTrue, reason: first.posted.denialFa);
  expect(pendingOutbox(h.db), 2);

  await _reopenHarness(h);

  await h.drain(h.repo);
  h.repo.rehydrateFromSqlite();

  final statuses = h.db.rawDatabase.select(
    '''SELECT idempotency_key, sync_status FROM zar_acct_events
       WHERE idempotency_key LIKE ?''',
    ['qa:$opsDoc:%'],
  );
  expect(statuses.length, 2);
  final dlvKey = 'qa:$opsDoc:delivery';
  final dlvRow = statuses.cast<Map>().firstWhere(
        (r) => r['idempotency_key'] == dlvKey,
        orElse: () => {},
      );
  expect(dlvRow, isNotEmpty);
  expect(
    dlvRow['sync_status'],
    isNot(ZarAccountingLedgerStore.syncAcknowledged),
  );
  final anyRejected = statuses.any(
    (r) =>
        r['sync_status'] == ZarAccountingLedgerStore.syncRejected ||
        r['sync_status'] == ZarAccountingLedgerStore.syncConflict,
  );
  expect(anyRejected, isTrue, reason: 'statuses=$statuses');

  expect(
    ZarAccountingReports(h.repo.memoryStore).cashOnHandToman(),
    BigInt.from(50000000),
  );
  final layer = h.repo.memoryStore.costLayerForAsset(h.pieceKey);
  expect(
    layer == null || layer.carryingCostToman.toString() == '0',
    isTrue,
    reason: 'no confirmed manufactured layer on rejected path',
  );

  // Provisional local compound effects may remain; confirmed economic must not grow.
  final serverSnap = await h.remote.fetchAccountingSnapshot();
  h.repo.db.applyServerAccountingSnapshot(
    serverSnap,
    workspaceId: h.workspaceId,
  );
  h.repo.rehydrateFromSqlite();
  expect(
    ZarAccountingReports(h.repo.memoryStore).cashOnHandToman(),
    BigInt.from(50000000),
  );

  final marker = File('build/e2b5/compound-period-lock-reject.json');
  marker.parent.createSync(recursive: true);
  marker.writeAsStringSync(
    jsonEncode({
      'status': 'PASS',
      'periodLockReject': true,
      'deliveryNotAcknowledged': true,
      'cashBaselineToman': '50000000',
      'note': 'locked period rejects HTTP drain — no false delivery confirm',
    }),
  );
  await h.db.closeAsync();
}

class _CompoundHarness {
  _CompoundHarness({
    required this.lab,
    required this.pieceId,
    required this.pieceKey,
    required this.snapshotId,
    required this.supplierId,
    required this.cashboxId,
    required this.workspaceId,
    required this.userId,
    required this.at,
    required this.path,
    required this.db,
    required this.repo,
    required this.owner,
    required this.identity,
    required this.openRepo,
    required this.drain,
    required this.loadCompleteSnapshot,
    required this.cmds,
    required this.remote,
    required this.client,
  });

  final Map lab;
  final String pieceId;
  final String pieceKey;
  final String snapshotId;
  final String supplierId;
  final String cashboxId;
  final String workspaceId;
  final String userId;
  final DateTime at;
  final String path;
  ZarAccountingSqlite db;
  ZarPersistentAccountingRepository repo;
  final ZarUserPermissionSnapshot owner;
  final ZarAssetIdentity identity;
  final ZarPersistentAccountingRepository Function(ZarAccountingSqlite) openRepo;
  final Future<void> Function(
    ZarPersistentAccountingRepository, {
    int failAuthoritativePulls,
    int failAfterAuthoritativeSnapshot,
    int failAfterCommittedRemap,
  }) drain;
  final Future<void> Function(ZarPersistentAccountingRepository)
      loadCompleteSnapshot;
  ZarFinancialCommands cmds;
  final ZarPocketBaseRepository remote;
  final ZarPocketBaseClient client;
}

class _QuickAddPost {
  _QuickAddPost({required this.posted, required this.opsInvoked});
  final ZarFinancialCommandResult<ZarQuickAddPostingSummary> posted;
  final int opsInvoked;
}

int pendingOutbox(ZarAccountingSqlite db) => db.rawDatabase.select(
      "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
    ).first['c'] as int;

int dealCount(ZarAccountingSqlite db) => db.rawDatabase.select(
      'SELECT COUNT(*) AS c FROM zar_deals',
    ).first['c'] as int;

Map<String, int> economicCounts(ZarAccountingSqlite db) {
  int c(String table) => db.rawDatabase.select(
        'SELECT COUNT(*) AS c FROM $table',
      ).first['c'] as int;
  return {
    'events': c('zar_acct_events'),
    'journals': c('zar_acct_journals'),
    'movements': c('zar_acct_movements'),
    'obligations': c('zar_acct_obligations'),
    'fulfilments': c('zar_acct_obligation_fulfilments'),
    'outbox': c('zar_sync_outbox_entries'),
    'deals': c('zar_deals'),
  };
}

String durableEconomic(ZarAccountingSqlite db, String ws) {
  final full = db.exportBackup(ws);
  return jsonEncode({
    'events': full['events'],
    'journals': full['journals'],
    'lines': full['lines'],
    'movements': full['movements'],
    'obligations': full['obligations'],
    'costBasis': full['costBasis'],
  });
}