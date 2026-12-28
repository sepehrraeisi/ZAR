import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/features/inventory/zar_observational_stocktake_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

/// Independent TX-15 capture-only oracles. Expected values are not derived
/// from the implementation under test.
void main() {
  const ws = 'W1';
  const actor = 'owner-tx15';
  const cash = 'vitrine-1';
  final openingAt = DateTime.utc(2026, 12, 28, 8);
  final cutoff = DateTime.utc(2026, 12, 28, 10);
  final later = DateTime.utc(2026, 12, 28, 11);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableStocktakeCaptureForIsolatedTests();
  });
  tearDown(ZarAccountingFeatureFlags.resetToSafeDefaults);

  ZarUserPermissionSnapshot owner() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  ZarUserPermissionSnapshot member() => ZarUserPermissionSnapshot.fromMembership(
    userId: 'member-tx15',
    workspaceId: ws,
    expectedWorkspaceId: ws,
    role: 'member',
    isActiveMember: true,
  );

  Future<
    ({
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter writer,
      ZarFinancialCommands cmds,
    })
  >
  boot() async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: const [cash, 'vitrine-2'], actorId: actor);
    return (
      db: db,
      repo: repo,
      writer: ZarCanonicalLiveWriter(repo),
      cmds: ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo)),
    );
  }

  Map<String, Object?> financialIdentity(ZarAccountingSqlite db) {
    final backup = db.exportBackup(ws);
    return {
      for (final key in [
        'events',
        'journals',
        'lines',
        'movements',
        'obligations',
        'fulfilments',
        'receipts',
        'costBasis',
        'accounts',
      ])
        key: backup[key],
    };
  }

  Future<void> seedOpening(
    ZarCanonicalLiveWriter writer,
  ) async {
    writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: openingAt,
      idempotencyKey: 'tx15-cash',
    );
    writer.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '75.000',
      carryingCostToman: BigInt.from(1500000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: openingAt.add(const Duration(minutes: 1)),
      idempotencyKey: 'tx15-open-750',
    );
  }

  ZarStocktakeCaptureRequest request({
    String observed = '74.500',
    String? book,
    String? difference,
    String key = 'tx15-a',
    String cashboxId = cash,
    String asset = 'gold:750',
    String unit = 'gram',
    ZarOwnershipKind ownership = ZarOwnershipKind.owned,
    DateTime? cutoffAt,
    String reason = 'شمارش ویترین',
    String actorId = actor,
  }) {
    return ZarStocktakeCaptureRequest(
      workspaceId: ws,
      cashboxId: cashboxId,
      assetIdentityKey: asset,
      unit: unit,
      ownership: ownership,
      cutoffAt: cutoffAt ?? cutoff,
      observedQuantity: observed,
      reason: reason,
      actorId: actorId,
      idempotencyKey: key,
      claimedBookQuantity: book,
      claimedDifference: difference,
      recordedAt: cutoff.add(const Duration(minutes: 5)),
    );
  }

  test('TX15-A capture-only stocktake leaves financial identity unchanged', () async {
    final h = await boot();
    await seedOpening(h.writer);
    final before = jsonEncode(financialIdentity(h.db));
    final eventsBefore = h.repo.memoryStore.events.length;
    final journalsBefore = h.repo.memoryStore.journals.length;
    final movementsBefore = h.repo.memoryStore.movements.length;
    final recorded = await h.repo.recordStocktakeCapture(
      request: request(book: '75.000', difference: '-0.500'),
      permissions: owner(),
      knownCashboxIds: {cash, 'vitrine-2'},
    );
    expect(ZarExactDecimal.parse(recorded.bookQuantity).toString(), '75');
    expect(ZarExactDecimal.parse(recorded.observedQuantity).toString(), '74.5');
    expect(ZarExactDecimal.parseSigned(recorded.difference).toString(), '-0.5');
    expect(recorded.reason, 'شمارش ویترین');
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.gold(fineness: '750'),
        ownershipFilter: ZarOwnershipKind.owned,
        asOf: cutoff,
      ),
      '75',
    );
    expect(
      h.repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
      BigInt.from(1500000000),
    );
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('TOMAN'),
      ),
      '100000000',
    );
    expect(h.repo.memoryStore.events.length, eventsBefore);
    expect(h.repo.memoryStore.journals.length, journalsBefore);
    expect(h.repo.memoryStore.movements.length, movementsBefore);
    expect(jsonEncode(financialIdentity(h.db)), before);
    final replay = await h.repo.recordStocktakeCapture(
      request: request(book: '75.000', difference: '-0.500'),
      permissions: owner(),
      knownCashboxIds: {cash, 'vitrine-2'},
    );
    expect(replay.observationId, recorded.observationId);
    expect(h.repo.listStocktakeObservations(), hasLength(1));
    expect(jsonEncode(financialIdentity(h.db)), before);
    h.db.close();
  });

  test('TX15-A2 later sale keeps historical observation', () async {
    final h = await boot();
    await seedOpening(h.writer);
    await h.repo.recordStocktakeCapture(
      request: request(),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    final sell = h.writer.postTradeAgreement(
      personId: 'cust-tx15',
      side: 'sell',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '1.000',
      amountToman: BigInt.from(25000000),
      actorId: actor,
      effectiveAt: later,
      tradeId: 'tx15-a2-sale',
      idempotencyKey: 'tx15-a2-sale',
    );
    final goldLeg = sell.obligationsCreated.firstWhere(
      (o) => o.assetIdentity.key == 'gold:750',
    );
    h.writer.postDelivery(
      obligationId: goldLeg.obligationId,
      quantity: '1.000',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: later.add(const Duration(minutes: 1)),
      idempotencyKey: 'tx15-a2-dlv',
    );
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.gold(fineness: '750'),
        ownershipFilter: ZarOwnershipKind.owned,
      ),
      '74',
    );
    expect(
      h.repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
      BigInt.from(1480000000),
    );
    final historical = h.repo.listStocktakeObservations().single;
    expect(historical.cutoffAt, cutoff);
    expect(historical.bookQuantity, '75');
    expect(historical.observedQuantity, '74.5');
    expect(historical.difference, '-0.5');
    final backup = h.db.exportBackup(ws);
    h.db.restoreBackup(backup, targetWorkspaceId: ws);
    h.repo.rehydrateFromSqlite();
    final restored = h.repo.listStocktakeObservations().single;
    expect(restored.bookQuantity, '75');
    expect(restored.observedQuantity, '74.5');
    expect(restored.difference, '-0.5');
    expect(restored.cashboxId, cash);
    h.db.close();
  });

  test('positive, zero, and negative discrepancies remain observations', () async {
    final h = await boot();
    await seedOpening(h.writer);
    final before = jsonEncode(financialIdentity(h.db));
    await h.repo.recordStocktakeCapture(
      request: request(observed: '75.500', key: 'tx15-pos'),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    await h.repo.recordStocktakeCapture(
      request: request(observed: '75.000', key: 'tx15-zero'),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    await h.repo.recordStocktakeCapture(
      request: request(observed: '74.500', key: 'tx15-neg'),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    final byKey = {
      for (final row in h.repo.listStocktakeObservations())
        row.idempotencyKey: ZarExactDecimal.parseSigned(row.difference).toString(),
    };
    expect(byKey['tx15-pos'], '0.5');
    expect(byKey['tx15-zero'], '0');
    expect(byKey['tx15-neg'], '-0.5');
    expect(jsonEncode(financialIdentity(h.db)), before);
    h.db.close();
  });

  test('mandatory negatives fail closed without rewriting inventory', () async {
    final h = await boot();
    await seedOpening(h.writer);
    final before = jsonEncode(financialIdentity(h.db));
    Future<void> reject(ZarStocktakeCaptureRequest req, {ZarUserPermissionSnapshot? perms}) {
      return expectLater(
        h.repo.recordStocktakeCapture(
          request: req,
          permissions: perms ?? owner(),
          knownCashboxIds: {cash, 'vitrine-2'},
        ),
        throwsA(isA<FormatException>()),
      );
    }

    await reject(
      ZarStocktakeCaptureRequest(
        workspaceId: ws,
        cashboxId: cash,
        assetIdentityKey: 'gold:750',
        unit: 'gram',
        ownership: ZarOwnershipKind.owned,
        cutoffAt: null,
        observedQuantity: '74.500',
        reason: 'شمارش ویترین',
        actorId: actor,
        idempotencyKey: 'missing-cutoff',
      ),
    );
    await reject(request(reason: '', key: 'missing-reason'));
    await reject(request(cashboxId: 'foreign-till', key: 'foreign-loc'));
    await reject(request(unit: 'piece', key: 'wrong-unit'));
    await reject(request(asset: 'gold:bad', key: 'bad-asset'));
    await reject(request(asset: 'currency:USD', unit: 'USD', key: 'fx'));
    await reject(request(key: 'member'), perms: member());
    await reject(request(book: '74.500', key: 'forged-book'));
    await reject(request(difference: '0.500', key: 'forged-diff'));
    await reject(request(observed: '-1', key: 'neg-obs'));
    expect(
      () => h.repo.rejectDirectInventoryOverwrite(),
      throwsFormatException,
    );
    expect(
      () => h.repo.rejectStocktakeShortageOrSurplusPosting(),
      throwsFormatException,
    );
    expect(
      () => h.repo.rejectStocktakeProcessLossPosting(),
      throwsFormatException,
    );
    expect(jsonEncode(financialIdentity(h.db)), before);
    expect(h.repo.listStocktakeObservations(), isEmpty);
    h.db.close();
  });

  test('native identities stay distinct and indivisible pieces reject fractions', () async {
    final h = await boot();
    await seedOpening(h.writer);
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.silver(fineness: '925'),
      quantity: '20.000',
      carryingCostToman: BigInt.from(40000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: openingAt.add(const Duration(minutes: 3)),
      idempotencyKey: 'tx15-open-silver',
    );
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.coin('emami'),
      quantity: '3',
      carryingCostToman: BigInt.from(150000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: openingAt.add(const Duration(minutes: 4)),
      idempotencyKey: 'tx15-open-coin',
    );
    final before = jsonEncode(financialIdentity(h.db));
    final silver = await h.repo.recordStocktakeCapture(
      request: request(
        asset: 'silver:925',
        observed: '19.500',
        key: 'tx15-silver',
      ),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    expect(silver.assetIdentityKey, 'silver:925');
    expect(silver.unit, 'gram');
    expect(ZarExactDecimal.parse(silver.bookQuantity).toString(), '20');
    expect(ZarExactDecimal.parseSigned(silver.difference).toString(), '-0.5');
    final coin = await h.repo.recordStocktakeCapture(
      request: request(
        asset: 'coin:emami',
        unit: 'piece',
        observed: '3',
        key: 'tx15-coin',
      ),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    expect(coin.unit, 'piece');
    expect(ZarExactDecimal.parse(coin.bookQuantity).toString(), '3');
    expect(ZarExactDecimal.parseSigned(coin.difference).toString(), '0');
    await expectLater(
      h.repo.recordStocktakeCapture(
        request: request(
          asset: 'coin:emami',
          unit: 'piece',
          observed: '1.5',
          key: 'tx15-coin-frac',
        ),
        permissions: owner(),
        knownCashboxIds: {cash},
      ),
      throwsFormatException,
    );
    final jewelry = await h.repo.recordStocktakeCapture(
      request: request(
        asset: 'jewelry:piece:ring1',
        unit: 'piece',
        observed: '0',
        key: 'tx15-jwl',
      ),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    expect(jewelry.assetIdentityKey, 'jewelry:piece:ring1');
    expect(ZarExactDecimal.parse(jewelry.bookQuantity).toString(), '0');
    expect(ZarExactDecimal.parseSigned(jewelry.difference).toString(), '0');
    await expectLater(
      h.repo.recordStocktakeCapture(
        request: request(
          asset: 'jewelry:piece:ring1',
          unit: 'piece',
          observed: '2',
          key: 'tx15-jwl-two',
        ),
        permissions: owner(),
        knownCashboxIds: {cash},
      ),
      throwsFormatException,
    );
    await expectLater(
      h.repo.recordStocktakeCapture(
        request: request(asset: 'mgold:sku:wac1', key: 'tx15-sku'),
        permissions: owner(),
        knownCashboxIds: {cash},
      ),
      throwsFormatException,
    );
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.gold(fineness: '750'),
      ),
      '75',
    );
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.silver(fineness: '925'),
      ),
      '20',
    );
    expect(jsonEncode(financialIdentity(h.db)), before);
    h.db.close();
  });

  test('same-key conflicting replay does not overwrite original observation', () async {
    final h = await boot();
    await seedOpening(h.writer);
    await h.repo.recordStocktakeCapture(
      request: request(),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    await expectLater(
      h.repo.recordStocktakeCapture(
        request: request(observed: '70.000'),
        permissions: owner(),
        knownCashboxIds: {cash},
      ),
      throwsFormatException,
    );
    expect(
      ZarExactDecimal.parse(
        h.repo.listStocktakeObservations().single.observedQuantity,
      ).toString(),
      '74.5',
    );
    h.db.close();
  });

  test('location and ownership isolation use location book basis', () async {
    final h = await boot();
    await seedOpening(h.writer);
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '10.000',
      carryingCostToman: BigInt.from(200000000),
      cashboxId: 'vitrine-2',
      actorId: actor,
      effectiveAt: openingAt.add(const Duration(minutes: 2)),
      idempotencyKey: 'tx15-open-v2',
    );
    final counted = await h.repo.recordStocktakeCapture(
      request: request(),
      permissions: owner(),
      knownCashboxIds: {cash, 'vitrine-2'},
    );
    expect(ZarExactDecimal.parse(counted.bookQuantity).toString(), '75');
    expect(counted.cashboxId, cash);
    final custody = await h.repo.recordStocktakeCapture(
      request: request(
        ownership: ZarOwnershipKind.consignment,
        observed: '10.000',
        key: 'custody-basis',
      ),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    expect(ZarExactDecimal.parse(custody.bookQuantity).toString(), '0');
    expect(custody.ownership, ZarOwnershipKind.consignment);
    await expectLater(
      h.repo.recordStocktakeCapture(
        request: request(
          book: '85.000',
          key: 'custody-presented-as-owned',
        ),
        permissions: owner(),
        knownCashboxIds: {cash},
      ),
      throwsFormatException,
    );
    h.db.close();
  });

  test('person financial state stays unchanged by a location count', () async {
    final h = await boot();
    await seedOpening(h.writer);
    h.writer.postTradeAgreement(
      personId: 'cust-tx15',
      side: 'sell',
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '1.000',
      amountToman: BigInt.from(25000000),
      actorId: actor,
      effectiveAt: openingAt.add(const Duration(hours: 1)),
      tradeId: 'tx15-person',
      idempotencyKey: 'tx15-person',
    );
    final before = const ZarCanonicalCustomerBalance().project(
      store: h.repo.memoryStore,
      personId: 'cust-tx15',
    );
    await h.repo.recordStocktakeCapture(
      request: request(),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    final after = const ZarCanonicalCustomerBalance().project(
      store: h.repo.memoryStore,
      personId: 'cust-tx15',
    );
    expect(
      after.receivableAssetBuckets.length,
      before.receivableAssetBuckets.length,
    );
    expect(
      after.payableAssetBuckets.length,
      before.payableAssetBuckets.length,
    );
    expect(after.obligations.length, before.obligations.length);
    h.db.close();
  });

  test('corrupted observation difference cannot restore as authority', () async {
    final h = await boot();
    await seedOpening(h.writer);
    await h.repo.recordStocktakeCapture(
      request: request(),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    final backup = h.db.exportBackup(ws);
    final rows = ((backup['stocktakeObservations'] as Map)['rows'] as List);
    final row = Map<String, Object?>.from(rows.first as Map);
    row['difference'] = '9.999';
    (backup['stocktakeObservations'] as Map)['rows'] = [row];
    final before = jsonEncode(financialIdentity(h.db));
    expect(
      () => h.db.restoreBackup(backup, targetWorkspaceId: ws),
      throwsFormatException,
    );
    expect(jsonEncode(financialIdentity(h.db)), before);
    expect(
      ZarExactDecimal.parseSigned(
        h.repo.listStocktakeObservations().single.difference,
      ).toString(),
      '-0.5',
    );
    h.db.close();
  });

  test('TX15-B/C preservation witnesses remain non-posting display and lab W2', () {
    expect(
      ZarExactMoneyAndMetal.pureGoldGrams(weightGrams: '100', fineness: '740'),
      '74',
    );
    expect(
      ZarExactMoneyAndMetal.equivalentFinenessGrams(
        weightGrams: '100',
        sourceFineness: '740',
        targetFineness: '750',
      ),
      '98.666666666667',
    );
  });

  testWidgets('product path sheet shows book, observed, and non-posting copy', (
    tester,
  ) async {
    final h = await boot();
    await seedOpening(h.writer);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => ZarObservationalStocktakeSheet(
                    repo: h.repo,
                    permissions: owner(),
                    actorId: actor,
                    cashboxId: cash,
                    assetIdentityKey: 'gold:750',
                    unit: 'gram',
                    ownership: ZarOwnershipKind.owned,
                    cutoffAt: cutoff,
                    knownCashboxIds: {cash},
                  ),
                );
              },
              child: const Text('open-stocktake'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open-stocktake'));
    await tester.pumpAndSettle();
    expect(find.text('انبارگردانی مشاهده‌ای'), findsOneWidget);
    expect(find.text('موجودی دفتری: 75'), findsOneWidget);
    expect(find.text('مقدار شمارش‌شده'), findsOneWidget);
    expect(
      find.text('ثبت شمارش موجودی حسابداری را اصلاح نمی‌کند.'),
      findsOneWidget,
    );
    expect(find.text('ثبت کسری'), findsNothing);
    expect(find.text('ثبت مازاد'), findsNothing);
    expect(find.text('اصلاح مانده'), findsNothing);
    expect(find.text('ثبت زیان ذوب'), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('tx15-observed-quantity')),
      '74.500',
    );
    await tester.tap(find.byKey(const ValueKey('tx15-record-observation')));
    await tester.pumpAndSettle();
    expect(h.repo.listStocktakeObservations(), hasLength(1));
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.gold(fineness: '750'),
      ),
      '75',
    );
    h.db.close();
  });
}
