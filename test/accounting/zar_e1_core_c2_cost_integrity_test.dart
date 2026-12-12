import 'dart:convert';

import 'package:flutter_app/application/accounting/zar_application_accounting.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/zar_amount_parser.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// E1-C2 exact arithmetic & cost integrity (ACC-12–17; ACC-03/04/05 support).
/// Expected values are independent — not derived from the engine under test.
void main() {
  const ws = 'ws-c2';
  const actor = 'owner-c2';
  const cash = 'cash-c2';
  const cash2 = 'cash-c2-b';
  final day = DateTime.utc(2026, 11, 1, 10);

  setUp(() => ZarAccountingFeatureFlags.enableLiveIntegrationLab());
  tearDown(() => ZarAccountingFeatureFlags.resetToSafeDefaults());

  ZarPersistentAccountingRepository boot({List<String> boxes = const [cash]}) {
    final db = ZarAccountingSqlite.memory();
    final repo = ZarPersistentAccountingRepository(db: db, workspaceId: ws);
    repo.bootstrapLab(cashboxIds: boxes, actorId: actor);
    return repo;
  }

  Future<({ZarPersistentAccountingRepository repo, ZarAccountingSqlite db})>
      bootOutbox() async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash, cash2], actorId: actor);
    return (repo: repo, db: db);
  }

  ZarUserPermissionSnapshot ownerPerms() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  String durableJson(ZarAccountingSqlite db) {
    final full = db.exportBackup(ws);
    final ops = full['ops'];
    return jsonEncode({
      'events': full['events'],
      'journals': full['journals'],
      'lines': full['lines'],
      'movements': full['movements'],
      'obligations': full['obligations'],
      'fulfilments': full['fulfilments'],
      'costBasis': full['costBasis'],
      'receipts': full['receipts'],
      'syncOutbox': ops is Map ? ops['syncOutbox'] : null,
    });
  }

  group('A. exact currency arithmetic (ACC-12/13)', () {
    test('1,234,567 TOMAN = 12,345,670 IRR; USD 100.25 exact; rejects', () {
      expect(
        ZarExactMoneyAndMetal.tomanToIrr(BigInt.from(1234567)),
        BigInt.from(12345670),
      );
      expect(
        ZarExactMoneyAndMetal.irrToToman(BigInt.from(12345670)),
        BigInt.from(1234567),
      );
      expect(
        () => ZarExactMoneyAndMetal.irrToToman(BigInt.from(12345671)),
        throwsFormatException,
      );

      final usd = ZarAmountParser.currency('100.25', code: 'USD');
      expect(usd.minorUnits, 10025);
      expect(usd.minorUnitScale, 2);
      expect(
        () => ZarAmountParser.currency('100.251', code: 'USD'),
        throwsFormatException,
      );
      expect(() => ZarAssetIdentity.currency(''), throwsFormatException);
      expect(() => ZarAssetIdentity.parse('unknown:x'), throwsFormatException);

      // No double path: ExactDecimal retains 0.1 exactly as string math.
      final a = ZarExactDecimal.parse('0.1');
      final b = ZarExactDecimal.parse('0.2');
      expect(a.add(b).toString(), '0.3');
    });
  });

  group('B. gold weight and fineness (ACC-14)', () {
    test('mithqal 4.6083g; 100g@740 → 74 pure / 98.666… @750; identity intact',
        () {
      expect(ZarExactMoneyAndMetal.weightMithqalToGrams('1'), '4.6083');
      expect(
        zarGoldWeightInGrams('1', ZarGoldUnit.mesghal),
        '4.6083',
      );
      expect(
        ZarExactMoneyAndMetal.pureGoldGrams(
          weightGrams: '100',
          fineness: '740',
        ),
        '74',
      );
      final eq750 = ZarExactMoneyAndMetal.equivalentFinenessGrams(
        weightGrams: '100',
        sourceFineness: '740',
        targetFineness: '750',
      );
      // 100 * 740 / 750 = 98.666… (ExactDecimal divide scale 12, trimmed).
      expect(eq750.startsWith('98.6'), isTrue);
      final asDec = ZarExactDecimal.parse(eq750);
      final expected = ZarExactDecimal.parse('100')
          .multiply(ZarExactDecimal.parse('740'))
          .divide(ZarExactDecimal.parse('750'), decimalPlaces: 12);
      expect(asDec.toString(), expected.toString());

      final id740 = ZarAssetIdentity.gold(fineness: '740');
      final id750 = ZarAssetIdentity.gold(fineness: '750');
      expect(id740.key, 'gold:740');
      expect(id750.key, 'gold:750');
      expect(id740, isNot(id750));
      expect(
        () => ZarExactMoneyAndMetal.pureGoldGrams(
          weightGrams: '100',
          fineness: 'bad',
        ),
        throwsFormatException,
      );
    });
  });

  group('C. WAC buy/buy/sell (ACC-15/16)', () {
    test(
      '100g/1B + 50g/600M − sell30g/390M → rem120g, carry1.28B, COGS320M, GP70M',
      () {
        final repo = boot();
        final live = ZarCanonicalLiveWriter(repo);
        final gold = ZarAssetIdentity.gold(fineness: '750');
        final cmds = ZarFinancialCommands(writer: live);
        final perms = ownerPerms();

        live.postContribution(
          cashboxId: cash,
          amountToman: BigInt.from(5000000000),
          actorId: actor,
          effectiveAt: day.subtract(const Duration(days: 1)),
          idempotencyKey: 'c2-cash',
        );

        void buy({
          required String tradeId,
          required String qty,
          required BigInt amount,
          required String key,
        }) {
          final buy = cmds.postPurchaseAgreement(
            permissions: perms,
            workspaceId: ws,
            personId: 'sup-c',
            asset: gold,
            quantity: qty,
            amountToman: amount,
            actorId: actor,
            effectiveAt: day,
            tradeId: tradeId,
            idempotencyKey: key,
          );
          expect(buy.allowed, isTrue);
          final goldObl = buy.value!.obligationsCreated.firstWhere(
            (o) => o.assetIdentity.key == 'gold:750',
          );
          expect(
            cmds
                .postDelivery(
                  permissions: perms,
                  workspaceId: ws,
                  obligationId: goldObl.obligationId,
                  quantity: qty,
                  cashboxId: cash,
                  actorId: actor,
                  effectiveAt: day.add(const Duration(minutes: 1)),
                  idempotencyKey: '$key-dlv',
                )
                .allowed,
            isTrue,
          );
        }

        buy(
          tradeId: 't-c2-b1',
          qty: '100',
          amount: BigInt.from(1000000000),
          key: 'c2-b1',
        );
        buy(
          tradeId: 't-c2-b2',
          qty: '50',
          amount: BigInt.from(600000000),
          key: 'c2-b2',
        );

        final sell = cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-c',
          asset: gold,
          quantity: '30',
          amountToman: BigInt.from(390000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 1)),
          tradeId: 't-c2-s1',
          idempotencyKey: 'c2-s1',
        );
        expect(sell.allowed, isTrue);
        final sellGold = sell.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
        );
        expect(
          cmds
              .postDelivery(
                permissions: perms,
                workspaceId: ws,
                obligationId: sellGold.obligationId,
                quantity: '30',
                cashboxId: cash,
                actorId: actor,
                effectiveAt: day.add(const Duration(hours: 1, minutes: 1)),
                idempotencyKey: 'c2-s1-dlv',
              )
              .allowed,
          isTrue,
        );

        final layer = repo.memoryStore.costLayerForAsset('gold:750')!;
        expect(layer.remainingQuantity, '120');
        expect(layer.carryingCostToman, BigInt.from(1280000000));
        expect(
          repo.memoryStore.accountBalanceToman(
            repo.requireRole(ZarAccountSystemRole.cogs).accountId,
          ),
          BigInt.from(320000000),
        );
        expect(
          repo.memoryStore.accountBalanceToman(
            repo.requireRole(ZarAccountSystemRole.revenueSales).accountId,
          ),
          BigInt.from(390000000),
        );
        final pl = ZarAccountingReports(
          repo.memoryStore,
          scope: ZarAccountingEffectScope.confirmed,
        ).profitAndLoss();
        expect(pl.completeness, ZarReportCompleteness.complete);
        expect(pl.grossProfit, BigInt.from(70000000));
      },
    );
  });

  group('D. residual-safe allocation (ACC-17)', () {
    test('33+33+34 = 100; final depletion zeros qty and carrying', () {
      final a = zarProportionalConsideration(
        totalQuantity: '3',
        portionQuantity: '1',
        totalConsiderationToman: BigInt.from(100),
        alreadyAllocated: BigInt.zero,
        remainingQuantityAfterPortion: '2',
      );
      final b = zarProportionalConsideration(
        totalQuantity: '3',
        portionQuantity: '1',
        totalConsiderationToman: BigInt.from(100),
        alreadyAllocated: a,
        remainingQuantityAfterPortion: '1',
      );
      final c = zarProportionalConsideration(
        totalQuantity: '3',
        portionQuantity: '1',
        totalConsiderationToman: BigInt.from(100),
        alreadyAllocated: a + b,
        remainingQuantityAfterPortion: '0',
      );
      expect(a + b + c, BigInt.from(100));
      expect(c, BigInt.from(34));

      final layer = ZarCostBasisLayer(
        layerId: 'cbl-d',
        workspaceId: ws,
        assetIdentityKey: 'gold:750',
        originalQuantity: '100',
        remainingQuantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        method: 'mwa',
        policyVersion: '1',
        acquisitionEventId: 'e',
        effectiveAt: day,
      );
      ZarMovingWeightedAverage.allocateCogs(layer: layer, soldQuantity: '40');
      ZarMovingWeightedAverage.allocateCogs(layer: layer, soldQuantity: '60');
      expect(layer.remainingQuantity, '0');
      expect(layer.carryingCostToman, BigInt.zero);
    });
  });

  group('E. asset and ownership isolation (ACC-03/04/05)', () {
    test(
      '740≠750 pools; custody no owned cost; transfer no revenue/COGS/profit',
      () {
        final repo = boot(boxes: const [cash, cash2]);
        final live = ZarCanonicalLiveWriter(repo);
        final g740 = ZarAssetIdentity.gold(fineness: '740');
        final g750 = ZarAssetIdentity.gold(fineness: '750');
        final cmds = ZarFinancialCommands(writer: live);
        final perms = ownerPerms();

        live.postOpeningInventory(
          asset: g750,
          quantity: '100',
          carryingCostToman: BigInt.from(1000000000),
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'c2-e-o750',
        );
        live.postOpeningInventory(
          asset: g740,
          quantity: '50',
          carryingCostToman: BigInt.from(400000000),
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'c2-e-o740',
        );
        expect(
          repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
          BigInt.from(1000000000),
        );
        expect(
          repo.memoryStore.costLayerForAsset('gold:740')!.carryingCostToman,
          BigInt.from(400000000),
        );

        // Custody intake must not increase owned cost layer.
        final buy = cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-e',
          asset: g750,
          quantity: '20',
          amountToman: BigInt.from(200000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 1)),
          tradeId: 't-c2-e-cust',
          idempotencyKey: 'c2-e-cust',
        );
        final goldObl = buy.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
        );
        expect(
          cmds
              .postDelivery(
                permissions: perms,
                workspaceId: ws,
                obligationId: goldObl.obligationId,
                quantity: '20',
                cashboxId: cash,
                actorId: actor,
                effectiveAt: day.add(const Duration(hours: 2)),
                transferControl: false,
                idempotencyKey: 'c2-e-cust-dlv',
              )
              .allowed,
          isTrue,
        );
        expect(
          repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
          BigInt.from(1000000000),
        );
        expect(
          repo.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity,
          '100',
        );
        expect(
          repo.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: g750,
            ownershipFilter: ZarOwnershipKind.owned,
          ),
          '100',
        );
        expect(
          repo.memoryStore.cashboxQuantity(cashboxId: cash, identity: g750),
          '120',
        );

        live.postContribution(
          cashboxId: cash,
          amountToman: BigInt.from(500000000),
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'c2-e-cash',
        );
        final revBefore = repo.memoryStore.accountBalanceToman(
          repo.requireRole(ZarAccountSystemRole.revenueSales).accountId,
        );
        final cogsBefore = repo.memoryStore.accountBalanceToman(
          repo.requireRole(ZarAccountSystemRole.cogs).accountId,
        );
        live.postTransfer(
          fromCashboxId: cash,
          toCashboxId: cash2,
          amountToman: BigInt.from(100000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 3)),
          idempotencyKey: 'c2-e-xfer',
        );
        expect(
          repo.memoryStore.accountBalanceToman(
            repo.requireRole(ZarAccountSystemRole.revenueSales).accountId,
          ),
          revBefore,
        );
        expect(
          repo.memoryStore.accountBalanceToman(
            repo.requireRole(ZarAccountSystemRole.cogs).accountId,
          ),
          cogsBefore,
        );

        expect(ZarAssetIdentity.currency('USD').key, isNot(g750.key));
        expect(ZarAssetIdentity.silver(fineness: '925').key, startsWith('silver:'));
        expect(ZarAssetIdentity.coin('emami').key, startsWith('coin:'));
      },
    );
  });

  group('F. COGS honesty (ACC-16)', () {
    test('positive COGS; justified zero allocate; missing cost blocks sale', () {
      final layerZero = ZarCostBasisLayer(
        layerId: 'cbl-z',
        workspaceId: ws,
        assetIdentityKey: 'gold:750',
        originalQuantity: '10',
        remainingQuantity: '10',
        carryingCostToman: BigInt.zero,
        method: 'mwa',
        policyVersion: '1',
        acquisitionEventId: 'ez',
        effectiveAt: day,
      );
      final zeroCogs = ZarMovingWeightedAverage.allocateCogs(
        layer: layerZero,
        soldQuantity: '4',
      );
      expect(zeroCogs, BigInt.zero);
      expect(layerZero.remainingQuantity, '6');
      expect(layerZero.carryingCostToman, BigInt.zero);

      final repo = boot();
      final live = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      // Physical qty without cost layer — sale recognition must block.
      live.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(100000000),
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c2-f-cash',
      );
      // Create sell obligation without owned inventory/cost.
      final sell = live.postTradeAgreement(
        personId: 'cust-f',
        side: 'sell',
        asset: gold,
        quantity: '1',
        amountToman: BigInt.from(10000000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 't-c2-f',
        idempotencyKey: 'c2-f-sell',
      );
      final goldObl = sell.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == 'gold:750',
      );
      expect(
        () => live.postDelivery(
          obligationId: goldObl.obligationId,
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'c2-f-dlv',
        ),
        throwsFormatException,
      );

      final honesty = const ZarFinancialQueries().projectCostBasisHonesty(
        foundationEnabled: true,
        accountingRepo: repo,
        asset: gold,
        permissions: ownerPerms(),
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
      );
      expect(honesty.value!.cashboxSpecificHistoricalAvailable, isFalse);
      expect(honesty.value!.completeness, ZarReportCompleteness.incomplete);
      expect(honesty.value!.isWorkspaceWideCurrentLayer, isTrue);
    });
  });

  group('G. persistence / replay / durable deny (ACC-15)', () {
    test(
      'rehydrate WAC; identical replay; denied sale leaves SQLite contents equal',
      () async {
        final pair = await bootOutbox();
        addTearDown(pair.db.close);
        final repo = pair.repo;
        final db = pair.db;
        final live = ZarCanonicalLiveWriter(repo);
        final gold = ZarAssetIdentity.gold(fineness: '750');
        final cmds = ZarFinancialCommands(writer: live);
        final perms = ownerPerms();

        live.postContribution(
          cashboxId: cash,
          amountToman: BigInt.from(3000000000),
          actorId: actor,
          effectiveAt: day.subtract(const Duration(days: 1)),
          idempotencyKey: 'c2-g-cash',
        );
        final buy = cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-g',
          asset: gold,
          quantity: '100',
          amountToman: BigInt.from(1000000000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-c2-g',
          idempotencyKey: 'c2-g-buy',
        );
        final goldObl = buy.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
        );
        expect(
          cmds
              .postDelivery(
                permissions: perms,
                workspaceId: ws,
                obligationId: goldObl.obligationId,
                quantity: '100',
                cashboxId: cash,
                actorId: actor,
                effectiveAt: day.add(const Duration(minutes: 1)),
                idempotencyKey: 'c2-g-dlv',
              )
              .allowed,
          isTrue,
        );
        expect(
          repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
          BigInt.from(1000000000),
        );

        final repo2 = ZarPersistentAccountingRepository(
          db: db,
          workspaceId: ws,
          enqueueOutbox: true,
        );
        repo2.bootstrap(
          cashboxIds: const [cash, cash2],
          actorId: actor,
          authorizeActorToPost: true,
        );
        expect(
          repo2.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity,
          '100',
        );
        expect(
          repo2.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
          BigInt.from(1000000000),
        );

        final replay = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: goldObl.obligationId,
          quantity: '100',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 1)),
          idempotencyKey: 'c2-g-dlv',
        );
        expect(replay.allowed, isTrue);
        expect(replay.value!.replayed, isTrue);
        expect(
          repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
          BigInt.from(1000000000),
        );

        final before = durableJson(db);
        final denied = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: goldObl.obligationId,
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 2)),
          idempotencyKey: 'c2-g-over',
        );
        expect(denied.allowed, isFalse);
        expect(durableJson(db), before);

        // Backup round-trip preserves cost basis rows.
        final backup = db.exportBackup(ws);
        expect((backup['costBasis'] as Map)['rows'], isNotEmpty);
      },
    );
  });
}
