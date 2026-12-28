import 'dart:convert';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_financial_queries.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/industry/zar_industry_configuration_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// E2-TX-14 independent oracles. Expected numbers come from the accepted
/// design/scope document, not from posting output.
void main() {
  const ws = 'ws-tx14';
  const actor = 'poster-1';
  const cash = 'main';
  const supplier = 'sup-1';
  const customer = 'cust-1';
  final day = DateTime.utc(2026, 12, 20, 12);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableManufacturedTx14ForIsolatedTests();
  });
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarManufacturedPieceRecord sealedPiece({
    required String pieceId,
    String n = '4.000',
    String workspaceId = ws,
  }) {
    final p = ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: n,
      fineness: '750',
    );
    return ZarManufacturedPieceRecord(
      workspaceId: workspaceId,
      identity: ZarAssetIdentity.manufacturedPiece(pieceId),
      pieceCount: 1,
      grossGrams: '5.000',
      nonMetalGrams: '1.000',
      netAlloyGrams: n,
      fineness: '750',
      pureMetalGrams: p,
      ownership: ZarOwnershipKind.owned,
      cashboxId: cash,
    );
  }

  ZarManufacturedPricingInput purchaseInput(
    ZarAssetIdentity identity, {
    BigInt? rate,
    BigInt? discount,
  }) => ZarManufacturedPricingInput(
    identity: identity,
    netAlloyGrams: '4.000',
    fineness: '750',
    referenceFineness: '750',
    referenceRateTomanPerGram: rate ?? BigInt.from(3000000),
    labourMode: ZarManufacturedLabourMode.none,
    discountToman: discount ?? BigInt.zero,
    pricingPolicyVersion: 'pp-tx14',
  );

  ZarManufacturedPricingInput saleInput(
    ZarAssetIdentity identity, {
    ZarManufacturedLabourMode labourMode = ZarManufacturedLabourMode.fixed,
    BigInt? discount,
  }) => ZarManufacturedPricingInput(
    identity: identity,
    netAlloyGrams: '4.000',
    fineness: '750',
    referenceFineness: '750',
    referenceRateTomanPerGram: BigInt.from(2500000),
    labourMode: labourMode,
    labourFixedToman: labourMode == ZarManufacturedLabourMode.fixed
        ? BigInt.from(1500000)
        : null,
    labourRateTomanPerGram: labourMode == ZarManufacturedLabourMode.weight
        ? BigInt.from(375000)
        : null,
    labourPercent: labourMode == ZarManufacturedLabourMode.percent
        ? ZarExactDecimal.parse('15')
        : null,
    labourPercentBase: labourMode == ZarManufacturedLabourMode.percent
        ? ZarManufacturedPercentBase.materialRef
        : null,
    markupMode: ZarManufacturedMarkupMode.fixed,
    markupFixedToman: BigInt.from(500000),
    discountToman: discount ?? BigInt.from(1000000),
    pricingPolicyVersion: 'pp-tx14',
  );

  Future<
    ({
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter live,
      ZarUserPermissionSnapshot owner,
    })
  >
  boot({String workspaceId = ws, BigInt? seedCash}) async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: workspaceId,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    final live = ZarCanonicalLiveWriter(repo);
    live.postContribution(
      cashboxId: cash,
      amountToman: seedCash ?? BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day.subtract(const Duration(days: 2)),
      idempotencyKey: 'seed-cash',
    );
    for (final person in [supplier, customer]) {
      db.rawDatabase.execute(
        '''INSERT OR IGNORE INTO zar_people
           (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
           VALUES (?, ?, 0, 1, 1, ?)''',
        [person, person, actor],
      );
    }
    final owner = ZarUserPermissionSnapshot.localOwner(
      userId: actor,
      workspaceId: workspaceId,
    );
    return (db: db, repo: repo, live: live, owner: owner);
  }

  void sealAndSnap({
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    required ZarManufacturedPricingInput input,
    String workspaceId = ws,
    bool insertCatalog = true,
  }) {
    if (insertCatalog) {
      db.insertAuthorizedManufacturedCatalogRow(
        record: piece,
        actorId: actor,
        trustedPermissions: owner,
        boundWorkspaceId: workspaceId,
      );
    }
    db.insertAuthorizedManufacturedPricingSnapshot(
      snapshot: zarBuildManufacturedPricingSnapshot(
        workspaceId: workspaceId,
        snapshotId: snapshotId,
        sealedPiece: piece,
        policyInput: input,
        actorId: actor,
        capturedAt: day,
      ),
      actorId: actor,
      trustedPermissions: owner,
      boundWorkspaceId: workspaceId,
    );
  }

  Map<String, Object?> snapMap(
    ZarAccountingSqlite db,
    ZarUserPermissionSnapshot owner,
    String snapshotId, {
    String workspaceId = ws,
  }) => db
      .loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: workspaceId,
        snapshotId: snapshotId,
        actorId: actor,
        trustedPermissions: owner,
      )!
      .toMap();

  Map<String, Object?> catMap(
    ZarAccountingSqlite db,
    ZarUserPermissionSnapshot owner,
    String identityKey, {
    String workspaceId = ws,
  }) => db
      .loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: workspaceId,
        identityKey: identityKey,
        actorId: actor,
        trustedPermissions: owner,
      )!
      .toMap();

  BigInt cashOf(ZarAccountingLedgerStore store) => ZarExactDecimal.parse(
    store.cashboxQuantity(
      cashboxId: cash,
      identity: ZarAssetIdentity.currency('TOMAN'),
    ),
  ).unscaled;

  BigInt accountNetCredit(ZarAccountingLedgerStore store, String code) {
    final ids = store.accounts.values
        .where((a) => a.code == code)
        .map((a) => a.accountId)
        .toSet();
    var credit = BigInt.zero;
    var debit = BigInt.zero;
    for (final j in store.journals.values) {
      for (final l in j.lines) {
        if (!ids.contains(l.accountId)) continue;
        credit += l.creditToman;
        debit += l.debitToman;
      }
    }
    return credit - debit;
  }

  BigInt roleNetDebit(ZarAccountingLedgerStore store, String role) {
    final acct = store.requireRole(role);
    var d = BigInt.zero;
    var c = BigInt.zero;
    for (final j in store.journals.values) {
      for (final l in j.lines) {
        if (l.accountId != acct.accountId) continue;
        d += l.debitToman;
        c += l.creditToman;
      }
    }
    return d - c;
  }

  BigInt openAr(ZarAccountingLedgerStore store) {
    var total = BigInt.zero;
    for (final o in store.obligations.values) {
      if (!o.isOpen || !o.isRecognizedReceivable) continue;
      if (o.personId != customer) continue;
      total += BigInt.parse(o.remainingQuantity);
    }
    return total;
  }

  void acquire({
    required ZarCanonicalLiveWriter live,
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    required String tradeId,
    required BigInt consideration,
    required DateTime at,
    bool pay = true,
    String workspaceId = ws,
  }) {
    live.postTradeAgreement(
      personId: supplier,
      side: 'buy',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: consideration,
      actorId: actor,
      effectiveAt: at,
      tradeId: tradeId,
      idempotencyKey: 'buy-$tradeId',
      pricingSnapshotId: snapshotId,
      catalogPiece: catMap(
        db,
        owner,
        piece.identity.key,
        workspaceId: workspaceId,
      ),
      pricingSnapshot: snapMap(db, owner, snapshotId, workspaceId: workspaceId),
    );
    final obl = live.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == tradeId &&
          o.direction == ZarObligationDirection.receive &&
          o.assetIdentity.isManufacturedPiece,
    );
    live.postDelivery(
      obligationId: obl.obligationId,
      quantity: piece.netAlloyGrams,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: at.add(const Duration(minutes: 1)),
      idempotencyKey: 'dlv-buy-$tradeId',
    );
    if (!pay) return;
    final ap = live.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.linkedTradeId == tradeId && o.isRecognizedPayable && o.isOpen,
    );
    live.postPayablePayment(
      personId: supplier,
      cashboxId: cash,
      amountToman: consideration,
      actorId: actor,
      effectiveAt: at.add(const Duration(minutes: 2)),
      obligationId: ap.obligationId,
      idempotencyKey: 'pay-$tradeId',
    );
  }

  String sellAndDeliver({
    required ZarCanonicalLiveWriter live,
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    required String snapshotId,
    required String tradeId,
    required BigInt amount,
    required DateTime at,
    String workspaceId = ws,
  }) {
    live.postTradeAgreement(
      personId: customer,
      side: 'sell',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: amount,
      actorId: actor,
      effectiveAt: at,
      tradeId: tradeId,
      idempotencyKey: 'sell-$tradeId',
      pricingSnapshotId: snapshotId,
      catalogPiece: catMap(
        db,
        owner,
        piece.identity.key,
        workspaceId: workspaceId,
      ),
      pricingSnapshot: snapMap(db, owner, snapshotId, workspaceId: workspaceId),
    );
    final obl = live.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == tradeId &&
          o.direction == ZarObligationDirection.deliver &&
          o.assetIdentity.isManufacturedPiece,
    );
    return live
        .postDelivery(
          obligationId: obl.obligationId,
          quantity: piece.netAlloyGrams,
          cashboxId: cash,
          actorId: actor,
          effectiveAt: at.add(const Duration(minutes: 1)),
          idempotencyKey: 'dlv-sell-$tradeId',
        )
        .event
        .eventId;
  }

  void seedTx14a({
    required ZarAccountingSqlite db,
    required ZarUserPermissionSnapshot owner,
    required ZarManufacturedPieceRecord piece,
    String workspaceId = ws,
  }) {
    final pieceId = piece.identity.key.split(':').last;
    sealAndSnap(
      db: db,
      owner: owner,
      piece: piece,
      snapshotId: 'snap-buy-$pieceId',
      input: purchaseInput(piece.identity),
      workspaceId: workspaceId,
    );
    sealAndSnap(
      db: db,
      owner: owner,
      piece: piece,
      snapshotId: 'snap-sell-$pieceId',
      input: saleInput(piece.identity),
      workspaceId: workspaceId,
      insertCatalog: false,
    );
  }

  test('TX14-A sale with wage markup discount and collection', () async {
    final b = await boot();
    addTearDown(b.db.closeAsync);
    final piece = sealedPiece(pieceId: 'P1');
    seedTx14a(db: b.db, owner: b.owner, piece: piece);
    final preview = b.db
        .loadAuthorizedManufacturedPricingSnapshot(
          boundWorkspaceId: ws,
          snapshotId: 'snap-sell-P1',
          actorId: actor,
          trustedPermissions: b.owner,
        )!
        .pricing;
    expect(preview.materialRefToman, BigInt.from(10000000));
    expect(preview.labourToman, BigInt.from(1500000));
    expect(preview.markupToman, BigInt.from(500000));
    expect(preview.discountToman, BigInt.from(1000000));
    expect(preview.preTaxCommercialToman, BigInt.from(11000000));

    acquire(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-buy-P1',
      tradeId: 'BUY-P1',
      consideration: BigInt.from(12000000),
      at: day.subtract(const Duration(hours: 3)),
    );
    expect(
      b.repo.memoryStore
          .costLayerForAsset(piece.identity.key)!
          .carryingCostToman,
      BigInt.from(12000000),
    );
    expect(cashOf(b.repo.memoryStore), BigInt.from(88000000));

    b.live.postTradeAgreement(
      personId: customer,
      side: 'sell',
      asset: piece.identity,
      quantity: piece.netAlloyGrams,
      amountToman: BigInt.from(11000000),
      actorId: actor,
      effectiveAt: day,
      tradeId: 'SELL-P1',
      idempotencyKey: 'sell-P1',
      pricingSnapshotId: 'snap-sell-P1',
      catalogPiece: catMap(b.db, b.owner, piece.identity.key),
      pricingSnapshot: snapMap(b.db, b.owner, 'snap-sell-P1'),
    );
    expect(accountNetCredit(b.repo.memoryStore, '4100'), BigInt.zero);
    expect(accountNetCredit(b.repo.memoryStore, '4500'), BigInt.zero);
    expect(
      roleNetDebit(b.repo.memoryStore, ZarAccountSystemRole.cogs),
      BigInt.zero,
    );
    expect(openAr(b.repo.memoryStore), BigInt.zero);
    final beforeDelivery = ZarManufacturedReports.dashboard(
      store: b.repo.memoryStore,
      asOf: day,
    );
    expect(beforeDelivery.recognizedWageRevenueToman, BigInt.zero);

    final obl = b.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.linkedTradeId == 'SELL-P1' &&
          o.direction == ZarObligationDirection.deliver,
    );
    b.live.postDelivery(
      obligationId: obl.obligationId,
      quantity: piece.netAlloyGrams,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: 'dlv-SELL-P1',
    );
    expect(openAr(b.repo.memoryStore), BigInt.from(11000000));
    expect(accountNetCredit(b.repo.memoryStore, '4100'), BigInt.from(9500000));
    expect(accountNetCredit(b.repo.memoryStore, '4500'), BigInt.from(1500000));
    expect(
      roleNetDebit(b.repo.memoryStore, ZarAccountSystemRole.cogs),
      BigInt.from(12000000),
    );
    expect(
      ZarExactDecimal.parse(
        b.repo.memoryStore
                .costLayerForAsset(piece.identity.key)
                ?.remainingQuantity ??
            '0',
      ).unscaled,
      BigInt.zero,
    );
    expect(cashOf(b.repo.memoryStore), BigInt.from(88000000));
    final dash = ZarManufacturedReports.dashboard(store: b.repo.memoryStore);
    expect(dash.grossProfitToman, BigInt.from(-1000000));
    expect(dash.recognizedGoodsRevenueToman, BigInt.from(9500000));
    expect(dash.recognizedWageRevenueToman, BigInt.from(1500000));

    final ar = b.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.isRecognizedReceivable && o.isOpen && o.personId == customer,
    );
    b.live.postCollection(
      personId: customer,
      cashboxId: cash,
      amountToman: BigInt.from(11000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      obligationId: ar.obligationId,
      idempotencyKey: 'col-P1',
    );
    expect(cashOf(b.repo.memoryStore), BigInt.from(99000000));
    expect(openAr(b.repo.memoryStore), BigInt.zero);
    expect(accountNetCredit(b.repo.memoryStore, '4100'), BigInt.from(9500000));
    expect(accountNetCredit(b.repo.memoryStore, '4500'), BigInt.from(1500000));
    expect(
      roleNetDebit(b.repo.memoryStore, ZarAccountSystemRole.cogs),
      BigInt.from(12000000),
    );
    final afterCollect = ZarManufacturedReports.dashboard(
      store: b.repo.memoryStore,
      asOf: day.add(const Duration(minutes: 2)),
    );
    expect(afterCollect.recognizedWageRevenueToman, BigInt.from(1500000));
  });

  test('TX14-B purchase discount reduces acquisition not sales', () async {
    final b = await boot();
    addTearDown(b.db.closeAsync);
    final piece = sealedPiece(pieceId: 'P2');
    sealAndSnap(
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-P2',
      input: purchaseInput(
        piece.identity,
        rate: BigInt.from(3000000),
        discount: BigInt.from(1000000),
      ),
    );
    final preview = b.db
        .loadAuthorizedManufacturedPricingSnapshot(
          boundWorkspaceId: ws,
          snapshotId: 'snap-P2',
          actorId: actor,
          trustedPermissions: b.owner,
        )!
        .pricing;
    expect(preview.materialRefToman, BigInt.from(12000000));
    expect(preview.preTaxCommercialToman, BigInt.from(11000000));
    acquire(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-P2',
      tradeId: 'BUY-P2',
      consideration: BigInt.from(11000000),
      at: day.subtract(const Duration(hours: 2)),
      pay: false,
    );
    expect(
      b.repo.memoryStore
          .costLayerForAsset(piece.identity.key)!
          .carryingCostToman,
      BigInt.from(11000000),
    );
    expect(
      roleNetDebit(b.repo.memoryStore, ZarAccountSystemRole.apControl),
      BigInt.from(-11000000),
    );
    expect(cashOf(b.repo.memoryStore), BigInt.from(100000000));
    expect(accountNetCredit(b.repo.memoryStore, '4100'), BigInt.zero);
    expect(accountNetCredit(b.repo.memoryStore, '4500'), BigInt.zero);
    final ap = b.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.linkedTradeId == 'BUY-P2' && o.isRecognizedPayable && o.isOpen,
    );
    b.live.postPayablePayment(
      personId: supplier,
      cashboxId: cash,
      amountToman: BigInt.from(11000000),
      actorId: actor,
      effectiveAt: day,
      obligationId: ap.obligationId,
      idempotencyKey: 'pay-P2',
    );
    expect(cashOf(b.repo.memoryStore), BigInt.from(89000000));
    expect(
      b.repo.memoryStore.obligations.values
          .where((o) => o.linkedTradeId == 'BUY-P2' && o.isRecognizedPayable)
          .every((o) => !o.isOpen),
      isTrue,
    );
  });

  test('TX14-C return before collection restores piece and AR', () async {
    final b = await boot();
    addTearDown(b.db.closeAsync);
    final piece = sealedPiece(pieceId: 'P1');
    seedTx14a(db: b.db, owner: b.owner, piece: piece);
    acquire(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-buy-P1',
      tradeId: 'BUY-P1',
      consideration: BigInt.from(12000000),
      at: day.subtract(const Duration(hours: 3)),
    );
    final deliveryId = sellAndDeliver(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-sell-P1',
      tradeId: 'SELL-P1',
      amount: BigInt.from(11000000),
      at: day,
    );
    b.live.postSaleReturn(
      originalEventId: deliveryId,
      personId: customer,
      quantity: piece.netAlloyGrams,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      reason: 'full-return',
      assetIdentityKey: piece.identity.key,
      idempotencyKey: 'sret-P1',
    );
    expect(
      ZarExactDecimal.parse(
            b.repo.memoryStore.cashboxQuantity(
              cashboxId: cash,
              identity: piece.identity,
              ownershipFilter: ZarOwnershipKind.owned,
            ),
          ).unscaled >
          BigInt.zero,
      isTrue,
    );
    expect(
      b.repo.memoryStore
          .costLayerForAsset(piece.identity.key)!
          .carryingCostToman,
      BigInt.from(12000000),
    );
    expect(openAr(b.repo.memoryStore), BigInt.zero);
    expect(
      accountNetCredit(b.repo.memoryStore, '4190'),
      BigInt.from(-11000000),
    );
    expect(
      roleNetDebit(b.repo.memoryStore, ZarAccountSystemRole.cogs),
      BigInt.zero,
    );
    expect(cashOf(b.repo.memoryStore), BigInt.from(88000000));
    final dash = ZarManufacturedReports.dashboard(store: b.repo.memoryStore);
    expect(dash.recognizedGoodsRevenueToman, BigInt.zero);
    expect(dash.recognizedWageRevenueToman, BigInt.zero);
  });

  test('TX14-E return after collection creates refund liability', () async {
    final b = await boot();
    addTearDown(b.db.closeAsync);
    final piece = sealedPiece(pieceId: 'P1');
    seedTx14a(db: b.db, owner: b.owner, piece: piece);
    acquire(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-buy-P1',
      tradeId: 'BUY-P1',
      consideration: BigInt.from(12000000),
      at: day.subtract(const Duration(hours: 3)),
    );
    final deliveryId = sellAndDeliver(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-sell-P1',
      tradeId: 'SELL-P1',
      amount: BigInt.from(11000000),
      at: day,
    );
    final ar = b.repo.memoryStore.obligations.values.firstWhere(
      (o) => o.isRecognizedReceivable && o.isOpen && o.personId == customer,
    );
    b.live.postCollection(
      personId: customer,
      cashboxId: cash,
      amountToman: BigInt.from(11000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
      obligationId: ar.obligationId,
      idempotencyKey: 'col-P1',
    );
    expect(cashOf(b.repo.memoryStore), BigInt.from(99000000));
    b.live.postSaleReturn(
      originalEventId: deliveryId,
      personId: customer,
      quantity: piece.netAlloyGrams,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      reason: 'full-return',
      assetIdentityKey: piece.identity.key,
      idempotencyKey: 'sret-P1',
    );
    expect(
      b.repo.memoryStore
          .costLayerForAsset(piece.identity.key)!
          .carryingCostToman,
      BigInt.from(12000000),
    );
    expect(
      accountNetCredit(b.repo.memoryStore, '4190'),
      BigInt.from(-11000000),
    );
    expect(
      roleNetDebit(b.repo.memoryStore, ZarAccountSystemRole.cogs),
      BigInt.zero,
    );
    expect(cashOf(b.repo.memoryStore), BigInt.from(99000000));
    final dash = ZarManufacturedReports.dashboard(store: b.repo.memoryStore);
    expect(dash.recognizedGoodsRevenueToman, BigInt.zero);
    expect(dash.recognizedWageRevenueToman, BigInt.zero);
    final refund = b.repo.memoryStore.obligations.values.firstWhere(
      (o) =>
          o.isOpen &&
          o.isRecognizedPayable &&
          o.personId == customer &&
          o.remainingQuantity == '11000000',
    );
    b.live.postPayablePayment(
      personId: customer,
      cashboxId: cash,
      amountToman: BigInt.from(11000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
      obligationId: refund.obligationId,
      idempotencyKey: 'refund-P1',
    );
    expect(cashOf(b.repo.memoryStore), BigInt.from(88000000));
    expect(
      b.repo.memoryStore.obligations[refund.obligationId]!.isOpen,
      isFalse,
    );
    expect(
      roleNetDebit(b.repo.memoryStore, ZarAccountSystemRole.cogs),
      BigInt.zero,
    );
  });

  test(
    'TX14-N1 N2 N3 N4 reject invalid commercial amounts atomically',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'P1');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-P1',
        tradeId: 'BUY-P1',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      final before = b.repo.memoryStore.journals.length;
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: piece.identity,
          quantity: piece.netAlloyGrams,
          amountToman: BigInt.from(10000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'SELL-N1',
          idempotencyKey: 'sell-N1',
          pricingSnapshotId: 'snap-sell-P1',
          catalogPiece: catMap(b.db, b.owner, piece.identity.key),
          pricingSnapshot: snapMap(b.db, b.owner, 'snap-sell-P1'),
        ),
        throwsFormatException,
      );
      expect(b.repo.memoryStore.journals.length, before);
      expect(
        () => b.live.repo.post(
          ZarPostAccountingCommand(
            workspaceId: ws,
            idempotencyKey: 'n2',
            actorId: actor,
            economicType: ZarSettlementEconomicType.expense,
            effectiveAt: day,
            payload: {
              'cashboxId': cash,
              'amountToman': '800000',
              'workshopCostToman': '800000',
              'assetIdentityKey': piece.identity.key,
            },
          ),
        ),
        throwsFormatException,
      );
      expect(
        b.repo.memoryStore
            .costLayerForAsset(piece.identity.key)!
            .carryingCostToman,
        BigInt.from(12000000),
      );

      final taxPiece = sealedPiece(pieceId: 'Ptax');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: taxPiece,
        snapshotId: 'snap-buy-tax',
        input: purchaseInput(taxPiece.identity),
      );
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: taxPiece,
        snapshotId: 'snap-buy-tax',
        tradeId: 'BUY-tax',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 1)),
      );
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: taxPiece,
        snapshotId: 'snap-tax',
        input: ZarManufacturedPricingInput(
          identity: taxPiece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(2500000),
          labourMode: ZarManufacturedLabourMode.fixed,
          labourFixedToman: BigInt.from(1500000),
          markupMode: ZarManufacturedMarkupMode.fixed,
          markupFixedToman: BigInt.from(500000),
          discountToman: BigInt.from(1000000),
          taxPreviewMode: ZarManufacturedTaxPreviewMode.percent,
          taxPreviewPercent: ZarExactDecimal.parse('10'),
          taxPolicyVersion: 'tax-preview',
          pricingPolicyVersion: 'pp-tx14',
        ),
        insertCatalog: false,
      );
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: taxPiece.identity,
          quantity: taxPiece.netAlloyGrams,
          amountToman: BigInt.from(12100000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 'SELL-N3',
          idempotencyKey: 'sell-N3',
          pricingSnapshotId: 'snap-tax',
          catalogPiece: catMap(b.db, b.owner, taxPiece.identity.key),
          pricingSnapshot: snapMap(b.db, b.owner, 'snap-tax'),
        ),
        throwsFormatException,
      );

      final pCase1 = sealedPiece(pieceId: 'N4a');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pCase1,
        snapshotId: 'snap-buy-n4a',
        input: purchaseInput(pCase1.identity),
      );
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pCase1,
        snapshotId: 'snap-buy-n4a',
        tradeId: 'BUY-n4a',
        consideration: BigInt.from(12000000),
        at: day,
      );
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pCase1,
        snapshotId: 'snap-n4a',
        input: saleInput(pCase1.identity, discount: BigInt.from(11000000)),
        insertCatalog: false,
      );
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: pCase1.identity,
          quantity: pCase1.netAlloyGrams,
          amountToman: BigInt.from(1000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 10)),
          tradeId: 'SELL-n4a',
          idempotencyKey: 'sell-n4a',
          pricingSnapshotId: 'snap-n4a',
          catalogPiece: catMap(b.db, b.owner, pCase1.identity.key),
          pricingSnapshot: snapMap(b.db, b.owner, 'snap-n4a'),
        ),
        throwsFormatException,
      );

      final pCase2 = sealedPiece(pieceId: 'N4b');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pCase2,
        snapshotId: 'snap-buy-n4b',
        input: purchaseInput(pCase2.identity),
      );
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pCase2,
        snapshotId: 'snap-buy-n4b',
        tradeId: 'BUY-n4b',
        consideration: BigInt.from(12000000),
        at: day.add(const Duration(minutes: 20)),
      );
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: pCase2,
        snapshotId: 'snap-n4b',
        input: saleInput(pCase2.identity, discount: BigInt.from(10500000)),
        insertCatalog: false,
      );
      sellAndDeliver(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: pCase2,
        snapshotId: 'snap-n4b',
        tradeId: 'SELL-n4b',
        amount: BigInt.from(1500000),
        at: day.add(const Duration(minutes: 21)),
      );
      expect(
        accountNetCredit(b.repo.memoryStore, '4500') >= BigInt.from(1500000),
        isTrue,
      );
      expect(accountNetCredit(b.repo.memoryStore, '4100'), BigInt.zero);

      expect(
        () => ZarManufacturedTx14Posting.componentsFromSnapshot(
          zarBuildManufacturedPricingSnapshot(
            workspaceId: ws,
            snapshotId: 'snap-n4c',
            sealedPiece: sealedPiece(pieceId: 'N4c'),
            policyInput: saleInput(
              sealedPiece(pieceId: 'N4c').identity,
              discount: BigInt.from(10500001),
            ),
            actorId: actor,
            capturedAt: day,
          ),
        ),
        throwsFormatException,
      );
      expect(
        () => b.live.postTradeAgreement(
          personId: customer,
          side: 'sell',
          asset: piece.identity,
          quantity: piece.netAlloyGrams,
          amountToman: BigInt.zero,
          actorId: actor,
          effectiveAt: day,
          tradeId: 'SELL-n4d',
          idempotencyKey: 'sell-n4d',
          pricingSnapshotId: 'snap-sell-P1',
          catalogPiece: catMap(b.db, b.owner, piece.identity.key),
          pricingSnapshot: snapMap(b.db, b.owner, 'snap-sell-P1'),
        ),
        throwsFormatException,
      );
    },
  );

  test('TX14-N5 missing or incompatible 4500 fails closed', () async {
    final b = await boot();
    addTearDown(b.db.closeAsync);
    final piece = sealedPiece(pieceId: 'P1');
    seedTx14a(db: b.db, owner: b.owner, piece: piece);
    acquire(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-buy-P1',
      tradeId: 'BUY-P1',
      consideration: BigInt.from(12000000),
      at: day.subtract(const Duration(hours: 3)),
    );
    final wage = b.repo.memoryStore.accounts['acct-4500']!;
    b.repo.memoryStore.accounts['acct-4500'] = ZarAccount(
      accountId: wage.accountId,
      workspaceId: wage.workspaceId,
      code: wage.code,
      name: 'حساب ناسازگار',
      accountType: wage.accountType,
      normalBalance: wage.normalBalance,
      parentAccountId: wage.parentAccountId,
      controlAccount: wage.controlAccount,
      systemRole: wage.systemRole,
      postingAllowed: wage.postingAllowed,
      active: wage.active,
    );
    expect(
      () => b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: piece.netAlloyGrams,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-N5',
        idempotencyKey: 'sell-N5',
        pricingSnapshotId: 'snap-sell-P1',
        catalogPiece: catMap(b.db, b.owner, piece.identity.key),
        pricingSnapshot: snapMap(b.db, b.owner, 'snap-sell-P1'),
      ),
      throwsFormatException,
    );
    expect(accountNetCredit(b.repo.memoryStore, '4100'), BigInt.zero);
    expect(
      b.repo.memoryStore
          .costLayerForAsset(piece.identity.key)!
          .carryingCostToman,
      BigInt.from(12000000),
    );
  });

  test(
    'wage modes none/fixed/weight/percent post from sealed snapshots',
    () async {
      for (final mode in ZarManufacturedLabourMode.values) {
        ZarAccountingFeatureFlags.resetToSafeDefaults();
        ZarAccountingFeatureFlags.enableManufacturedTx14ForIsolatedTests();
        final b = await boot();
        addTearDown(b.db.closeAsync);
        final piece = sealedPiece(pieceId: 'M-${mode.name}');
        final input = ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(2500000),
          labourMode: mode,
          labourFixedToman: mode == ZarManufacturedLabourMode.fixed
              ? BigInt.from(1500000)
              : null,
          labourRateTomanPerGram: mode == ZarManufacturedLabourMode.weight
              ? BigInt.from(375000)
              : null,
          labourPercent: mode == ZarManufacturedLabourMode.percent
              ? ZarExactDecimal.parse('15')
              : null,
          labourPercentBase: mode == ZarManufacturedLabourMode.percent
              ? ZarManufacturedPercentBase.materialRef
              : null,
          markupMode: ZarManufacturedMarkupMode.fixed,
          markupFixedToman: BigInt.from(500000),
          discountToman: BigInt.from(1000000),
          pricingPolicyVersion: 'pp-tx14',
        );
        sealAndSnap(
          db: b.db,
          owner: b.owner,
          piece: piece,
          snapshotId: 'snap-buy-${mode.name}',
          input: purchaseInput(piece.identity),
        );
        sealAndSnap(
          db: b.db,
          owner: b.owner,
          piece: piece,
          snapshotId: 'snap-${mode.name}',
          input: input,
          insertCatalog: false,
        );
        final preview = ZarManufacturedPricingCalculator.compute(input);
        acquire(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: piece,
          snapshotId: 'snap-buy-${mode.name}',
          tradeId: 'BUY-${mode.name}',
          consideration: BigInt.from(12000000),
          at: day.subtract(const Duration(hours: 2)),
        );
        sellAndDeliver(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: piece,
          snapshotId: 'snap-${mode.name}',
          tradeId: 'SELL-${mode.name}',
          amount: preview.preTaxCommercialToman,
          at: day,
        );
        expect(
          accountNetCredit(b.repo.memoryStore, '4500'),
          preview.labourToman,
        );
        expect(
          accountNetCredit(b.repo.memoryStore, '4100'),
          preview.materialRefToman +
              preview.nonMetalCommercialToman +
              preview.markupToman -
              preview.discountToman,
        );
      }
    },
  );

  test(
    'product path Quick Add sale uses sealed components and consumers',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'QA1');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-QA1',
        tradeId: 'BUY-QA1',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 2)),
      );
      final conf = ZarSqliteIndustryConfigurationRepository(b.db);
      expect(
        await conf.saveWorkspaceCapabilities(
          ws,
          ZarWorkspaceCapabilities(
            enabledActivities: {
              ZarBusinessActivity.manufacturedGold,
              ZarBusinessActivity.meltedGold,
            },
            tradingAssets: ZarEnabledTradingAssets(
              identities: [
                ZarAssetIdentity.gold(fineness: '750'),
                piece.identity,
              ],
              defaultTradingAssetKey: 'gold:750',
              displayOrderKeys: ['gold:750', piece.identity.key],
            ),
          ),
        ),
        isTrue,
      );
      final cmds = ZarFinancialCommands(
        writer: b.live,
        industryAuthority: ZarLocalIndustryTradingAuthority(
          loadCapabilities: conf.loadWorkspaceCapabilitiesSync,
        ),
      );
      final components = ZarManufacturedTx14Posting.componentsFromSnapshot(
        b.db.loadAuthorizedManufacturedPricingSnapshot(
          boundWorkspaceId: ws,
          snapshotId: 'snap-sell-QA1',
          actorId: actor,
          trustedPermissions: b.owner,
        )!,
      );
      expect(
        components.persianConfirmationLines(),
        contains('اجرت: 1500000 تومان'),
      );
      final posted = cmds.postQuickAdd(
        permissions: b.owner,
        workspaceId: ws,
        opsDocumentId: 'doc-QA1',
        operation: 'فروش',
        assetLabel: piece.identity.key,
        personId: customer,
        amount: piece.netAlloyGrams,
        currencyCode: null,
        goldFineness: null,
        totalToman: components.agreedConsiderationToman,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        deliveredQuantity: piece.netAlloyGrams,
        settledToman: BigInt.zero,
        pricingSnapshotId: 'snap-sell-QA1',
      );
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      expect(
        accountNetCredit(b.repo.memoryStore, '4100'),
        BigInt.from(9500000),
      );
      expect(
        accountNetCredit(b.repo.memoryStore, '4500'),
        BigInt.from(1500000),
      );
      expect(cashOf(b.repo.memoryStore), BigInt.from(88000000));
      expect(openAr(b.repo.memoryStore), BigInt.from(11000000));

      final queries = ZarFinancialQueries();
      final ownerDash = queries.projectManufacturedDashboard(
        accountingRepo: b.repo,
        permissions: b.owner,
        workspaceId: ws,
        actorId: actor,
      );
      expect(ownerDash.hasValue, isTrue);
      expect(ownerDash.value!.recognizedWageRevenueToman, BigInt.from(1500000));
      final home = queries.getFinancialSummary(
        foundationEnabled: true,
        accountingRepo: b.repo,
        permissions: b.owner,
        workspaceId: ws,
        cashboxId: cash,
        legacyEntries: const [],
        legacySettlements: const [],
        legacyAllocations: const [],
        actorId: actor,
      );
      expect(home.hasValue, isTrue);
      expect(home.value!.cashToman, BigInt.from(88000000));
      expect(home.value!.receivablesToman, BigInt.from(11000000));
      final cashbox = queries.projectCashbox(
        foundationEnabled: true,
        accountingRepo: b.repo,
        permissions: b.owner,
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
        legacyEntries: const [],
        legacySettlements: const [],
        legacyAllocations: const [],
      );
      expect(cashbox.hasValue, isTrue);
      final person = queries.projectPersonBalance(
        foundationEnabled: true,
        accountingRepo: b.repo,
        personId: customer,
        legacyBalanceFor: (_) =>
            throw StateError('legacy person balance unused'),
        permissions: b.owner,
        workspaceId: ws,
        actorId: actor,
      );
      expect(person.hasValue, isTrue);
      final denied = queries.projectManufacturedDashboard(
        accountingRepo: b.repo,
        permissions: ZarUserPermissionSnapshot.denied('restricted'),
        workspaceId: ws,
        actorId: 'restricted',
      );
      expect(denied.isUnavailable, isTrue);
      ZarAccountingFeatureFlags.professionalUiSurfacesEnabled = true;
      final pro = queries.projectManufacturedDashboard(
        accountingRepo: b.repo,
        permissions: b.owner,
        workspaceId: ws,
        actorId: actor,
      );
      expect(pro.value!.recognizedGoodsRevenueToman, BigInt.from(9500000));
      expect(pro.value!.recognizedWageRevenueToman, BigInt.from(1500000));
    },
  );

  test('two workspaces map 4500 independently', () async {
    final a = await boot(workspaceId: 'ws-a');
    final b = await boot(workspaceId: 'ws-b');
    addTearDown(a.db.closeAsync);
    addTearDown(b.db.closeAsync);
    for (final pair in [(a, 'ws-a', 'PA'), (b, 'ws-b', 'PB')]) {
      final piece = sealedPiece(pieceId: pair.$3, workspaceId: pair.$2);
      seedTx14a(
        db: pair.$1.db,
        owner: pair.$1.owner,
        piece: piece,
        workspaceId: pair.$2,
      );
      acquire(
        live: pair.$1.live,
        db: pair.$1.db,
        owner: pair.$1.owner,
        piece: piece,
        snapshotId: 'snap-buy-${pair.$3}',
        tradeId: 'BUY-${pair.$3}',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 2)),
        workspaceId: pair.$2,
      );
      sellAndDeliver(
        live: pair.$1.live,
        db: pair.$1.db,
        owner: pair.$1.owner,
        piece: piece,
        snapshotId: 'snap-sell-${pair.$3}',
        tradeId: 'SELL-${pair.$3}',
        amount: BigInt.from(11000000),
        at: day,
        workspaceId: pair.$2,
      );
      expect(
        accountNetCredit(pair.$1.repo.memoryStore, '4500'),
        BigInt.from(1500000),
      );
      expect(
        pair.$1.repo.memoryStore.accounts['acct-4500']!.workspaceId,
        pair.$2,
      );
    }
  });

  test('goods/wage swap with unchanged total freezes reconstruct', () async {
    final b = await boot();
    addTearDown(b.db.closeAsync);
    final piece = sealedPiece(pieceId: 'P1');
    seedTx14a(db: b.db, owner: b.owner, piece: piece);
    acquire(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-buy-P1',
      tradeId: 'BUY-P1',
      consideration: BigInt.from(12000000),
      at: day.subtract(const Duration(hours: 3)),
    );
    sellAndDeliver(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-sell-P1',
      tradeId: 'SELL-P1',
      amount: BigInt.from(11000000),
      at: day,
    );
    final journal = b.repo.memoryStore.journals.values.firstWhere(
      (j) => (j.memo ?? '').contains('tx14:1'),
    );
    for (final line in journal.lines) {
      if (line.accountId == 'acct-4100') {
        b.db.rawDatabase.execute(
          'UPDATE zar_acct_journal_lines SET credit_toman = ? WHERE line_id = ?',
          ['10000000', line.lineId],
        );
      }
      if (line.accountId == 'acct-4500') {
        b.db.rawDatabase.execute(
          'UPDATE zar_acct_journal_lines SET credit_toman = ? WHERE line_id = ?',
          ['1000000', line.lineId],
        );
      }
    }
    expect(() => b.repo.rehydrateFromSqlite(), throwsFormatException);
  });

  test('backup restore preserves TX-14 lineage identity', () async {
    final b = await boot();
    addTearDown(b.db.closeAsync);
    final piece = sealedPiece(pieceId: 'P1');
    seedTx14a(db: b.db, owner: b.owner, piece: piece);
    acquire(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-buy-P1',
      tradeId: 'BUY-P1',
      consideration: BigInt.from(12000000),
      at: day.subtract(const Duration(hours: 3)),
    );
    sellAndDeliver(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-sell-P1',
      tradeId: 'SELL-P1',
      amount: BigInt.from(11000000),
      at: day,
    );
    final backup = b.db.exportBackup(ws);
    final restoredDb = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(restoredDb.closeAsync);
    restoredDb.restoreBackup(backup, targetWorkspaceId: ws);
    final restored = ZarPersistentAccountingRepository(
      db: restoredDb,
      workspaceId: ws,
      enqueueOutbox: false,
    );
    restored.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    expect(
      accountNetCredit(restored.memoryStore, '4100'),
      BigInt.from(9500000),
    );
    expect(
      accountNetCredit(restored.memoryStore, '4500'),
      BigInt.from(1500000),
    );
    expect(
      restored.memoryStore.journals.values.any(
        (j) => (j.memo ?? '').contains('tx14:1'),
      ),
      isTrue,
    );
    expect(jsonEncode(backup['journals']), isNotEmpty);
  });

  Map<String, Object?> durableIdentity(ZarPersistentAccountingRepository repo) {
    final store = repo.memoryStore;
    return {
      'events': store.events.length,
      'journals': store.journals.length,
      'obligations': store.obligations.length,
      'movements': store.movements.length,
      'cash': cashOf(store).toString(),
      'goods': accountNetCredit(store, '4100').toString(),
      'wage': accountNetCredit(store, '4500').toString(),
      'accounts': store.accounts.keys.toList()..sort(),
    };
  }

  test('TX14-R1 missing 4500 fails closed without auto-create', () async {
    final b = await boot();
    addTearDown(b.db.closeAsync);
    final piece = sealedPiece(pieceId: 'P1');
    seedTx14a(db: b.db, owner: b.owner, piece: piece);
    acquire(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-buy-P1',
      tradeId: 'BUY-P1',
      consideration: BigInt.from(12000000),
      at: day.subtract(const Duration(hours: 3)),
    );
    b.repo.memoryStore.accounts.remove('acct-4500');
    b.db.rawDatabase.execute(
      'DELETE FROM zar_acct_accounts WHERE account_id = ?',
      ['acct-4500'],
    );
    b.repo.rehydrateFromSqlite();
    b.repo.bindManufacturedAuthSession(b.owner);
    final before = durableIdentity(b.repo);
    expect(b.repo.memoryStore.accounts.containsKey('acct-4500'), isFalse);
    expect(
      () => b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: piece.netAlloyGrams,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-MISS',
        idempotencyKey: 'sell-MISS',
        pricingSnapshotId: 'snap-sell-P1',
        catalogPiece: catMap(b.db, b.owner, piece.identity.key),
        pricingSnapshot: snapMap(b.db, b.owner, 'snap-sell-P1'),
      ),
      throwsFormatException,
    );
    expect(durableIdentity(b.repo), before);
    expect(
      b.db.rawDatabase.select(
        'SELECT account_id FROM zar_acct_accounts WHERE account_id = ?',
        ['acct-4500'],
      ),
      isEmpty,
    );
    expect(
      b.repo.memoryStore
          .costLayerForAsset(piece.identity.key)!
          .carryingCostToman,
      BigInt.from(12000000),
    );
  });

  test(
    'TX14-R2 conflicting snapshot id and two legitimate snapshots',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'P1');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      final original = b.db.loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: ws,
        snapshotId: 'snap-sell-P1',
        actorId: actor,
        trustedPermissions: b.owner,
      )!;
      expect(
        () => b.db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: zarBuildManufacturedPricingSnapshot(
            workspaceId: ws,
            snapshotId: 'snap-sell-P1',
            sealedPiece: piece,
            policyInput: ZarManufacturedPricingInput(
              identity: piece.identity,
              netAlloyGrams: '4.000',
              fineness: '750',
              referenceFineness: '750',
              referenceRateTomanPerGram: BigInt.from(2500000),
              labourMode: ZarManufacturedLabourMode.fixed,
              labourFixedToman: BigInt.from(1000000),
              markupMode: ZarManufacturedMarkupMode.fixed,
              markupFixedToman: BigInt.from(500000),
              discountToman: BigInt.from(500000),
              pricingPolicyVersion: 'pp-tx14',
            ),
            actorId: actor,
            capturedAt: day,
          ),
          actorId: actor,
          trustedPermissions: b.owner,
          boundWorkspaceId: ws,
        ),
        throwsFormatException,
      );
      final afterConflict = b.db.loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: ws,
        snapshotId: 'snap-sell-P1',
        actorId: actor,
        trustedPermissions: b.owner,
      )!;
      expect(afterConflict.contentFingerprint, original.contentFingerprint);
      expect(afterConflict.pricing.labourToman, BigInt.from(1500000));
      expect(afterConflict.pricing.discountToman, BigInt.from(1000000));

      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-P1-b',
        input: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(2500000),
          labourMode: ZarManufacturedLabourMode.fixed,
          labourFixedToman: BigInt.from(1000000),
          markupMode: ZarManufacturedMarkupMode.fixed,
          markupFixedToman: BigInt.from(500000),
          discountToman: BigInt.from(500000),
          pricingPolicyVersion: 'pp-tx14',
        ),
        insertCatalog: false,
      );
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-P1',
        tradeId: 'BUY-P1',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      sellAndDeliver(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-P1',
        tradeId: 'SELL-P1',
        amount: BigInt.from(11000000),
        at: day,
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-P1' &&
            o.direction == ZarObligationDirection.deliver,
      );
      expect(obl.pricingSnapshotId, 'snap-sell-P1');
      expect(
        accountNetCredit(b.repo.memoryStore, '4100'),
        BigInt.from(9500000),
      );
      expect(
        accountNetCredit(b.repo.memoryStore, '4500'),
        BigInt.from(1500000),
      );
    },
  );

  test(
    'TX14-R2 reconstruct freeze on stripped memo swap and wrong snapshot',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'P1');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-P1',
        tradeId: 'BUY-P1',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      sellAndDeliver(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-P1',
        tradeId: 'SELL-P1',
        amount: BigInt.from(11000000),
        at: day,
      );
      final journal = b.repo.memoryStore.journals.values.firstWhere(
        (j) => (j.memo ?? '').contains('tx14:1'),
      );
      b.db.rawDatabase.execute(
        'UPDATE zar_acct_journals SET memo = ? WHERE journal_id = ?',
        ['stripped', journal.journalId],
      );
      b.repo.rehydrateFromSqlite();
      expect(
        accountNetCredit(b.repo.memoryStore, '4100'),
        BigInt.from(9500000),
      );
      for (final line in journal.lines) {
        if (line.accountId == 'acct-4100') {
          b.db.rawDatabase.execute(
            'UPDATE zar_acct_journal_lines SET credit_toman = ? WHERE line_id = ?',
            ['10000000', line.lineId],
          );
        }
        if (line.accountId == 'acct-4500') {
          b.db.rawDatabase.execute(
            'UPDATE zar_acct_journal_lines SET credit_toman = ? WHERE line_id = ?',
            ['1000000', line.lineId],
          );
        }
      }
      expect(() => b.repo.rehydrateFromSqlite(), throwsFormatException);
    },
  );

  test(
    'TX14-R2 reconstruct freeze on wrong snapshot reference unchanged total',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'P1');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-P1',
        tradeId: 'BUY-P1',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      sellAndDeliver(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-P1',
        tradeId: 'SELL-P1',
        amount: BigInt.from(11000000),
        at: day,
      );
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-P1-later',
        input: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(2500000),
          labourMode: ZarManufacturedLabourMode.fixed,
          labourFixedToman: BigInt.from(1000000),
          markupMode: ZarManufacturedMarkupMode.fixed,
          markupFixedToman: BigInt.from(500000),
          discountToman: BigInt.from(500000),
          pricingPolicyVersion: 'pp-tx14',
        ),
        insertCatalog: false,
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-P1' &&
            o.direction == ZarObligationDirection.deliver,
      );
      final rows = b.db.rawDatabase.select(
        'SELECT payload_json FROM zar_acct_obligations WHERE obligation_id = ?',
        [obl.obligationId],
      );
      final payload = jsonDecode('${rows.first['payload_json']}') as Map;
      payload['pricingSnapshotId'] = 'snap-sell-P1-later';
      b.db.rawDatabase.execute(
        'UPDATE zar_acct_obligations SET payload_json = ? WHERE obligation_id = ?',
        [jsonEncode(payload), obl.obligationId],
      );
      expect(() => b.repo.rehydrateFromSqlite(), throwsFormatException);
    },
  );

  test(
    'TX14-R3 mixed workspace manufactured report ignores ordinary gold',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'P1');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-P1',
        tradeId: 'BUY-P1',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      sellAndDeliver(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-P1',
        tradeId: 'SELL-P1',
        amount: BigInt.from(11000000),
        at: day,
      );
      b.live.postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '20.000',
        carryingCostToman: BigInt.from(40000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'gold-open',
      );
      b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '4.000',
        amountToman: BigInt.from(4000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        tradeId: 'SELL-GOLD',
        idempotencyKey: 'sell-gold',
      );
      final goldObl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-GOLD' &&
            o.direction == ZarObligationDirection.deliver,
      );
      final goldDelivery = b.live.postDelivery(
        obligationId: goldObl.obligationId,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 4)),
        idempotencyKey: 'dlv-gold',
      );
      expect(
        accountNetCredit(b.repo.memoryStore, '4100'),
        BigInt.from(13500000),
      );
      final dash = ZarManufacturedReports.dashboard(store: b.repo.memoryStore);
      expect(dash.recognizedGoodsRevenueToman, BigInt.from(9500000));
      expect(dash.recognizedWageRevenueToman, BigInt.from(1500000));
      b.live.postSaleReturn(
        originalEventId: goldDelivery.event.eventId,
        personId: customer,
        quantity: '4.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 5)),
        reason: 'gold-return',
        assetIdentityKey: 'gold:750',
        idempotencyKey: 'sret-gold',
      );
      final afterReturn = ZarManufacturedReports.dashboard(
        store: b.repo.memoryStore,
      );
      expect(afterReturn.recognizedGoodsRevenueToman, BigInt.from(9500000));
      expect(afterReturn.recognizedWageRevenueToman, BigInt.from(1500000));
      final cutoff = ZarManufacturedReports.dashboard(
        store: b.repo.memoryStore,
        asOf: day.add(const Duration(minutes: 1)),
      );
      expect(cutoff.recognizedGoodsRevenueToman, BigInt.from(9500000));
      expect(cutoff.recognizedWageRevenueToman, BigInt.from(1500000));
      ZarAccountingFeatureFlags.professionalUiSurfacesEnabled = true;
      final queries = ZarFinancialQueries();
      final simple = queries.projectManufacturedDashboard(
        accountingRepo: b.repo,
        permissions: b.owner,
        workspaceId: ws,
        actorId: actor,
      );
      final professional = queries.projectManufacturedDashboard(
        accountingRepo: b.repo,
        permissions: b.owner,
        workspaceId: ws,
        actorId: actor,
      );
      expect(simple.value!.recognizedGoodsRevenueToman, BigInt.from(9500000));
      expect(
        professional.value!.recognizedWageRevenueToman,
        BigInt.from(1500000),
      );
      final denied = queries.projectManufacturedDashboard(
        accountingRepo: b.repo,
        permissions: ZarUserPermissionSnapshot.denied('restricted'),
        workspaceId: ws,
        actorId: 'restricted',
      );
      expect(denied.isUnavailable, isTrue);
    },
  );

  test('TX14-R2 backup restore rejects component-only corruption', () async {
    final b = await boot();
    addTearDown(b.db.closeAsync);
    final piece = sealedPiece(pieceId: 'P1');
    seedTx14a(db: b.db, owner: b.owner, piece: piece);
    acquire(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-buy-P1',
      tradeId: 'BUY-P1',
      consideration: BigInt.from(12000000),
      at: day.subtract(const Duration(hours: 3)),
    );
    sellAndDeliver(
      live: b.live,
      db: b.db,
      owner: b.owner,
      piece: piece,
      snapshotId: 'snap-sell-P1',
      tradeId: 'SELL-P1',
      amount: BigInt.from(11000000),
      at: day,
    );
    final backup = b.db.exportBackup(ws);
    final lines = (backup['lines'] as Map)['rows'] as List;
    for (final raw in lines) {
      final row = raw as Map;
      if (row['account_id'] == 'acct-4100' &&
          '${row['credit_toman']}' == '9500000') {
        row['credit_toman'] = '10000000';
      }
      if (row['account_id'] == 'acct-4500' &&
          '${row['credit_toman']}' == '1500000') {
        row['credit_toman'] = '1000000';
      }
    }
    final restoredDb = await ZarAccountingSqlite.openUnifiedMemory();
    addTearDown(restoredDb.closeAsync);
    expect(
      () => restoredDb.restoreBackup(backup, targetWorkspaceId: ws),
      throwsFormatException,
    );
    expect(
      restoredDb.rawDatabase.select('SELECT event_id FROM zar_acct_events'),
      isEmpty,
    );
  });

  test(
    'TX14-R2a wage downgrade with stripped memo freezes from booking',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'P1');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-P1',
        tradeId: 'BUY-P1',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      final deliveryId = sellAndDeliver(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-P1',
        tradeId: 'SELL-P1',
        amount: BigInt.from(11000000),
        at: day,
      );
      final payloadRows = b.db.rawDatabase.select(
        'SELECT payload_json FROM zar_acct_events WHERE event_id = ?',
        [deliveryId],
      );
      final payload = jsonDecode('${payloadRows.first['payload_json']}') as Map;
      expect(payload['tx14Booking'], isA<Map>());
      expect('${(payload['tx14Booking'] as Map)['goodsNetToman']}', '9500000');
      expect('${(payload['tx14Booking'] as Map)['labourToman']}', '1500000');
      b.db.rawDatabase.execute(
        '''UPDATE zar_acct_journal_lines SET credit_toman = ?
         WHERE account_id = ? AND credit_toman = ?''',
        ['11000000', 'acct-4100', '9500000'],
      );
      b.db.rawDatabase.execute(
        '''DELETE FROM zar_acct_journal_lines
         WHERE account_id = ? AND credit_toman = ?''',
        ['acct-4500', '1500000'],
      );
      b.db.rawDatabase.execute(
        "UPDATE zar_acct_journals SET memo = 'stripped' WHERE event_id = ?",
        [deliveryId],
      );
      expect(() => b.repo.rehydrateFromSqlite(), throwsFormatException);

      final backup = b.db.exportBackup(ws);
      final lines = (backup['lines'] as Map)['rows'] as List;
      expect(
        lines.any(
          (raw) =>
              (raw as Map)['account_id'] == 'acct-4100' &&
              '${raw['credit_toman']}' == '11000000',
        ),
        isTrue,
      );
      expect(
        lines.any((raw) => (raw as Map)['account_id'] == 'acct-4500'),
        isFalse,
      );
      final journals = (backup['journals'] as Map)['rows'] as List;
      for (final raw in journals) {
        final row = raw as Map;
        if ('${row['event_id']}' == deliveryId) row['memo'] = 'stripped';
      }
      final restoredDb = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(restoredDb.closeAsync);
      expect(
        () => restoredDb.restoreBackup(backup, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expect(
        restoredDb.rawDatabase.select('SELECT event_id FROM zar_acct_events'),
        isEmpty,
      );
    },
  );

  test(
    'TX14-R2a wage downgrade with stripped memo and missing booking freezes',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'PM');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-PM',
        tradeId: 'BUY-PM',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      final deliveryId = sellAndDeliver(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-PM',
        tradeId: 'SELL-PM',
        amount: BigInt.from(11000000),
        at: day,
      );
      b.db.rawDatabase.execute(
        '''UPDATE zar_acct_journal_lines SET credit_toman = ?
         WHERE account_id = ? AND credit_toman = ?''',
        ['11000000', 'acct-4100', '9500000'],
      );
      b.db.rawDatabase.execute(
        '''DELETE FROM zar_acct_journal_lines
         WHERE account_id = ? AND credit_toman = ?''',
        ['acct-4500', '1500000'],
      );
      b.db.rawDatabase.execute(
        "UPDATE zar_acct_journals SET memo = 'stripped' WHERE event_id = ?",
        [deliveryId],
      );
      final rows = b.db.rawDatabase.select(
        'SELECT payload_json FROM zar_acct_events WHERE event_id = ?',
        [deliveryId],
      );
      final payload = Map<String, Object?>.from(
        jsonDecode('${rows.first['payload_json']}') as Map,
      );
      payload.remove('tx14Booking');
      b.db.rawDatabase.execute(
        'UPDATE zar_acct_events SET payload_json = ? WHERE event_id = ?',
        [jsonEncode(payload), deliveryId],
      );
      expect(() => b.repo.rehydrateFromSqlite(), throwsFormatException);

      final backup = b.db.exportBackup(ws);
      final restoredDb = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(restoredDb.closeAsync);
      expect(
        () => restoredDb.restoreBackup(backup, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expect(
        restoredDb.rawDatabase.select('SELECT event_id FROM zar_acct_events'),
        isEmpty,
      );
    },
  );

  test(
    'TX14-R2a zero-wage booking survives stripped memo and missing booking freezes',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'P0');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-P0',
        input: purchaseInput(piece.identity),
      );
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-P0',
        input: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: '4.000',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(2500000),
          labourMode: ZarManufacturedLabourMode.none,
          markupMode: ZarManufacturedMarkupMode.fixed,
          markupFixedToman: BigInt.from(500000),
          discountToman: BigInt.from(1000000),
          pricingPolicyVersion: 'pp-tx14',
        ),
        insertCatalog: false,
      );
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-P0',
        tradeId: 'BUY-P0',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      final deliveryId = sellAndDeliver(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-P0',
        tradeId: 'SELL-P0',
        amount: BigInt.from(9500000),
        at: day,
      );
      expect(
        accountNetCredit(b.repo.memoryStore, '4100'),
        BigInt.from(9500000),
      );
      expect(accountNetCredit(b.repo.memoryStore, '4500'), BigInt.zero);
      b.db.rawDatabase.execute(
        "UPDATE zar_acct_journals SET memo = 'stripped' WHERE event_id = ?",
        [deliveryId],
      );
      b.repo.rehydrateFromSqlite();
      expect(
        accountNetCredit(b.repo.memoryStore, '4100'),
        BigInt.from(9500000),
      );
      final rows = b.db.rawDatabase.select(
        'SELECT payload_json FROM zar_acct_events WHERE event_id = ?',
        [deliveryId],
      );
      final payload = Map<String, Object?>.from(
        jsonDecode('${rows.first['payload_json']}') as Map,
      );
      payload.remove('tx14Booking');
      b.db.rawDatabase.execute(
        'UPDATE zar_acct_events SET payload_json = ? WHERE event_id = ?',
        [jsonEncode(payload), deliveryId],
      );
      expect(() => b.repo.rehydrateFromSqlite(), throwsFormatException);

      final backup = b.db.exportBackup(ws);
      final events = (backup['events'] as Map)['rows'] as List;
      for (final raw in events) {
        final row = raw as Map;
        if ('${row['event_id']}' != deliveryId) continue;
        final restoredPayload = jsonDecode('${row['payload_json']}') as Map;
        restoredPayload.remove('tx14Booking');
        row['payload_json'] = jsonEncode(restoredPayload);
      }
      final journals = (backup['journals'] as Map)['rows'] as List;
      for (final raw in journals) {
        final row = raw as Map;
        if ('${row['event_id']}' == deliveryId) row['memo'] = 'stripped';
      }
      final restoredDb = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(restoredDb.closeAsync);
      expect(
        () => restoredDb.restoreBackup(backup, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expect(
        restoredDb.rawDatabase.select('SELECT event_id FROM zar_acct_events'),
        isEmpty,
      );
    },
  );

  test(
    'TX14-R2a contradictory booking eventId or obligationId freezes',
    () async {
      Future<void> witness({required bool mutateEventId}) async {
        final b = await boot();
        addTearDown(b.db.closeAsync);
        final pieceId = mutateEventId ? 'PE' : 'PO';
        final piece = sealedPiece(pieceId: pieceId);
        seedTx14a(db: b.db, owner: b.owner, piece: piece);
        acquire(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: piece,
          snapshotId: 'snap-buy-$pieceId',
          tradeId: 'BUY-$pieceId',
          consideration: BigInt.from(12000000),
          at: day.subtract(const Duration(hours: 3)),
        );
        final deliveryId = sellAndDeliver(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: piece,
          snapshotId: 'snap-sell-$pieceId',
          tradeId: 'SELL-$pieceId',
          amount: BigInt.from(11000000),
          at: day,
        );
        final before = b.db.rawDatabase.select(
          'SELECT payload_json FROM zar_acct_events WHERE event_id = ?',
          [deliveryId],
        );
        final payload = Map<String, Object?>.from(
          jsonDecode('${before.first['payload_json']}') as Map,
        );
        final booking = Map<String, Object?>.from(
          payload['tx14Booking'] as Map,
        );
        if (mutateEventId) {
          booking['eventId'] = 'evt-tx14-contradictory';
        } else {
          booking['obligationId'] = 'tob-tx14-contradictory';
        }
        payload['tx14Booking'] = booking;
        b.db.rawDatabase.execute(
          'UPDATE zar_acct_events SET payload_json = ? WHERE event_id = ?',
          [jsonEncode(payload), deliveryId],
        );
        expect(() => b.repo.rehydrateFromSqlite(), throwsFormatException);
        final after = b.db.rawDatabase.select(
          'SELECT payload_json FROM zar_acct_events WHERE event_id = ?',
          [deliveryId],
        );
        final afterPayload =
            jsonDecode('${after.first['payload_json']}') as Map;
        expect(afterPayload['tx14Booking'], payload['tx14Booking']);

        final backup = b.db.exportBackup(ws);
        final restoredDb = await ZarAccountingSqlite.openUnifiedMemory();
        addTearDown(restoredDb.closeAsync);
        expect(
          () => restoredDb.restoreBackup(backup, targetWorkspaceId: ws),
          throwsFormatException,
        );
        expect(
          restoredDb.rawDatabase.select('SELECT event_id FROM zar_acct_events'),
          isEmpty,
        );
      }

      await witness(mutateEventId: true);
      await witness(mutateEventId: false);
    },
  );

  test(
    'TX14-R2a missing authority freezes known booking and B4 stays historical',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'P1');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-P1',
        tradeId: 'BUY-P1',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      sellAndDeliver(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-P1',
        tradeId: 'SELL-P1',
        amount: BigInt.from(11000000),
        at: day,
      );
      ZarAccountingFeatureFlags.manufacturedWageDiscountPostingEnabled = false;
      b.repo.rehydrateFromSqlite();
      expect(
        accountNetCredit(b.repo.memoryStore, '4100'),
        BigInt.from(9500000),
      );
      expect(
        accountNetCredit(b.repo.memoryStore, '4500'),
        BigInt.from(1500000),
      );
      b.repo.memoryStore.manufacturedPurchaseAuthority = null;
      b.repo.memoryStore.manufacturedAuthSession = null;
      expect(
        () => ZarManufacturedTx14Reconstruct.validate(b.repo.memoryStore),
        throwsFormatException,
      );
      expect(() => b.repo.rehydrateFromSqlite(), throwsFormatException);

      ZarAccountingFeatureFlags.resetToSafeDefaults();
      ZarAccountingFeatureFlags.enableManufacturedSaleReturnsForIsolatedTests();
      final b4 = await boot();
      addTearDown(b4.db.closeAsync);
      final piece4 = sealedPiece(pieceId: 'PB4');
      seedTx14a(db: b4.db, owner: b4.owner, piece: piece4);
      acquire(
        live: b4.live,
        db: b4.db,
        owner: b4.owner,
        piece: piece4,
        snapshotId: 'snap-buy-PB4',
        tradeId: 'BUY-PB4',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      final b4Delivery = sellAndDeliver(
        live: b4.live,
        db: b4.db,
        owner: b4.owner,
        piece: piece4,
        snapshotId: 'snap-sell-PB4',
        tradeId: 'SELL-PB4',
        amount: BigInt.from(11000000),
        at: day,
      );
      expect(
        accountNetCredit(b4.repo.memoryStore, '4100'),
        BigInt.from(11000000),
      );
      expect(accountNetCredit(b4.repo.memoryStore, '4500'), BigInt.zero);
      final b4Payload =
          jsonDecode(
                '${b4.db.rawDatabase.select('SELECT payload_json FROM zar_acct_events WHERE event_id = ?', [b4Delivery]).first['payload_json']}',
              )
              as Map;
      expect(b4Payload.containsKey('tx14Booking'), isFalse);
      b4.repo.rehydrateFromSqlite();
      expect(
        accountNetCredit(b4.repo.memoryStore, '4100'),
        BigInt.from(11000000),
      );
      final dash = ZarManufacturedReports.dashboard(store: b4.repo.memoryStore);
      expect(dash.recognizedGoodsRevenueToman, BigInt.from(11000000));
      expect(dash.recognizedWageRevenueToman, BigInt.zero);
    },
  );

  test(
    'TX14-R2b snapshot stays immutable after the feature gate is disabled',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'P1');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      final original = b.db.loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: ws,
        snapshotId: 'snap-sell-P1',
        actorId: actor,
        trustedPermissions: b.owner,
      )!;
      ZarAccountingFeatureFlags.manufacturedWageDiscountPostingEnabled = false;
      expect(
        () => b.db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: zarBuildManufacturedPricingSnapshot(
            workspaceId: ws,
            snapshotId: 'snap-sell-P1',
            sealedPiece: piece,
            policyInput: ZarManufacturedPricingInput(
              identity: piece.identity,
              netAlloyGrams: '4.000',
              fineness: '750',
              referenceFineness: '750',
              referenceRateTomanPerGram: BigInt.from(2500000),
              labourMode: ZarManufacturedLabourMode.fixed,
              labourFixedToman: BigInt.from(1000000),
              markupMode: ZarManufacturedMarkupMode.fixed,
              markupFixedToman: BigInt.from(500000),
              discountToman: BigInt.zero,
              pricingPolicyVersion: 'pp-tx14',
            ),
            actorId: actor,
            capturedAt: day,
          ),
          actorId: actor,
          trustedPermissions: b.owner,
          boundWorkspaceId: ws,
        ),
        throwsFormatException,
      );
      ZarAccountingFeatureFlags.manufacturedWageDiscountPostingEnabled = true;
      final after = b.db.loadAuthorizedManufacturedPricingSnapshot(
        boundWorkspaceId: ws,
        snapshotId: 'snap-sell-P1',
        actorId: actor,
        trustedPermissions: b.owner,
      )!;
      expect(after.contentFingerprint, original.contentFingerprint);
      expect(after.pricing.labourToman, BigInt.from(1500000));
      expect(after.pricing.discountToman, BigInt.from(1000000));
    },
  );

  test(
    'TX14-R2c stripped return memo reconstructs from structured lineage',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'P1');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-P1',
        tradeId: 'BUY-P1',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      final deliveryId = sellAndDeliver(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-P1',
        tradeId: 'SELL-P1',
        amount: BigInt.from(11000000),
        at: day,
      );
      b.live.postSaleReturn(
        originalEventId: deliveryId,
        personId: customer,
        quantity: piece.netAlloyGrams,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        reason: 'full-return',
        assetIdentityKey: piece.identity.key,
        idempotencyKey: 'sret-memo',
      );
      final returnEvent = b.repo.memoryStore.events.values.firstWhere(
        (e) => e.economicType == ZarSettlementEconomicType.saleReturn,
      );
      b.db.rawDatabase.execute(
        "UPDATE zar_acct_journals SET memo = 'stripped-return' WHERE event_id = ?",
        [returnEvent.eventId],
      );
      b.repo.rehydrateFromSqlite();
      final dash = ZarManufacturedReports.dashboard(store: b.repo.memoryStore);
      expect(dash.recognizedGoodsRevenueToman, BigInt.zero);
      expect(dash.recognizedWageRevenueToman, BigInt.zero);
      expect(
        roleNetDebit(b.repo.memoryStore, ZarAccountSystemRole.cogs),
        BigInt.zero,
      );

      final rows = b.db.rawDatabase.select(
        'SELECT payload_json FROM zar_acct_events WHERE event_id = ?',
        [returnEvent.eventId],
      );
      final payload = Map<String, Object?>.from(
        jsonDecode('${rows.first['payload_json']}') as Map,
      );
      payload.remove('originalEventId');
      b.db.rawDatabase.execute(
        'UPDATE zar_acct_events SET payload_json = ? WHERE event_id = ?',
        [jsonEncode(payload), returnEvent.eventId],
      );
      expect(() => b.repo.rehydrateFromSqlite(), throwsFormatException);

      final backup = b.db.exportBackup(ws);
      final events = (backup['events'] as Map)['rows'] as List;
      for (final raw in events) {
        final row = raw as Map;
        if ('${row['event_id']}' == returnEvent.eventId) {
          final p = Map<String, Object?>.from(
            jsonDecode('${row['payload_json']}') as Map,
          );
          p.remove('originalEventId');
          row['payload_json'] = jsonEncode(p);
        }
      }
      final restoredDb = await ZarAccountingSqlite.openUnifiedMemory();
      addTearDown(restoredDb.closeAsync);
      expect(
        () => restoredDb.restoreBackup(backup, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expect(
        restoredDb.rawDatabase.select('SELECT event_id FROM zar_acct_events'),
        isEmpty,
      );
    },
  );

  test(
    'TX14-R2a positive wage and zero goods remains a valid TX14 boundary',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'PZ');
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-PZ',
        input: purchaseInput(piece.identity),
      );
      sealAndSnap(
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-PZ',
        input: saleInput(piece.identity, discount: BigInt.from(10500000)),
        insertCatalog: false,
      );
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-PZ',
        tradeId: 'BUY-PZ',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      final deliveryId = sellAndDeliver(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-sell-PZ',
        tradeId: 'SELL-PZ',
        amount: BigInt.from(1500000),
        at: day,
      );
      expect(accountNetCredit(b.repo.memoryStore, '4100'), BigInt.zero);
      expect(
        accountNetCredit(b.repo.memoryStore, '4500'),
        BigInt.from(1500000),
      );
      final payload =
          jsonDecode(
                '${b.db.rawDatabase.select('SELECT payload_json FROM zar_acct_events WHERE event_id = ?', [deliveryId]).first['payload_json']}',
              )
              as Map;
      expect('${(payload['tx14Booking'] as Map)['goodsNetToman']}', '0');
      expect('${(payload['tx14Booking'] as Map)['labourToman']}', '1500000');
      expect(
        '${(payload['tx14Booking'] as Map)['agreedConsiderationToman']}',
        '1500000',
      );
      b.db.rawDatabase.execute(
        "UPDATE zar_acct_journals SET memo = 'stripped' WHERE event_id = ?",
        [deliveryId],
      );
      b.repo.rehydrateFromSqlite();
      expect(
        accountNetCredit(b.repo.memoryStore, '4500'),
        BigInt.from(1500000),
      );
      final dash = ZarManufacturedReports.dashboard(store: b.repo.memoryStore);
      expect(dash.recognizedGoodsRevenueToman, BigInt.zero);
      expect(dash.recognizedWageRevenueToman, BigInt.from(1500000));
    },
  );

  test(
    'TX14-R2a-final-c marked delivery after disable fails closed then re-enables',
    () async {
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'PGA');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-PGA',
        tradeId: 'BUY-PGA',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: piece.netAlloyGrams,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-PGA',
        idempotencyKey: 'sell-PGA',
        pricingSnapshotId: 'snap-sell-PGA',
        catalogPiece: catMap(b.db, b.owner, piece.identity.key),
        pricingSnapshot: snapMap(b.db, b.owner, 'snap-sell-PGA'),
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-PGA' &&
            o.direction == ZarObligationDirection.deliver &&
            o.assetIdentity.isManufacturedPiece,
      );
      expect(obl.tx14Version, ZarManufacturedTx14Booking.version);
      final beforeDisable = jsonEncode(b.db.exportBackup(ws));
      ZarAccountingFeatureFlags.manufacturedWageDiscountPostingEnabled = false;
      expect(
        () => b.live.postDelivery(
          obligationId: obl.obligationId,
          quantity: piece.netAlloyGrams,
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'dlv-sell-PGA',
        ),
        throwsFormatException,
      );
      expect(jsonEncode(b.db.exportBackup(ws)), beforeDisable);
      expect(accountNetCredit(b.repo.memoryStore, '4100'), BigInt.zero);
      expect(accountNetCredit(b.repo.memoryStore, '4500'), BigInt.zero);
      expect(
        b.repo.memoryStore
            .costLayerForAsset(piece.identity.key)!
            .carryingCostToman,
        BigInt.from(12000000),
      );

      ZarAccountingFeatureFlags.manufacturedWageDiscountPostingEnabled = true;
      final deliveryId = b.live
          .postDelivery(
            obligationId: obl.obligationId,
            quantity: piece.netAlloyGrams,
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 1)),
            idempotencyKey: 'dlv-sell-PGA',
          )
          .event
          .eventId;
      expect(
        accountNetCredit(b.repo.memoryStore, '4100'),
        BigInt.from(9500000),
      );
      expect(
        accountNetCredit(b.repo.memoryStore, '4500'),
        BigInt.from(1500000),
      );
      final afterDelivery = jsonEncode(b.db.exportBackup(ws));
      final replay = b.live.postDelivery(
        obligationId: obl.obligationId,
        quantity: piece.netAlloyGrams,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'dlv-sell-PGA',
      );
      expect(replay.replayed, isTrue);
      expect(replay.event.eventId, deliveryId);
      expect(jsonEncode(b.db.exportBackup(ws)), afterDelivery);
    },
  );

  test(
    'TX14-R2a-final-c unmarked B4 agreement then enable fails closed',
    () async {
      ZarAccountingFeatureFlags.manufacturedWageDiscountPostingEnabled = false;
      final b = await boot();
      addTearDown(b.db.closeAsync);
      final piece = sealedPiece(pieceId: 'PGB');
      seedTx14a(db: b.db, owner: b.owner, piece: piece);
      acquire(
        live: b.live,
        db: b.db,
        owner: b.owner,
        piece: piece,
        snapshotId: 'snap-buy-PGB',
        tradeId: 'BUY-PGB',
        consideration: BigInt.from(12000000),
        at: day.subtract(const Duration(hours: 3)),
      );
      b.live.postTradeAgreement(
        personId: customer,
        side: 'sell',
        asset: piece.identity,
        quantity: piece.netAlloyGrams,
        amountToman: BigInt.from(11000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 'SELL-PGB',
        idempotencyKey: 'sell-PGB',
        pricingSnapshotId: 'snap-sell-PGB',
        catalogPiece: catMap(b.db, b.owner, piece.identity.key),
        pricingSnapshot: snapMap(b.db, b.owner, 'snap-sell-PGB'),
      );
      final obl = b.repo.memoryStore.obligations.values.firstWhere(
        (o) =>
            o.linkedTradeId == 'SELL-PGB' &&
            o.direction == ZarObligationDirection.deliver &&
            o.assetIdentity.isManufacturedPiece,
      );
      expect((obl.tx14Version ?? '').trim(), isEmpty);
      final beforeEnable = jsonEncode(b.db.exportBackup(ws));
      ZarAccountingFeatureFlags.manufacturedWageDiscountPostingEnabled = true;
      expect(
        () => b.live.postDelivery(
          obligationId: obl.obligationId,
          quantity: piece.netAlloyGrams,
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'dlv-sell-PGB',
        ),
        throwsFormatException,
      );
      expect(jsonEncode(b.db.exportBackup(ws)), beforeEnable);

      ZarAccountingFeatureFlags.manufacturedWageDiscountPostingEnabled = false;
      b.live.postDelivery(
        obligationId: obl.obligationId,
        quantity: piece.netAlloyGrams,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'dlv-sell-PGB',
      );
      expect(
        accountNetCredit(b.repo.memoryStore, '4100'),
        BigInt.from(11000000),
      );
      expect(accountNetCredit(b.repo.memoryStore, '4500'), BigInt.zero);
      b.repo.rehydrateFromSqlite();
      expect(
        accountNetCredit(b.repo.memoryStore, '4100'),
        BigInt.from(11000000),
      );
    },
  );

  test(
    'TX14-R2a-final-c marked lineage with missing booking and snapshot or authority freezes',
    () async {
      Future<void> witness({
        required String pieceId,
        required void Function(
          ({
            ZarAccountingSqlite db,
            ZarPersistentAccountingRepository repo,
            ZarCanonicalLiveWriter live,
            ZarUserPermissionSnapshot owner,
          })
          b,
          String deliveryId,
        )
        mutate,
        bool restore = true,
        bool clearSession = false,
      }) async {
        final b = await boot();
        addTearDown(b.db.closeAsync);
        final piece = sealedPiece(pieceId: pieceId);
        seedTx14a(db: b.db, owner: b.owner, piece: piece);
        acquire(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: piece,
          snapshotId: 'snap-buy-$pieceId',
          tradeId: 'BUY-$pieceId',
          consideration: BigInt.from(12000000),
          at: day.subtract(const Duration(hours: 3)),
        );
        final deliveryId = sellAndDeliver(
          live: b.live,
          db: b.db,
          owner: b.owner,
          piece: piece,
          snapshotId: 'snap-sell-$pieceId',
          tradeId: 'SELL-$pieceId',
          amount: BigInt.from(11000000),
          at: day,
        );
        b.db.rawDatabase.execute(
          "UPDATE zar_acct_journals SET memo = 'stripped' WHERE event_id = ?",
          [deliveryId],
        );
        final rows = b.db.rawDatabase.select(
          'SELECT payload_json FROM zar_acct_events WHERE event_id = ?',
          [deliveryId],
        );
        final payload = Map<String, Object?>.from(
          jsonDecode('${rows.first['payload_json']}') as Map,
        );
        payload.remove('tx14Booking');
        b.db.rawDatabase.execute(
          'UPDATE zar_acct_events SET payload_json = ? WHERE event_id = ?',
          [jsonEncode(payload), deliveryId],
        );
        mutate(b, deliveryId);
        if (clearSession) {
          b.repo.memoryStore.manufacturedPurchaseAuthority = null;
          b.repo.memoryStore.manufacturedAuthSession = null;
          expect(
            () => ZarManufacturedTx14Reconstruct.validate(b.repo.memoryStore),
            throwsFormatException,
          );
        }
        expect(() => b.repo.rehydrateFromSqlite(), throwsFormatException);
        if (!restore) return;
        final backup = b.db.exportBackup(ws);
        final restoredDb = await ZarAccountingSqlite.openUnifiedMemory();
        addTearDown(restoredDb.closeAsync);
        expect(
          () => restoredDb.restoreBackup(backup, targetWorkspaceId: ws),
          throwsFormatException,
        );
        expect(
          restoredDb.rawDatabase.select('SELECT event_id FROM zar_acct_events'),
          isEmpty,
        );
      }

      await witness(
        pieceId: 'PGC',
        mutate: (b, _) {
          b.db.rawDatabase.execute(
            'DELETE FROM zar_acct_mgold_pricing_snapshots WHERE snapshot_id = ?',
            ['snap-sell-PGC'],
          );
        },
      );
      await witness(
        pieceId: 'PGD',
        mutate: (b, _) {
          final oblRows = b.db.rawDatabase.select(
            "SELECT obligation_id, payload_json FROM zar_acct_obligations WHERE remaining_quantity = '0'",
          );
          var mutated = false;
          for (final row in oblRows) {
            final payload = Map<String, Object?>.from(
              jsonDecode('${row['payload_json']}') as Map,
            );
            if ('${payload['tx14Version'] ?? ''}' !=
                ZarManufacturedTx14Booking.version) {
              continue;
            }
            payload['pricingSnapshotId'] = 'snap-tx14-mismatch';
            b.db.rawDatabase.execute(
              'UPDATE zar_acct_obligations SET payload_json = ? WHERE obligation_id = ?',
              [jsonEncode(payload), row['obligation_id']],
            );
            mutated = true;
          }
          expect(mutated, isTrue);
        },
      );
      await witness(
        pieceId: 'PGE',
        mutate: (_, _) {},
        restore: true,
        clearSession: true,
      );
    },
  );
}
