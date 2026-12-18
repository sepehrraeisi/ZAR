import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/industry/zar_industry_configuration_commands.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/industry/zar_industry_configuration_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-B5.3 — Fixture P manufactured Quick Add compound + identity re-enable.
/// Does **not** flip `manufacturedFinancialPostingEnabled` (broad flag stays off).
void main() {
  const ws = 'ws-gld';
  const actor = 'poster-1';
  const cash = 'main';
  const supplier = 'sup-1';
  final day = DateTime.utc(2026, 12, 16, 12);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
  });
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  int pendingOutbox(ZarAccountingSqlite db) => db.rawDatabase.select(
        "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
      ).first['c'] as int;

  int dealCount(ZarAccountingSqlite db) => db.rawDatabase.select(
        'SELECT COUNT(*) AS c FROM zar_deals',
      ).first['c'] as int;

  String durableCanonical(ZarAccountingSqlite db) {
    final full = db.exportBackup(ws);
    final ops = full['ops'];
    Object? outbox;
    if (ops is Map) {
      outbox = ops['syncOutbox'];
    }
    return jsonEncode({
      'events': full['events'],
      'journals': full['journals'],
      'lines': full['lines'],
      'movements': full['movements'],
      'obligations': full['obligations'],
      'costBasis': full['costBasis'],
      'syncOutbox': outbox,
      'mgoldCatalog': full['mgoldCatalog'] ?? full['manufacturedCatalog'],
      'mgoldPricing': full['mgoldPricing'] ?? full['manufacturedPricing'],
    });
  }

  ZarManufacturedPieceRecord sealedPiece({
    required String pieceId,
    required String n,
    String g = '4.000',
    String s = '1.000',
    String f = '750',
  }) {
    final p = ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: n,
      fineness: f,
    );
    return ZarManufacturedPieceRecord(
      workspaceId: ws,
      identity: ZarAssetIdentity.manufacturedPiece(pieceId),
      pieceCount: 1,
      grossGrams: g,
      nonMetalGrams: s,
      netAlloyGrams: n,
      fineness: f,
      pureMetalGrams: p,
      ownership: ZarOwnershipKind.owned,
      cashboxId: cash,
    );
  }

  ZarWorkspaceCapabilities capsFor(List<ZarAssetIdentity> pieces) {
    final identities = <ZarAssetIdentity>[
      ZarAssetIdentity.gold(fineness: '750'),
      ...pieces,
    ];
    return ZarWorkspaceCapabilities(
      enabledActivities: {
        ZarBusinessActivity.manufacturedGold,
        ZarBusinessActivity.meltedGold,
      },
      tradingAssets: ZarEnabledTradingAssets(
        identities: identities,
        defaultTradingAssetKey: 'gold:750',
        displayOrderKeys: identities.map((e) => e.key).toList(),
      ),
    );
  }

  group('B5.3 Fixture P Quick Add compound', () {
    test('P0 compound + identical replay + disable/re-enable identity', () async {
      final dir = Directory.systemTemp.createTempSync('e2b5-fix-p');
      addTearDown(() {
        try {
          dir.deleteSync(recursive: true);
        } catch (_) {}
      });
      final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
      var db = await ZarAccountingSqlite.openUnifiedFile(path);

      ZarPersistentAccountingRepository openRepo(ZarAccountingSqlite database) {
        final r = ZarPersistentAccountingRepository(
          db: database,
          workspaceId: ws,
          enqueueOutbox: true,
        );
        r.bootstrapLab(cashboxIds: const [cash], actorId: actor);
        return r;
      }

      var repo = openRepo(db);
      final live = ZarCanonicalLiveWriter(repo);
      live.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(50000000),
        actorId: actor,
        effectiveAt: day.subtract(const Duration(days: 2)),
        idempotencyKey: 'seed-cash',
      );
      live.postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '100.000',
        carryingCostToman: BigInt.from(200000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.subtract(const Duration(days: 1)),
        idempotencyKey: 'seed-melted',
      );
      db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
      final seedEvents = repo.memoryStore.events.length;

      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
      final piece = sealedPiece(pieceId: 'pP', n: '3.000');
      db.insertAuthorizedManufacturedCatalogRow(
        record: piece,
        actorId: actor,
        trustedPermissions: owner,
        boundWorkspaceId: ws,
      );
      final snap = zarBuildManufacturedPricingSnapshot(
        workspaceId: ws,
        snapshotId: 'snap-pP',
        sealedPiece: piece,
        policyInput: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: piece.netAlloyGrams,
          fineness: piece.fineness,
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(1500000),
          labourMode: ZarManufacturedLabourMode.none,
          pricingPolicyVersion: 'pp-v1',
        ),
        actorId: actor,
        capturedAt: day,
      );
      db.insertAuthorizedManufacturedPricingSnapshot(
        snapshot: snap,
        actorId: actor,
        trustedPermissions: owner,
        boundWorkspaceId: ws,
      );

      db.rawDatabase.execute(
        '''
INSERT OR IGNORE INTO zar_people
  (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
VALUES ('$supplier', 'Sup', 0, 1, 1, '$actor')
''',
      );

      var conf = ZarSqliteIndustryConfigurationRepository(db);
      final cfg = ZarIndustryConfigurationCommands(repository: conf);
      final enabled = capsFor([piece.identity]);
      expect(await conf.saveWorkspaceCapabilities(ws, enabled), isTrue);

      var cmds = ZarFinancialCommands(
        writer: live,
        industryAuthority: ZarLocalIndustryTradingAuthority(
          loadCapabilities: conf.loadWorkspaceCapabilitiesSync,
        ),
      );

      var opsInvoked = 0;
      void opsWriter() {
        opsInvoked++;
        repo.insertOpsDealRaw(
          id: 'doc-pP',
          businessId: ws,
          type: 'buy',
          personId: supplier,
          assetType: 'manufacturedGold',
          goldDecimal: '3.000',
          goldUnit: 'gram',
          goldPurity: 'pP',
          currencyCode: null,
          currencyMinorUnits: null,
          currencyMinorUnitScale: null,
          pricingKind: 'manufacturedGold',
          totalToman: 5000000,
          dealAtMicros: 1,
          status: 'active',
          createdBy: actor,
          createdAtMicros: 1,
          updatedAtMicros: 1,
          cashboxId: cash,
        );
      }

      final first = cmds.postQuickAdd(
        permissions: owner,
        workspaceId: ws,
        opsDocumentId: 'doc-pP',
        operation: 'خرید',
        assetLabel: piece.identity.key,
        personId: supplier,
        amount: '3.000',
        currencyCode: null,
        goldFineness: null,
        totalToman: BigInt.from(5000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        deliveredQuantity: '3.000',
        settledToman: BigInt.zero,
        pricingSnapshotId: 'snap-pP',
        opsWriter: opsWriter,
      );
      expect(first.allowed, isTrue, reason: first.denialFa);
      expect(opsInvoked, 1);
      expect(first.value!.receipts.length, 2);
      expect(first.value!.receipts.every((r) => !r.replayed), isTrue);

      final store = repo.memoryStore;
      expect(store.events.length, seedEvents + 2);
      expect(pendingOutbox(db), 2);
      expect(dealCount(db), 1);
      final layer = store.costLayerForAsset(piece.identity.key)!;
      expect(layer.method, 'specific_identification');
      expect(layer.carryingCostToman.toString(), '5000000');
      expect(
        ZarExactDecimal.parse(layer.remainingQuantity).toString(),
        ZarExactDecimal.parse('3.000').toString(),
      );
      expect(
        store.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '50000000',
      );
      final ap = store.obligations.values.where(
        (o) => o.isRecognizedPayable && o.isOpen,
      );
      expect(ap.length, 1);
      expect(ap.first.remainingQuantity, '5000000');
      expect(
        store.accountBalanceToman(store.requireRole('inventory_gold').accountId),
        BigInt.from(205000000),
      );

      final afterP0 = durableCanonical(db);
      final intended = ZarQuickAddCompoundPlanner.intendedKeysForShape(
        opsDocumentId: 'doc-pP',
        operation: 'خرید',
        deliveredQuantity: '3.000',
        settledToman: BigInt.zero,
      );
      expect(
        ZarQuickAddCompoundPlanner.persistedKeys(store, 'doc-pP'),
        intended,
      );

      // Identical compound replay — no new event/outbox/deal; opsWriter not run.
      opsInvoked = 0;
      final replay = cmds.postQuickAdd(
        permissions: owner,
        workspaceId: ws,
        opsDocumentId: 'doc-pP',
        operation: 'خرید',
        assetLabel: piece.identity.key,
        personId: supplier,
        amount: '3.000',
        currencyCode: null,
        goldFineness: null,
        totalToman: BigInt.from(5000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        deliveredQuantity: '3.000',
        settledToman: BigInt.zero,
        pricingSnapshotId: 'snap-pP',
        opsWriter: opsWriter,
      );
      expect(replay.allowed, isTrue, reason: replay.denialFa);
      expect(opsInvoked, 0);
      expect(replay.value!.receipts.every((r) => r.replayed), isTrue);
      expect(store.events.length, seedEvents + 2);
      expect(pendingOutbox(db), 2);
      expect(dealCount(db), 1);
      expect(durableCanonical(db), afterP0);

      // Subset / changed child must not be accepted as identical replay.
      final subset = cmds.postQuickAdd(
        permissions: owner,
        workspaceId: ws,
        opsDocumentId: 'doc-pP',
        operation: 'خرید',
        assetLabel: piece.identity.key,
        personId: supplier,
        amount: '3.000',
        currencyCode: null,
        goldFineness: null,
        totalToman: BigInt.from(5000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        deliveredQuantity: '',
        settledToman: BigInt.zero,
        pricingSnapshotId: 'snap-pP',
        opsWriter: opsWriter,
      );
      expect(subset.allowed, isFalse);

      // Disable exact identity — new sale denied (B4 evidence follow-up).
      ZarAccountingFeatureFlags.enableManufacturedSaleReturnsForIsolatedTests();
      expect(
        (await cfg.disableAssetForNewTrading(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          assetKey: piece.identity.key,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      final saleDenied = cmds.postSaleAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: supplier,
        asset: piece.identity,
        quantity: '3.000',
        amountToman: BigInt.from(6000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        tradeId: 'SALE-disabled',
        pricingSnapshotId: 'snap-pP',
      );
      expect(saleDenied.allowed, isFalse);

      // Re-enable same identity — legitimate new sale succeeds.
      expect(
        (await cfg.saveWorkspaceCapabilities(
          workspaceId: ws,
          actorId: actor,
          trustedPermissions: owner,
          capabilities: enabled,
          boundUserId: actor,
        )).allowed,
        isTrue,
      );
      final saleOk = cmds.postSaleAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: supplier,
        asset: piece.identity,
        quantity: '3.000',
        amountToman: BigInt.from(6000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        tradeId: 'SALE-reenabled',
        pricingSnapshotId: 'snap-pP',
      );
      expect(saleOk.allowed, isTrue, reason: saleOk.denialFa);

      // File reopen preserves outbox + ledger.
      await db.closeAsync();
      db = await ZarAccountingSqlite.openUnifiedFile(path);
      repo = openRepo(db);
      expect(pendingOutbox(db), greaterThanOrEqualTo(2));
      expect(
        repo.memoryStore
            .costLayerForAsset(piece.identity.key)
            ?.carryingCostToman
            .toString(),
        anyOf('5000000', '0'),
      );
      await db.closeAsync();
    });
  });
}
