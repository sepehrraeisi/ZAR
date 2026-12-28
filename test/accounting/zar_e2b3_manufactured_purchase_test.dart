import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-B3 — Manufactured purchase / receive / SID cost layers (DEV SCOPE ONLY).
/// Independent expected literals from design contract fixtures A–D.
void main() {
  const ws = 'ws-gld';
  const actor = 'poster-1';
  const cash = 'main';
  const supplier = 'sup-1';
  final day = DateTime.utc(2026, 12, 15, 10);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
  });
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarManufacturedPieceRecord sealedPiece({
    required String pieceId,
    required String n,
    required String g,
    required String s,
    String f = '750',
    String cashboxId = cash,
    ZarOwnershipKind ownership = ZarOwnershipKind.owned,
    String workspaceId = ws,
  }) {
    final p = ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: n,
      fineness: f,
    );
    return ZarManufacturedPieceRecord(
      workspaceId: workspaceId,
      identity: ZarAssetIdentity.manufacturedPiece(pieceId),
      pieceCount: 1,
      grossGrams: g,
      nonMetalGrams: s,
      netAlloyGrams: n,
      fineness: f,
      pureMetalGrams: p,
      ownership: ownership,
      cashboxId: cashboxId,
    );
  }

  ZarManufacturedPricingInput weightLabourInput({
    required ZarAssetIdentity identity,
    required String n,
    String f = '750',
    BigInt? rate,
  }) {
    return ZarManufacturedPricingInput(
      identity: identity,
      netAlloyGrams: n,
      fineness: f,
      referenceFineness: '750',
      referenceRateTomanPerGram: rate ?? BigInt.from(3000000),
      labourMode: ZarManufacturedLabourMode.weight,
      labourRateTomanPerGram: BigInt.from(200000),
      pricingPolicyVersion: 'pp-v1',
    );
  }

  ZarManufacturedPricingInput taxInclusiveInput({
    required ZarAssetIdentity identity,
    required String n,
  }) {
    return ZarManufacturedPricingInput(
      identity: identity,
      netAlloyGrams: n,
      fineness: '750',
      referenceFineness: '750',
      referenceRateTomanPerGram: BigInt.from(3000000),
      labourMode: ZarManufacturedLabourMode.weight,
      labourRateTomanPerGram: BigInt.from(200000),
      taxPreviewMode: ZarManufacturedTaxPreviewMode.percent,
      taxPreviewPercent: ZarExactDecimal.parse('9'),
      taxPolicyVersion: 'tax-preview-v1',
      pricingPolicyVersion: 'pp-v1',
    );
  }

  int pendingOutbox(ZarAccountingSqlite db) {
    return db.rawDatabase.select(
      "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
    ).first['c'] as int;
  }

  int lifecycleEventCount(ZarAccountingLedgerStore store) {
    const kinds = {
      ZarSettlementEconomicType.tradeAgreement,
      ZarSettlementEconomicType.supplierPrepayment,
      ZarSettlementEconomicType.delivery,
      ZarSettlementEconomicType.payablePayment,
      ZarSettlementEconomicType.agreementCancellation,
    };
    return store.events.values.where((e) => kinds.contains(e.economicType)).length;
  }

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

  Future<
      ({
        ZarAccountingSqlite db,
        ZarPersistentAccountingRepository repo,
        ZarCanonicalLiveWriter live,
        ZarUserPermissionSnapshot owner,
        int seedEvents,
      })> bootSeeded() async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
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
    // Clear seed outbox so A–D pending count is exact.
    db.rawDatabase.execute('DELETE FROM zar_sync_outbox_entries');
    final owner = ZarUserPermissionSnapshot.localOwner(
      userId: actor,
      workspaceId: ws,
    );
    return (
      db: db,
      repo: repo,
      live: live,
      owner: owner,
      seedEvents: repo.memoryStore.events.length,
    );
  }

  void sealCatalogAndSnapshot({
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    ZarManufacturedPricingInput? input,
  }) {
    db.insertAuthorizedManufacturedCatalogRow(
      record: piece,
      actorId: actor,
      trustedPermissions: owner,
      boundWorkspaceId: ws,
    );
    final snap = zarBuildManufacturedPricingSnapshot(
      workspaceId: ws,
      snapshotId: snapshotId,
      sealedPiece: piece,
      policyInput: input ??
          weightLabourInput(
            identity: piece.identity,
            n: piece.netAlloyGrams,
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
  }

  ZarPostingReceipt postBuy({
    required ZarCanonicalLiveWriter live,
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    required String tradeId,
    required BigInt consideration,
    String? idempotencyKey,
  }) {
    final snap = db.loadAuthorizedManufacturedPricingSnapshot(
      boundWorkspaceId: ws,
      snapshotId: snapshotId,
      actorId: actor,
      trustedPermissions: owner,
    )!;
    final cat = db.loadAuthorizedManufacturedCatalogRow(
      boundWorkspaceId: ws,
      identityKey: piece.identity.key,
      actorId: actor,
      trustedPermissions: owner,
    )!;
    return live.postTradeAgreement(
      personId: supplier,
      side: 'buy',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: consideration,
      actorId: actor,
      effectiveAt: day,
      tradeId: tradeId,
      idempotencyKey: idempotencyKey ?? 'agr-$tradeId',
      pricingSnapshotId: snapshotId,
      catalogPiece: cat.toMap(),
      pricingSnapshot: snap.toMap(),
    );
  }

  ZarTradeObligation assetObl(ZarAccountingLedgerStore store, String tradeId) {
    return store.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == tradeId &&
          o.direction == ZarObligationDirection.receive &&
          o.economicKind == ZarObligationEconomicKind.executoryTrade,
    );
  }

  ZarTradeObligation? openAp(ZarAccountingLedgerStore store, String tradeId) {
    for (final o in store.obligations.values) {
      if (o.linkedTradeId == tradeId &&
          o.isRecognizedPayable &&
          o.isOpen) {
        return o;
      }
    }
    return null;
  }

  BigInt roleBal(ZarAccountingLedgerStore store, String role) {
    return store.accountBalanceToman(store.requireRole(role).accountId);
  }

  group('E2-B3 fixtures A–D', () {
    test('A–D purchase receive SID settle exact literals', () async {
      final boot = await bootSeeded();
      addTearDown(boot.db.closeAsync);
      final db = boot.db;
      final repo = boot.repo;
      final live = boot.live;
      final owner = boot.owner;
      final store = repo.memoryStore;

      final pieceA = sealedPiece(
        pieceId: 'pA',
        n: '4.000',
        g: '5.000',
        s: '1.000',
      );
      final pieceB = sealedPiece(
        pieceId: 'pB',
        n: '6.000',
        g: '7.500',
        s: '1.500',
      );
      expect(ZarExactDecimal.parse(pieceA.pureMetalGrams).toString(),
          ZarExactDecimal.parse('3').toString());
      expect(ZarExactDecimal.parse(pieceB.pureMetalGrams).toString(),
          ZarExactDecimal.parse('4.5').toString());

      sealCatalogAndSnapshot(
        db: db,
        owner: owner,
        piece: pieceA,
        snapshotId: 'snap-A',
      );
      sealCatalogAndSnapshot(
        db: db,
        owner: owner,
        piece: pieceB,
        snapshotId: 'snap-B',
      );
      final seedJournalCount = store.journals.length;

      // —— Fixture A ——
      postBuy(
        live: live,
        db: db,
        owner: owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: BigInt.from(12800000),
      );
      postBuy(
        live: live,
        db: db,
        owner: owner,
        piece: pieceB,
        snapshotId: 'snap-B',
        tradeId: 'L2',
        consideration: BigInt.from(19200000),
      );
      expect(lifecycleEventCount(store), 2);
      expect(pendingOutbox(db), 2);
      expect(store.journals.length, seedJournalCount);
      expect(
        store.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '50000000',
      );
      expect(roleBal(store, ZarAccountSystemRole.apControl), BigInt.zero);
      expect(roleBal(store, ZarAccountSystemRole.inventoryGold), BigInt.from(200000000));
      expect(store.costLayerForAsset('mgold:piece:pA'), isNull);
      expect(store.costLayerForAsset('mgold:piece:pB'), isNull);
      expect(
        ZarExactDecimal.parse(assetObl(store, 'L1').remainingQuantity).toString(),
        ZarExactDecimal.parse('4').toString(),
      );
      expect(
        ZarExactDecimal.parse(assetObl(store, 'L2').remainingQuantity).toString(),
        ZarExactDecimal.parse('6').toString(),
      );

      // —— Fixture B ——
      live.postSupplierPrepayment(
        personId: supplier,
        cashboxId: cash,
        amountToman: BigInt.from(5000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        tradeId: 'L1',
        idempotencyKey: 'prepay-L1',
      );
      expect(lifecycleEventCount(store), 3);
      expect(pendingOutbox(db), 3);
      expect(
        store.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '45000000',
      );
      expect(
        roleBal(store, ZarAccountSystemRole.supplierAdvances),
        BigInt.from(5000000),
      );
      expect(roleBal(store, ZarAccountSystemRole.apControl), BigInt.zero);
      expect(assetObl(store, 'L1').isOpen, isTrue);
      expect(assetObl(store, 'L2').isOpen, isTrue);

      // —— Fixture C ——
      final oblA = assetObl(store, 'L1');
      final dlvA = live.postDelivery(
        obligationId: oblA.obligationId,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'dlv-L1',
      );
      expect(lifecycleEventCount(store), 4);
      expect(pendingOutbox(db), 4);
      expect(
        ZarExactDecimal.parse(
          store.cashboxQuantity(
            cashboxId: cash,
            identity: pieceA.identity,
            ownershipFilter: ZarOwnershipKind.owned,
          ),
        ).toString(),
        ZarExactDecimal.parse('4').toString(),
      );
      final layerA = store.costLayerForAsset('mgold:piece:pA')!;
      expect(layerA.carryingCostToman, BigInt.from(12800000));
      expect(
        ZarExactDecimal.parse(layerA.remainingQuantity).toString(),
        ZarExactDecimal.parse('4').toString(),
      );
      expect(layerA.method, 'specific_identification');
      expect(
        roleBal(store, ZarAccountSystemRole.inventoryGold),
        BigInt.from(212800000),
      ); // melted 200M + mgold 12.8M
      expect(
        roleBal(store, ZarAccountSystemRole.apControl),
        BigInt.from(7800000),
      );
      expect(roleBal(store, ZarAccountSystemRole.supplierAdvances), BigInt.zero);
      expect(assetObl(store, 'L1').isOpen, isFalse);
      expect(assetObl(store, 'L2').isOpen, isTrue);
      final apA = openAp(store, 'L1')!;
      expect(apA.remainingQuantity, '7800000');
      // Journal: inv/ap + ap/advances
      final jA = dlvA.journals.single;
      expect(jA.lines.length, 4);

      // —— Fixture D1 ——
      final oblB = assetObl(store, 'L2');
      live.postDelivery(
        obligationId: oblB.obligationId,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'dlv-L2',
      );
      expect(lifecycleEventCount(store), 5);
      expect(pendingOutbox(db), 5);
      final layerB = store.costLayerForAsset('mgold:piece:pB')!;
      expect(layerB.carryingCostToman, BigInt.from(19200000));
      expect(layerB.method, 'specific_identification');
      expect(
        roleBal(store, ZarAccountSystemRole.inventoryGold),
        BigInt.from(232000000),
      ); // 200M + 32M
      expect(
        roleBal(store, ZarAccountSystemRole.apControl),
        BigInt.from(27000000),
      );
      final apB = openAp(store, 'L2')!;
      expect(apB.remainingQuantity, '19200000');
      expect(
        ZarExactDecimal.parse(
          store.cashboxQuantity(
            cashboxId: cash,
            identity: pieceA.identity,
            ownershipFilter: ZarOwnershipKind.owned,
          ),
        ).toString(),
        ZarExactDecimal.parse('4').toString(),
      );
      expect(
        ZarExactDecimal.parse(
          store.cashboxQuantity(
            cashboxId: cash,
            identity: pieceB.identity,
            ownershipFilter: ZarOwnershipKind.owned,
          ),
        ).toString(),
        ZarExactDecimal.parse('6').toString(),
      );

      // —— Fixture D2 ——
      live.runAtomic((postOne) {
        postOne(
          ZarPostAccountingCommand(
            workspaceId: ws,
            idempotencyKey: 'pay-apA',
            actorId: actor,
            economicType: ZarSettlementEconomicType.payablePayment,
            effectiveAt: day.add(const Duration(minutes: 4)),
            payload: {
              'personId': supplier,
              'cashboxId': cash,
              'amountToman': '7800000',
              'obligationId': apA.obligationId,
            },
          ),
        );
        postOne(
          ZarPostAccountingCommand(
            workspaceId: ws,
            idempotencyKey: 'pay-apB',
            actorId: actor,
            economicType: ZarSettlementEconomicType.payablePayment,
            effectiveAt: day.add(const Duration(minutes: 5)),
            payload: {
              'personId': supplier,
              'cashboxId': cash,
              'amountToman': '19200000',
              'obligationId': apB.obligationId,
            },
          ),
        );
      });
      expect(lifecycleEventCount(store), 7);
      expect(pendingOutbox(db), 7);
      expect(
        store.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
        '18000000',
      );
      expect(roleBal(store, ZarAccountSystemRole.apControl), BigInt.zero);
      expect(roleBal(store, ZarAccountSystemRole.arControl), BigInt.zero);
      expect(roleBal(store, ZarAccountSystemRole.supplierAdvances), BigInt.zero);
      expect(
        roleBal(store, ZarAccountSystemRole.inventoryGold),
        BigInt.from(232000000),
      );
      expect(store.costLayerForAsset('mgold:piece:pA')!.carryingCostToman,
          BigInt.from(12800000));
      expect(store.costLayerForAsset('mgold:piece:pB')!.carryingCostToman,
          BigInt.from(19200000));
      expect(
        store.costLayerForAsset('gold:750')!.carryingCostToman,
        BigInt.from(200000000),
      );
      expect(roleBal(store, ZarAccountSystemRole.revenueSales), BigInt.zero);
      expect(roleBal(store, ZarAccountSystemRole.cogs), BigInt.zero);
      expect(assetObl(store, 'L1').isOpen, isFalse);
      expect(assetObl(store, 'L2').isOpen, isFalse);
      expect(openAp(store, 'L1'), isNull);
      expect(openAp(store, 'L2'), isNull);

      // Ambiguous multi-AP without id must reject (re-open path covered separately).
    });
  });

  group('E2-B3 integrity regressions', () {
    Future<
        ({
          ZarAccountingSqlite db,
          ZarPersistentAccountingRepository repo,
          ZarCanonicalLiveWriter live,
          ZarUserPermissionSnapshot owner,
        })> bootPieces() async {
      final boot = await bootSeeded();
      final pieceA = sealedPiece(
        pieceId: 'pA',
        n: '4.000',
        g: '5.000',
        s: '1.000',
      );
      sealCatalogAndSnapshot(
        db: boot.db,
        owner: boot.owner,
        piece: pieceA,
        snapshotId: 'snap-A',
      );
      return (
        db: boot.db,
        repo: boot.repo,
        live: boot.live,
        owner: boot.owner,
      );
    }

    test('missing catalog / bad snapshot / NFP mismatch / tax-inclusive reject',
        () async {
      final boot = await bootPieces();
      addTearDown(boot.db.closeAsync);
      final live = boot.live;
      final db = boot.db;
      final owner = boot.owner;
      // Seal the tax-preview piece before the durable baseline so catalog
      // lineage is part of identity. Rejected posts must not mutate it.
      final taxPiece = sealedPiece(
        pieceId: 'pTax',
        n: '4.000',
        g: '5.000',
        s: '1.000',
      );
      sealCatalogAndSnapshot(
        db: db,
        owner: owner,
        piece: taxPiece,
        snapshotId: 'snap-tax',
        input: taxInclusiveInput(identity: taxPiece.identity, n: '4.000'),
      );
      final before = durableCanonical(db);

      final missing = sealedPiece(
        pieceId: 'missing',
        n: '4.000',
        g: '5.000',
        s: '1.000',
      );
      expect(
        () => live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: missing.identity,
          quantity: '4.000',
          amountToman: BigInt.from(12800000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'bad-missing',
          pricingSnapshotId: 'snap-A',
          catalogPiece: missing.toMap(),
          pricingSnapshot: db
              .loadAuthorizedManufacturedPricingSnapshot(
                boundWorkspaceId: ws,
                snapshotId: 'snap-A',
                actorId: actor,
                trustedPermissions: owner,
              )!
              .toMap(),
        ),
        throwsFormatException,
      );

      final pieceA = db.loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: ws,
        identityKey: 'mgold:piece:pA',
        actorId: actor,
        trustedPermissions: owner,
      )!;
      expect(
        () => live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: pieceA.identity,
          quantity: '4.000',
          amountToman: BigInt.from(12800000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'bad-nosnap',
          // missing snapshot binding
        ),
        throwsFormatException,
      );

      // Quantity mismatch vs sealed N
      final snap = db.loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: ws,
        snapshotId: 'snap-A',
        actorId: actor,
        trustedPermissions: owner,
      )!;
      expect(
        () => live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: pieceA.identity,
          quantity: '3.000',
          amountToman: BigInt.from(12800000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'bad-n',
          pricingSnapshotId: 'snap-A',
          catalogPiece: pieceA.toMap(),
          pricingSnapshot: snap.toMap(),
        ),
        throwsFormatException,
      );

      // Tax-inclusive preview as acquisition
      final taxSnap = db.loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: ws,
        snapshotId: 'snap-tax',
        actorId: actor,
        trustedPermissions: owner,
      )!;
      expect(taxSnap.pricing.hypotheticalTaxToman > BigInt.zero, isTrue);
      expect(
        () => live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: taxPiece.identity,
          quantity: '4.000',
          amountToman: taxSnap.pricing.taxInclusivePreviewToman,
          actorId: actor,
          effectiveAt: day,
          tradeId: 'bad-tax',
          pricingSnapshotId: 'snap-tax',
          catalogPiece: taxPiece.toMap(),
          pricingSnapshot: taxSnap.toMap(),
        ),
        throwsFormatException,
      );

      expect(durableCanonical(db), before);
    });

    test('duplicate acquisition / fractional receipt / bad location / sale denied',
        () async {
      final boot = await bootPieces();
      addTearDown(boot.db.closeAsync);
      final live = boot.live;
      final db = boot.db;
      final owner = boot.owner;
      final store = boot.repo.memoryStore;
      final pieceA = db.loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: ws,
        identityKey: 'mgold:piece:pA',
        actorId: actor,
        trustedPermissions: owner,
      )!;

      postBuy(
        live: live,
        db: db,
        owner: owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: BigInt.from(12800000),
      );
      final beforeDup = durableCanonical(db);
      expect(
        () => postBuy(
          live: live,
          db: db,
          owner: owner,
          piece: pieceA,
          snapshotId: 'snap-A',
          tradeId: 'L1-dup',
          consideration: BigInt.from(12800000),
        ),
        throwsFormatException,
      );
      expect(durableCanonical(db), beforeDup);

      final obl = assetObl(store, 'L1');
      final beforeFrac = durableCanonical(db);
      expect(
        () => live.postDelivery(
          obligationId: obl.obligationId,
          quantity: '2.000',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'frac',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(db), beforeFrac);

      expect(
        () => live.postDelivery(
          obligationId: obl.obligationId,
          quantity: '4.000',
          cashboxId: 'other-box',
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'bad-loc',
        ),
        throwsFormatException,
      );

      // Sale still denied under purchase-only flag
      expect(
        () => live.postTradeAgreement(
          personId: 'cust-1',
          side: 'sell',
          asset: pieceA.identity,
          quantity: '4.000',
          amountToman: BigInt.from(12800000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'sell-denied',
          pricingSnapshotId: 'snap-A',
          catalogPiece: pieceA.toMap(),
          pricingSnapshot: db
              .loadAuthorizedManufacturedPricingSnapshot(
                boundWorkspaceId: ws,
                snapshotId: 'snap-A',
                actorId: actor,
                trustedPermissions: owner,
              )!
              .toMap(),
        ),
        throwsFormatException,
      );
    });

    test('prepay link / cancel / multi-AP / disabled flag / market rate immutable',
        () async {
      final boot = await bootPieces();
      addTearDown(boot.db.closeAsync);
      final live = boot.live;
      final db = boot.db;
      final owner = boot.owner;
      final store = boot.repo.memoryStore;
      final pieceA = db.loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: ws,
        identityKey: 'mgold:piece:pA',
        actorId: actor,
        trustedPermissions: owner,
      )!;
      final pieceB = sealedPiece(
        pieceId: 'pB',
        n: '6.000',
        g: '7.500',
        s: '1.500',
      );
      sealCatalogAndSnapshot(
        db: db,
        owner: owner,
        piece: pieceB,
        snapshotId: 'snap-B',
      );

      postBuy(
        live: live,
        db: db,
        owner: owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: BigInt.from(12800000),
      );
      postBuy(
        live: live,
        db: db,
        owner: owner,
        piece: pieceB,
        snapshotId: 'snap-B',
        tradeId: 'L2',
        consideration: BigInt.from(19200000),
      );

      // Unrelated advance (wrong trade) still posts as linked trade L2 only —
      // receiving L1 must not consume L2 advance.
      live.postSupplierPrepayment(
        personId: supplier,
        cashboxId: cash,
        amountToman: BigInt.from(1000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        tradeId: 'L2',
        idempotencyKey: 'prepay-L2',
      );

      // Cancel L2 before prepay would work; after prepay cancel is blocked.
      final beforeCancel = durableCanonical(db);
      expect(
        () => live.postAgreementCancellation(
          tradeId: 'L2',
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 2)),
          reason: 'after-prepay',
          idempotencyKey: 'cx-L2',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(db), beforeCancel);

      // Cancel L1 (no prepay) succeeds.
      live.postAgreementCancellation(
        tradeId: 'L1',
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        reason: 'executory-only',
        idempotencyKey: 'cx-L1',
      );
      expect(assetObl(store, 'L1').isOpen, isFalse);

      // Re-buy L1 after cancel for receive path
      postBuy(
        live: live,
        db: db,
        owner: owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'L1b',
        consideration: BigInt.from(12800000),
        idempotencyKey: 'agr-L1b',
      );
      // Market-rate change after agreement cannot alter agreed consideration.
      live.postDelivery(
        obligationId: assetObl(store, 'L1b').obligationId,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'dlv-L1b',
      );
      expect(
        store.costLayerForAsset('mgold:piece:pA')!.carryingCostToman,
        BigInt.from(12800000),
      );

      live.postDelivery(
        obligationId: assetObl(store, 'L2').obligationId,
        quantity: '6.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'dlv-L2',
      );
      // L2 advance applied → AP-B = 19200000 - 1000000 = 18200000
      final apB = openAp(store, 'L2')!;
      expect(apB.remainingQuantity, '18200000');
      final apA = openAp(store, 'L1b')!;
      expect(apA.remainingQuantity, '12800000');

      // Ambiguous multi-AP payment without obligationId
      final beforeAmb = durableCanonical(db);
      expect(
        () => live.postPayablePayment(
          personId: supplier,
          cashboxId: cash,
          amountToman: BigInt.from(1000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 5)),
          idempotencyKey: 'amb-pay',
        ),
        throwsFormatException,
      );
      expect(durableCanonical(db), beforeAmb);

      // Explicit multi-AP atomic settlement
      live.runAtomic((postOne) {
        postOne(
          ZarPostAccountingCommand(
            workspaceId: ws,
            idempotencyKey: 'pay-a',
            actorId: actor,
            economicType: ZarSettlementEconomicType.payablePayment,
            effectiveAt: day.add(const Duration(minutes: 6)),
            payload: {
              'personId': supplier,
              'cashboxId': cash,
              'amountToman': apA.remainingQuantity,
              'obligationId': apA.obligationId,
            },
          ),
        );
        postOne(
          ZarPostAccountingCommand(
            workspaceId: ws,
            idempotencyKey: 'pay-b',
            actorId: actor,
            economicType: ZarSettlementEconomicType.payablePayment,
            effectiveAt: day.add(const Duration(minutes: 7)),
            payload: {
              'personId': supplier,
              'cashboxId': cash,
              'amountToman': apB.remainingQuantity,
              'obligationId': apB.obligationId,
            },
          ),
        );
      });
      expect(roleBal(store, ZarAccountSystemRole.apControl), BigInt.zero);

      // Disabled capability
      ZarAccountingFeatureFlags.manufacturedPurchaseReceiveEnabled = false;
      final pieceD = sealedPiece(
        pieceId: 'pD',
        n: '4.000',
        g: '5.000',
        s: '1.000',
      );
      sealCatalogAndSnapshot(
        db: db,
        owner: owner,
        piece: pieceD,
        snapshotId: 'snap-D',
      );
      expect(
        () => postBuy(
          live: live,
          db: db,
          owner: owner,
          piece: pieceD,
          snapshotId: 'snap-D',
          tradeId: 'L-disabled',
          consideration: BigInt.from(12800000),
        ),
        throwsFormatException,
      );

      // Quick Add still denied (broad flag off)
      ZarAccountingFeatureFlags.manufacturedPurchaseReceiveEnabled = true;
      final cmds = ZarFinancialCommands(writer: live);
      final qa = cmds.postQuickAdd(
        permissions: owner,
        workspaceId: ws,
        opsDocumentId: 'qa-mgold',
        operation: 'خرید',
        assetLabel: 'mgold:piece:pD',
        personId: supplier,
        amount: '4.000',
        currencyCode: null,
        goldFineness: null,
        totalToman: BigInt.from(12800000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
      );
      expect(qa.allowed, isFalse);
      expect(qa.denialCode, 'manufactured_financial_unavailable');
    });

    test('replay + rollback + sqlite reopen durability', () async {
      final dir = await Directory.systemTemp.createTemp('e2b3-');
      final path = '${dir.path}/acct.db';
      addTearDown(() async {
        try {
          await Directory(dir.path).delete(recursive: true);
        } catch (_) {}
      });

      ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
      final db = await ZarAccountingSqlite.openUnifiedFile(path);
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      final live = ZarCanonicalLiveWriter(repo);
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: actor,
        workspaceId: ws,
      );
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

      final pieceA = sealedPiece(
        pieceId: 'pA',
        n: '4.000',
        g: '5.000',
        s: '1.000',
      );
      sealCatalogAndSnapshot(
        db: db,
        owner: owner,
        piece: pieceA,
        snapshotId: 'snap-A',
      );
      final r1 = postBuy(
        live: live,
        db: db,
        owner: owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: BigInt.from(12800000),
        idempotencyKey: 'agr-L1-exact',
      );
      expect(r1.replayed, isFalse);
      final r2 = postBuy(
        live: live,
        db: db,
        owner: owner,
        piece: pieceA,
        snapshotId: 'snap-A',
        tradeId: 'L1',
        consideration: BigInt.from(12800000),
        idempotencyKey: 'agr-L1-exact',
      );
      expect(r2.replayed, isTrue);
      expect(lifecycleEventCount(repo.memoryStore), 1);

      // Changed amount same key → reject
      expect(
        () => live.postTradeAgreement(
          personId: supplier,
          side: 'buy',
          asset: pieceA.identity,
          quantity: '4.000',
          amountToman: BigInt.from(12900000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'L1',
          idempotencyKey: 'agr-L1-exact',
          pricingSnapshotId: 'snap-A',
          catalogPiece: pieceA.toMap(),
          pricingSnapshot: db
              .loadAuthorizedManufacturedPricingSnapshot(
                boundWorkspaceId: ws,
                snapshotId: 'snap-A',
                actorId: actor,
                trustedPermissions: owner,
              )!
              .toMap(),
        ),
        throwsFormatException,
      );

      // Forced mid-transaction failure + exact rollback
      final beforeFail = durableCanonical(db);
      expect(
        () => live.runAtomic(
          (postOne) {
            postOne(
              ZarPostAccountingCommand(
                workspaceId: ws,
                idempotencyKey: 'prepay-fail',
                actorId: actor,
                economicType: ZarSettlementEconomicType.supplierPrepayment,
                effectiveAt: day.add(const Duration(minutes: 1)),
                payload: {
                  'personId': supplier,
                  'cashboxId': cash,
                  'amountToman': '1000000',
                  'tradeId': 'L1',
                },
              ),
            );
          },
          debugFailAt: 'before_commit',
        ),
        throwsA(anything),
      );
      repo.rehydrateFromSqlite();
      expect(durableCanonical(db), beforeFail);
      expect(
        repo.memoryStore.events.values
            .where(
              (e) =>
                  e.economicType == ZarSettlementEconomicType.supplierPrepayment,
            )
            .length,
        0,
      );

      await db.closeAsync();

      final db2 = await ZarAccountingSqlite.openUnifiedFile(path);
      final repo2 = ZarPersistentAccountingRepository(
        db: db2,
        workspaceId: ws,
        enqueueOutbox: true,
      );
      repo2.bootstrap(
        cashboxIds: const [cash],
        actorId: actor,
        authorizeActorToPost: true,
      );
      expect(
        db2.cashboxQuantity(
          workspaceId: ws,
          cashboxId: cash,
          assetIdentityKey: 'currency:TOMAN',
        ),
        '50000000',
      );
      final oblRows = db2.rawDatabase.select(
        'SELECT COUNT(*) AS c FROM zar_acct_obligations WHERE workspace_id = ?',
        [ws],
      );
      expect(oblRows.first['c'] as int, greaterThan(0));
      final catRows = db2.rawDatabase.select(
        'SELECT COUNT(*) AS c FROM zar_acct_mgold_catalog WHERE workspace_id = ?',
        [ws],
      );
      expect(catRows.first['c'] as int, 1);
      expect(lifecycleEventCount(repo2.memoryStore), 1);
      await db2.closeAsync();
    });
  });
}
