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

/// E2-B5-R2 — offline Fixture P compound (agreement+delivery already persisted)
/// drains through one HTTP path with obligation remap. Not a staged post.
///
/// Requires [ZAR_B5_SYNC_LAB]. When absent and [ZAR_B5_REQUIRE_SYNC] unset, skips.
void main() {
  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
  });
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  test('Fixture P offline compound → single drain remap → confirmed once', () async {
    final labPath = Platform.environment['ZAR_B5_SYNC_LAB']?.trim() ?? '';
    final require = Platform.environment['ZAR_B5_REQUIRE_SYNC'] == '1';

    Future<void> assertMarker() async {
      final marker = File('build/e2b5/compound-sync-result.json');
      expect(
        marker.existsSync(),
        isTrue,
        reason: 'compound Fixture P HTTP sync was not executed',
      );
      final body = jsonDecode(marker.readAsStringSync()) as Map;
      expect(body['status'], 'PASS');
      expect(body['bothConfirmed'], isTrue);
      expect(body['noUnresolved'], isTrue);
    }

    if (labPath.isEmpty || !File(labPath).existsSync()) {
      if (require) {
        await assertMarker();
        return;
      }
      markTestSkipped('manufactured sync lab not requested');
      return;
    }
    final lab = jsonDecode(File(labPath).readAsStringSync()) as Map;
    final baseUrl = '${lab['baseUrl'] ?? ''}'.trim();
    if (baseUrl.isEmpty || !await _labReachable(baseUrl)) {
      if (require) {
        await assertMarker();
        return;
      }
      markTestSkipped('manufactured sync lab not live at $baseUrl');
      return;
    }
    await _liveCompound(lab);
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

Future<void> _liveCompound(Map lab) async {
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

  // Authoritative baseline on server before the offline compound (cash + melted).
  await drain(repo);
  final baselineSnap = await remote.fetchAccountingSnapshot();
  repo.db.applyServerAccountingSnapshot(
    baselineSnap,
    workspaceId: workspaceId,
  );
  repo.rehydrateFromSqlite();
  db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
  expect(
    ZarAccountingReports(repo.memoryStore).cashOnHandToman(),
    BigInt.from(50000000),
  );

  final cmds = ZarFinancialCommands(
    writer: live,
    industryAuthority: ZarLocalIndustryTradingAuthority(
      loadCapabilities: conf.loadWorkspaceCapabilitiesSync,
    ),
  );

  const opsDoc = 'doc-pP-cmp';
  var opsInvoked = 0;
  final posted = cmds.postQuickAdd(
    permissions: owner,
    workspaceId: workspaceId,
    opsDocumentId: opsDoc,
    operation: 'خرید',
    assetLabel: identity.key,
    personId: supplierId,
    amount: '3.000',
    currencyCode: null,
    goldFineness: null,
    totalToman: BigInt.from(5000000),
    cashboxId: cashboxId,
    actorId: userId,
    effectiveAt: at,
    deliveredQuantity: '3.000',
    settledToman: BigInt.zero,
    pricingSnapshotId: snapshotId,
    opsWriter: () {
      opsInvoked++;
      repo.insertOpsDealRaw(
        id: opsDoc,
        businessId: workspaceId,
        type: 'buy',
        personId: supplierId,
        assetType: 'manufacturedGold',
        goldDecimal: '3.000',
        goldUnit: 'gram',
        goldPurity: pieceId,
        pricingKind: 'manufacturedGold',
        totalToman: 5000000,
        dealAtMicros: at.microsecondsSinceEpoch,
        status: 'active',
        createdBy: userId,
        createdAtMicros: at.microsecondsSinceEpoch,
        updatedAtMicros: at.microsecondsSinceEpoch,
        cashboxId: cashboxId,
      );
    },
  );
  expect(posted.allowed, isTrue, reason: posted.denialFa);
  expect(opsInvoked, 1);
  expect(posted.value!.receipts.length, 2);
  expect(pendingOutbox(db), 2);
  expect(dealCount(db), 1);
  expect(
    repo.memoryStore.costLayerForAsset(pieceKey)!.carryingCostToman.toString(),
    '5000000',
  );
  expect(
    repo.memoryStore.cashboxQuantity(
      cashboxId: cashboxId,
      identity: ZarAssetIdentity.currency('TOMAN'),
    ),
    '50000000',
  );

  // Close and reopen before first compound drain (durable offline compound).
  await db.closeAsync();
  db = await ZarAccountingSqlite.openUnifiedFile(path);
  repo = openRepo(db);
  repo.bindManufacturedAuthSession(owner);
  repo.rehydrateFromSqlite();
  expect(pendingOutbox(db), 2);
  expect(dealCount(db), 1);

  await drain(repo);
  final snap = await remote.fetchAccountingSnapshot();
  repo.db.applyServerAccountingSnapshot(snap, workspaceId: workspaceId);
  repo.rehydrateFromSqlite();

  final outboxRows = db.rawDatabase.select(
    'SELECT id, status, last_error, payload_json FROM zar_sync_outbox_entries',
  );
  final statuses = db.rawDatabase.select(
    '''SELECT idempotency_key, sync_status, event_id FROM zar_acct_events
       WHERE idempotency_key LIKE ?''',
    ['qa:$opsDoc:%'],
  );
  expect(
    pendingOutbox(db),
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

  final layer = repo.memoryStore.costLayerForAsset(pieceKey);
  expect(layer, isNotNull);
  expect(layer!.method, 'specific_identification');
  expect(layer.carryingCostToman.toString(), '5000000');
  expect(
    ZarAccountingReports(repo.memoryStore).cashOnHandToman(),
    BigInt.from(50000000),
  );
  final ap = repo.memoryStore.obligations.values.where(
    (o) => o.isRecognizedPayable && o.isOpen,
  );
  expect(ap.length, 1);
  expect(ap.first.remainingQuantity, '5000000');
  expect(dealCount(db), 1);

  final beforeReplay = durableEconomic(db, workspaceId);
  await drain(repo);
  repo.rehydrateFromSqlite();
  expect(durableEconomic(db, workspaceId), beforeReplay);
  expect(pendingOutbox(db), 0);

  final marker = File('build/e2b5/compound-sync-result.json');
  marker.parent.createSync(recursive: true);
  marker.writeAsStringSync(
    jsonEncode({
      'status': 'PASS',
      'bothConfirmed': true,
      'noUnresolved': true,
      'pieceIdentityKey': pieceKey,
      'carryingCostToman': '5000000',
      'apToman': '5000000',
      'cashToman': '50000000',
      'note':
          'offline compound agreement+delivery remapped in one drain — '
          'DEV only, not production authorization',
    }),
  );
  await db.closeAsync();
}

int pendingOutbox(ZarAccountingSqlite db) => db.rawDatabase.select(
      "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
    ).first['c'] as int;

int dealCount(ZarAccountingSqlite db) => db.rawDatabase.select(
      'SELECT COUNT(*) AS c FROM zar_deals',
    ).first['c'] as int;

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
