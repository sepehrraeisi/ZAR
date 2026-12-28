import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/application/accounting/zar_jewelry_quick_add_submission.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/application/zar_phase_a2_store.dart';
import 'package:flutter_app/data/zar_domain_repository.dart';
import 'package:flutter_app/features/inventory/cashbox_screen.dart';
import 'package:flutter_app/features/inventory/zar_observational_stocktake_sheet.dart';
import 'package:flutter_app/features/reports/financial_reports_hub_screen.dart';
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

  ZarUserPermissionSnapshot member() =>
      ZarUserPermissionSnapshot.fromMembership(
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

  Future<void> seedOpening(ZarCanonicalLiveWriter writer) async {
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

  test(
    'TX15-A capture-only stocktake leaves financial identity unchanged',
    () async {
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
      expect(
        ZarExactDecimal.parse(recorded.observedQuantity).toString(),
        '74.5',
      );
      expect(
        ZarExactDecimal.parseSigned(recorded.difference).toString(),
        '-0.5',
      );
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
    },
  );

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

  test(
    'positive, zero, and negative discrepancies remain observations',
    () async {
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
          row.idempotencyKey: ZarExactDecimal.parseSigned(
            row.difference,
          ).toString(),
      };
      expect(byKey['tx15-pos'], '0.5');
      expect(byKey['tx15-zero'], '0');
      expect(byKey['tx15-neg'], '-0.5');
      expect(jsonEncode(financialIdentity(h.db)), before);
      h.db.close();
    },
  );

  test('mandatory negatives fail closed without rewriting inventory', () async {
    final h = await boot();
    await seedOpening(h.writer);
    final before = jsonEncode(financialIdentity(h.db));
    Future<void> reject(
      ZarStocktakeCaptureRequest req, {
      ZarUserPermissionSnapshot? perms,
    }) {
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

  test(
    'native identities stay distinct and indivisible pieces reject fractions',
    () async {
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
    },
  );

  test(
    'same-key conflicting replay does not overwrite original observation',
    () async {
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
    },
  );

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
        request: request(book: '85.000', key: 'custody-presented-as-owned'),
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
    expect(after.payableAssetBuckets.length, before.payableAssetBuckets.length);
    expect(after.obligations.length, before.obligations.length);
    h.db.close();
  });

  test(
    'corrupted observation difference cannot restore as authority',
    () async {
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
    },
  );

  test(
    'TX15-B/C preservation witnesses remain non-posting display and lab W2',
    () {
      expect(
        ZarExactMoneyAndMetal.pureGoldGrams(
          weightGrams: '100',
          fineness: '740',
        ),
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
    },
  );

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
    expect(find.text('gold:750'), findsWidgets);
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

  test(
    'R1 complete movement basis includes rows beyond the old 5000 cap',
    () async {
      final h = await boot();
      await seedOpening(h.writer);
      final seqRow = h.db.rawDatabase.select(
        'SELECT COALESCE(MAX(posting_seq), 0) AS m FROM zar_acct_events WHERE workspace_id = ?',
        [ws],
      );
      var seq = (seqRow.first['m'] as int);
      h.db.rawDatabase.execute('BEGIN IMMEDIATE');
      for (var i = 0; i < 4999; i++) {
        seq += 1;
        final eventId = 'tx15-unrel-evt-$i';
        final at = openingAt
            .add(Duration(minutes: 2, milliseconds: i))
            .toIso8601String();
        h.db.rawDatabase.execute(
          '''INSERT INTO zar_acct_events(
          event_id, workspace_id, idempotency_key, payload_fingerprint,
          economic_type, effective_at, created_at, actor_id, payload_json, sync_status,
          posting_seq
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?)''',
          [
            eventId,
            ws,
            'tx15-unrel-$i',
            'fp-tx15-unrel-$i-xxxxxxxx',
            'openingInventory',
            at,
            at,
            actor,
            '{}',
            'acknowledged',
            seq,
          ],
        );
        h.db.rawDatabase.execute(
          '''INSERT INTO zar_acct_movements(
          movement_id, workspace_id, event_id, cashbox_id, asset_identity_key,
          quantity_delta, ownership, effective_at
        ) VALUES (?,?,?,?,?,?,?,?)''',
          ['tx15-unrel-mv-$i', ws, eventId, cash, 'gold:740', '1', 'owned', at],
        );
      }
      h.db.rawDatabase.execute('COMMIT');
      h.repo.rehydrateFromSqlite();
      h.writer.postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '25.000',
        carryingCostToman: BigInt.from(500000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: openingAt.add(const Duration(minutes: 3)),
        idempotencyKey: 'tx15-rel-25',
      );
      final recorded = await h.repo.recordStocktakeCapture(
        request: request(observed: '100.000', key: 'tx15-complete-100'),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      expect(ZarExactDecimal.parse(recorded.bookQuantity).toString(), '100');
      expect(ZarExactDecimal.parseSigned(recorded.difference).toString(), '0');
      h.db.close();
    },
  );

  test(
    'R1 stale claimed book after before-cutoff delivery is rejected',
    () async {
      final h = await boot();
      await seedOpening(h.writer);
      final sell = h.writer.postTradeAgreement(
        personId: 'cust-tx15',
        side: 'sell',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1.000',
        amountToman: BigInt.from(25000000),
        actorId: actor,
        effectiveAt: cutoff.subtract(const Duration(minutes: 2)),
        tradeId: 'tx15-before-cut',
        idempotencyKey: 'tx15-before-cut',
      );
      final goldLeg = sell.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == 'gold:750',
      );
      h.writer.postDelivery(
        obligationId: goldLeg.obligationId,
        quantity: '1.000',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: cutoff.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'tx15-before-cut-dlv',
      );
      await expectLater(
        h.repo.recordStocktakeCapture(
          request: request(book: '75.000', key: 'tx15-stale-75'),
          permissions: owner(),
          knownCashboxIds: {cash},
        ),
        throwsFormatException,
      );
      final fresh = await h.repo.recordStocktakeCapture(
        request: request(
          observed: '74.500',
          book: '74.000',
          difference: '0.500',
          key: 'tx15-fresh-74',
        ),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      expect(ZarExactDecimal.parse(fresh.bookQuantity).toString(), '74');
      expect(ZarExactDecimal.parseSigned(fresh.difference).toString(), '0.5');
      h.db.close();
    },
  );

  test(
    'R2 unique manufactured and jewelry pieces use native piece counts',
    () async {
      final h = await boot();
      await seedOpening(h.writer);
      ZarAccountingFeatureFlags.enableJewelryForIsolatedTests();
      ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
      ZarAccountingFeatureFlags.stocktakeCaptureEnabled = true;
      const jewelry = ZarJewelryQuickAddSubmission();
      final bought = jewelry.submitPostedTrade(
        cmds: h.cmds,
        permissions: owner(),
        workspaceId: ws,
        opsDocumentId: 'tx15-jwl-buy',
        operation: 'خرید',
        personId: 'sup-jwl',
        pieceId: 'P-A',
        metalNetGrams: '4.5',
        stoneCarats: '0',
        metalFineness: '750',
        agreedTotalToman: '8000000',
        previewFallback: BigInt.from(7999999),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: openingAt.add(const Duration(minutes: 6)),
        deliveredQuantity: '1',
        settledToman: BigInt.from(8000000),
      );
      expect(bought.allowed, isTrue, reason: bought.denialFa);
      final jewelryCount = await h.repo.recordStocktakeCapture(
        request: request(
          asset: 'jewelry:piece:P-A',
          unit: 'piece',
          observed: '1',
          key: 'tx15-jwl-present',
        ),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      expect(jewelryCount.unit, 'piece');
      expect(ZarExactDecimal.parse(jewelryCount.bookQuantity).toString(), '1');
      expect(
        ZarExactDecimal.parseSigned(jewelryCount.difference).toString(),
        '0',
      );

      final piece = ZarManufacturedPieceRecord(
        workspaceId: ws,
        identity: ZarAssetIdentity.manufacturedPiece('P-A'),
        pieceCount: 1,
        grossGrams: '5.000',
        nonMetalGrams: '0.500',
        netAlloyGrams: '4.500',
        fineness: '750',
        pureMetalGrams: ZarManufacturedPieceContract.computePureMetalGrams(
          netAlloyGrams: '4.500',
          fineness: '750',
        ),
        ownership: ZarOwnershipKind.owned,
        cashboxId: cash,
      );
      h.db.insertAuthorizedManufacturedCatalogRow(
        record: piece,
        actorId: actor,
        trustedPermissions: owner(),
        boundWorkspaceId: ws,
      );
      final snap = zarBuildManufacturedPricingSnapshot(
        workspaceId: ws,
        snapshotId: 'tx15-mg-snap',
        sealedPiece: piece,
        policyInput: ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: piece.netAlloyGrams,
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(3000000),
          labourMode: ZarManufacturedLabourMode.weight,
          labourRateTomanPerGram: BigInt.from(200000),
          pricingPolicyVersion: 'pp-v1',
        ),
        actorId: actor,
        capturedAt: openingAt,
      );
      h.db.insertAuthorizedManufacturedPricingSnapshot(
        snapshot: snap,
        actorId: actor,
        trustedPermissions: owner(),
        boundWorkspaceId: ws,
      );
      final cat = h.db.loadAuthorizedManufacturedCatalogRow(
        boundWorkspaceId: ws,
        identityKey: piece.identity.key,
        actorId: actor,
        trustedPermissions: owner(),
      )!;
      final agr = h.writer.postTradeAgreement(
        personId: 'sup-mg',
        side: 'buy',
        asset: piece.identity,
        quantity: piece.netAlloyGrams,
        amountToman: BigInt.from(12800000),
        actorId: actor,
        effectiveAt: openingAt.add(const Duration(minutes: 7)),
        tradeId: 'tx15-mg-buy',
        idempotencyKey: 'tx15-mg-buy',
        pricingSnapshotId: 'tx15-mg-snap',
        catalogPiece: cat.toMap(),
        pricingSnapshot: snap.toMap(),
      );
      final recv = agr.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == piece.identity.key,
      );
      h.writer.postDelivery(
        obligationId: recv.obligationId,
        quantity: piece.netAlloyGrams,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: openingAt.add(const Duration(minutes: 8)),
        idempotencyKey: 'tx15-mg-dlv',
      );
      expect(
        ZarExactDecimal.parse(
          h.repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: piece.identity,
          ),
        ).toString(),
        '4.5',
      );
      final mgCount = await h.repo.recordStocktakeCapture(
        request: request(
          asset: 'mgold:piece:P-A',
          unit: 'piece',
          observed: '1',
          key: 'tx15-mg-present',
        ),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      expect(mgCount.unit, 'piece');
      expect(ZarExactDecimal.parse(mgCount.bookQuantity).toString(), '1');
      expect(ZarExactDecimal.parseSigned(mgCount.difference).toString(), '0');
      h.db.close();
    },
  );

  test('R2 identity unit and precision negatives fail closed', () async {
    final h = await boot();
    await seedOpening(h.writer);
    Future<void> reject(ZarStocktakeCaptureRequest req) {
      return expectLater(
        h.repo.recordStocktakeCapture(
          request: req,
          permissions: owner(),
          knownCashboxIds: {cash},
        ),
        throwsFormatException,
      );
    }

    await reject(request(asset: 'gold:750:other', key: 'bad-gold-other'));
    await reject(
      request(
        asset: 'jewelry:piece:',
        unit: 'piece',
        observed: '0',
        key: 'bad-jwl',
      ),
    );
    await reject(
      request(
        asset: 'mgold:piece:a:b',
        unit: 'piece',
        observed: '0',
        key: 'bad-mg',
      ),
    );
    await reject(request(asset: 'gold:bad', key: 'bad-id'));
    await reject(request(unit: 'piece', key: 'bad-unit'));
    await reject(
      request(
        asset: 'jewelry:piece:ring1',
        unit: 'piece',
        observed: '0.5',
        key: 'frac-piece',
      ),
    );
    await reject(
      request(
        asset: 'jewelry:piece:ring1',
        unit: 'piece',
        observed: '2',
        key: 'two-piece',
      ),
    );
    await reject(request(asset: 'currency:USD', unit: 'USD', key: 'fx2'));
    await reject(request(asset: 'mgold:sku:wac1', key: 'sku2'));
    final precise = await h.repo.recordStocktakeCapture(
      request: request(observed: '0.000000000000001', key: 'tx15-precise'),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    expect(
      ZarExactDecimal.parseSigned(precise.difference).toString(),
      '-74.999999999999999',
    );
    h.db.close();
  });

  test('R3 identity-only and cutoff-only corruptions cannot restore', () async {
    final h = await boot();
    await seedOpening(h.writer);
    await h.repo.recordStocktakeCapture(
      request: request(),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    Future<void> rejectMutation(
      void Function(Map<String, Object?> row) mutate,
    ) async {
      final backup = h.db.exportBackup(ws);
      final rows = ((backup['stocktakeObservations'] as Map)['rows'] as List);
      final row = Map<String, Object?>.from(rows.first as Map);
      mutate(row);
      (backup['stocktakeObservations'] as Map)['rows'] = [row];
      final before = jsonEncode(financialIdentity(h.db));
      expect(
        () => h.db.restoreBackup(backup, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expect(jsonEncode(financialIdentity(h.db)), before);
      expect(
        h.repo.listStocktakeObservations().single.assetIdentityKey,
        'gold:750',
      );
      expect(
        ZarExactDecimal.parseSigned(
          h.repo.listStocktakeObservations().single.difference,
        ).toString(),
        '-0.5',
      );
    }

    await rejectMutation((row) => row['asset_identity_key'] = 'gold:740');
    await rejectMutation(
      (row) => row['cutoff_at'] = cutoff
          .add(const Duration(hours: 1))
          .toIso8601String(),
    );
    await rejectMutation((row) => row['cashbox_id'] = 'vitrine-2');
    await rejectMutation((row) {
      row['book_quantity'] = '70';
      row['difference'] = '4.5';
    });
    await rejectMutation((row) => row['workspace_id'] = 'FOREIGN');
    h.db.close();
  });

  Future<void> insertCutoffMovement({
    required ZarAccountingSqlite db,
    required String movementId,
    required String eventId,
    String? quantityDelta = '25.000',
    String asset = 'gold:750',
  }) async {
    db.rawDatabase.execute('PRAGMA foreign_keys = OFF');
    db.rawDatabase.execute(
      '''INSERT INTO zar_acct_movements(
        movement_id, workspace_id, event_id, cashbox_id, asset_identity_key,
        quantity_delta, ownership, effective_at
      ) VALUES (?,?,?,?,?,?,?,?)''',
      [
        movementId,
        ws,
        eventId,
        cash,
        asset,
        quantityDelta ?? '',
        'owned',
        cutoff.subtract(const Duration(minutes: 1)).toIso8601String(),
      ],
    );
    db.rawDatabase.execute('PRAGMA foreign_keys = ON');
  }

  test(
    'R1a orphan and missing quantityDelta fail closed in both scopes',
    () async {
      Future<void> rejectAfter(
        Future<void> Function(dynamic h) contaminate, {
        required ZarAccountingEffectScope scope,
        required String key,
      }) async {
        final h = await boot();
        await seedOpening(h.writer);
        await contaminate(h);
        final before = jsonEncode(financialIdentity(h.db));
        await expectLater(() async {
          h.repo.rehydrateFromSqlite();
          await h.repo.recordStocktakeCapture(
            request: ZarStocktakeCaptureRequest(
              workspaceId: ws,
              cashboxId: cash,
              assetIdentityKey: 'gold:750',
              unit: 'gram',
              ownership: ZarOwnershipKind.owned,
              cutoffAt: cutoff,
              observedQuantity: '74.500',
              reason: 'شمارش ویترین',
              actorId: actor,
              idempotencyKey: key,
              recordedAt: cutoff.add(const Duration(minutes: 5)),
              effectScope: scope,
            ),
            permissions: owner(),
            knownCashboxIds: {cash},
          );
        }(), throwsFormatException);
        expect(jsonEncode(financialIdentity(h.db)), before);
        expect(h.repo.listStocktakeObservations(), isEmpty);
        h.db.close();
      }

      await rejectAfter(
        (h) => insertCutoffMovement(
          db: h.db,
          movementId: 'tx15-orphan-op',
          eventId: 'missing-event-op',
        ),
        scope: ZarAccountingEffectScope.operational,
        key: 'tx15-orphan-op',
      );
      await rejectAfter(
        (h) => insertCutoffMovement(
          db: h.db,
          movementId: 'tx15-orphan-cf',
          eventId: 'missing-event-cf',
        ),
        scope: ZarAccountingEffectScope.confirmed,
        key: 'tx15-orphan-cf',
      );
      await rejectAfter(
        (h) async {
          final eventId = h.repo.memoryStore.events.values
              .firstWhere((e) => e.idempotencyKey == 'tx15-open-750')
              .eventId;
          await insertCutoffMovement(
            db: h.db,
            movementId: 'tx15-missing-delta-op',
            eventId: eventId,
            quantityDelta: '',
          );
        },
        scope: ZarAccountingEffectScope.operational,
        key: 'tx15-missing-delta-op',
      );
      await rejectAfter(
        (h) async {
          final eventId = h.repo.memoryStore.events.values
              .firstWhere((e) => e.idempotencyKey == 'tx15-open-750')
              .eventId;
          await insertCutoffMovement(
            db: h.db,
            movementId: 'tx15-missing-delta-cf',
            eventId: eventId,
            quantityDelta: '',
          );
        },
        scope: ZarAccountingEffectScope.confirmed,
        key: 'tx15-missing-delta-cf',
      );
      await rejectAfter(
        (h) async {
          final eventId = h.repo.memoryStore.events.values
              .firstWhere((e) => e.idempotencyKey == 'tx15-open-750')
              .eventId;
          h.db.rawDatabase.execute(
            'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
            ['not-a-status', eventId],
          );
        },
        scope: ZarAccountingEffectScope.operational,
        key: 'tx15-bad-status-op',
      );
      await rejectAfter(
        (h) async {
          final eventId = h.repo.memoryStore.events.values
              .firstWhere((e) => e.idempotencyKey == 'tx15-open-750')
              .eventId;
          h.db.rawDatabase.execute(
            'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
            ['not-a-status', eventId],
          );
        },
        scope: ZarAccountingEffectScope.confirmed,
        key: 'tx15-bad-status-cf',
      );
    },
  );

  test(
    'R1a operational and confirmed scopes keep inclusion distinction',
    () async {
      final h = await boot();
      await seedOpening(h.writer);
      final eventId = h.repo.memoryStore.events.values
          .firstWhere((e) => e.idempotencyKey == 'tx15-open-750')
          .eventId;
      h.db.rawDatabase.execute(
        'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
        [ZarAccountingLedgerStore.syncProvisional, eventId],
      );
      h.repo.rehydrateFromSqlite();
      final confirmed = await h.repo.recordStocktakeCapture(
        request: ZarStocktakeCaptureRequest(
          workspaceId: ws,
          cashboxId: cash,
          assetIdentityKey: 'gold:750',
          unit: 'gram',
          ownership: ZarOwnershipKind.owned,
          cutoffAt: cutoff,
          observedQuantity: '0',
          reason: 'شمارش ویترین',
          actorId: actor,
          idempotencyKey: 'tx15-confirmed-prov',
          recordedAt: cutoff.add(const Duration(minutes: 5)),
          effectScope: ZarAccountingEffectScope.confirmed,
        ),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      expect(ZarExactDecimal.parse(confirmed.bookQuantity).toString(), '0');
      final operational = await h.repo.recordStocktakeCapture(
        request: ZarStocktakeCaptureRequest(
          workspaceId: ws,
          cashboxId: cash,
          assetIdentityKey: 'gold:750',
          unit: 'gram',
          ownership: ZarOwnershipKind.owned,
          cutoffAt: cutoff,
          observedQuantity: '74.500',
          reason: 'شمارش ویترین',
          actorId: actor,
          idempotencyKey: 'tx15-operational-prov',
          recordedAt: cutoff.add(const Duration(minutes: 5)),
          effectScope: ZarAccountingEffectScope.operational,
        ),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      expect(ZarExactDecimal.parse(operational.bookQuantity).toString(), '75');
      h.db.close();
    },
  );

  test('R3a replaced matching observation IDs cannot restore', () async {
    final h = await boot();
    await seedOpening(h.writer);
    final recorded = await h.repo.recordStocktakeCapture(
      request: request(),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    final backup = h.db.exportBackup(ws);
    final rows = ((backup['stocktakeObservations'] as Map)['rows'] as List);
    final row = Map<String, Object?>.from(rows.first as Map);
    row['observation_id'] = 'stk0000000000000000000000000000';
    (backup['stocktakeObservations'] as Map)['rows'] = [row];
    final before = jsonEncode(financialIdentity(h.db));
    expect(
      () => h.db.restoreBackup(backup, targetWorkspaceId: ws),
      throwsFormatException,
    );
    expect(jsonEncode(financialIdentity(h.db)), before);
    expect(
      h.repo.listStocktakeObservations().single.observationId,
      recorded.observationId,
    );
    h.db.close();
  });

  test(
    'R3a later backdated movement preserves sealed observation on restore',
    () async {
      final h = await boot();
      await seedOpening(h.writer);
      final recorded = await h.repo.recordStocktakeCapture(
        request: request(),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      h.writer.postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '25.000',
        carryingCostToman: BigInt.from(500000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: cutoff.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'tx15-later-backdate-25',
      );
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.gold(fineness: '750'),
        ),
        '100',
      );
      final replay = await h.repo.recordStocktakeCapture(
        request: request(),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      expect(replay.bookQuantity, recorded.bookQuantity);
      expect(replay.observationId, recorded.observationId);
      final backup = h.db.exportBackup(ws);
      h.db.restoreBackup(backup, targetWorkspaceId: ws);
      h.repo.rehydrateFromSqlite();
      final restored = h.repo.listStocktakeObservations().single;
      expect(ZarExactDecimal.parse(restored.bookQuantity).toString(), '75');
      expect(
        ZarExactDecimal.parseSigned(restored.difference).toString(),
        '-0.5',
      );
      expect(restored.observationId, recorded.observationId);
      h.db.close();
    },
  );

  test('R3a authoritative recordedAt mutation cannot restore', () async {
    final h = await boot();
    await seedOpening(h.writer);
    await h.repo.recordStocktakeCapture(
      request: request(),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    final original = h.repo.listStocktakeObservations().single;
    final backup = h.db.exportBackup(ws);
    final rows = ((backup['stocktakeObservations'] as Map)['rows'] as List);
    final row = Map<String, Object?>.from(rows.first as Map);
    row['recorded_at'] = later.toIso8601String();
    (backup['stocktakeObservations'] as Map)['rows'] = [row];
    expect(
      () => h.db.restoreBackup(backup, targetWorkspaceId: ws),
      throwsFormatException,
    );
    expect(
      h.repo.listStocktakeObservations().single.recordedAt,
      original.recordedAt,
    );
    h.db.close();
  });

  test(
    'R3a-final fresh backup restore rejects mutated authoritative recordedAt',
    () async {
      final h = await boot();
      await seedOpening(h.writer);
      await h.repo.recordStocktakeCapture(
        request: request(),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      final original = h.repo.listStocktakeObservations().single;
      final valid = h.db.exportBackup(ws);
      final mutated = jsonDecode(jsonEncode(valid)) as Map<String, Object?>;
      final rows = ((mutated['stocktakeObservations'] as Map)['rows'] as List);
      final row = Map<String, Object?>.from(rows.first as Map);
      final originalSeal = '${row['authority_seal'] ?? ''}';
      final originalFingerprint = '${row['payload_fingerprint'] ?? ''}';
      row['recorded_at'] = '2030-01-01T00:00:00.000Z';
      (mutated['stocktakeObservations'] as Map)['rows'] = [row];
      final fresh = await ZarAccountingSqlite.openUnifiedMemory();
      expect(
        () => fresh.restoreBackup(mutated, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expect(fresh.listStocktakeObservations(ws), isEmpty);
      expect('${row['authority_seal']}', originalSeal);
      expect('${row['payload_fingerprint']}', originalFingerprint);
      fresh.restoreBackup(valid, targetWorkspaceId: ws);
      expect(
        fresh.listStocktakeObservations(ws).single.recordedAt.toUtc(),
        original.recordedAt.toUtc(),
      );
      expect(
        jsonEncode(financialIdentity(fresh)),
        jsonEncode(financialIdentity(h.db)),
      );
      fresh.close();
      h.db.close();
    },
  );

  test(
    'R3a fresh local snapshot import rejects replaced matching IDs',
    () async {
      final h = await boot();
      await seedOpening(h.writer);
      final recorded = await h.repo.recordStocktakeCapture(
        request: request(),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      final valid = h.db.exportBackup(ws);
      final mutated = jsonDecode(jsonEncode(valid)) as Map<String, Object?>;
      final rows = ((mutated['stocktakeObservations'] as Map)['rows'] as List);
      final row = Map<String, Object?>.from(rows.first as Map);
      row['observation_id'] = 'stk0000000000000000000000000000';
      (mutated['stocktakeObservations'] as Map)['rows'] = [row];
      final fresh = await ZarAccountingSqlite.openUnifiedMemory();
      expect(
        () => fresh.restoreBackup(mutated, targetWorkspaceId: ws),
        throwsFormatException,
      );
      expect(fresh.listStocktakeObservations(ws), isEmpty);
      fresh.restoreBackup(valid, targetWorkspaceId: ws);
      expect(
        fresh.listStocktakeObservations(ws).single.observationId,
        recorded.observationId,
      );
      fresh.close();
      h.db.close();
    },
  );

  test(
    'R3a later rejected sealed event preserves committed observation',
    () async {
      final h = await boot();
      await seedOpening(h.writer);
      final recorded = await h.repo.recordStocktakeCapture(
        request: request(),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      final eventId = h.repo.memoryStore.events.values
          .firstWhere((e) => e.idempotencyKey == 'tx15-open-750')
          .eventId;
      h.db.markEventSyncStatus(eventId, ZarAccountingLedgerStore.syncRejected);
      h.repo.rehydrateFromSqlite();
      final replay = await h.repo.recordStocktakeCapture(
        request: request(),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      expect(replay.observationId, recorded.observationId);
      expect(ZarExactDecimal.parse(replay.bookQuantity).toString(), '75');
      final backup = h.db.exportBackup(ws);
      h.db.restoreBackup(backup, targetWorkspaceId: ws);
      h.repo.rehydrateFromSqlite();
      expect(
        ZarExactDecimal.parse(
          h.repo.listStocktakeObservations().single.bookQuantity,
        ).toString(),
        '75',
      );
      h.db.close();
    },
  );

  test(
    'R4a contradictory claimed difference and unit are rejected on replay',
    () async {
      final h = await boot();
      await seedOpening(h.writer);
      final recorded = await h.repo.recordStocktakeCapture(
        request: request(book: '75.000', difference: '-0.500'),
        permissions: owner(),
        knownCashboxIds: {cash},
      );
      final before = jsonEncode(financialIdentity(h.db));
      await expectLater(
        h.repo.recordStocktakeCapture(
          request: request(
            book: '75.000',
            difference: '99',
            key: recorded.idempotencyKey,
          ),
          permissions: owner(),
          knownCashboxIds: {cash},
        ),
        throwsFormatException,
      );
      await expectLater(
        h.repo.recordStocktakeCapture(
          request: request(unit: 'piece', key: recorded.idempotencyKey),
          permissions: owner(),
          knownCashboxIds: {cash},
        ),
        throwsFormatException,
      );
      expect(jsonEncode(financialIdentity(h.db)), before);
      expect(h.repo.listStocktakeObservations(), hasLength(1));
      expect(
        ZarExactDecimal.parseSigned(
          h.repo.listStocktakeObservations().single.difference,
        ).toString(),
        '-0.5',
      );
      h.db.close();
    },
  );

  testWidgets(
    'R5 cashbox production entry uses eligible non-default identity',
    (tester) async {
      final h = await boot();
      await seedOpening(h.writer);
      h.writer.postOpeningInventory(
        asset: ZarAssetIdentity.silver(fineness: '925'),
        quantity: '20.000',
        carryingCostToman: BigInt.from(40000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: openingAt.add(const Duration(minutes: 3)),
        idempotencyKey: 'tx15-open-silver-path',
      );
      final domainRepo = InMemoryZarDomainRepository();
      final store = ZarPhaseA2Store(
        repository: domainRepo,
        bridge: ZarLegacyPresentationBridge(businessId: ws, userId: actor),
      );
      await store.refresh();
      await tester.pumpWidget(
        MaterialApp(
          home: CashboxScreen(
            store: store,
            businessId: ws,
            onOpenRecord: (_) {},
            onChanged: () {},
            onOpenObservationalStocktake: () {
              showModalBottomSheet<void>(
                context: tester.element(find.byType(CashboxScreen)),
                isScrollControlled: true,
                builder: (_) => ZarObservationalStocktakeSheet(
                  repo: h.repo,
                  permissions: owner(),
                  actorId: actor,
                  cashboxId: cash,
                  cutoffAt: cutoff,
                  knownCashboxIds: {cash},
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('tx15-open-observational-stocktake')),
      );
      await tester.pumpAndSettle();
      expect(find.text('gold:750'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('tx15-identity')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('silver:925').last);
      await tester.pumpAndSettle();
      expect(find.text('واحد: gram'), findsOneWidget);
      expect(find.text('موجودی دفتری: 20'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('tx15-observed-quantity')),
        '19.500',
      );
      await tester.tap(find.byKey(const ValueKey('tx15-record-observation')));
      await tester.pumpAndSettle();
      final row = h.repo.listStocktakeObservations().single;
      expect(row.assetIdentityKey, 'silver:925');
      expect(ZarExactDecimal.parse(row.bookQuantity).toString(), '20');
      expect(
        h.repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.gold(fineness: '750'),
        ),
        '75',
      );
      h.db.close();
    },
  );

  testWidgets('R5 restricted reader does not receive observation overlay', (
    tester,
  ) async {
    final h = await boot();
    await seedOpening(h.writer);
    await h.repo.recordStocktakeCapture(
      request: request(),
      permissions: owner(),
      knownCashboxIds: {cash},
    );
    await tester.pumpWidget(
      MaterialApp(
        home: FinancialReportsHubScreen(
          store: h.repo.memoryStore,
          uiMode: ZarAccountingUiMode.simple,
          permissions: ZarUserPermissionSnapshot(
            userId: actor,
            workspaceId: ws,
            role: 'member',
            canPostManualJournal: false,
            canManageMembers: false,
            canViewSensitiveFinancial: false,
            canViewProfessionalReports: false,
          ),
          shopName: 'lab',
          stocktakeObservationsFa:
              'cutoff x · دفتری 75 · شمارش 74.5 · اختلاف -0.5',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tx15-report-overlay')), findsNothing);
    h.db.close();
  });
}
