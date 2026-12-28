import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_local_repository.dart';
import 'package:flutter_app/data/local/zar_melted_lot_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/local/zar_sync_outbox.dart';
import 'package:flutter_app/data/pocketbase/zar_cloud_offline_repository.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_client.dart';
import 'package:flutter_app/data/pocketbase/zar_pocketbase_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_app/domain/industry/zar_enabled_trading_assets.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// Independent C4 oracles. Expected values are precomputed — not derived from
/// the engine under test.
void main() {
  const labWs = 'lab-c4-noloss';
  const commercialWs = 'ws-c4-commercial';
  const actor = 'owner-c4';
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 21, 10);

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });
  tearDown(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingSqlite.resetMeltedAssayClockForTest();
  });

  ZarUserPermissionSnapshot owner(String ws) =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  ZarWorkspaceCapabilities meltedCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.meltedGold},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [
        ZarAssetIdentity.gold(fineness: '750'),
        ZarAssetIdentity.gold(fineness: '740'),
        ZarAssetIdentity.gold(fineness: '1000'),
      ],
      defaultTradingAssetKey: 'gold:750',
      displayOrderKeys: const ['gold:750', 'gold:740', 'gold:1000'],
    ),
  );

  Future<
    ({
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarFinancialCommands cmds,
      ZarCanonicalLiveWriter writer,
      ZarMeltedLotRepository lots,
    })
  >
  boot({
    required String ws,
    bool authorizeLab = false,
    String? path,
    bool? disposableLabFixture,
  }) async {
    final useFixture =
        disposableLabFixture ??
        ZarC4NoLossPolicy.isDisposableLabWorkspaceId(ws);
    final ZarAccountingSqlite db;
    if (path == null) {
      db = useFixture
          ? await ZarAccountingSqlite.openDisposableC4LabFixtureMemory()
          : await ZarAccountingSqlite.openUnifiedMemory();
    } else {
      db = useFixture
          ? await ZarAccountingSqlite.openDisposableC4LabFixtureFile(path)
          : await ZarAccountingSqlite.openUnifiedFile(path);
    }
    db.saveIndustryConfig(ws, meltedCaps().toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    if (authorizeLab) {
      repo.authorizeC4Lab();
    }
    final writer = ZarCanonicalLiveWriter(repo);
    final cmds = ZarFinancialCommands(
      writer: writer,
      industryAuthority: ZarLocalIndustryTradingAuthority(
        loadCapabilities: (id) {
          final raw = db.loadIndustryConfig(id);
          if (raw == null) return null;
          return ZarWorkspaceCapabilities.fromMap(raw);
        },
      ),
    );
    return (
      db: db,
      repo: repo,
      cmds: cmds,
      writer: writer,
      lots: ZarMeltedLotRepository(db, workspaceId: ws),
    );
  }

  void createLot({
    required ZarMeltedLotRepository lots,
    required String ws,
    required String lotId,
    required String grams,
    required String fineness,
    ZarOwnershipKind ownership = ZarOwnershipKind.owned,
  }) {
    lots.createLot(
      record: ZarMeltedLotRecord(
        workspaceId: ws,
        lotId: lotId,
        economicAssetKey: 'gold:$fineness',
        observationalAlloyGrams: grams,
        declaredFineness: fineness,
        ownership: ownership,
        cashboxId: cash,
        actorId: actor,
        createdAt: day,
      ),
      actorId: actor,
      trustedPermissions: owner(ws),
    );
  }

  String goldReceiveObl(ZarPostingReceipt receipt, String key) => receipt
      .obligationsCreated
      .firstWhere((o) => o.assetIdentity.key == key)
      .obligationId;

  void receiveOwned({
    required dynamic h,
    required String ws,
    required String lotId,
    required String grams,
    required String fineness,
    required BigInt cost,
    required String tradeId,
    ZarOwnershipKind ownership = ZarOwnershipKind.owned,
  }) {
    createLot(
      lots: h.lots,
      ws: ws,
      lotId: lotId,
      grams: grams,
      fineness: fineness,
      ownership: ownership,
    );
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(ws),
      workspaceId: ws,
      personId: 'sup-$tradeId',
      asset: ZarAssetIdentity.gold(fineness: fineness),
      quantity: grams,
      amountToman: cost,
      actorId: actor,
      effectiveAt: day,
      tradeId: tradeId,
      idempotencyKey: '$tradeId-a',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final recv = h.cmds.postDelivery(
      permissions: owner(ws),
      workspaceId: ws,
      obligationId: goldReceiveObl(buy.value!, 'gold:$fineness'),
      quantity: grams,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: '$tradeId-d',
      meltedLotId: lotId,
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
  }

  Future<void> seedW2Opening(dynamic h, String ws) async {
    h.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(2000000000),
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'c4-cash',
    );
    receiveOwned(
      h: h,
      ws: ws,
      lotId: 'L740',
      grams: '150',
      fineness: '740',
      cost: BigInt.from(1500000000),
      tradeId: 'src',
    );
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '26',
      carryingCostToman: BigInt.from(260000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'dst-open-$ws',
    );
  }

  Map<String, Object?> freeze(
    String ws,
    ZarAccountingSqlite db,
    ZarPersistentAccountingRepository repo,
  ) {
    final backup = db.exportBackup(ws);
    var lineCount = 0;
    for (final j in repo.memoryStore.journals.values) {
      lineCount += j.lines.length;
    }
    return {
      'events': repo.memoryStore.events.length,
      'journals': repo.memoryStore.journals.length,
      'lines': lineCount,
      'movements': repo.memoryStore.movements.length,
      'outbox': ((backup['ops'] as Map)['syncOutbox'] as List).length,
      'bindings': db.loadMeltedLotBindings(ws).length,
      'lots': db.loadMeltedLotsInternal(ws).length,
      'provenance': db.loadC4PolicyProvenance(ws).length,
      'durable': backup,
    };
  }

  void expectFrozen(Map<String, Object?> after, Map<String, Object?> before) {
    expect(after['durable'], before['durable']);
    expect(after['events'], before['events']);
    expect(after['bindings'], before['bindings']);
    expect(after['lots'], before['lots']);
    expect(after['provenance'], before['provenance']);
    expect(after['outbox'], before['outbox']);
  }

  BigInt carrying(dynamic repo, String key) =>
      repo.memoryStore.costLayerForAsset(key)?.carryingCostToman ?? BigInt.zero;

  String poolQty(dynamic repo, String key) =>
      repo.memoryStore.costLayerForAsset(key)?.remainingQuantity ?? '0';

  BigInt inventoryGold(dynamic repo) {
    final acct = repo.memoryStore.requireRole('inventory_gold');
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final j in repo.memoryStore.journals.values) {
      for (final line in j.lines) {
        if (line.accountId != acct.accountId) continue;
        debit += line.debitToman;
        credit += line.creditToman;
      }
    }
    return debit - credit;
  }

  ZarFinancialCommandResult<ZarPostingReceipt> transform(
    dynamic h, {
    required String ws,
    String sourceLotId = 'L740',
    String destLotId = 'L750C',
    String sourceGrams = '75',
    String destGrams = '74',
    String sourceF = '740',
    String destF = '750',
    String key = 'w2',
    String policyVersion = 'v0.2',
    Map<String, Object?> extra = const {},
  }) => h.cmds.postNoLossFinenessTransformation(
    permissions: owner(ws),
    workspaceId: ws,
    sourceLotId: sourceLotId,
    destLotId: destLotId,
    sourceAlloyGrams: sourceGrams,
    destAlloyGrams: destGrams,
    sourceFineness: sourceF,
    destFineness: destF,
    cashboxId: cash,
    actorId: actor,
    effectiveAt: day.add(const Duration(minutes: 5)),
    reason: 'تبدیل بدون زیان آزمایشگاهی',
    policyVersion: policyVersion,
    idempotencyKey: key,
    extraPayload: extra,
  );

  test('W1 display-only 100g@740 posts nothing', () async {
    final h = await boot(ws: labWs, authorizeLab: true);
    await seedW2Opening(h, labWs);
    final before = freeze(labWs, h.db, h.repo);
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
    expectFrozen(freeze(labWs, h.db, h.repo), before);
    h.db.close();
  });

  test('W2 exact no-loss 75@740 → 74@750 transfers pooled carrying', () async {
    final h = await boot(ws: labWs, authorizeLab: true);
    await seedW2Opening(h, labWs);
    final before = freeze(labWs, h.db, h.repo);
    final invBefore = inventoryGold(h.repo);
    final cashBefore = poolQty(h.repo, 'currency:TOMAN');
    final posted = transform(h, ws: labWs);
    expect(posted.allowed, isTrue, reason: posted.denialFa);
    expect(h.repo.meltedLotRemainingGrams('L740'), '75');
    expect(h.repo.meltedLotRemainingGrams('L750C'), '74');
    expect(poolQty(h.repo, 'gold:740'), '75');
    expect(carrying(h.repo, 'gold:740'), BigInt.from(750000000));
    expect(poolQty(h.repo, 'gold:750'), '100');
    expect(carrying(h.repo, 'gold:750'), BigInt.from(1010000000));
    expect(
      carrying(h.repo, 'gold:740') + carrying(h.repo, 'gold:750'),
      BigInt.from(1760000000),
    );
    expect(inventoryGold(h.repo), invBefore);
    expect(poolQty(h.repo, 'currency:TOMAN'), cashBefore);
    final journal = posted.value!.journals.single;
    expect(journal.lines, hasLength(2));
    expect(
      journal.lines.fold<BigInt>(BigInt.zero, (s, l) => s + l.debitToman),
      BigInt.from(750000000),
    );
    expect(
      journal.lines.fold<BigInt>(BigInt.zero, (s, l) => s + l.creditToman),
      BigInt.from(750000000),
    );
    expect(posted.value!.obligationsCreated, isEmpty);
    expect(
      freeze(labWs, h.db, h.repo)['events'] as int,
      (before['events'] as int) + 1,
    );
    expect(
      freeze(labWs, h.db, h.repo)['outbox'] as int,
      (before['outbox'] as int) + 1,
    );
    final child = h.db.loadMeltedLotInternal(
      workspaceId: labWs,
      lotId: 'L750C',
    );
    expect(child!.originalLotId, 'L740');
    expect(h.db.loadC4PolicyProvenance(labWs), hasLength(1));
    expect(h.db.loadC4PolicyProvenance(labWs).single.policyVersion, 'v0.2');
    expect(
      h.db.loadC4PolicyProvenance(labWs).single.allocatedCarryingToman,
      '750000000',
    );
    h.db.close();
  });

  test('W3 fractional 37.5@740 → 37@750', () async {
    final h = await boot(ws: labWs, authorizeLab: true);
    await seedW2Opening(h, labWs);
    final posted = transform(
      h,
      ws: labWs,
      sourceGrams: '37.5',
      destGrams: '37',
      destLotId: 'L750C3',
      key: 'w3',
    );
    expect(posted.allowed, isTrue, reason: posted.denialFa);
    expect(h.repo.meltedLotRemainingGrams('L740'), '112.5');
    expect(carrying(h.repo, 'gold:740'), BigInt.from(1125000000));
    expect(poolQty(h.repo, 'gold:750'), '63');
    expect(carrying(h.repo, 'gold:750'), BigInt.from(635000000));
    expect(
      carrying(h.repo, 'gold:740') + carrying(h.repo, 'gold:750'),
      BigInt.from(1760000000),
    );
    expect(
      posted.value!.journals.single.lines.fold<BigInt>(
        BigInt.zero,
        (s, l) => s + l.debitToman,
      ),
      BigInt.from(375000000),
    );
    h.db.close();
  });

  test('W4 full depletion transfers residual carrying', () async {
    final h = await boot(ws: labWs, authorizeLab: true);
    await seedW2Opening(h, labWs);
    final posted = transform(
      h,
      ws: labWs,
      sourceGrams: '150',
      destGrams: '148',
      destLotId: 'L750C4',
      key: 'w4',
    );
    expect(posted.allowed, isTrue, reason: posted.denialFa);
    expect(h.repo.meltedLotRemainingGrams('L740'), '0');
    expect(poolQty(h.repo, 'gold:740'), '0');
    expect(
      h.repo.memoryStore.costLayers.values
          .firstWhere((l) => l.assetIdentityKey == 'gold:740')
          .carryingCostToman,
      BigInt.zero,
    );
    expect(poolQty(h.repo, 'gold:750'), '174');
    expect(carrying(h.repo, 'gold:750'), BigInt.from(1760000000));
    h.db.close();
  });

  test('W4-R floor residual then full depletion', () async {
    final h = await boot(ws: labWs, authorizeLab: true);
    h.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(1000),
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'c4-cash-r',
    );
    receiveOwned(
      h: h,
      ws: labWs,
      lotId: 'L740',
      grams: '150',
      fineness: '740',
      cost: BigInt.from(11),
      tradeId: 'src-r',
    );
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.gold(fineness: '750'),
      quantity: '26',
      carryingCostToman: BigInt.from(260),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'dst-r-open',
    );
    final first = transform(h, ws: labWs, key: 'w4r-1');
    expect(first.allowed, isTrue, reason: first.denialFa);
    expect(poolQty(h.repo, 'gold:740'), '75');
    expect(carrying(h.repo, 'gold:740'), BigInt.from(6));
    expect(poolQty(h.repo, 'gold:750'), '100');
    expect(carrying(h.repo, 'gold:750'), BigInt.from(265));
    final second = transform(
      h,
      ws: labWs,
      sourceGrams: '75',
      destGrams: '74',
      destLotId: 'L750C2',
      key: 'w4r-2',
    );
    expect(second.allowed, isTrue, reason: second.denialFa);
    expect(h.repo.meltedLotRemainingGrams('L740'), '0');
    expect(
      h.repo.memoryStore.costLayers.values
          .firstWhere((l) => l.assetIdentityKey == 'gold:740')
          .carryingCostToman,
      BigInt.zero,
    );
    expect(poolQty(h.repo, 'gold:750'), '174');
    expect(carrying(h.repo, 'gold:750'), BigInt.from(271));
    h.db.close();
  });

  test('GOV-R3-P 15@740 → 14.8@750 canonical dest', () async {
    expect(ZarExactDecimal.parse('14.80').toString(), '14.8');
    expect(
      ZarC4NoLossPolicy.exactNoLossMatch(
        sourceAlloy: ZarExactDecimal.parse('15'),
        sourceFineness: 740,
        destAlloy: ZarExactDecimal.parse('14.8'),
        destFineness: 750,
      ),
      isTrue,
    );
    final h = await boot(ws: labWs, authorizeLab: true);
    await seedW2Opening(h, labWs);
    final posted = transform(
      h,
      ws: labWs,
      sourceGrams: '15',
      destGrams: '14.8',
      destLotId: 'L750P',
      key: 'r3p',
    );
    expect(posted.allowed, isTrue, reason: posted.denialFa);
    expect(h.repo.meltedLotRemainingGrams('L750P'), '14.8');
    h.db.close();
  });

  test(
    'GOV-R3-N / W11 / W20 nonrepresentable dest reject with freeze',
    () async {
      final h = await boot(ws: labWs, authorizeLab: true);
      await seedW2Opening(h, labWs);
      final before = freeze(labWs, h.db, h.repo);
      expect(() => ZarExactDecimal.parse('74/75'), throwsFormatException);
      expect(986666666667 * 75 == 74 * 1000000000000, isFalse);
      for (final dest in ['0.986666666667', '98.666666666667', '74/75']) {
        final rejected = transform(
          h,
          ws: labWs,
          sourceGrams: dest == '98.666666666667' ? '100' : '1',
          destGrams: dest,
          destLotId: 'bad-$dest',
          key: 'bad-$dest',
        );
        expect(rejected.allowed, isFalse);
        expectFrozen(freeze(labWs, h.db, h.repo), before);
      }
      h.db.close();
    },
  );

  test('unsupported operations reject with complete durable freeze', () async {
    final h = await boot(ws: labWs, authorizeLab: true);
    await seedW2Opening(h, labWs);
    createLot(
      lots: h.lots,
      ws: labWs,
      lotId: 'Lcusto',
      grams: '10',
      fineness: '740',
      ownership: ZarOwnershipKind.consignment,
    );
    final before = freeze(labWs, h.db, h.repo);
    final cases = <ZarFinancialCommandResult<ZarPostingReceipt>>[
      transform(h, ws: labWs, destGrams: '0', destLotId: 'z0', key: 'z0'),
      transform(
        h,
        ws: labWs,
        sourceF: '740',
        destF: '740',
        sourceLotId: 'L740',
        sourceGrams: '75',
        destGrams: '75',
        destLotId: 'same',
        key: 'same',
      ),
      transform(
        h,
        ws: labWs,
        sourceLotId: 'Lcusto',
        sourceGrams: '10',
        destGrams: '9.866666666667',
        destLotId: 'custd',
        key: 'cust',
      ),
      transform(
        h,
        ws: labWs,
        sourceGrams: '151',
        destGrams: '148.986666666667',
        destLotId: 'over',
        key: 'over',
      ),
      transform(h, ws: labWs, destF: '9999', destLotId: 'badf', key: 'badf'),
      transform(h, ws: labWs, destGrams: '80', destLotId: 'gain', key: 'gain'),
      transform(
        h,
        ws: labWs,
        destLotId: 'fee',
        key: 'fee',
        extra: {'processingFeeToman': '1000000'},
      ),
      transform(
        h,
        ws: labWs,
        destLotId: 'loss',
        key: 'loss',
        extra: {'verifiedLoss': true, 'pureLossGrams': '0.5'},
      ),
      transform(
        h,
        ws: labWs,
        destLotId: 'multi',
        key: 'multi',
        extra: {
          'sourceLotIds': ['L740', 'L750'],
        },
      ),
    ];
    for (final rejected in cases) {
      expect(rejected.allowed, isFalse, reason: rejected.denialFa);
    }
    expectFrozen(freeze(labWs, h.db, h.repo), before);
    h.db.close();
  });

  test('W10 unresolved assay mismatch blocks transform', () async {
    final h = await boot(ws: labWs, authorizeLab: true);
    await seedW2Opening(h, labWs);
    h.lots.appendAssay(
      record: ZarMeltedAssayRecord(
        workspaceId: labWs,
        assayId: 'as-p',
        lotId: 'L740',
        declaredFinenessContext: '740',
        status: ZarMeltedAssayStatus.pending,
        actorId: actor,
        recordedAt: day.add(const Duration(minutes: 2)),
      ),
      actorId: actor,
      trustedPermissions: owner(labWs),
    );
    h.lots.appendAssay(
      record: ZarMeltedAssayRecord(
        workspaceId: labWs,
        assayId: 'as-mis',
        lotId: 'L740',
        declaredFinenessContext: '740',
        status: ZarMeltedAssayStatus.confirmed,
        actorId: actor,
        assayedFineness: '750',
        assayAt: day.add(const Duration(minutes: 3)),
        recordedAt: day.add(const Duration(minutes: 3)),
      ),
      actorId: actor,
      trustedPermissions: owner(labWs),
    );
    final before = freeze(labWs, h.db, h.repo);
    final rejected = transform(h, ws: labWs, key: 'w10');
    expect(rejected.allowed, isFalse);
    expectFrozen(freeze(labWs, h.db, h.repo), before);
    h.db.close();
  });

  test('W7 denied actor and period lock freeze', () async {
    final h = await boot(ws: labWs, authorizeLab: true);
    await seedW2Opening(h, labWs);
    final before = freeze(labWs, h.db, h.repo);
    final denied = h.cmds.postNoLossFinenessTransformation(
      permissions: ZarUserPermissionSnapshot.denied(actor),
      workspaceId: labWs,
      sourceLotId: 'L740',
      destLotId: 'Ldenied',
      sourceAlloyGrams: '75',
      destAlloyGrams: '74',
      sourceFineness: '740',
      destFineness: '750',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 5)),
      reason: 'denied',
      idempotencyKey: 'denied',
    );
    expect(denied.allowed, isFalse);
    expectFrozen(freeze(labWs, h.db, h.repo), before);
    h.repo.memoryStore.openPeriod = ZarAccountingOpenPeriod(
      periodId: 'period-open',
      workspaceId: labWs,
      label: 'locked',
      startsAt: DateTime.utc(2020, 1, 1),
      endsAt: DateTime.utc(2099, 12, 31),
      locked: true,
    );
    final locked = transform(h, ws: labWs, key: 'locked');
    expect(locked.allowed, isFalse);
    expectFrozen(freeze(labWs, h.db, h.repo), before);
    h.db.close();
  });

  test('W12 replay +0 and W13 changed payload conflict', () async {
    final h = await boot(ws: labWs, authorizeLab: true);
    await seedW2Opening(h, labWs);
    final first = transform(h, ws: labWs, key: 'idem');
    expect(first.allowed, isTrue, reason: first.denialFa);
    final after = freeze(labWs, h.db, h.repo);
    final replay = transform(h, ws: labWs, key: 'idem');
    expect(replay.allowed, isTrue, reason: replay.denialFa);
    expect(replay.value!.replayed, isTrue);
    expectFrozen(freeze(labWs, h.db, h.repo), after);
    final conflict = transform(h, ws: labWs, destGrams: '73', key: 'idem');
    expect(conflict.allowed, isFalse);
    expectFrozen(freeze(labWs, h.db, h.repo), after);
    h.db.close();
  });

  test('W14 injected failure rolls back durable state', () async {
    final h = await boot(ws: labWs, authorizeLab: true);
    await seedW2Opening(h, labWs);
    final before = freeze(labWs, h.db, h.repo);
    expect(
      () => h.repo.runAtomic((postOne) {
        postOne(
          ZarPostAccountingCommand(
            workspaceId: labWs,
            idempotencyKey: 'fail-c4',
            actorId: actor,
            economicType: ZarSettlementEconomicType.physicalTransformation,
            effectiveAt: day.add(const Duration(minutes: 5)),
            payload: {
              'sourceLotId': 'L740',
              'destLotId': 'Lfail',
              'sourceAlloyGrams': '75',
              'destAlloyGrams': '74',
              'sourceFineness': '740',
              'destFineness': '750',
              'cashboxId': cash,
              'reason': 'fail',
              'policyId': ZarC4NoLossPolicy.policyId,
              'policyVersion': ZarC4NoLossPolicy.policyVersion,
            },
          ),
        );
      }, debugFailAt: 'after_accounting_before_c4_lot'),
      throwsFormatException,
    );
    expectFrozen(freeze(labWs, h.db, h.repo), before);
    h.db.close();
  });

  test('W15 sqlite reopen and backup restore preserve transform', () async {
    final dir = await Directory.systemTemp.createTemp('e2c4-dur-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}/acct.db';
    late Map<String, Object?> backup;
    {
      final h = await boot(ws: labWs, authorizeLab: true, path: path);
      await seedW2Opening(h, labWs);
      expect(transform(h, ws: labWs).allowed, isTrue);
      backup = h.db.exportBackup(labWs);
      h.db.close();
    }
    {
      // Independently authorized fixture reopen hydrates durable permit.
      final db = await ZarAccountingSqlite.openDisposableC4LabFixtureFile(path);
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: labWs,
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      expect(repo.memoryStore.c4LabAuthorized, isTrue);
      expect(repo.memoryStore.c4PolicyVersion, ZarC4NoLossPolicy.policyVersion);
      expect(repo.meltedLotRemainingGrams('L740'), '75');
      expect(repo.meltedLotRemainingGrams('L750C'), '74');
      expect(
        repo.memoryStore.costLayerForAsset('gold:750')!.carryingCostToman,
        BigInt.from(1010000000),
      );
      db.close();
    }
    {
      // Ordinary open of the same file must not grant C4 authority (C4-R1).
      final live = await ZarAccountingSqlite.openUnifiedFile(path);
      final liveRepo = ZarPersistentAccountingRepository(
        db: live,
        workspaceId: labWs,
        enqueueOutbox: true,
      );
      liveRepo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      expect(liveRepo.memoryStore.c4LabAuthorized, isFalse);
      expect(() => liveRepo.authorizeC4Lab(), throwsFormatException);
      live.close();
    }
    {
      // Restore never grants authority; independent authorize required.
      final db = await ZarAccountingSqlite.openDisposableC4LabFixtureMemory();
      db.restoreBackup(backup, targetWorkspaceId: labWs);
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: labWs,
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      expect(repo.memoryStore.c4LabAuthorized, isFalse);
      expect(repo.meltedLotRemainingGrams('L750C'), '74');
      expect(db.loadC4PolicyProvenance(labWs), hasLength(1));
      repo.authorizeC4Lab();
      expect(repo.memoryStore.c4LabAuthorized, isTrue);
      db.close();
    }
  });

  test(
    'W18 reversal restores original pools; W19/W19-P reject unsafe restore',
    () async {
      final h = await boot(ws: labWs, authorizeLab: true);
      await seedW2Opening(h, labWs);
      final posted = transform(h, ws: labWs, key: 'w18');
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      final reversed = h.cmds.reverseNoLossFinenessTransformation(
        permissions: owner(labWs),
        workspaceId: labWs,
        originalEventId: posted.value!.event.eventId,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 6)),
        reason: 'برگشت تبدیل',
        idempotencyKey: 'w18-r',
      );
      expect(reversed.allowed, isTrue, reason: reversed.denialFa);
      expect(h.repo.meltedLotRemainingGrams('L740'), '150');
      expect(h.repo.meltedLotRemainingGrams('L750C'), '0');
      expect(poolQty(h.repo, 'gold:740'), '150');
      expect(carrying(h.repo, 'gold:740'), BigInt.from(1500000000));
      expect(poolQty(h.repo, 'gold:750'), '26');
      expect(carrying(h.repo, 'gold:750'), BigInt.from(260000000));
      expect(
        reversed.value!.journals.single.lines.fold<BigInt>(
          BigInt.zero,
          (s, l) => s + l.debitToman,
        ),
        BigInt.from(750000000),
      );

      final h2 = await boot(ws: labWs, authorizeLab: true);
      await seedW2Opening(h2, labWs);
      final posted2 = transform(h2, ws: labWs, key: 'w19');
      expect(posted2.allowed, isTrue, reason: posted2.denialFa);
      final sell = h2.cmds.postSaleAgreement(
        permissions: owner(labWs),
        workspaceId: labWs,
        personId: 'cust-w19',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '74',
        amountToman: BigInt.from(800000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 7)),
        tradeId: 'w19-s',
        idempotencyKey: 'w19-sa',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final sdlv = h2.cmds.postDelivery(
        permissions: owner(labWs),
        workspaceId: labWs,
        obligationId: goldReceiveObl(sell.value!, 'gold:750'),
        quantity: '74',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 8)),
        idempotencyKey: 'w19-sd',
        meltedLotId: 'L750C',
      );
      expect(sdlv.allowed, isTrue, reason: sdlv.denialFa);
      final before19 = freeze(labWs, h2.db, h2.repo);
      final unsafe = h2.cmds.reverseNoLossFinenessTransformation(
        permissions: owner(labWs),
        workspaceId: labWs,
        originalEventId: posted2.value!.event.eventId,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 9)),
        reason: 'برگشت ناامن',
        idempotencyKey: 'w19-r',
      );
      expect(unsafe.allowed, isFalse);
      expectFrozen(freeze(labWs, h2.db, h2.repo), before19);

      final h3 = await boot(ws: labWs, authorizeLab: true);
      await seedW2Opening(h3, labWs);
      final posted3 = transform(h3, ws: labWs, key: 'w19p');
      expect(posted3.allowed, isTrue, reason: posted3.denialFa);
      final sellLegacy = h3.cmds.postSaleAgreement(
        permissions: owner(labWs),
        workspaceId: labWs,
        personId: 'cust-w19p',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '26',
        amountToman: BigInt.from(300000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 7)),
        tradeId: 'w19p-s',
        idempotencyKey: 'w19p-sa',
      );
      expect(sellLegacy.allowed, isTrue, reason: sellLegacy.denialFa);
      final legacy = h3.cmds.postDelivery(
        permissions: owner(labWs),
        workspaceId: labWs,
        obligationId: goldReceiveObl(sellLegacy.value!, 'gold:750'),
        quantity: '26',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 8)),
        idempotencyKey: 'w19p-sd',
      );
      expect(legacy.allowed, isTrue, reason: legacy.denialFa);
      expect(poolQty(h3.repo, 'gold:750'), '74');
      expect(carrying(h3.repo, 'gold:750'), BigInt.from(747400000));
      final beforeP = freeze(labWs, h3.db, h3.repo);
      final unsafeP = h3.cmds.reverseNoLossFinenessTransformation(
        permissions: owner(labWs),
        workspaceId: labWs,
        originalEventId: posted3.value!.event.eventId,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 9)),
        reason: 'برگشت پس از فروش استخر',
        idempotencyKey: 'w19p-r',
      );
      expect(unsafeP.allowed, isFalse);
      expectFrozen(freeze(labWs, h3.db, h3.repo), beforeP);
      expect(carrying(h3.repo, 'gold:750'), BigInt.from(747400000));

      // C4-R4: later unbound dest sale + compensating saleReturn restoring nets
      // must NOT make reversal newly legal.
      final h4 = await boot(ws: labWs, authorizeLab: true);
      await seedW2Opening(h4, labWs);
      final posted4 = transform(h4, ws: labWs, key: 'w19r4');
      expect(posted4.allowed, isTrue, reason: posted4.denialFa);
      final sellR4 = h4.cmds.postSaleAgreement(
        permissions: owner(labWs),
        workspaceId: labWs,
        personId: 'cust-r4',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1',
        amountToman: BigInt.from(20000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 7)),
        tradeId: 'w19r4-s',
        idempotencyKey: 'w19r4-sa',
      );
      expect(sellR4.allowed, isTrue, reason: sellR4.denialFa);
      final dlvR4 = h4.cmds.postDelivery(
        permissions: owner(labWs),
        workspaceId: labWs,
        obligationId: goldReceiveObl(sellR4.value!, 'gold:750'),
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 8)),
        idempotencyKey: 'w19r4-sd',
      );
      expect(dlvR4.allowed, isTrue, reason: dlvR4.denialFa);
      final cogsR4 = dlvR4.value!.journals
          .expand((j) => j.lines)
          .where((l) => l.debitToman == BigInt.from(10100000))
          .fold<BigInt>(BigInt.zero, (s, l) => s + l.debitToman);
      expect(cogsR4, BigInt.from(10100000));
      final retR4 = h4.cmds.postSaleReturn(
        permissions: owner(labWs),
        workspaceId: labWs,
        originalEventId: dlvR4.value!.event.eventId,
        personId: 'cust-r4',
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 9)),
        reason: 'برگشت جبرانی فروش بدون پیوند',
        idempotencyKey: 'w19r4-sr',
      );
      expect(retR4.allowed, isTrue, reason: retR4.denialFa);
      expect(poolQty(h4.repo, 'gold:750'), '100');
      expect(carrying(h4.repo, 'gold:750'), BigInt.from(1010000000));
      expect(h4.repo.meltedLotRemainingGrams('L750C'), '74');
      final beforeR4 = freeze(labWs, h4.db, h4.repo);
      final unsafeR4 = h4.cmds.reverseNoLossFinenessTransformation(
        permissions: owner(labWs),
        workspaceId: labWs,
        originalEventId: posted4.value!.event.eventId,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 10)),
        reason: 'برگشت پس از فروش و برگشت جبرانی',
        idempotencyKey: 'w19r4-r',
      );
      expect(unsafeR4.allowed, isFalse);
      expectFrozen(freeze(labWs, h4.db, h4.repo), beforeR4);
      expect(carrying(h4.repo, 'gold:750'), BigInt.from(1010000000));

      h.db.close();
      h2.db.close();
      h3.db.close();
      h4.db.close();
    },
  );

  test('GOV-R2-P lab writer proceeds; N1-N6 fail closed', () async {
    final lab = await boot(ws: labWs, authorizeLab: true);
    await seedW2Opening(lab, labWs);
    expect(transform(lab, ws: labWs, key: 'r2p').allowed, isTrue);

    final commercial = await boot(ws: commercialWs, authorizeLab: false);
    await seedW2Opening(commercial, commercialWs);
    final beforeN1 = freeze(commercialWs, commercial.db, commercial.repo);
    final n1 = transform(commercial, ws: commercialWs, key: 'n1');
    expect(n1.allowed, isFalse);
    expectFrozen(
      freeze(commercialWs, commercial.db, commercial.repo),
      beforeN1,
    );
    expect(
      () => commercial.repo.post(
        ZarPostAccountingCommand(
          workspaceId: commercialWs,
          idempotencyKey: 'n1-bypass',
          actorId: actor,
          economicType: ZarSettlementEconomicType.physicalTransformation,
          effectiveAt: day.add(const Duration(minutes: 5)),
          payload: {
            'sourceLotId': 'L740',
            'destLotId': 'N1D',
            'sourceAlloyGrams': '75',
            'destAlloyGrams': '74',
            'sourceFineness': '740',
            'destFineness': '750',
            'cashboxId': cash,
            'reason': 'bypass',
            'policyId': ZarC4NoLossPolicy.policyId,
            'policyVersion': ZarC4NoLossPolicy.policyVersion,
          },
        ),
      ),
      throwsFormatException,
    );
    expectFrozen(
      freeze(commercialWs, commercial.db, commercial.repo),
      beforeN1,
    );

    final missing = await boot(ws: labWs, authorizeLab: false);
    await seedW2Opening(missing, labWs);
    final beforeN2 = freeze(labWs, missing.db, missing.repo);
    expect(transform(missing, ws: labWs, key: 'n2').allowed, isFalse);
    expectFrozen(freeze(labWs, missing.db, missing.repo), beforeN2);

    final mismatch = await boot(ws: labWs, authorizeLab: true);
    await seedW2Opening(mismatch, labWs);
    final beforeN3 = freeze(labWs, mismatch.db, mismatch.repo);
    expect(
      transform(mismatch, ws: labWs, key: 'n3', policyVersion: 'v0.1').allowed,
      isFalse,
    );
    expectFrozen(freeze(labWs, mismatch.db, mismatch.repo), beforeN3);

    final labBackup = Map<String, Object?>.from(lab.db.exportBackup(labWs))
      ..['workspaceId'] = commercialWs;
    final commercialTarget = await boot(ws: commercialWs);
    final beforeN5 = freeze(
      commercialWs,
      commercialTarget.db,
      commercialTarget.repo,
    );
    expect(
      () => commercialTarget.db.restoreBackup(
        labBackup,
        targetWorkspaceId: commercialWs,
      ),
      throwsFormatException,
    );
    expectFrozen(
      freeze(commercialWs, commercialTarget.db, commercialTarget.repo),
      beforeN5,
    );

    final flag = await boot(ws: labWs, authorizeLab: false);
    final cfg = Map<String, Object?>.from(meltedCaps().toMap())
      ..['c4Enabled'] = true
      ..['policyId'] = ZarC4NoLossPolicy.policyId
      ..['policyVersion'] = ZarC4NoLossPolicy.policyVersion;
    flag.db.saveIndustryConfig(labWs, cfg);
    await seedW2Opening(flag, labWs);
    final beforeN6 = freeze(labWs, flag.db, flag.repo);
    expect(transform(flag, ws: labWs, key: 'n6').allowed, isFalse);
    expectFrozen(freeze(labWs, flag.db, flag.repo), beforeN6);

    lab.db.close();
    commercial.db.close();
    missing.db.close();
    mismatch.db.close();
    commercialTarget.db.close();
    flag.db.close();
  });

  test(
    'W16/W16-U/W16-I/W17/GOV-R2-N4 C4 containment holds affected posts',
    () async {
      final dir = await Directory.systemTemp.createTemp('e2c4-drain-');
      addTearDown(() async {
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      });
      final path = '${dir.path}/acct.db';
      final h = await boot(ws: labWs, authorizeLab: true, path: path);
      await seedW2Opening(h, labWs);
      final posted = transform(h, ws: labWs, key: 'w16');
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(labWs),
        workspaceId: labWs,
        personId: 'cust-u',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1',
        amountToman: BigInt.from(20000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 7)),
        tradeId: 'w16u',
        idempotencyKey: 'w16u-a',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final unbound = h.cmds.postDelivery(
        permissions: owner(labWs),
        workspaceId: labWs,
        obligationId: goldReceiveObl(sell.value!, 'gold:750'),
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 8)),
        idempotencyKey: 'w16u-d',
      );
      expect(unbound.allowed, isTrue, reason: unbound.denialFa);
      expect(
        unbound.value!.journals
            .expand((j) => j.lines)
            .where((l) => l.debitToman == BigInt.from(10100000))
            .isNotEmpty,
        isTrue,
      );
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(5000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 9)),
        idempotencyKey: 'w16i-cash',
      );
      String? recognizedAr;
      for (final o in h.repo.memoryStore.obligations.values) {
        if (o.personId != 'cust-u') continue;
        if (o.economicKind != ZarObligationEconomicKind.recognizedReceivable) {
          continue;
        }
        if (o.assetIdentity.key != 'currency:TOMAN' || !o.isOpen) continue;
        recognizedAr = o.obligationId;
      }
      expect(recognizedAr, isNotNull);
      final collect = h.cmds.postCollection(
        permissions: owner(labWs),
        workspaceId: labWs,
        personId: 'cust-u',
        cashboxId: cash,
        amountToman: BigInt.from(20000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 10)),
        obligationId: recognizedAr,
        idempotencyKey: 'w17-c',
      );
      expect(collect.allowed, isTrue, reason: collect.denialFa);

      final posts = <Map<String, Object?>>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((req) async {
        final raw = await utf8.decoder.bind(req).join();
        if (req.method == 'GET' &&
            req.uri.path.contains('/accounting/snapshot')) {
          req.response.headers.contentType = ContentType.json;
          req.response.write(
            jsonEncode({
              'workspaceId': labWs,
              'complete': true,
              'events': const [],
              'movements': const [],
              'journals': const [],
              'obligations': const [],
              'fulfilments': const [],
              'receipts': const [],
              'costBasis': const [],
              'accounts': const [],
              'periods': const [],
              'policies': const [],
              'audits': const [],
            }),
          );
          await req.response.close();
          return;
        }
        if (req.method == 'POST' && req.uri.path.contains('/accounting/post')) {
          final body = Map<String, Object?>.from(jsonDecode(raw) as Map);
          posts.add(body);
          req.response.headers.contentType = ContentType.json;
          req.response.write(
            jsonEncode({
              'eventId': body['localEventId'],
              'payloadFingerprint': h.db.eventPayloadFingerprint(
                '${body['localEventId'] ?? ''}',
              ),
              'idempotencyKey': body['idempotencyKey'],
              'workspaceId': labWs,
            }),
          );
          await req.response.close();
          return;
        }
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write('{}');
        await req.response.close();
      });
      final cloud = ZarCloudOfflineRepository(
        remote: ZarPocketBaseRepository(
          client: ZarPocketBaseClient(
            baseUrl: 'http://${server.address.host}:${server.port}',
            requireHttps: false,
          ),
          workspaceId: labWs,
          businessId: labWs,
        ),
        local: ZarLocalRepository(h.db.local!),
        outbox: ZarSyncOutbox(h.db.local!),
        accounting: h.db,
        onAccountingSnapshotApplied: h.repo.rehydrateFromSqlite,
      );
      await cloud.drainOutbox();
      expect(
        posts.any(
          (p) =>
              p['economicType'] == 'physicalTransformation' ||
              '${p['localEventId']}' == posted.value!.event.eventId,
        ),
        isFalse,
      );
      expect(
        posts.any(
          (p) => '${p['localEventId']}' == unbound.value!.event.eventId,
        ),
        isFalse,
      );
      expect(
        posts.any(
          (p) => '${p['localEventId']}' == collect.value!.event.eventId,
        ),
        isFalse,
      );
      expect(posts.any((p) => p['idempotencyKey'] == 'w16i-cash'), isTrue);
      final pending = await ZarSyncOutbox(h.db.local!).pending(limit: 200);
      expect(
        pending.any((r) => r.entityId == posted.value!.event.eventId),
        isTrue,
      );
      // After drain/snapshot, local C4 provenance and carrying must survive.
      expect(h.db.loadC4PolicyProvenance(labWs), isNotEmpty);
      expect(carrying(h.repo, 'gold:750'), BigInt.from(999900000));
      expect(h.repo.memoryStore.c4LabAuthorized, isTrue);
      h.db.close();
    },
  );

  test(
    'C4-R1 forged permit / untrusted restore / direct engine bypass',
    () async {
      final forged = await ZarAccountingSqlite.openUnifiedMemory();
      forged.saveIndustryConfig(labWs, meltedCaps().toMap());
      final forgedRepo = ZarPersistentAccountingRepository(
        db: forged,
        workspaceId: labWs,
        enqueueOutbox: true,
      );
      forgedRepo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      expect(() => forgedRepo.authorizeC4Lab(), throwsFormatException);
      forged.rawDatabase.execute(
        '''INSERT OR REPLACE INTO zar_acct_c4_lab_authorization(
           workspace_id, lab_workspace_id, policy_id, policy_version,
           authorized_at, disposable
         ) VALUES (?,?,?,?,?,1)''',
        [
          labWs,
          labWs,
          ZarC4NoLossPolicy.policyId,
          ZarC4NoLossPolicy.policyVersion,
          DateTime.now().toUtc().toIso8601String(),
        ],
      );
      forgedRepo.rehydrateFromSqlite();
      expect(forgedRepo.memoryStore.c4LabAuthorized, isFalse);
      final beforeForge = freeze(labWs, forged, forgedRepo);
      forgedRepo.memoryStore.c4LabAuthorized = true;
      forgedRepo.memoryStore.c4LabWorkspaceId = labWs;
      forgedRepo.memoryStore.c4PolicyId = ZarC4NoLossPolicy.policyId;
      forgedRepo.memoryStore.c4PolicyVersion = ZarC4NoLossPolicy.policyVersion;
      expect(
        () => forgedRepo.post(
          ZarPostAccountingCommand(
            workspaceId: labWs,
            idempotencyKey: 'r1-bypass',
            actorId: actor,
            economicType: ZarSettlementEconomicType.physicalTransformation,
            effectiveAt: day.add(const Duration(minutes: 5)),
            payload: {
              'sourceLotId': 'L740',
              'destLotId': 'R1D',
              'sourceAlloyGrams': '75',
              'destAlloyGrams': '74',
              'sourceFineness': '740',
              'destFineness': '750',
              'cashboxId': cash,
              'reason': 'bypass',
              'policyId': ZarC4NoLossPolicy.policyId,
              'policyVersion': ZarC4NoLossPolicy.policyVersion,
            },
          ),
        ),
        throwsFormatException,
      );
      expectFrozen(freeze(labWs, forged, forgedRepo), beforeForge);

      final lab = await boot(ws: labWs, authorizeLab: true);
      await seedW2Opening(lab, labWs);
      expect(transform(lab, ws: labWs, key: 'r1-src').allowed, isTrue);
      final backup = lab.db.exportBackup(labWs);
      final untrusted = await ZarAccountingSqlite.openUnifiedMemory();
      expect(
        () => untrusted.restoreBackup(backup, targetWorkspaceId: labWs),
        throwsFormatException,
      );
      lab.db.close();
      forged.close();
      untrusted.close();
    },
  );

  Map<String, Object?> cloneBackup(Map<String, Object?> backup) =>
      Map<String, Object?>.from(jsonDecode(jsonEncode(backup)) as Map);

  List<Map<String, Object?>> backupRows(
    Map<String, Object?> backup,
    String key,
  ) {
    final block = Map<String, Object?>.from(backup[key] as Map);
    return [
      for (final raw in (block['rows'] as List))
        Map<String, Object?>.from(raw as Map),
    ];
  }

  test(
    'C4-R2 equal-cardinality restore corruptions reject with freeze',
    () async {
      final lab = await boot(ws: labWs, authorizeLab: true);
      await seedW2Opening(lab, labWs);
      final posted = transform(lab, ws: labWs, key: 'r2-src');
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      final reversed = lab.cmds.reverseNoLossFinenessTransformation(
        permissions: owner(labWs),
        workspaceId: labWs,
        originalEventId: posted.value!.event.eventId,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 6)),
        reason: 'برگشت برای شاهد گراف',
        idempotencyKey: 'r2-rev',
      );
      expect(reversed.allowed, isTrue, reason: reversed.denialFa);
      final originalBackup = cloneBackup(lab.db.exportBackup(labWs));
      final before = freeze(labWs, lab.db, lab.repo);

      Future<void> expectReject(
        void Function(Map<String, Object?> backup) mutate,
      ) async {
        final corrupted = cloneBackup(originalBackup);
        mutate(corrupted);
        final target = await boot(ws: labWs, authorizeLab: true);
        final beforeTarget = freeze(labWs, target.db, target.repo);
        final peer = await boot(ws: commercialWs);
        await seedW2Opening(peer, commercialWs);
        final beforePeer = freeze(commercialWs, peer.db, peer.repo);
        expect(
          () => target.db.restoreBackup(corrupted, targetWorkspaceId: labWs),
          throwsFormatException,
        );
        expectFrozen(freeze(labWs, target.db, target.repo), beforeTarget);
        expectFrozen(freeze(commercialWs, peer.db, peer.repo), beforePeer);
        target.db.close();
        peer.db.close();
      }

      await expectReject((backup) {
        final rows = backupRows(backup, 'c4PolicyProvenance');
        rows.firstWhere(
          (r) => r['kind'] == 'physicalTransformation',
        )['allocated_carrying_toman'] = '1';
        backup['c4PolicyProvenance'] = {'rows': rows};
      });
      await expectReject((backup) {
        final rows = backupRows(backup, 'c4PolicyProvenance');
        rows.first['event_id'] = 'forged-c4-event';
        backup['c4PolicyProvenance'] = {'rows': rows};
      });
      await expectReject((backup) {
        final rows = backupRows(backup, 'c4PolicyProvenance');
        rows.firstWhere((r) => r['kind'] == 'physicalTransformation')['kind'] =
            'physicalTransformationReversal';
        backup['c4PolicyProvenance'] = {'rows': rows};
      });
      await expectReject((backup) {
        final rows = backupRows(backup, 'movements');
        final c4 = rows.where(
          (r) => r['event_id'] == posted.value!.event.eventId,
        );
        final consume = c4.firstWhere(
          (r) => '${r['quantity_delta']}'.startsWith('-'),
        );
        consume['asset_identity_key'] = 'gold:750';
        backup['movements'] = {'rows': rows};
      });
      await expectReject((backup) {
        final rows = backupRows(backup, 'meltedLotBindings');
        final bind = rows.firstWhere(
          (r) =>
              r['event_id'] == posted.value!.event.eventId &&
              r['kind'] == 'transformConsume',
        );
        bind['kind'] = 'transformProduce';
        backup['meltedLotBindings'] = {'rows': rows};
      });
      await expectReject((backup) {
        final rows = backupRows(backup, 'c4PolicyProvenance');
        rows.firstWhere(
          (r) => r['kind'] == 'physicalTransformation',
        )['reversed_by_event_id'] = 'missing-reversal';
        backup['c4PolicyProvenance'] = {'rows': rows};
      });
      await expectReject((backup) {
        final rows = backupRows(backup, 'c4PolicyProvenance');
        final extra = Map<String, Object?>.from(rows.first);
        extra['event_id'] = lab.repo.memoryStore.events.values
            .firstWhere(
              (e) => e.economicType == ZarSettlementEconomicType.contribution,
            )
            .eventId;
        extra['kind'] = 'ownerContribution';
        backup['c4PolicyProvenance'] = {
          'rows': [...rows, extra],
        };
      });
      await expectReject((backup) {
        final rows = backupRows(backup, 'c4PolicyProvenance');
        backup['c4PolicyProvenance'] = {
          'rows': [...rows, Map<String, Object?>.from(rows.first)],
        };
      });

      final roundTrip = await boot(ws: labWs);
      roundTrip.db.restoreBackup(originalBackup, targetWorkspaceId: labWs);
      roundTrip.repo.rehydrateFromSqlite();
      expect(roundTrip.db.loadC4PolicyProvenance(labWs), hasLength(2));
      expect(roundTrip.repo.meltedLotRemainingGrams('L740'), '150');
      expect(roundTrip.repo.memoryStore.c4LabAuthorized, isFalse);
      roundTrip.repo.authorizeC4Lab();
      expect(roundTrip.repo.memoryStore.c4LabAuthorized, isTrue);
      expect(poolQty(roundTrip.repo, 'gold:740'), '150');
      expect(carrying(roundTrip.repo, 'gold:740'), BigInt.from(1500000000));
      expect(poolQty(roundTrip.repo, 'gold:750'), '26');
      expect(carrying(roundTrip.repo, 'gold:750'), BigInt.from(260000000));

      expectFrozen(freeze(labWs, lab.db, lab.repo), before);
      lab.db.close();
      roundTrip.db.close();
    },
  );

  test(
    'C4-R5 high-scale finite dest and zero-floor carrying transfer',
    () async {
      expect(
        ZarC4NoLossPolicy.destAlloyIsRepresentable(
          sourceAlloy: ZarExactDecimal.parse('0.${'0' * 47}15'),
          sourceFineness: 740,
          destFineness: 750,
        ),
        isTrue,
      );
      final dest = ZarC4NoLossPolicy.computeExactDestAlloy(
        sourceAlloy: ZarExactDecimal.parse('0.${'0' * 47}15'),
        sourceFineness: 740,
        destFineness: 750,
      );
      expect(dest.toString().startsWith('0.'), isTrue);
      expect(
        ZarC4NoLossPolicy.exactNoLossMatch(
          sourceAlloy: ZarExactDecimal.parse('0.${'0' * 47}15'),
          sourceFineness: 740,
          destFineness: 750,
          destAlloy: dest,
        ),
        isTrue,
      );
      expect(
        ZarC4NoLossPolicy.destAlloyIsRepresentable(
          sourceAlloy: ZarExactDecimal.parse('1'),
          sourceFineness: 740,
          destFineness: 750,
        ),
        isFalse,
      );
      expect(
        () => ZarC4NoLossPolicy.computeExactDestAlloy(
          sourceAlloy: ZarExactDecimal.parse('1'),
          sourceFineness: 740,
          destFineness: 750,
        ),
        throwsFormatException,
      );

      final h = await boot(ws: labWs, authorizeLab: true);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000),
        actorId: actor,
        effectiveAt: day.subtract(const Duration(minutes: 1)),
        idempotencyKey: 'r5-cash',
      );
      receiveOwned(
        h: h,
        ws: labWs,
        lotId: 'L740Z',
        grams: '150',
        fineness: '740',
        cost: BigInt.one,
        tradeId: 'r5-src',
      );
      h.writer.postOpeningInventory(
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '26',
        carryingCostToman: BigInt.from(260),
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day,
        idempotencyKey: 'r5-open-750',
      );
      final posted = transform(
        h,
        ws: labWs,
        key: 'r5-zero-floor',
        sourceLotId: 'L740Z',
        destLotId: 'L750Z',
      );
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      expect(posted.value!.journals, isEmpty);
      expect(poolQty(h.repo, 'gold:740'), '75');
      expect(carrying(h.repo, 'gold:740'), BigInt.one);
      expect(poolQty(h.repo, 'gold:750'), '100');
      expect(carrying(h.repo, 'gold:750'), BigInt.from(260));
      final prov = h.db.loadC4PolicyProvenance(labWs).single;
      expect(prov.allocatedCarryingToman, '0');
      h.db.close();
    },
  );

  test(
    'C4-R4 source later consumption plus compensating return still blocks reversal',
    () async {
      final h = await boot(ws: labWs, authorizeLab: true);
      await seedW2Opening(h, labWs);
      final posted = transform(h, ws: labWs, key: 'r4-src');
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(labWs),
        workspaceId: labWs,
        personId: 'cust-r4s',
        asset: ZarAssetIdentity.gold(fineness: '740'),
        quantity: '1',
        amountToman: BigInt.from(12000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 7)),
        tradeId: 'r4s',
        idempotencyKey: 'r4s-a',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final dlv = h.cmds.postDelivery(
        permissions: owner(labWs),
        workspaceId: labWs,
        obligationId: goldReceiveObl(sell.value!, 'gold:740'),
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 8)),
        idempotencyKey: 'r4s-d',
        meltedLotId: 'L740',
      );
      expect(dlv.allowed, isTrue, reason: dlv.denialFa);
      final cogs = dlv.value!.journals
          .expand((j) => j.lines)
          .where((l) => l.debitToman == BigInt.from(10000000))
          .fold<BigInt>(BigInt.zero, (s, l) => s + l.debitToman);
      expect(cogs, BigInt.from(10000000));
      final ret = h.cmds.postSaleReturn(
        permissions: owner(labWs),
        workspaceId: labWs,
        originalEventId: dlv.value!.event.eventId,
        personId: 'cust-r4s',
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 9)),
        reason: 'برگشت جبرانی فروش مبدأ',
        idempotencyKey: 'r4s-r',
      );
      expect(ret.allowed, isTrue, reason: ret.denialFa);
      expect(poolQty(h.repo, 'gold:740'), '75');
      expect(carrying(h.repo, 'gold:740'), BigInt.from(750000000));
      final before = freeze(labWs, h.db, h.repo);
      final unsafe = h.cmds.reverseNoLossFinenessTransformation(
        permissions: owner(labWs),
        workspaceId: labWs,
        originalEventId: posted.value!.event.eventId,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 10)),
        reason: 'برگشت پس از مصرف مبدأ',
        idempotencyKey: 'r4s-rev',
      );
      expect(unsafe.allowed, isFalse);
      expectFrozen(freeze(labWs, h.db, h.repo), before);
      expect(carrying(h.repo, 'gold:740'), BigInt.from(750000000));
      h.db.close();
    },
  );

  test(
    'C4-R3 backwards-clock hold, snapshot keep/reject, reopen, peer isolation',
    () async {
      final dir = await Directory.systemTemp.createTemp('e2c4-r3-');
      addTearDown(() async {
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      });
      final path = '${dir.path}/acct.db';
      final h = await boot(ws: labWs, authorizeLab: true, path: path);
      await seedW2Opening(h, labWs);
      final posted = transform(h, ws: labWs, key: 'r3');
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(labWs),
        workspaceId: labWs,
        personId: 'cust-r3',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1',
        amountToman: BigInt.from(20000000),
        actorId: actor,
        effectiveAt: day.subtract(const Duration(hours: 2)),
        tradeId: 'r3u',
        idempotencyKey: 'r3u-a',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final unbound = h.cmds.postDelivery(
        permissions: owner(labWs),
        workspaceId: labWs,
        obligationId: goldReceiveObl(sell.value!, 'gold:750'),
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.subtract(const Duration(hours: 1)),
        idempotencyKey: 'r3u-d',
      );
      expect(unbound.allowed, isTrue, reason: unbound.denialFa);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(7000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 12)),
        idempotencyKey: 'r3-cash',
      );
      final reversed = h.cmds.reverseNoLossFinenessTransformation(
        permissions: owner(labWs),
        workspaceId: labWs,
        originalEventId: posted.value!.event.eventId,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 13)),
        reason: 'برگشت باید نگه داشته شود',
        idempotencyKey: 'r3-rev',
      );
      expect(reversed.allowed, isFalse);

      final posts = <Map<String, Object?>>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      var snapshotMode = 'empty';
      server.listen((req) async {
        final raw = await utf8.decoder.bind(req).join();
        if (req.method == 'GET' &&
            req.uri.path.contains('/accounting/snapshot')) {
          req.response.headers.contentType = ContentType.json;
          if (snapshotMode == 'stripped') {
            req.response.write(
              jsonEncode({
                'workspaceId': labWs,
                'complete': true,
                'events': [
                  {
                    'eventId': posted.value!.event.eventId,
                    'idempotencyKey': 'r3',
                    'economicType': 'physicalTransformation',
                  },
                ],
                'movements': const [],
                'journals': const [],
                'obligations': const [],
                'fulfilments': const [],
                'receipts': const [],
                'costBasis': const [],
                'accounts': const [],
                'periods': const [],
                'policies': const [],
                'audits': const [],
              }),
            );
          } else {
            req.response.write(
              jsonEncode({
                'workspaceId': labWs,
                'complete': true,
                'events': const [],
                'movements': const [],
                'journals': const [],
                'obligations': const [],
                'fulfilments': const [],
                'receipts': const [],
                'costBasis': const [],
                'accounts': const [],
                'periods': const [],
                'policies': const [],
                'audits': const [],
              }),
            );
          }
          await req.response.close();
          return;
        }
        if (req.method == 'POST' && req.uri.path.contains('/accounting/post')) {
          final body = Map<String, Object?>.from(jsonDecode(raw) as Map);
          posts.add(body);
          req.response.headers.contentType = ContentType.json;
          req.response.write(
            jsonEncode({
              'eventId': body['localEventId'],
              'payloadFingerprint': h.db.eventPayloadFingerprint(
                '${body['localEventId'] ?? ''}',
              ),
              'idempotencyKey': body['idempotencyKey'],
              'workspaceId': labWs,
            }),
          );
          await req.response.close();
          return;
        }
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write('{}');
        await req.response.close();
      });
      final cloud = ZarCloudOfflineRepository(
        remote: ZarPocketBaseRepository(
          client: ZarPocketBaseClient(
            baseUrl: 'http://${server.address.host}:${server.port}',
            requireHttps: false,
          ),
          workspaceId: labWs,
          businessId: labWs,
        ),
        local: ZarLocalRepository(h.db.local!),
        outbox: ZarSyncOutbox(h.db.local!),
        accounting: h.db,
        onAccountingSnapshotApplied: h.repo.rehydrateFromSqlite,
      );
      await cloud.drainOutbox();
      await cloud.drainOutbox();
      expect(
        posts.any((p) => p['economicType'] == 'physicalTransformation'),
        isFalse,
      );
      expect(
        posts.any(
          (p) => '${p['localEventId']}' == unbound.value!.event.eventId,
        ),
        isFalse,
      );
      expect(posts.any((p) => p['idempotencyKey'] == 'r3-cash'), isTrue);

      final keepBefore = freeze(labWs, h.db, h.repo);
      h.db.applyServerAccountingSnapshot({
        'workspaceId': labWs,
        'complete': true,
        'events': const [],
        'movements': const [],
        'journals': const [],
        'obligations': const [],
        'fulfilments': const [],
        'receipts': const [],
        'costBasis': const [],
        'accounts': const [],
        'periods': const [],
        'policies': const [],
        'audits': const [],
      }, workspaceId: labWs);
      h.repo.rehydrateFromSqlite();
      expect(h.db.loadC4PolicyProvenance(labWs), isNotEmpty);
      expect(h.repo.memoryStore.c4LabAuthorized, isTrue);
      expect(carrying(h.repo, 'gold:750'), BigInt.from(999900000));
      expect(h.repo.meltedLotRemainingGrams('L750C'), '74');
      expect(
        keepBefore['provenance'],
        freeze(labWs, h.db, h.repo)['provenance'],
      );

      final rejectBefore = freeze(labWs, h.db, h.repo);
      expect(
        () => h.db.applyServerAccountingSnapshot({
          'workspaceId': labWs,
          'complete': true,
          'events': [
            {
              'eventId': posted.value!.event.eventId,
              'idempotencyKey': 'r3',
              'economicType': 'physicalTransformation',
            },
          ],
          'movements': const [],
          'journals': const [],
          'obligations': const [],
          'fulfilments': const [],
          'receipts': const [],
          'costBasis': const [],
          'accounts': const [],
          'periods': const [],
          'policies': const [],
          'audits': const [],
        }, workspaceId: labWs),
        throwsFormatException,
      );
      expectFrozen(freeze(labWs, h.db, h.repo), rejectBefore);

      final peer = await boot(ws: commercialWs);
      await seedW2Opening(peer, commercialWs);
      final beforePeer = freeze(commercialWs, peer.db, peer.repo);
      h.db.close();
      final reopened = await ZarAccountingSqlite.openDisposableC4LabFixtureFile(
        path,
      );
      final repo = ZarPersistentAccountingRepository(
        db: reopened,
        workspaceId: labWs,
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      expect(repo.memoryStore.c4LabAuthorized, isTrue);
      expect(reopened.loadC4PolicyProvenance(labWs), isNotEmpty);
      expect(carrying(repo, 'gold:750'), BigInt.from(999900000));
      expectFrozen(freeze(commercialWs, peer.db, peer.repo), beforePeer);
      reopened.close();
      peer.db.close();
    },
  );

  test(
    'C4-R1a trusted fixture identity and non-forgeable atomic persist',
    () async {
      final dir = await Directory.systemTemp.createTemp('e2c4-r1a-');
      addTearDown(() async {
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      });
      final ordinaryPath = '${dir.path}/ordinary.db';
      late Map<String, Object?> ordinaryBefore;
      {
        final ordinary = await ZarAccountingSqlite.openUnifiedFile(
          ordinaryPath,
        );
        ordinary.saveIndustryConfig(labWs, meltedCaps().toMap());
        ordinaryBefore = cloneBackup(ordinary.exportBackup(labWs));
        ordinary.close();
      }
      await expectLater(
        ZarAccountingSqlite.openDisposableC4LabFixtureFile(ordinaryPath),
        throwsFormatException,
      );
      final stillOrdinary = await ZarAccountingSqlite.openUnifiedFile(
        ordinaryPath,
      );
      expect(stillOrdinary.exportBackup(labWs), ordinaryBefore);
      stillOrdinary.close();

      final fixturePath = '${dir.path}/fixture.db';
      {
        final created =
            await ZarAccountingSqlite.openDisposableC4LabFixtureFile(
              fixturePath,
            );
        expect(created.hasC4LabFixtureSeal, isTrue);
        created.close();
      }
      final reopened = await ZarAccountingSqlite.openDisposableC4LabFixtureFile(
        fixturePath,
      );
      expect(reopened.disposableC4LabFixture, isTrue);
      expect(reopened.hasC4LabFixtureSeal, isTrue);
      reopened.close();

      final h = await boot(ws: labWs, authorizeLab: true);
      await seedW2Opening(h, labWs);
      final before = freeze(labWs, h.db, h.repo);
      h.repo.memoryStore.c4LabAuthorized = true;
      h.repo.memoryStore.c4LabWorkspaceId = labWs;
      h.repo.memoryStore.c4PolicyId = ZarC4NoLossPolicy.policyId;
      h.repo.memoryStore.c4PolicyVersion = ZarC4NoLossPolicy.policyVersion;
      final engine = ZarPostAccountingEvent(h.repo.memoryStore);
      final forgedAuthority = Object();
      ZarPostAccountingCommand c4Cmd(String key, String dest, String reason) =>
          ZarPostAccountingCommand(
            workspaceId: labWs,
            idempotencyKey: key,
            actorId: actor,
            economicType: ZarSettlementEconomicType.physicalTransformation,
            effectiveAt: day.add(const Duration(minutes: 5)),
            payload: {
              'sourceLotId': 'L740',
              'destLotId': dest,
              'sourceAlloyGrams': '75',
              'destAlloyGrams': '74',
              'sourceFineness': '740',
              'destFineness': '750',
              'cashboxId': cash,
              'reason': reason,
              'policyId': ZarC4NoLossPolicy.policyId,
              'policyVersion': ZarC4NoLossPolicy.policyVersion,
            },
          );
      expect(
        () => engine.post(c4Cmd('r1a-direct', 'R1AD', 'direct-bypass')),
        throwsFormatException,
      );
      expect(
        () => engine.post(
          c4Cmd('r1a-forged-auth', 'R1AF', 'forged-authority'),
          c4TrustedAtomicAuthority: forgedAuthority,
        ),
        throwsFormatException,
      );
      expectFrozen(freeze(labWs, h.db, h.repo), before);

      expect(
        () => h.db.commitReceipt(
          receipt: ZarPostingReceipt(
            event: ZarAccountingEvent(
              eventId: 'forged-c4',
              workspaceId: labWs,
              idempotencyKey: 'r1a-gate-only',
              economicType: ZarSettlementEconomicType.physicalTransformation,
              payloadFingerprint: 'forged',
              effectiveAt: day,
              createdAt: day,
              actorId: actor,
            ),
            journals: const [],
            movements: const [],
            obligationsCreated: const [],
            obligationsUpdated: const [],
            replayed: false,
            postedAt: day,
          ),
          commandPayload: c4Cmd(
            'r1a-gate-only',
            'R1AG',
            'gate-only-bypass',
          ).payload,
          engineVersion: ZarAccountingFeatureFlags.engineVersion,
          c4TrustedAtomicAuthority: forgedAuthority,
        ),
        throwsFormatException,
      );
      h.db.rawDatabase.execute('BEGIN IMMEDIATE');
      expect(
        () => h.db.insertC4ChildLot(
          ZarMeltedLotRecord(
            workspaceId: labWs,
            lotId: 'R1A-CHILD',
            economicAssetKey: 'gold:750',
            observationalAlloyGrams: '74',
            declaredFineness: '750',
            ownership: ZarOwnershipKind.owned,
            cashboxId: cash,
            actorId: actor,
            originalLotId: 'L740',
            allowC4Lineage: true,
          ),
          alreadyInTransaction: true,
        ),
        throwsFormatException,
      );
      expect(
        () => h.db.insertC4LotBindingPair(
          const [],
          alreadyInTransaction: true,
          c4TrustedAtomicAuthority: forgedAuthority,
        ),
        throwsFormatException,
      );
      expect(
        () => h.db.insertC4PolicyProvenance(
          ZarC4PolicyProvenanceRecord(
            workspaceId: labWs,
            eventId: 'forged-c4',
            policyId: ZarC4NoLossPolicy.policyId,
            policyVersion: ZarC4NoLossPolicy.policyVersion,
            kind: 'physicalTransformation',
            sourceLotId: 'L740',
            destLotId: 'R1A-CHILD',
            sourceAssetKey: 'gold:740',
            destAssetKey: 'gold:750',
            sourceAlloyGrams: '75',
            destAlloyGrams: '74',
            allocatedCarryingToman: '1',
            sourceQtyAfter: '0',
            sourceCarryingAfter: '0',
            destQtyAfter: '74',
            destCarryingAfter: '1',
            actorId: actor,
            recordedAt: day,
          ),
          alreadyInTransaction: true,
        ),
        throwsFormatException,
      );
      expect(
        () => h.db.markC4ProvenanceReversed(
          workspaceId: labWs,
          originalEventId: 'forged-c4',
          reversalEventId: 'forged-rev',
          alreadyInTransaction: true,
          c4TrustedAtomicAuthority: forgedAuthority,
        ),
        throwsFormatException,
      );
      h.db.rawDatabase.execute('ROLLBACK');
      h.repo.rehydrateFromSqlite();
      expectFrozen(freeze(labWs, h.db, h.repo), before);

      final posted = transform(h, ws: labWs, key: 'r1a-ok');
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      final persistTarget = await boot(ws: labWs, authorizeLab: true);
      await seedW2Opening(persistTarget, labWs);
      final persistBefore = freeze(labWs, persistTarget.db, persistTarget.repo);
      expect(
        () => persistTarget.db.commitReceipt(
          receipt: posted.value!,
          commandPayload: {
            'sourceLotId': 'L740',
            'destLotId': 'L750C',
            'sourceAlloyGrams': '75',
            'destAlloyGrams': '74',
            'sourceFineness': '740',
            'destFineness': '750',
            'cashboxId': cash,
            'reason': 'persist-bypass',
            'policyId': ZarC4NoLossPolicy.policyId,
            'policyVersion': ZarC4NoLossPolicy.policyVersion,
          },
          engineVersion: ZarAccountingFeatureFlags.engineVersion,
        ),
        throwsFormatException,
      );
      expectFrozen(
        freeze(labWs, persistTarget.db, persistTarget.repo),
        persistBefore,
      );
      persistTarget.db.close();
      expect(h.db.loadC4PolicyProvenance(labWs), hasLength(1));
      h.db.close();
    },
  );

  test(
    'C4-R2a journal role, carrying, payload, and same-db peer freeze',
    () async {
      final dir = await Directory.systemTemp.createTemp('e2c4-r2a-');
      addTearDown(() async {
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      });
      final path = '${dir.path}/acct.db';
      final lab = await boot(ws: labWs, authorizeLab: true, path: path);
      await seedW2Opening(lab, labWs);
      final posted = transform(lab, ws: labWs, key: 'r2a-src');
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      final originalBackup = cloneBackup(lab.db.exportBackup(labWs));
      final before = freeze(labWs, lab.db, lab.repo);

      Future<void> expectReject(
        void Function(Map<String, Object?> backup) mutate,
      ) async {
        final corrupted = cloneBackup(originalBackup);
        mutate(corrupted);
        final beforeTarget = freeze(labWs, lab.db, lab.repo);
        expect(
          () => lab.db.restoreBackup(corrupted, targetWorkspaceId: labWs),
          throwsFormatException,
        );
        expectFrozen(freeze(labWs, lab.db, lab.repo), beforeTarget);
      }

      await expectReject((backup) {
        final journals = backupRows(backup, 'journals');
        final c4Journal = journals.firstWhere(
          (j) => j['event_id'] == posted.value!.event.eventId,
        );
        final lines = backupRows(backup, 'lines');
        final debit = lines.firstWhere(
          (l) =>
              l['journal_id'] == c4Journal['journal_id'] &&
              '${l['debit_toman']}' != '0',
        );
        final cashAcct = backupRows(backup, 'accounts').firstWhere(
          (a) =>
              '${a['system_role']}'.startsWith('cash') ||
              '${a['account_id']}' == 'acct-1100',
        );
        debit['account_id'] = cashAcct['account_id'];
        backup['lines'] = {'rows': lines};
      });
      await expectReject((backup) {
        final journals = backupRows(backup, 'journals');
        final c4Journal = journals.firstWhere(
          (j) => j['event_id'] == posted.value!.event.eventId,
        );
        final lines = backupRows(backup, 'lines');
        final debit = lines.firstWhere(
          (l) =>
              l['journal_id'] == c4Journal['journal_id'] &&
              '${l['debit_toman']}' != '0',
        );
        final expenseAcct = backupRows(backup, 'accounts').firstWhere(
          (a) =>
              '${a['account_type']}' == 'expense' ||
              '${a['system_role']}'.contains('expense') ||
              '${a['account_id']}' == 'acct-5100',
        );
        debit['account_id'] = expenseAcct['account_id'];
        backup['lines'] = {'rows': lines};
      });
      await expectReject((backup) {
        final rows = backupRows(backup, 'costBasis');
        final dest = rows.firstWhere(
          (r) => r['asset_identity_key'] == 'gold:750',
        );
        final payload = Map<String, Object?>.from(
          jsonDecode('${dest['payload_json']}') as Map,
        );
        payload['carryingCostToman'] =
            (BigInt.parse('${payload['carryingCostToman']}') + BigInt.one)
                .toString();
        dest['payload_json'] = jsonEncode(payload);
        backup['costBasis'] = {'rows': rows};
      });
      await expectReject((backup) {
        final rows = backupRows(backup, 'c4PolicyProvenance');
        rows.first['dest_qty_after'] = '99';
        backup['c4PolicyProvenance'] = {'rows': rows};
      });
      await expectReject((backup) {
        final rows = backupRows(backup, 'events');
        final ev = rows.firstWhere(
          (r) => r['event_id'] == posted.value!.event.eventId,
        );
        final payload = Map<String, Object?>.from(
          jsonDecode('${ev['payload_json']}') as Map,
        );
        payload['destLotId'] = 'FORGED-DEST';
        ev['payload_json'] = jsonEncode(payload);
        backup['events'] = {'rows': rows};
      });

      lab.db.rawDatabase.execute('BEGIN IMMEDIATE');
      expect(
        () => lab.db.insertMeltedLotBinding(
          lab.db.loadMeltedLotBindings(labWs).first,
          alreadyInTransaction: true,
          validateNow: false,
        ),
        throwsFormatException,
      );
      lab.db.rawDatabase.execute('ROLLBACK');
      expectFrozen(freeze(labWs, lab.db, lab.repo), before);

      final roundTrip = await boot(ws: labWs);
      roundTrip.db.restoreBackup(originalBackup, targetWorkspaceId: labWs);
      roundTrip.repo.rehydrateFromSqlite();
      expect(roundTrip.db.loadC4PolicyProvenance(labWs), hasLength(1));
      expect(carrying(roundTrip.repo, 'gold:750'), BigInt.from(1010000000));
      expectFrozen(freeze(labWs, lab.db, lab.repo), before);
      lab.db.close();
      roundTrip.db.close();
    },
  );

  test(
    'C4-R2a later dest sale/return carrying corruption is rejected',
    () async {
      // Independent oracles, not copied from restore output:
      // W2 dest after transform = 100 g / 1_010_000_000
      // dest sale 1 g COGS = floor(1_010_000_000 * 1 / 100) = 10_100_000
      // after sale = 99 g / 999_900_000
      // after sale + full original-cost return = 100 g / 1_010_000_000
      const destAfterSale = 999900000;
      const destAfterSaleReturn = 1010000000;

      Future<void> runWitness({
        required bool saleAndReturn,
        required int expectedDestCarrying,
        required String expectedDestQty,
      }) async {
        final dir = await Directory.systemTemp.createTemp('e2c4-r2a-later-');
        addTearDown(() async {
          try {
            await dir.delete(recursive: true);
          } catch (_) {}
        });
        final path = '${dir.path}/acct.db';
        final lab = await boot(ws: labWs, authorizeLab: true, path: path);
        await seedW2Opening(lab, labWs);
        final posted = transform(lab, ws: labWs, key: 'r2a-later');
        expect(posted.allowed, isTrue, reason: posted.denialFa);
        final sell = lab.cmds.postSaleAgreement(
          permissions: owner(labWs),
          workspaceId: labWs,
          personId: 'cust-r2a-later',
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: '1',
          amountToman: BigInt.from(20000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 7)),
          tradeId: 'r2a-later-s',
          idempotencyKey: 'r2a-later-sa',
        );
        expect(sell.allowed, isTrue, reason: sell.denialFa);
        final dlv = lab.cmds.postDelivery(
          permissions: owner(labWs),
          workspaceId: labWs,
          obligationId: goldReceiveObl(sell.value!, 'gold:750'),
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 8)),
          idempotencyKey: 'r2a-later-sd',
          meltedLotId: 'L750C',
        );
        expect(dlv.allowed, isTrue, reason: dlv.denialFa);
        if (saleAndReturn) {
          final ret = lab.cmds.postSaleReturn(
            permissions: owner(labWs),
            workspaceId: labWs,
            originalEventId: dlv.value!.event.eventId,
            personId: 'cust-r2a-later',
            quantity: '1',
            cashboxId: cash,
            actorId: actor,
            effectiveAt: day.add(const Duration(minutes: 9)),
            reason: 'برگشت فروش مقصد',
            idempotencyKey: 'r2a-later-sr',
          );
          expect(ret.allowed, isTrue, reason: ret.denialFa);
        }
        expect(poolQty(lab.repo, 'gold:750'), expectedDestQty);
        expect(
          carrying(lab.repo, 'gold:750'),
          BigInt.from(expectedDestCarrying),
        );
        final originalBackup = cloneBackup(lab.db.exportBackup(labWs));
        final before = freeze(labWs, lab.db, lab.repo);

        final roundTrip = await boot(ws: labWs);
        roundTrip.db.restoreBackup(originalBackup, targetWorkspaceId: labWs);
        roundTrip.repo.rehydrateFromSqlite();
        expect(roundTrip.db.loadC4PolicyProvenance(labWs), hasLength(1));
        expect(poolQty(roundTrip.repo, 'gold:750'), expectedDestQty);
        expect(
          carrying(roundTrip.repo, 'gold:750'),
          BigInt.from(expectedDestCarrying),
        );
        roundTrip.db.close();

        final corrupted = cloneBackup(originalBackup);
        final rows = backupRows(corrupted, 'costBasis');
        final dest = rows.firstWhere(
          (r) => r['asset_identity_key'] == 'gold:750',
        );
        final payload = Map<String, Object?>.from(
          jsonDecode('${dest['payload_json']}') as Map,
        );
        payload['carryingCostToman'] =
            (BigInt.parse('${payload['carryingCostToman']}') + BigInt.one)
                .toString();
        dest['payload_json'] = jsonEncode(payload);
        corrupted['costBasis'] = {'rows': rows};
        expect(
          () => lab.db.restoreBackup(corrupted, targetWorkspaceId: labWs),
          throwsFormatException,
        );
        expectFrozen(freeze(labWs, lab.db, lab.repo), before);
        lab.db.close();
      }

      await runWitness(
        saleAndReturn: false,
        expectedDestCarrying: destAfterSale,
        expectedDestQty: '99',
      );
      await runWitness(
        saleAndReturn: true,
        expectedDestCarrying: destAfterSaleReturn,
        expectedDestQty: '100',
      );
    },
  );

  test(
    'C4-R3a/R4a reordered restore keeps causal hold across reopen',
    () async {
      final dir = await Directory.systemTemp.createTemp('e2c4-r3a-');
      addTearDown(() async {
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      });
      final path = '${dir.path}/acct.db';
      late Map<String, Object?> backup;
      late String originalEventId;
      late String deliveryEventId;
      {
        final h = await boot(ws: labWs, authorizeLab: true, path: path);
        await seedW2Opening(h, labWs);
        final posted = transform(h, ws: labWs, key: 'r3a');
        expect(posted.allowed, isTrue, reason: posted.denialFa);
        originalEventId = posted.value!.event.eventId;
        final sell = h.cmds.postSaleAgreement(
          permissions: owner(labWs),
          workspaceId: labWs,
          personId: 'cust-r3a',
          asset: ZarAssetIdentity.gold(fineness: '740'),
          quantity: '1',
          amountToman: BigInt.from(12000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 7)),
          tradeId: 'r3a',
          idempotencyKey: 'r3a-a',
        );
        expect(sell.allowed, isTrue, reason: sell.denialFa);
        final dlv = h.cmds.postDelivery(
          permissions: owner(labWs),
          workspaceId: labWs,
          obligationId: goldReceiveObl(sell.value!, 'gold:740'),
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 8)),
          idempotencyKey: 'r3a-d',
          meltedLotId: 'L740',
        );
        expect(dlv.allowed, isTrue, reason: dlv.denialFa);
        deliveryEventId = dlv.value!.event.eventId;
        final ret = h.cmds.postSaleReturn(
          permissions: owner(labWs),
          workspaceId: labWs,
          originalEventId: deliveryEventId,
          personId: 'cust-r3a',
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 9)),
          reason: 'برگشت جبرانی',
          idempotencyKey: 'r3a-r',
        );
        expect(ret.allowed, isTrue, reason: ret.denialFa);
        backup = cloneBackup(h.db.exportBackup(labWs));
        h.db.close();
      }

      final events = backupRows(backup, 'events');
      backup['events'] = {'rows': events.reversed.toList()};
      final target = await boot(ws: labWs, authorizeLab: false, path: path);
      // Fresh fixture file at same path was closed; reopen via boot path.
      target.db.restoreBackup(backup, targetWorkspaceId: labWs);
      target.repo.rehydrateFromSqlite();
      target.repo.authorizeC4Lab();
      expect(
        target.db.hasLaterC4PoolCostEffect(
          workspaceId: labWs,
          originalEventId: originalEventId,
          sourceAssetKey: 'gold:740',
          destAssetKey: 'gold:750',
        ),
        isTrue,
      );
      final beforeReverse = freeze(labWs, target.db, target.repo);
      final blocked = target.cmds.reverseNoLossFinenessTransformation(
        permissions: owner(labWs),
        workspaceId: labWs,
        originalEventId: originalEventId,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 10)),
        reason: 'برگشت پس از reorder',
        idempotencyKey: 'r3a-rev',
      );
      expect(blocked.allowed, isFalse);
      expectFrozen(freeze(labWs, target.db, target.repo), beforeReverse);

      Future<List<Map<String, Object?>>> drainTwice(
        ZarAccountingSqlite db,
        ZarPersistentAccountingRepository repo,
      ) async {
        final posts = <Map<String, Object?>>[];
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(server.close);
        server.listen((req) async {
          final raw = await utf8.decoder.bind(req).join();
          if (req.method == 'GET' &&
              req.uri.path.contains('/accounting/snapshot')) {
            req.response.headers.contentType = ContentType.json;
            req.response.write(
              jsonEncode({
                'workspaceId': labWs,
                'complete': true,
                'events': const [],
                'movements': const [],
                'journals': const [],
                'obligations': const [],
                'fulfilments': const [],
                'receipts': const [],
                'costBasis': const [],
                'accounts': const [],
                'periods': const [],
                'policies': const [],
                'audits': const [],
              }),
            );
            await req.response.close();
            return;
          }
          if (req.method == 'POST' &&
              req.uri.path.contains('/accounting/post')) {
            final body = Map<String, Object?>.from(jsonDecode(raw) as Map);
            posts.add(body);
            req.response.headers.contentType = ContentType.json;
            req.response.write(
              jsonEncode({
                'eventId': body['localEventId'],
                'payloadFingerprint': db.eventPayloadFingerprint(
                  '${body['localEventId'] ?? ''}',
                ),
                'idempotencyKey': body['idempotencyKey'],
                'workspaceId': labWs,
              }),
            );
            await req.response.close();
            return;
          }
          req.response.statusCode = 200;
          req.response.headers.contentType = ContentType.json;
          req.response.write('{}');
          await req.response.close();
        });
        final cloud = ZarCloudOfflineRepository(
          remote: ZarPocketBaseRepository(
            client: ZarPocketBaseClient(
              baseUrl: 'http://${server.address.host}:${server.port}',
              requireHttps: false,
            ),
            workspaceId: labWs,
            businessId: labWs,
          ),
          local: ZarLocalRepository(db.local!),
          outbox: ZarSyncOutbox(db.local!),
          accounting: db,
          onAccountingSnapshotApplied: repo.rehydrateFromSqlite,
        );
        await cloud.drainOutbox();
        await cloud.drainOutbox();
        return posts;
      }

      final firstDrain = await drainTwice(target.db, target.repo);
      expect(
        firstDrain.any((p) => p['economicType'] == 'physicalTransformation'),
        isFalse,
      );
      expect(
        firstDrain.any((p) => '${p['localEventId']}' == deliveryEventId),
        isFalse,
      );
      expect(firstDrain.any((p) => p['idempotencyKey'] == 'c4-cash'), isTrue);
      expect(target.db.loadC4PolicyProvenance(labWs), isNotEmpty);
      target.db.close();

      final reopened = await ZarAccountingSqlite.openDisposableC4LabFixtureFile(
        path,
      );
      final repo = ZarPersistentAccountingRepository(
        db: reopened,
        workspaceId: labWs,
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
      expect(
        reopened.hasLaterC4PoolCostEffect(
          workspaceId: labWs,
          originalEventId: originalEventId,
          sourceAssetKey: 'gold:740',
          destAssetKey: 'gold:750',
        ),
        isTrue,
      );
      expect(repo.memoryStore.c4LabAuthorized, isTrue);
      final cmds = ZarFinancialCommands(
        writer: ZarCanonicalLiveWriter(repo),
        industryAuthority: ZarLocalIndustryTradingAuthority(
          loadCapabilities: (id) {
            final raw = reopened.loadIndustryConfig(id);
            if (raw == null) return null;
            return ZarWorkspaceCapabilities.fromMap(raw);
          },
        ),
      );
      final reopenBefore = freeze(labWs, reopened, repo);
      final reopenBlocked = cmds.reverseNoLossFinenessTransformation(
        permissions: owner(labWs),
        workspaceId: labWs,
        originalEventId: originalEventId,
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 11)),
        reason: 'برگشت پس از بازگشایی',
        idempotencyKey: 'r3a-rev-reopen',
      );
      expect(reopenBlocked.allowed, isFalse);
      expectFrozen(freeze(labWs, reopened, repo), reopenBefore);
      final secondDrain = await drainTwice(reopened, repo);
      expect(
        secondDrain.any((p) => p['economicType'] == 'physicalTransformation'),
        isFalse,
      );
      expect(
        secondDrain.any((p) => '${p['localEventId']}' == deliveryEventId),
        isFalse,
      );
      expect(reopened.loadC4PolicyProvenance(labWs), isNotEmpty);
      reopened.close();
    },
  );

  test(
    'C4-R3a/R4a mutated posting_seq cannot authorize reversal or release hold',
    () async {
      // Independent oracles for the existing source compensating-return path:
      // W2 source 150 g / 1_500_000_000 -> 75 g / 750_000_000
      // source sale 1 g COGS = 10_000_000; after sale 74 g / 740_000_000
      // full original-cost return restores 75 g / 750_000_000
      final dir = await Directory.systemTemp.createTemp('e2c4-r3a-seq-');
      addTearDown(() async {
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      });
      final path = '${dir.path}/acct.db';
      late Map<String, Object?> originalBackup;
      late String originalEventId;
      late String saleAgreementId;
      late String deliveryEventId;
      late String returnEventId;
      {
        final h = await boot(ws: labWs, authorizeLab: true, path: path);
        await seedW2Opening(h, labWs);
        final posted = transform(h, ws: labWs, key: 'r3a-seq');
        expect(posted.allowed, isTrue, reason: posted.denialFa);
        originalEventId = posted.value!.event.eventId;
        final sell = h.cmds.postSaleAgreement(
          permissions: owner(labWs),
          workspaceId: labWs,
          personId: 'cust-r3a-seq',
          asset: ZarAssetIdentity.gold(fineness: '740'),
          quantity: '1',
          amountToman: BigInt.from(12000000),
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 7)),
          tradeId: 'r3a-seq',
          idempotencyKey: 'r3a-seq-a',
        );
        expect(sell.allowed, isTrue, reason: sell.denialFa);
        saleAgreementId = sell.value!.event.eventId;
        final dlv = h.cmds.postDelivery(
          permissions: owner(labWs),
          workspaceId: labWs,
          obligationId: goldReceiveObl(sell.value!, 'gold:740'),
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 8)),
          idempotencyKey: 'r3a-seq-d',
          meltedLotId: 'L740',
        );
        expect(dlv.allowed, isTrue, reason: dlv.denialFa);
        deliveryEventId = dlv.value!.event.eventId;
        final cogs = dlv.value!.journals
            .expand((j) => j.lines)
            .where((l) => l.debitToman == BigInt.from(10000000))
            .fold<BigInt>(BigInt.zero, (s, l) => s + l.debitToman);
        expect(cogs, BigInt.from(10000000));
        expect(poolQty(h.repo, 'gold:740'), '74');
        expect(carrying(h.repo, 'gold:740'), BigInt.from(740000000));
        final ret = h.cmds.postSaleReturn(
          permissions: owner(labWs),
          workspaceId: labWs,
          originalEventId: deliveryEventId,
          personId: 'cust-r3a-seq',
          quantity: '1',
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 9)),
          reason: 'برگشت جبرانی فروش مبدأ',
          idempotencyKey: 'r3a-seq-r',
        );
        expect(ret.allowed, isTrue, reason: ret.denialFa);
        returnEventId = ret.value!.event.eventId;
        expect(poolQty(h.repo, 'gold:740'), '75');
        expect(carrying(h.repo, 'gold:740'), BigInt.from(750000000));
        originalBackup = cloneBackup(h.db.exportBackup(labWs));
        h.db.close();
      }

      Future<List<Map<String, Object?>>> drainTwice(
        ZarAccountingSqlite db,
        ZarPersistentAccountingRepository repo,
      ) async {
        final posts = <Map<String, Object?>>[];
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(server.close);
        server.listen((req) async {
          final raw = await utf8.decoder.bind(req).join();
          if (req.method == 'GET' &&
              req.uri.path.contains('/accounting/snapshot')) {
            req.response.headers.contentType = ContentType.json;
            req.response.write(
              jsonEncode({
                'workspaceId': labWs,
                'complete': true,
                'events': const [],
                'movements': const [],
                'journals': const [],
                'obligations': const [],
                'fulfilments': const [],
                'receipts': const [],
                'costBasis': const [],
                'accounts': const [],
                'periods': const [],
                'policies': const [],
                'audits': const [],
              }),
            );
            await req.response.close();
            return;
          }
          if (req.method == 'POST' &&
              req.uri.path.contains('/accounting/post')) {
            final body = Map<String, Object?>.from(jsonDecode(raw) as Map);
            posts.add(body);
            req.response.headers.contentType = ContentType.json;
            req.response.write(
              jsonEncode({
                'eventId': body['localEventId'],
                'payloadFingerprint': db.eventPayloadFingerprint(
                  '${body['localEventId'] ?? ''}',
                ),
                'idempotencyKey': body['idempotencyKey'],
                'workspaceId': labWs,
              }),
            );
            await req.response.close();
            return;
          }
          req.response.statusCode = 200;
          req.response.headers.contentType = ContentType.json;
          req.response.write('{}');
          await req.response.close();
        });
        final cloud = ZarCloudOfflineRepository(
          remote: ZarPocketBaseRepository(
            client: ZarPocketBaseClient(
              baseUrl: 'http://${server.address.host}:${server.port}',
              requireHttps: false,
            ),
            workspaceId: labWs,
            businessId: labWs,
          ),
          local: ZarLocalRepository(db.local!),
          outbox: ZarSyncOutbox(db.local!),
          accounting: db,
          onAccountingSnapshotApplied: repo.rehydrateFromSqlite,
        );
        await cloud.drainOutbox();
        await cloud.drainOutbox();
        return posts;
      }

      Future<void> assertHeldAfterRestore(Map<String, Object?> backup) async {
        final target = await boot(ws: labWs, authorizeLab: false, path: path);
        target.db.restoreBackup(backup, targetWorkspaceId: labWs);
        target.repo.rehydrateFromSqlite();
        target.repo.authorizeC4Lab();
        expect(poolQty(target.repo, 'gold:740'), '75');
        expect(carrying(target.repo, 'gold:740'), BigInt.from(750000000));
        expect(
          target.db.hasLaterC4PoolCostEffect(
            workspaceId: labWs,
            originalEventId: originalEventId,
            sourceAssetKey: 'gold:740',
            destAssetKey: 'gold:750',
          ),
          isTrue,
        );
        expect(
          target.db.c4AffectedPoolEventMustHold(
            workspaceId: labWs,
            eventId: deliveryEventId,
          ),
          isTrue,
        );
        final beforeReverse = freeze(labWs, target.db, target.repo);
        final blocked = target.cmds.reverseNoLossFinenessTransformation(
          permissions: owner(labWs),
          workspaceId: labWs,
          originalEventId: originalEventId,
          cashboxId: cash,
          actorId: actor,
          effectiveAt: day.add(const Duration(minutes: 10)),
          reason: 'برگشت پس از دستکاری ترتیب',
          idempotencyKey: 'r3a-seq-rev',
        );
        expect(blocked.allowed, isFalse);
        expectFrozen(freeze(labWs, target.db, target.repo), beforeReverse);
        final posts = await drainTwice(target.db, target.repo);
        expect(
          posts.any((p) => p['economicType'] == 'physicalTransformation'),
          isFalse,
        );
        expect(
          posts.any((p) => '${p['localEventId']}' == deliveryEventId),
          isFalse,
        );
        expect(posts.any((p) => p['idempotencyKey'] == 'c4-cash'), isTrue);
        expect(target.db.loadC4PolicyProvenance(labWs), isNotEmpty);
        target.db.close();
      }

      await assertHeldAfterRestore(cloneBackup(originalBackup));

      final mutated = cloneBackup(originalBackup);
      final events = backupRows(mutated, 'events');
      int seqOf(String eventId) =>
          events.firstWhere((r) => r['event_id'] == eventId)['posting_seq']
              as int;
      final transformSeq = seqOf(originalEventId);
      final agreementSeq = seqOf(saleAgreementId);
      final deliverySeq = seqOf(deliveryEventId);
      final returnSeq = seqOf(returnEventId);
      expect(agreementSeq < deliverySeq && deliverySeq < returnSeq, isTrue);
      expect(transformSeq < agreementSeq, isTrue);
      final slots = [transformSeq, agreementSeq, deliverySeq, returnSeq]
        ..sort();
      events.firstWhere(
        (r) => r['event_id'] == saleAgreementId,
      )['posting_seq'] = slots[0];
      events.firstWhere(
        (r) => r['event_id'] == deliveryEventId,
      )['posting_seq'] = slots[1];
      events.firstWhere((r) => r['event_id'] == returnEventId)['posting_seq'] =
          slots[2];
      events.firstWhere(
        (r) => r['event_id'] == originalEventId,
      )['posting_seq'] = slots[3];
      mutated['events'] = {'rows': events};
      expect(seqOf(saleAgreementId) < seqOf(deliveryEventId), isTrue);
      expect(seqOf(deliveryEventId) < seqOf(returnEventId), isTrue);
      expect(seqOf(returnEventId) < seqOf(originalEventId), isTrue);
      final uniqueSeq = events.map((r) => r['posting_seq']).toSet();
      expect(uniqueSeq, hasLength(events.length));
      expect(events.every((r) => (r['posting_seq'] as int) > 0), isTrue);

      await assertHeldAfterRestore(mutated);
    },
  );

  test(
    'C4-R3a snapshot rejects affected-pool conflict and keeps dependents',
    () async {
      final h = await boot(ws: labWs, authorizeLab: true);
      await seedW2Opening(h, labWs);
      final posted = transform(h, ws: labWs, key: 'r3a-snap');
      expect(posted.allowed, isTrue, reason: posted.denialFa);
      final sell = h.cmds.postSaleAgreement(
        permissions: owner(labWs),
        workspaceId: labWs,
        personId: 'cust-snap',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '1',
        amountToman: BigInt.from(20000000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 7)),
        tradeId: 'snap',
        idempotencyKey: 'snap-a',
      );
      expect(sell.allowed, isTrue, reason: sell.denialFa);
      final dlv = h.cmds.postDelivery(
        permissions: owner(labWs),
        workspaceId: labWs,
        obligationId: goldReceiveObl(sell.value!, 'gold:750'),
        quantity: '1',
        cashboxId: cash,
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 8)),
        idempotencyKey: 'snap-d',
      );
      expect(dlv.allowed, isTrue, reason: dlv.denialFa);
      h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(3000),
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 9)),
        idempotencyKey: 'snap-cash',
      );
      final before = freeze(labWs, h.db, h.repo);
      expect(
        () => h.db.applyServerAccountingSnapshot({
          'workspaceId': labWs,
          'complete': true,
          'events': [
            {
              'eventId': 'server-gold-sale',
              'idempotencyKey': 'server-gold-sale',
              'economicType': 'delivery',
              'payloadFingerprint': 'x',
              'effectiveAt': day.toIso8601String(),
              'createdAt': day.toIso8601String(),
              'actorId': actor,
              'payload': const {},
            },
          ],
          'movements': [
            {
              'movementId': 'server-mv',
              'eventId': 'server-gold-sale',
              'cashboxId': cash,
              'assetIdentityKey': 'gold:750',
              'quantityDelta': '-1',
              'ownership': 'owned',
              'effectiveAt': day.toIso8601String(),
            },
          ],
          'journals': const [],
          'obligations': const [],
          'fulfilments': const [],
          'receipts': const [],
          'costBasis': const [],
          'accounts': const [],
          'periods': const [],
          'policies': const [],
          'audits': const [],
        }, workspaceId: labWs),
        throwsFormatException,
      );
      expectFrozen(freeze(labWs, h.db, h.repo), before);
      expect(
        () => h.db.applyServerAccountingSnapshot({
          'workspaceId': labWs,
          'complete': true,
          'events': [
            {
              'eventId': posted.value!.event.eventId,
              'idempotencyKey': 'server-c4-collision',
              'economicType': 'physicalTransformation',
              'payloadFingerprint': 'x',
              'effectiveAt': day.toIso8601String(),
              'createdAt': day.toIso8601String(),
              'actorId': actor,
              'payload': const {},
            },
          ],
          'movements': const [],
          'journals': const [],
          'obligations': const [],
          'fulfilments': const [],
          'receipts': const [],
          'costBasis': const [],
          'accounts': const [],
          'periods': const [],
          'policies': const [],
          'audits': const [],
        }, workspaceId: labWs),
        throwsFormatException,
      );
      expectFrozen(freeze(labWs, h.db, h.repo), before);
      h.db.applyServerAccountingSnapshot({
        'workspaceId': labWs,
        'complete': true,
        'events': const [],
        'movements': const [],
        'journals': const [],
        'obligations': const [],
        'fulfilments': const [],
        'receipts': const [],
        'costBasis': const [],
        'accounts': const [],
        'periods': const [],
        'policies': const [],
        'audits': const [],
      }, workspaceId: labWs);
      h.repo.rehydrateFromSqlite();
      expect(h.db.loadC4PolicyProvenance(labWs), isNotEmpty);
      expect(poolQty(h.repo, 'gold:750'), '99');
      expect(h.repo.meltedLotRemainingGrams('L750C'), '74');
      expect(carrying(h.repo, 'gold:750'), BigInt.from(999900000));
      expect(h.db.loadMeltedLotBindings(labWs), isNotEmpty);
      expect(h.repo.memoryStore.c4LabAuthorized, isTrue);
      expect(
        h.repo.memoryStore.events.values.any(
          (e) => e.idempotencyKey == 'snap-d',
        ),
        isTrue,
      );
      expect(
        h.repo.memoryStore.events.values.any(
          (e) => e.idempotencyKey == 'snap-cash',
        ),
        isTrue,
      );
      h.db.close();
    },
  );
}
