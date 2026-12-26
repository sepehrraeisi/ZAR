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

  void buyDeliver({
    required ZarFinancialCommands cmds,
    required ZarUserPermissionSnapshot perms,
    required ZarAssetIdentity asset,
    required String tradeId,
    required String qty,
    required BigInt amount,
    required String key,
    required DateTime at,
    String personId = 'sup-c',
  }) {
    final buy = cmds.postPurchaseAgreement(
      permissions: perms,
      workspaceId: ws,
      personId: personId,
      asset: asset,
      quantity: qty,
      amountToman: amount,
      actorId: actor,
      effectiveAt: at,
      tradeId: tradeId,
      idempotencyKey: key,
    );
    expect(buy.allowed, isTrue);
    final goldObl = buy.value!.obligationsCreated.firstWhere(
      (o) => o.assetIdentity.key == asset.key,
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
            effectiveAt: at.add(const Duration(minutes: 1)),
            idempotencyKey: '$key-dlv',
          )
          .allowed,
      isTrue,
    );
  }

  group('A. exact currency arithmetic + posting precision (ACC-12/13)', () {
    test('TOMAN/IRR helpers; USD posting accepts 100.25 rejects 100.251/zero/coin',
        () {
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

      final a = ZarExactDecimal.parse('0.1');
      final b = ZarExactDecimal.parse('0.2');
      expect(a.add(b).toString(), '0.3');

      // Real posting boundaries — not UI parser alone.
      final repo = boot();
      final live = ZarCanonicalLiveWriter(repo);
      final cmds = ZarFinancialCommands(
        writer: live,
        coinCatalog: const ZarIsolatedHistoricalC2CoinCatalogCompatibility(),
      );
      final perms = ownerPerms();
      final usdId = ZarAssetIdentity.currency('USD');
      final before = repo.memoryStore.exportSnapshot();

      expect(
        cmds
            .postPurchaseAgreement(
              permissions: perms,
              workspaceId: ws,
              personId: 'sup-usd',
              asset: usdId,
              quantity: '100.25',
              amountToman: BigInt.from(6000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 't-c2-usd-ok',
              idempotencyKey: 'c2-usd-ok',
            )
            .allowed,
        isTrue,
      );

      expect(
        cmds
            .postPurchaseAgreement(
              permissions: perms,
              workspaceId: ws,
              personId: 'sup-usd',
              asset: usdId,
              quantity: '100.251',
              amountToman: BigInt.from(6000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 't-c2-usd-bad',
              idempotencyKey: 'c2-usd-bad',
            )
            .allowed,
        isFalse,
      );
      expect(
        cmds
            .postPurchaseAgreement(
              permissions: perms,
              workspaceId: ws,
              personId: 'sup-usd',
              asset: usdId,
              quantity: '0',
              amountToman: BigInt.from(6000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 't-c2-usd-zero',
              idempotencyKey: 'c2-usd-zero',
            )
            .allowed,
        isFalse,
      );

      final coin = ZarAssetIdentity.coin('emami');
      expect(
        cmds
            .postPurchaseAgreement(
              permissions: perms,
              workspaceId: ws,
              personId: 'sup-coin',
              asset: coin,
              quantity: '1.5',
              amountToman: BigInt.from(50000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 't-c2-coin-frac',
              idempotencyKey: 'c2-coin-frac',
            )
            .allowed,
        isFalse,
      );
      expect(
        cmds
            .postPurchaseAgreement(
              permissions: perms,
              workspaceId: ws,
              personId: 'sup-coin',
              asset: coin,
              quantity: '2',
              amountToman: BigInt.from(50000000),
              actorId: actor,
              effectiveAt: day,
              tradeId: 't-c2-coin-ok',
              idempotencyKey: 'c2-coin-ok',
            )
            .allowed,
        isTrue,
      );

      expect(
        () => live.postOpeningInventory(
          asset: ZarAssetIdentity.gold(fineness: 'bad'),
          quantity: '10',
          carryingCostToman: BigInt.from(100000000),
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'c2-fineness-bad',
        ),
        throwsFormatException,
      );

      // Denied precision/fineness paths must not mutate durable financial maps
      // beyond the allowed posts above — snapshot keys for rejected ids absent.
      expect(repo.memoryStore.idempotencyToEventId.containsKey('c2-usd-bad'), isFalse);
      expect(repo.memoryStore.idempotencyToEventId.containsKey('c2-usd-zero'), isFalse);
      expect(repo.memoryStore.idempotencyToEventId.containsKey('c2-coin-frac'), isFalse);
      expect(repo.memoryStore.events.length, greaterThan(before['events'] is Map ? (before['events'] as Map).length : 0));
    });
  });

  group('B. gold weight and fineness (ACC-14)', () {
    test('mithqal 4.6083g; independent 98.666… @750 under half-up scale 12', () {
      expect(ZarExactMoneyAndMetal.weightMithqalToGrams('1'), '4.6083');
      expect(zarGoldWeightInGrams('1', ZarGoldUnit.mesghal), '4.6083');
      expect(
        ZarExactMoneyAndMetal.pureGoldGrams(
          weightGrams: '100',
          fineness: '740',
        ),
        '74',
      );

      // Mathematical exact: 100×740/750 = 98.666… = 296/3 (infinite 6s).
      // Documented ExactDecimal rule: divide decimalPlaces=12, half-up.
      // Independent integer rational: floor(74000×10^12 / 750) then half-up
      // on remainder 500 → 98666666666667 → "98.666666666667".
      const expectedRoundedHalfUp12 = '98.666666666667';
      final eq750 = ZarExactMoneyAndMetal.equivalentFinenessGrams(
        weightGrams: '100',
        sourceFineness: '740',
        targetFineness: '750',
      );
      expect(eq750, expectedRoundedHalfUp12);
      expect(eq750, isNot('98.666666666666')); // not truncated without round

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

        buyDeliver(
          cmds: cmds,
          perms: perms,
          asset: gold,
          tradeId: 't-c2-b1',
          qty: '100',
          amount: BigInt.from(1000000000),
          key: 'c2-b1',
          at: day,
        );
        buyDeliver(
          cmds: cmds,
          perms: perms,
          asset: gold,
          tradeId: 't-c2-b2',
          qty: '50',
          amount: BigInt.from(600000000),
          key: 'c2-b2',
          at: day.add(const Duration(minutes: 10)),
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

  group('D. residual-safe allocation via posting (ACC-17)', () {
    test('33+33+34 via deliveries; sell depletion zeros qty and carrying', () {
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
        idempotencyKey: 'c2-d-cash',
      );

      // Contract 3g / 100 toman → three 1g deliveries allocate 33+33+34.
      final buy = cmds.postPurchaseAgreement(
        permissions: perms,
        workspaceId: ws,
        personId: 'sup-d',
        asset: gold,
        quantity: '3',
        amountToman: BigInt.from(100),
        actorId: actor,
        effectiveAt: day,
        tradeId: 't-c2-d',
        idempotencyKey: 'c2-d-buy',
      );
      final goldObl = buy.value!.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == 'gold:750',
      );
      final portions = <BigInt>[];
      for (var i = 0; i < 3; i++) {
        final r = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: goldObl.obligationId,
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(Duration(minutes: i + 1)),
          idempotencyKey: 'c2-d-dlv-$i',
        );
        expect(r.allowed, isTrue);
        final invDebit = r.value!.journals.expand((j) => j.lines).firstWhere(
              (l) =>
                  l.debitToman > BigInt.zero &&
                  l.accountId ==
                      repo
                          .requireRole(ZarAccountSystemRole.inventoryGold)
                          .accountId,
            );
        portions.add(invDebit.debitToman);
      }
      expect(portions, [BigInt.from(33), BigInt.from(33), BigInt.from(34)]);
      expect(portions.fold<BigInt>(BigInt.zero, (a, b) => a + b), BigInt.from(100));
      expect(
        repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
        BigInt.from(100),
      );
      expect(repo.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity, '3');

      // Separate residual COGS depletion on a larger lot.
      live.postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        idempotencyKey: 'c2-d-open',
      );
      // Opening merges onto existing 3g/100 → rem 103, carry 1_000_000_100.
      // Sell down via two sales that exhaust the layer after rebuild isolation:
      // use a fresh asset fineness pool for clean depletion assert.
      final g740 = ZarAssetIdentity.gold(fineness: '740');
      live.postOpeningInventory(
        asset: g740,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 3)),
        idempotencyKey: 'c2-d-open740',
      );
      void sellPart(String qty, String key, DateTime at) {
        final sell = cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-d',
          asset: g740,
          quantity: qty,
          amountToman: BigInt.from(500000000),
          actorId: actor,
          effectiveAt: at,
          tradeId: 't-$key',
          idempotencyKey: key,
        );
        final obl = sell.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:740',
        );
        expect(
          cmds
              .postDelivery(
                permissions: perms,
                workspaceId: ws,
                obligationId: obl.obligationId,
                quantity: qty,
                cashboxId: cash,
                actorId: actor,
                effectiveAt: at.add(const Duration(minutes: 1)),
                idempotencyKey: '$key-dlv',
              )
              .allowed,
          isTrue,
        );
      }

      sellPart('40', 'c2-d-s40', day.add(const Duration(hours: 4)));
      sellPart('60', 'c2-d-s60', day.add(const Duration(hours: 5)));
      final depleted = repo.memoryStore.costLayers.values
          .where((l) => l.assetIdentityKey == 'gold:740')
          .toList();
      expect(depleted, isNotEmpty);
      expect(depleted.every((l) => l.remainingQuantity == '0'), isTrue);
      expect(depleted.every((l) => l.carryingCostToman == BigInt.zero), isTrue);
      expect(
        repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: g740,
          ownershipFilter: ZarOwnershipKind.owned,
        ),
        '0',
      );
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
        expect(
          ZarAssetIdentity.silver(fineness: '925').key,
          startsWith('silver:'),
        );
        expect(ZarAssetIdentity.coin('emami').key, startsWith('coin:'));
      },
    );
  });

  group('F. COGS honesty + scope-aware cost (ACC-15/16)', () {
    test(
      'positive COGS; rounding-zero COGS; missing/mismatch block; scope honesty',
      () {
        final repo = boot();
        final live = ZarCanonicalLiveWriter(repo);
        final gold = ZarAssetIdentity.gold(fineness: '750');
        final cmds = ZarFinancialCommands(writer: live);
        final perms = ownerPerms();
        final queries = const ZarFinancialQueries();

        live.postContribution(
          cashboxId: cash,
          amountToman: BigInt.from(5000000000),
          actorId: actor,
          effectiveAt: day.subtract(const Duration(days: 1)),
          idempotencyKey: 'c2-f-cash',
        );

        // Positive valid COGS path.
        buyDeliver(
          cmds: cmds,
          perms: perms,
          asset: gold,
          tradeId: 't-c2-f-pos',
          qty: '100',
          amount: BigInt.from(1000000000),
          key: 'c2-f-pos',
          at: day,
        );
        final sellPos = cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-f',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(150000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 1)),
          tradeId: 't-c2-f-spos',
          idempotencyKey: 'c2-f-spos',
        );
        final sellObl = sellPos.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
        );
        final posDlv = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: sellObl.obligationId,
          quantity: '10',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 1, minutes: 1)),
          idempotencyKey: 'c2-f-spos-dlv',
        );
        expect(posDlv.allowed, isTrue);
        expect(
          repo.memoryStore.accountBalanceToman(
            repo.requireRole(ZarAccountSystemRole.cogs).accountId,
          ),
          BigInt.from(100000000),
        );
        final cogsLines = posDlv.value!.journals
            .expand((j) => j.lines)
            .where(
              (l) =>
                  l.accountId ==
                      repo.requireRole(ZarAccountSystemRole.cogs).accountId &&
                  l.debitToman > BigInt.zero,
            );
        expect(cogsLines, isNotEmpty);

        // Legitimate zero COGS from proportional floor rounding.
        final g925 = ZarAssetIdentity.gold(fineness: '999');
        live.postOpeningInventory(
          asset: g925,
          quantity: '1000000',
          carryingCostToman: BigInt.one,
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 2)),
          idempotencyKey: 'c2-f-zero-open',
        );
        final sellZ = cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-fz',
          asset: g925,
          quantity: '1',
          amountToman: BigInt.from(10),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 2, minutes: 5)),
          tradeId: 't-c2-f-z',
          idempotencyKey: 'c2-f-z',
        );
        final zObl = sellZ.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:999',
        );
        final zDlv = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: zObl.obligationId,
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 2, minutes: 6)),
          idempotencyKey: 'c2-f-z-dlv',
        );
        expect(zDlv.allowed, isTrue);
        final zCogs = zDlv.value!.journals.expand((j) => j.lines).where(
              (l) =>
                  l.accountId ==
                      repo.requireRole(ZarAccountSystemRole.cogs).accountId &&
                  l.debitToman > BigInt.zero,
            );
        expect(zCogs, isEmpty); // zero COGS omits journal lines by design
        expect(
          repo.memoryStore.costLayerForAsset('gold:999')!.carryingCostToman,
          BigInt.one,
        );

        // Owned physical without cost evidence — sale blocked; durable unchanged.
        final g800 = ZarAssetIdentity.gold(fineness: '800');
        final sellMiss = live.postTradeAgreement(
          personId: 'cust-fm',
          side: 'sell',
          asset: g800,
          quantity: '1',
          amountToman: BigInt.from(10000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 3)),
          tradeId: 't-c2-f-miss',
          idempotencyKey: 'c2-f-miss',
        );
        final missObl = sellMiss.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:800',
        );
        final eventsBefore = repo.memoryStore.events.length;
        final layersBefore = Map.of(repo.memoryStore.costLayers);
        final journalsBefore = repo.memoryStore.journals.length;
        expect(
          () => live.postDelivery(
            obligationId: missObl.obligationId,
            quantity: '1',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(hours: 3, minutes: 1)),
            idempotencyKey: 'c2-f-miss-dlv',
          ),
          throwsFormatException,
        );
        expect(repo.memoryStore.events.length, eventsBefore);
        expect(repo.memoryStore.costLayers.length, layersBefore.length);
        expect(repo.memoryStore.journals.length, journalsBefore);

        // Mismatched / unsafe cost layer vs owned qty — block, no market quote.
        expect(repo.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity, '90');
        repo.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity = '50';
        final sellBad = cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-fb',
          asset: gold,
          quantity: '1',
          amountToman: BigInt.from(10000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 4)),
          tradeId: 't-c2-f-mis',
          idempotencyKey: 'c2-f-mis',
        );
        final badObl = sellBad.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
        );
        final denied = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: badObl.obligationId,
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 4, minutes: 1)),
          idempotencyKey: 'c2-f-mis-dlv',
        );
        expect(denied.allowed, isFalse);
        // Restore layer for honesty fixture (in-memory only).
        repo.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity = '90';

        // Scope-aware honesty: confirmed 100g/1B + provisional 50g/600M.
        final repo2 = boot();
        final live2 = ZarCanonicalLiveWriter(repo2);
        final cmds2 = ZarFinancialCommands(writer: live2);
        live2.postContribution(
          cashboxId: cash,
          amountToman: BigInt.from(5000000000),
          actorId: actor,
          effectiveAt: day.subtract(const Duration(days: 1)),
          idempotencyKey: 'c2-f2-cash',
        );
        buyDeliver(
          cmds: cmds2,
          perms: perms,
          asset: gold,
          tradeId: 't-c2-f2-a',
          qty: '100',
          amount: BigInt.from(1000000000),
          key: 'c2-f2-a',
          at: day,
        );
        // Capture confirmed delivery event ids then demote second buy to provisional.
        buyDeliver(
          cmds: cmds2,
          perms: perms,
          asset: gold,
          tradeId: 't-c2-f2-b',
          qty: '50',
          amount: BigInt.from(600000000),
          key: 'c2-f2-b',
          at: day.add(const Duration(hours: 1)),
        );
        // Demote the second purchase delivery (+trade) to provisional.
        final provisionalKeys = repo2.memoryStore.idempotencyToEventId.keys
            .where((k) => k.startsWith('c2-f2-b'))
            .toList();
        for (final k in provisionalKeys) {
          final eid = repo2.memoryStore.idempotencyToEventId[k]!;
          repo2.memoryStore.eventSyncStatus[eid] =
              ZarAccountingLedgerStore.syncProvisional;
        }

        final confQty = repo2.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: gold,
          ownershipFilter: ZarOwnershipKind.owned,
          scope: ZarAccountingEffectScope.confirmed,
        );
        final opsQty = repo2.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: gold,
          ownershipFilter: ZarOwnershipKind.owned,
          scope: ZarAccountingEffectScope.operational,
        );
        expect(confQty, '100');
        expect(opsQty, '150');

        final opsHonesty = queries.projectCostBasisHonesty(
          foundationEnabled: true,
          accountingRepo: repo2,
          asset: gold,
          permissions: perms,
          workspaceId: ws,
          actorId: actor,
          scope: ZarAccountingEffectScope.operational,
        );
        expect(opsHonesty.value!.remainingQuantity, '150');
        expect(opsHonesty.value!.carryingCostToman, BigInt.from(1600000000));
        expect(opsHonesty.value!.labelsCurrentLayerAsConfirmedComplete, isFalse);
        expect(opsHonesty.value!.completeness, ZarReportCompleteness.incomplete);

        final confHonesty = queries.projectCostBasisHonesty(
          foundationEnabled: true,
          accountingRepo: repo2,
          asset: gold,
          permissions: perms,
          workspaceId: ws,
          actorId: actor,
          scope: ZarAccountingEffectScope.confirmed,
        );
        expect(confHonesty.value!.remainingQuantity, '100');
        expect(confHonesty.value!.carryingCostToman, isNull);
        expect(confHonesty.value!.labelsCurrentLayerAsConfirmedComplete, isFalse);
        expect(confHonesty.value!.completeness, ZarReportCompleteness.incomplete);

        final pos = queries.projectPurchasePosition(
          foundationEnabled: true,
          accountingRepo: repo2,
          personId: 'sup-c',
          tradeId: 't-c2-f2-a',
          asset: gold,
          permissions: perms,
          workspaceId: ws,
          actorId: actor,
          cashboxId: cash,
          scope: ZarAccountingEffectScope.confirmed,
        );
        expect(pos.value!.inventoryQuantity, '100');
        expect(pos.value!.carryingCostToman, isNull);
        expect(pos.value!.completeness, ZarReportCompleteness.incomplete);

        // Rejected cost effect must not become definitive carrying.
        final rejectedEid = repo2.memoryStore.idempotencyToEventId['c2-f2-b-dlv']!;
        repo2.memoryStore.eventSyncStatus[rejectedEid] =
            ZarAccountingLedgerStore.syncRejected;
        final afterReject = queries.projectCostBasisHonesty(
          foundationEnabled: true,
          accountingRepo: repo2,
          asset: gold,
          permissions: perms,
          workspaceId: ws,
          actorId: actor,
          scope: ZarAccountingEffectScope.confirmed,
        );
        expect(afterReject.value!.carryingCostToman, isNull);
        expect(afterReject.value!.completeness, ZarReportCompleteness.incomplete);

        // Sensitive permission gate.
        final member = ZarUserPermissionSnapshot(
          userId: actor,
          workspaceId: ws,
          role: 'member',
          canViewSensitiveFinancial: false,
          canPostManualJournal: false,
          canManageMembers: false,
          canViewProfessionalReports: false,
        );
        final deniedView = queries.projectCostBasisHonesty(
          foundationEnabled: true,
          accountingRepo: repo2,
          asset: gold,
          permissions: member,
          workspaceId: ws,
          actorId: actor,
        );
        expect(deniedView.isUnavailable, isTrue);
      },
    );
  });

  group('G. backup restore round-trip (ACC-15)', () {
    test(
      'restore into disposable DB; qty/cost/journals/COGS; idempotent replay',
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

        final beforeDeny = durableJson(db);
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
        expect(durableJson(db), beforeDeny);

        final backup = db.exportBackup(ws);
        expect((backup['costBasis'] as Map)['rows'], isNotEmpty);
        expect((backup['journals'] as Map)['rows'], isNotEmpty);
        expect((backup['fulfilments'] as Map)['rows'], isNotEmpty);
        expect((backup['receipts'] as Map)['rows'], isNotEmpty);

        // Real restore into a separate disposable SQLite database.
        final dst = await ZarAccountingSqlite.openUnifiedMemory();
        addTearDown(dst.close);
        dst.restoreBackup(backup, targetWorkspaceId: ws);
        final repoDst = ZarPersistentAccountingRepository(
          db: dst,
          workspaceId: ws,
          enqueueOutbox: true,
        );
        repoDst.bootstrap(
          cashboxIds: const [cash, cash2],
          actorId: actor,
          authorizeActorToPost: true,
        );

        expect(
          repoDst.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity,
          '100',
        );
        expect(
          repoDst.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
          BigInt.from(1000000000),
        );
        expect(
          repoDst.memoryStore.cashboxQuantity(
            cashboxId: cash,
            identity: gold,
            ownershipFilter: ZarOwnershipKind.owned,
          ),
          '100',
        );
        expect(repoDst.memoryStore.journals, isNotEmpty);
        expect(repoDst.memoryStore.obligations, isNotEmpty);
        expect(repoDst.memoryStore.obligationFulfilments, isNotEmpty);
        expect(repoDst.memoryStore.receiptByIdempotencyKey, isNotEmpty);

        // Subsequent sale COGS after restore uses restored carrying.
        final cmdsDst = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repoDst));
        final sell = cmdsDst.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-g',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(150000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 3)),
          tradeId: 't-c2-g-sell',
          idempotencyKey: 'c2-g-sell',
        );
        final sellObl = sell.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:750',
        );
        final sellDlv = cmdsDst.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: sellObl.obligationId,
          quantity: '10',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 3, minutes: 1)),
          idempotencyKey: 'c2-g-sell-dlv',
        );
        expect(sellDlv.allowed, isTrue);
        expect(
          repoDst.memoryStore.accountBalanceToman(
            repoDst.requireRole(ZarAccountSystemRole.cogs).accountId,
          ),
          BigInt.from(100000000),
        );
        expect(
          repoDst.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity,
          '90',
        );
        expect(
          repoDst.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
          BigInt.from(900000000),
        );

        // Idempotent replay of restored delivery key (already fulfilled).
        final replay = cmdsDst.postDelivery(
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
          repoDst.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity,
          '90',
        );
      },
    );
  });

  group('H. canonical units, cost reconciliation, sensitive profit', () {
    test('mithqal posts as grams; gram input is not converted again', () {
      final repo = boot();
      final live = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final other = ZarAssetIdentity.gold(fineness: '740');
      const cost = 1000;

      final trade = live.postTradeAgreement(
        personId: 'sup-m',
        side: 'buy',
        asset: gold,
        quantity: '1',
        unit: 'mithqal',
        amountToman: BigInt.from(cost),
        actorId: actor,
        effectiveAt: day,
        tradeId: 't-mithqal',
        idempotencyKey: 'c2-h-m1',
      );
      final obl = trade.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == 'gold:750',
      );
      expect(obl.originalQuantity, '4.6083');
      expect(obl.unitLabel, 'gram');
      expect(trade.event.payloadFingerprint, isNotEmpty);

      live.postDelivery(
        obligationId: obl.obligationId,
        quantity: '1',
        unit: 'mithqal',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
        idempotencyKey: 'c2-h-m1-dlv',
      );
      expect(
        repo.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity,
        '4.6083',
      );
      expect(
        repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
        BigInt.from(cost),
      );
      expect(
        repo.memoryStore.movements.values.any(
          (m) => m.assetIdentity.key == 'gold:750' && m.quantityDelta == '4.6083',
        ),
        isTrue,
      );

      live.postOpeningInventory(
        asset: other,
        quantity: '4.6083',
        unit: 'gram',
        carryingCostToman: BigInt.from(cost),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c2-h-gram',
      );
      expect(
        repo.memoryStore.costLayerForAsset('gold:740')!.remainingQuantity,
        repo.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity,
      );
      expect(
        repo.memoryStore.costLayerForAsset('gold:740')!.carryingCostToman,
        repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
      );

      final ten = ZarAssetIdentity.gold(fineness: '999');
      live.postOpeningInventory(
        asset: ten,
        quantity: '10',
        unit: 'mithqal',
        carryingCostToman: BigInt.from(cost),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c2-h-m10',
      );
      expect(
        repo.memoryStore.costLayerForAsset('gold:999')!.remainingQuantity,
        '46.083',
      );
    });

    test('caller scale cannot widen USD; unknown currency fails closed; catalog custom kept', () {
      final repo = boot();
      final live = ZarCanonicalLiveWriter(repo);
      final before = repo.memoryStore.events.length;

      expect(
        () => live.repo.post(
          ZarPostAccountingCommand(
            workspaceId: ws,
            idempotencyKey: 'c2-h-scale',
            actorId: actor,
            economicType: ZarSettlementEconomicType.tradeAgreement,
            effectiveAt: day,
            payload: {
              'personId': 'sup-fx',
              'side': 'buy',
              'assetIdentityKey': 'currency:USD',
              'quantity': '100.251',
              'unit': 'USD',
              'amountToman': '1000',
              'minorUnitScale': 5,
              'tradeId': 't-scale',
            },
          ),
        ),
        throwsFormatException,
      );
      expect(
        () => live.postTradeAgreement(
          personId: 'sup-fx',
          side: 'buy',
          asset: ZarAssetIdentity.currency('ZZZ'),
          quantity: '10',
          amountToman: BigInt.from(1000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-zzz',
          idempotencyKey: 'c2-h-zzz',
        ),
        throwsFormatException,
      );
      expect(repo.memoryStore.events.length, before);

      expect(
        () => live.postTradeAgreement(
          personId: 'sup-fx',
          side: 'buy',
          asset: ZarAssetIdentity.currency('CHF'),
          quantity: '10.25',
          amountToman: BigInt.from(1000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-chf-early',
          idempotencyKey: 'c2-h-chf-early',
        ),
        throwsFormatException,
      );
      repo.memoryStore.trustConfiguredCurrencies(const ['CHF']);
      final chf = live.postTradeAgreement(
        personId: 'sup-fx',
        side: 'buy',
        asset: ZarAssetIdentity.currency('CHF'),
        quantity: '10.25',
        amountToman: BigInt.from(1000),
        actorId: actor,
        effectiveAt: day,
        tradeId: 't-chf',
        idempotencyKey: 'c2-h-chf',
      );
      expect(
        chf.obligationsCreated
            .firstWhere((o) => o.assetIdentity.key == 'currency:CHF')
            .originalQuantity,
        '10.25',
      );
      expect(
        () => live.postTradeAgreement(
          personId: 'sup-fx',
          side: 'buy',
          asset: ZarAssetIdentity.currency('CHF'),
          quantity: '10.251',
          amountToman: BigInt.from(1000),
          actorId: actor,
          effectiveAt: day,
          tradeId: 't-chf-bad',
          idempotencyKey: 'c2-h-chf-bad',
        ),
        throwsFormatException,
      );
    });

    test('mismatched, rejected, conflict and missing cost stay undisclosed', () {
      final queries = const ZarFinancialQueries();
      final perms = ownerPerms();
      final gold = ZarAssetIdentity.gold(fineness: '750');

      final clean = boot();
      final cleanLive = ZarCanonicalLiveWriter(clean);
      cleanLive.postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c2-h-ack',
      );
      final ack = queries.projectCostBasisHonesty(
        foundationEnabled: true,
        accountingRepo: clean,
        asset: gold,
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        scope: ZarAccountingEffectScope.confirmed,
      );
      expect(ack.value!.remainingQuantity, '100');
      expect(ack.value!.carryingCostToman, BigInt.from(1000000000));
      expect(ack.value!.labelsCurrentLayerAsConfirmedComplete, isTrue);

      final mismatch = boot();
      ZarCanonicalLiveWriter(mismatch).postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c2-h-mis',
      );
      mismatch.memoryStore.costLayerForAsset('gold:750')!.remainingQuantity = '150';
      for (final scope in ZarAccountingEffectScope.values) {
        final read = queries.projectCostBasisHonesty(
          foundationEnabled: true,
          accountingRepo: mismatch,
          asset: gold,
          permissions: perms,
          workspaceId: ws,
          actorId: actor,
          scope: scope,
        );
        expect(read.value!.remainingQuantity, '100');
        expect(read.value!.carryingCostToman, isNull);
        expect(read.value!.completeness, ZarReportCompleteness.incomplete);
      }

      final mixed = boot();
      final mixedLive = ZarCanonicalLiveWriter(mixed);
      mixedLive.postOpeningInventory(
        asset: gold,
        quantity: '100',
        carryingCostToman: BigInt.from(1000000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'c2-h-base',
      );
      mixedLive.postOpeningInventory(
        asset: gold,
        quantity: '50',
        carryingCostToman: BigInt.from(600000000),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 1)),
        idempotencyKey: 'c2-h-prov',
      );
      final provId = mixed.memoryStore.idempotencyToEventId['c2-h-prov']!;
      mixed.memoryStore.eventSyncStatus[provId] =
          ZarAccountingLedgerStore.syncProvisional;
      final ops = queries.projectCostBasisHonesty(
        foundationEnabled: true,
        accountingRepo: mixed,
        asset: gold,
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        scope: ZarAccountingEffectScope.operational,
      );
      expect(ops.value!.remainingQuantity, '150');
      expect(ops.value!.carryingCostToman, BigInt.from(1600000000));
      expect(ops.value!.labelsCurrentLayerAsConfirmedComplete, isFalse);
      final conf = queries.projectCostBasisHonesty(
        foundationEnabled: true,
        accountingRepo: mixed,
        asset: gold,
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        scope: ZarAccountingEffectScope.confirmed,
      );
      expect(conf.value!.remainingQuantity, '100');
      expect(conf.value!.carryingCostToman, isNull);

      mixed.memoryStore.eventSyncStatus[provId] =
          ZarAccountingLedgerStore.syncRejected;
      final rejected = queries.projectCostBasisHonesty(
        foundationEnabled: true,
        accountingRepo: mixed,
        asset: gold,
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
      );
      expect(rejected.value!.remainingQuantity, '100');
      expect(rejected.value!.carryingCostToman, isNull);

      mixed.memoryStore.eventSyncStatus[provId] =
          ZarAccountingLedgerStore.syncConflict;
      final conflict = queries.projectCostBasisHonesty(
        foundationEnabled: true,
        accountingRepo: mixed,
        asset: gold,
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        scope: ZarAccountingEffectScope.confirmed,
      );
      expect(conflict.value!.carryingCostToman, isNull);
      expect(conflict.value!.completeness, ZarReportCompleteness.incomplete);

      mixed.memoryStore.eventSyncStatus.remove(provId);
      final missing = queries.projectCostBasisHonesty(
        foundationEnabled: true,
        accountingRepo: mixed,
        asset: gold,
        permissions: perms,
        workspaceId: ws,
        actorId: actor,
        scope: ZarAccountingEffectScope.operational,
      );
      expect(missing.value!.carryingCostToman, isNull);
      expect(missing.value!.remainingQuantity, isNot('150'));
    });

    test('member without sensitive view gets no profit and no carrying', () {
      final repo = boot();
      final live = ZarCanonicalLiveWriter(repo);
      final gold = ZarAssetIdentity.gold(fineness: '750');
      final cmds = ZarFinancialCommands(writer: live);
      final owner = ownerPerms();
      buyDeliver(
        cmds: cmds,
        perms: owner,
        asset: gold,
        tradeId: 't-c2-h-p',
        qty: '100',
        amount: BigInt.from(1000000000),
        key: 'c2-h-p',
        at: day,
      );
      final sell = cmds.postSaleAgreement(
        permissions: owner,
        workspaceId: ws,
        personId: 'cust-h',
        asset: gold,
        quantity: '10',
        amountToman: BigInt.from(200000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(hours: 2)),
        tradeId: 't-c2-h-s',
        idempotencyKey: 'c2-h-s',
      );
      final sellObl = sell.value!.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == 'gold:750',
      );
      expect(
        cmds
            .postDelivery(
              permissions: owner,
              workspaceId: ws,
              obligationId: sellObl.obligationId,
              quantity: '10',
              cashboxId: cash,
              actorId: actor,
              effectiveAt: day.add(const Duration(hours: 2, minutes: 1)),
              idempotencyKey: 'c2-h-s-dlv',
            )
            .allowed,
        isTrue,
      );

      final queries = const ZarFinancialQueries();
      final ownerPos = queries.projectPurchasePosition(
        foundationEnabled: true,
        accountingRepo: repo,
        personId: 'sup-c',
        tradeId: 't-c2-h-p',
        asset: gold,
        permissions: owner,
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
        scope: ZarAccountingEffectScope.confirmed,
      );
      expect(ownerPos.value!.carryingCostToman, BigInt.from(900000000));
      expect(ownerPos.value!.periodProfitToman, BigInt.from(100000000));

      final member = ZarUserPermissionSnapshot(
        userId: actor,
        workspaceId: ws,
        role: 'member',
        canViewSensitiveFinancial: false,
        canPostManualJournal: false,
        canManageMembers: false,
        canViewProfessionalReports: false,
      );
      final memberPos = queries.projectPurchasePosition(
        foundationEnabled: true,
        accountingRepo: repo,
        personId: 'sup-c',
        tradeId: 't-c2-h-p',
        asset: gold,
        permissions: member,
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
      );
      expect(memberPos.value!.inventoryQuantity, '90');
      expect(memberPos.value!.carryingCostToman, isNull);
      expect(memberPos.value!.periodProfitToman, isNull);
      expect(
        queries
            .projectCostBasisHonesty(
              foundationEnabled: true,
              accountingRepo: repo,
              asset: gold,
              permissions: member,
              workspaceId: ws,
              actorId: actor,
            )
            .isUnavailable,
        isTrue,
      );
    });
  });

  group('I. sale uses full operational reconciliation (ACC-12–17)', () {
    test(
      'equal qty with contaminated carrying 1066666667 blocks the next sale',
      () async {
        final gold = ZarAssetIdentity.gold(fineness: '750');
        final perms = ownerPerms();
        final cmdsFor = ZarFinancialCommands.new;

        // Clean acknowledged sale still posts. Independent COGS: 1B * 10 / 100.
        final clean = boot();
        final cleanLive = ZarCanonicalLiveWriter(clean);
        final cleanCmds = cmdsFor(writer: cleanLive);
        cleanLive.postOpeningInventory(
          asset: gold,
          quantity: '100',
          carryingCostToman: BigInt.from(1000000000),
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'c2-i-clean-open',
        );
        final cleanSell = cleanCmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-i-clean',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(200000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 1)),
          tradeId: 't-c2-i-clean',
          idempotencyKey: 'c2-i-clean-s',
        );
        expect(cleanSell.allowed, isTrue);
        final cleanObl = cleanSell.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == gold.key,
        );
        expect(
          cleanCmds
              .postDelivery(
                permissions: perms,
                workspaceId: ws,
                obligationId: cleanObl.obligationId,
                quantity: '10',
                cashboxId: cash,
                actorId: actor,
                effectiveAt: day.add(const Duration(hours: 1, minutes: 1)),
                idempotencyKey: 'c2-i-clean-dlv',
              )
              .allowed,
          isTrue,
        );
        final cleanLayer = clean.memoryStore.costLayerForAsset(gold.key)!;
        expect(cleanLayer.remainingQuantity, '90');
        expect(cleanLayer.carryingCostToman, BigInt.from(900000000));

        // Provisional purchase still consistent with the layer: sale is allowed.
        // Independent COGS: 1.6B * 10 / 150 = 106666666; carry 1493333334; qty 140.
        final prov = boot();
        final provLive = ZarCanonicalLiveWriter(prov);
        final provCmds = cmdsFor(writer: provLive);
        provLive.postOpeningInventory(
          asset: gold,
          quantity: '100',
          carryingCostToman: BigInt.from(1000000000),
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'c2-i-prov-open',
        );
        final provBuy = provCmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-i-prov',
          asset: gold,
          quantity: '50',
          amountToman: BigInt.from(600000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 2)),
          tradeId: 't-c2-i-prov-b',
          idempotencyKey: 'c2-i-prov-b',
        );
        expect(provBuy.allowed, isTrue);
        final provBuyObl = provBuy.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == gold.key,
        );
        final provDlv = provCmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: provBuyObl.obligationId,
          quantity: '50',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 2, minutes: 1)),
          idempotencyKey: 'c2-i-prov-b-dlv',
        );
        expect(provDlv.allowed, isTrue);
        prov.memoryStore.eventSyncStatus[provDlv.value!.event.eventId] =
            ZarAccountingLedgerStore.syncProvisional;
        final beforeProvSale = ZarCostLayerReconciliation.reconcile(
          store: prov.memoryStore,
          asset: gold,
          scope: ZarAccountingEffectScope.operational,
        );
        expect(beforeProvSale.contaminated, isFalse);
        expect(beforeProvSale.scopedQuantity, '150');
        expect(beforeProvSale.carryingCostToman, BigInt.from(1600000000));
        final provSell = provCmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-i-prov',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(200000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 3)),
          tradeId: 't-c2-i-prov-s',
          idempotencyKey: 'c2-i-prov-s',
        );
        expect(provSell.allowed, isTrue);
        final provSellObl = provSell.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == gold.key,
        );
        expect(
          provCmds
              .postDelivery(
                permissions: perms,
                workspaceId: ws,
                obligationId: provSellObl.obligationId,
                quantity: '10',
                cashboxId: cash,
                actorId: actor,
                effectiveAt: day.add(const Duration(hours: 3, minutes: 1)),
                idempotencyKey: 'c2-i-prov-s-dlv',
              )
              .allowed,
          isTrue,
        );
        final provLayer = prov.memoryStore.costLayerForAsset(gold.key)!;
        expect(provLayer.remainingQuantity, '140');
        expect(provLayer.carryingCostToman, BigInt.from(1493333334));

        // Confirmed 100g/1B, provisional buy 50g/600M, provisional sell 50g,
        // then both provisional effects rejected. Operational qty returns to
        // 100g while the mutable layer still holds 1,066,666,667.
        // Independent: COGS = 1_600_000_000 * 50 ~/ 150 = 533_333_333;
        // remaining carrying = 1_066_666_667.
        final pair = await bootOutbox();
        final repo = pair.repo;
        final db = pair.db;
        final live = ZarCanonicalLiveWriter(repo);
        final cmds = cmdsFor(writer: live);
        void stamp(String eventId, String status) {
          repo.memoryStore.eventSyncStatus[eventId] = status;
          db.markEventSyncStatus(eventId, status);
        }

        final opening = live.postOpeningInventory(
          asset: gold,
          quantity: '100',
          carryingCostToman: BigInt.from(1000000000),
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'c2-i-open',
        );
        stamp(
          opening.event.eventId,
          ZarAccountingLedgerStore.syncAcknowledged,
        );

        final buy = cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'sup-i',
          asset: gold,
          quantity: '50',
          amountToman: BigInt.from(600000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 4)),
          tradeId: 't-c2-i-b',
          idempotencyKey: 'c2-i-b',
        );
        expect(buy.allowed, isTrue);
        final buyObl = buy.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == gold.key,
        );
        final buyDlv = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: buyObl.obligationId,
          quantity: '50',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 4, minutes: 1)),
          idempotencyKey: 'c2-i-b-dlv',
        );
        expect(buyDlv.allowed, isTrue);

        final sell = cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-i',
          asset: gold,
          quantity: '50',
          amountToman: BigInt.from(800000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 5)),
          tradeId: 't-c2-i-s',
          idempotencyKey: 'c2-i-s',
        );
        expect(sell.allowed, isTrue);
        final sellObl = sell.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == gold.key,
        );
        final sellDlv = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: sellObl.obligationId,
          quantity: '50',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 5, minutes: 1)),
          idempotencyKey: 'c2-i-s-dlv',
        );
        expect(sellDlv.allowed, isTrue, reason: 'provisional-consistent sale');
        final contaminated = repo.memoryStore.costLayerForAsset(gold.key)!;
        expect(contaminated.remainingQuantity, '100');
        expect(contaminated.carryingCostToman, BigInt.from(1066666667));

        stamp(buy.value!.event.eventId, ZarAccountingLedgerStore.syncRejected);
        stamp(buyDlv.value!.event.eventId, ZarAccountingLedgerStore.syncRejected);
        stamp(sell.value!.event.eventId, ZarAccountingLedgerStore.syncRejected);
        stamp(
          sellDlv.value!.event.eventId,
          ZarAccountingLedgerStore.syncRejected,
        );

        final found = ZarCostLayerReconciliation.reconcile(
          store: repo.memoryStore,
          asset: gold,
          scope: ZarAccountingEffectScope.operational,
        );
        expect(found.scopedQuantity, '100');
        expect(found.contaminated, isTrue);
        expect(found.carryingCostToman, isNull);
        expect(
          ZarCostLayerReconciliation.quantitiesMatch(
            found.scopedQuantity,
            contaminated.remainingQuantity,
          ),
          isTrue,
        );
        expect(contaminated.carryingCostToman, BigInt.from(1066666667));

        final later = cmds.postSaleAgreement(
          permissions: perms,
          workspaceId: ws,
          personId: 'cust-i2',
          asset: gold,
          quantity: '10',
          amountToman: BigInt.from(150000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 6)),
          tradeId: 't-c2-i-later',
          idempotencyKey: 'c2-i-later',
        );
        expect(later.allowed, isTrue);
        final laterObl = later.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == gold.key,
        );
        final before = durableJson(db);
        final denied = cmds.postDelivery(
          permissions: perms,
          workspaceId: ws,
          obligationId: laterObl.obligationId,
          quantity: '10',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(hours: 6, minutes: 1)),
          idempotencyKey: 'c2-i-later-dlv',
        );
        expect(denied.allowed, isFalse);
        expect(denied.denialCode, 'domain_rejected');
        expect(durableJson(db), before);
        final still = repo.memoryStore.costLayerForAsset(gold.key)!;
        expect(still.remainingQuantity, '100');
        expect(still.carryingCostToman, BigInt.from(1066666667));
      },
    );
  });
}
