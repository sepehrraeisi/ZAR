import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/application/accounting/zar_tx16_five_path_queries.dart';
import 'package:flutter_app/application/industry/zar_local_industry_trading_authority.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/features/editors/confirmed_quick_add_sheet.dart';
import 'package:flutter_app/features/editors/quick_entry_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

/// Independent TX-16 oracles. Expected values are contract literals, not
/// extracted from observed engine output.
void main() {
  const ws = 'ws-tx16';
  const actor = 'owner-tx16';
  const cash = 'main';
  const person = 'C1';
  final openAt = DateTime.utc(2026, 12, 29, 8);
  final tAgree = DateTime.utc(2026, 12, 29, 9);
  final tRecv = DateTime.utc(2026, 12, 29, 10);
  final tCollect = DateTime.utc(2026, 12, 29, 11);
  const rateAt = '2026-12-29T09:00:00.000Z';

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFxArConversionForIsolatedTests();
    ZarAccountingFeatureFlags.enableBankPosCheckForIsolatedTests();
  });
  tearDown(ZarAccountingFeatureFlags.resetToSafeDefaults);

  ZarUserPermissionSnapshot owner() =>
      ZarUserPermissionSnapshot.localOwner(userId: actor, workspaceId: ws);

  ZarUserPermissionSnapshot restricted() => ZarUserPermissionSnapshot(
    userId: actor,
    workspaceId: ws,
    role: 'member',
    canPostManualJournal: false,
    canManageMembers: false,
    canViewSensitiveFinancial: false,
    canViewProfessionalReports: false,
  );

  ZarWorkspaceCapabilities fxCaps() => ZarWorkspaceCapabilities(
    enabledActivities: {ZarBusinessActivity.currencyFx},
    tradingAssets: ZarEnabledTradingAssets(
      identities: [
        ZarAssetIdentity.currency('USD'),
        ZarAssetIdentity.currency('EUR'),
      ],
      defaultTradingAssetKey: 'currency:USD',
      displayOrderKeys: const ['currency:USD', 'currency:EUR'],
    ),
  );

  Future<
    ({
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter writer,
      ZarFinancialCommands cmds,
      String? path,
    })
  >
  boot({String? path}) async {
    final db = path == null
        ? await ZarAccountingSqlite.openUnifiedMemory()
        : await ZarAccountingSqlite.openUnifiedFile(path);
    db.saveIndustryConfig(ws, fxCaps().toMap());
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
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
    return (db: db, repo: repo, writer: writer, cmds: cmds, path: path);
  }

  String financialIdentity(ZarAccountingSqlite db) {
    final backup = db.exportBackup(ws);
    return jsonEncode({
      'events': backup['events'],
      'journals': backup['journals'],
      'lines': backup['lines'],
      'movements': backup['movements'],
      'obligations': backup['obligations'],
      'fulfilments': backup['fulfilments'],
      'costBasis': backup['costBasis'],
    });
  }

  BigInt ar(ZarPersistentAccountingRepository repo, {DateTime? asOf}) {
    final engine = ZarReportingEngine(repo.memoryStore);
    final bs = engine.balanceSheet(asOf: asOf);
    for (final row in bs.assets) {
      if (row.accountId.endsWith('1500') || row.accountId == 'acct-1500') {
        return row.balanceToman;
      }
    }
    return BigInt.zero;
  }

  BigInt cashQty(ZarPersistentAccountingRepository repo, {DateTime? asOf}) =>
      BigInt.parse(
        repo.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
          asOf: asOf,
        ),
      );

  String usdQty(ZarPersistentAccountingRepository repo, {DateTime? asOf}) =>
      repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('USD'),
        asOf: asOf,
      );

  BigInt carrying(ZarPersistentAccountingRepository repo) =>
      repo.memoryStore.costLayerForAsset('currency:USD')?.carryingCostToman ??
      BigInt.zero;

  BigInt bankA(ZarPersistentAccountingRepository repo, {DateTime? asOf}) {
    final engine = ZarReportingEngine(repo.memoryStore);
    final bs = engine.balanceSheet(asOf: asOf);
    for (final row in [...bs.assets]) {
      if (row.accountId.contains('1200') ||
          (repo.memoryStore.accounts[row.accountId]?.systemRole ?? '')
              .startsWith('bank:')) {
        if ((repo.memoryStore.accounts[row.accountId]?.systemRole ?? '') ==
            'bank:A') {
          return row.balanceToman;
        }
      }
    }
    final acct = repo.memoryStore.accounts.values
        .where((a) => a.systemRole == 'bank:A')
        .toList();
    if (acct.isEmpty) return BigInt.zero;
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final j in repo.memoryStore.journals.values) {
      if (asOf != null && j.effectiveAt.isAfter(asOf)) continue;
      for (final line in j.lines) {
        if (line.accountId != acct.single.accountId) continue;
        debit += line.debitToman;
        credit += line.creditToman;
      }
    }
    return debit - credit;
  }

  ZarProfitAndLossReport pl(ZarPersistentAccountingRepository repo) =>
      ZarReportingEngine(repo.memoryStore).profitAndLoss();

  String arId(ZarPersistentAccountingRepository repo) => repo
      .memoryStore
      .obligations
      .values
      .singleWhere(
        (o) =>
            o.personId == person &&
            o.isRecognizedReceivable &&
            o.assetIdentity.key == 'currency:TOMAN',
      )
      .obligationId;

  Future<void> seedOpening(
    ({
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      ZarCanonicalLiveWriter writer,
      ZarFinancialCommands cmds,
      String? path,
    })
    h,
  ) async {
    h.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: openAt,
      idempotencyKey: 'tx16-cash',
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankAccountRegister,
      payload: {'bankAccountId': 'A', 'displayName': 'بانک آ'},
      actorId: actor,
      effectiveAt: openAt,
      idempotencyKey: 'tx16-bank-reg',
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'A', 'amountToman': '50000000'},
      actorId: actor,
      effectiveAt: openAt,
      idempotencyKey: 'tx16-bank-open',
    );
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '400',
      carryingCostToman: BigInt.from(40000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 1)),
      idempotencyKey: 'tx16-usd',
    );
    h.writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 2)),
      idempotencyKey: 'tx16-ar',
    );
  }

  Map<String, Object?> agreementPayload({
    required String obligationId,
    String qty = '200',
    String rate = '300000',
    String? equivalent = '60000000',
    String cashPart = '0',
    String asset = 'currency:USD',
  }) => {
    'personId': person,
    'obligationId': obligationId,
    'cashboxId': cash,
    'assetIdentityKey': asset,
    'quantity': qty,
    'agreedRateToman': rate,
    'agreedRateAt': rateAt,
    if (equivalent != null) 'equivalentToman': equivalent,
    'tomanCashAmount': cashPart,
  };

  test('TX16-A FX receipt against recognized Toman AR', () async {
    final h = await boot();
    await seedOpening(h);
    final beforeJournals = h.repo.memoryStore.journals.length;
    final beforeMoves = h.repo.memoryStore.movements.length;
    final agree = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionAgreement,
      payload: agreementPayload(obligationId: arId(h.repo)),
      effectiveAt: tAgree,
      idempotencyKey: 'tx16-a-agree',
    );
    expect(agree.allowed, isTrue, reason: agree.denialFa);
    expect(ar(h.repo), BigInt.from(100000000));
    expect(usdQty(h.repo), '400');
    expect(carrying(h.repo), BigInt.from(40000000));
    expect(h.repo.memoryStore.journals.length, beforeJournals);
    expect(h.repo.memoryStore.movements.length, beforeMoves);

    final recv = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(h.repo)),
        'agreementEventId': agree.value!.event.eventId,
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-a-recv',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    expect(ar(h.repo), BigInt.from(40000000));
    expect(usdQty(h.repo), '600');
    expect(carrying(h.repo), BigInt.from(100000000));
    expect(cashQty(h.repo), BigInt.from(50000000));
    expect(bankA(h.repo), BigInt.from(50000000));
    expect(pl(h.repo).revenue, BigInt.zero);
    expect(pl(h.repo).cogs, BigInt.zero);
    expect(pl(h.repo).otherIncomeExpense, BigInt.zero);
    final journal = recv.value!.journals.single;
    expect(journal.totalDebit, journal.totalCredit);
    expect(
      journal.lines
          .where((l) => l.accountId == 'acct-1300')
          .fold<BigInt>(BigInt.zero, (s, l) => s + l.debitToman),
      BigInt.from(60000000),
    );
    expect(
      journal.lines
          .where((l) => l.accountId == 'acct-1500')
          .fold<BigInt>(BigInt.zero, (s, l) => s + l.creditToman),
      BigInt.from(60000000),
    );

    final collect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(40000000),
      actorId: actor,
      effectiveAt: tCollect,
      obligationId: arId(h.repo),
      idempotencyKey: 'tx16-a-t3',
    );
    expect(collect.allowed, isTrue, reason: collect.denialFa);
    expect(ar(h.repo), BigInt.zero);
    expect(cashQty(h.repo), BigInt.from(90000000));
    expect(ar(h.repo, asOf: tAgree), BigInt.from(100000000));
    expect(ar(h.repo, asOf: tRecv), BigInt.from(40000000));
    expect(usdQty(h.repo, asOf: tAgree), '400');
    expect(usdQty(h.repo, asOf: tRecv), '600');
    final personT1 = ZarTx16ProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
      asOf: tAgree,
    );
    final personT2 = ZarTx16ProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
      asOf: tRecv,
    );
    expect(personT1.textFa.contains('مانده 100000000'), isTrue);
    expect(personT2.textFa.contains('مانده 40000000'), isTrue);
  });

  test('TX16-B atomic mixed Toman cash plus FX receipt', () async {
    final h = await boot();
    await seedOpening(h);
    final mixed = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: arId(h.repo),
          cashPart: '40000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-b',
    );
    expect(mixed.allowed, isTrue, reason: mixed.denialFa);
    expect(ar(h.repo), BigInt.zero);
    expect(cashQty(h.repo), BigInt.from(90000000));
    expect(usdQty(h.repo), '600');
    expect(carrying(h.repo), BigInt.from(100000000));
    expect(pl(h.repo).revenue, BigInt.zero);
    expect(pl(h.repo).cogs, BigInt.zero);
    final journal = mixed.value!.journals.single;
    expect(journal.totalDebit, BigInt.from(100000000));
    expect(journal.totalCredit, BigInt.from(100000000));
    expect(mixed.value!.journals, hasLength(1));
  });

  test('TX16-C market quote is display only', () async {
    final h = await boot();
    await seedOpening(h);
    h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(h.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-c-recv',
    );
    final before = financialIdentity(h.db);
    final missing = ZarTx16ProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(missing.textFa.contains('ارزش بازار ناموجود'), isTrue);
    final quoted = ZarTx16ProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      quotes: [
        ZarMarketRateQuote(
          quoteId: 'q-c',
          workspaceId: ws,
          assetIdentity: ZarAssetIdentity.currency('USD'),
          unitPriceToman: BigInt.from(310000),
          quotedAt: tRecv,
          sourceKind: ZarMarketRateSourceKind.manual,
          unitLabel: 'USD',
        ),
      ],
    );
    expect(quoted.textFa.contains('186000000'), isTrue);
    final valuation = ZarReportingEngine(h.repo.memoryStore).inventoryValuation(
      marketUnitPriceByAssetKey: {'currency:USD': BigInt.from(310000)},
    );
    final usd = valuation.rows.singleWhere(
      (r) => r.asset.key == 'currency:USD',
    );
    expect(usd.marketValueToman, BigInt.from(186000000));
    expect(financialIdentity(h.db), before);
    expect(carrying(h.repo), BigInt.from(100000000));
    expect(pl(h.repo).netProfit, BigInt.zero);
  });

  test('TX16-D immediate linked original-cost reverse', () async {
    final h = await boot();
    await seedOpening(h);
    final recv = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(h.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-d-recv',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final rev = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': recv.value!.event.eventId},
      effectiveAt: tCollect,
      idempotencyKey: 'tx16-d-rev',
    );
    expect(rev.allowed, isTrue, reason: rev.denialFa);
    expect(usdQty(h.repo), '400');
    expect(carrying(h.repo), BigInt.from(40000000));
    expect(ar(h.repo), BigInt.from(100000000));
    expect(cashQty(h.repo), BigInt.from(50000000));
    expect(bankA(h.repo), BigInt.from(50000000));
    expect(pl(h.repo).revenue, BigInt.zero);
    expect(pl(h.repo).cogs, BigInt.zero);
    final dup = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': recv.value!.event.eventId},
      effectiveAt: tCollect,
      idempotencyKey: 'tx16-d-rev-dup',
    );
    expect(dup.allowed, isFalse);
    expect(usdQty(h.repo), '400');
    expect(ar(h.repo), BigInt.from(100000000));
  });

  test('TX16-N1 native USD obligation rejects Toman collection', () async {
    final h = await boot();
    await seedOpening(h);
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '600',
      amountToman: BigInt.from(180000000),
      actorId: actor,
      effectiveAt: tAgree,
      tradeId: 'usd-buy-n1',
      idempotencyKey: 'tx16-n1-buy',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final usdObl = buy.value!.obligationsCreated
        .firstWhere((o) => o.assetIdentity.key == 'currency:USD')
        .obligationId;
    final before = financialIdentity(h.db);
    final collect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(1000000),
      actorId: actor,
      effectiveAt: tRecv,
      obligationId: usdObl,
      idempotencyKey: 'tx16-n1-col',
    );
    expect(collect.allowed, isFalse);
    expect(
      h.repo.memoryStore.obligations[usdObl]!.remainingQuantity,
      '600',
    );
    expect(financialIdentity(h.db), before);
  });

  test('TX16-N2 missing rate or market substitution is rejected', () async {
    final h = await boot();
    await seedOpening(h);
    final before = financialIdentity(h.db);
    for (final payload in [
      {
        ...agreementPayload(obligationId: arId(h.repo)),
        'agreedRateToman': '',
        'confirmed': true,
      },
      {
        ...agreementPayload(obligationId: arId(h.repo)),
        'agreedRateAt': '',
        'confirmed': true,
      },
      {
        ...agreementPayload(obligationId: arId(h.repo)),
        'useMarketRate': true,
        'confirmed': true,
      },
    ]) {
      final posted = h.cmds.postTx16(
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: payload,
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-n2-${payload.hashCode}',
      );
      expect(posted.allowed, isFalse);
    }
    expect(financialIdentity(h.db), before);
  });

  test('TX16-N3 direct FX-to-FX is rejected', () async {
    final h = await boot();
    await seedOpening(h);
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('EUR'),
      quantity: '100',
      carryingCostToman: BigInt.from(20000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 3)),
      idempotencyKey: 'tx16-eur',
    );
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '50',
      amountToman: BigInt.from(15000000),
      actorId: actor,
      effectiveAt: tAgree,
      tradeId: 'usd-n3',
      idempotencyKey: 'tx16-n3-buy',
    );
    final usdObl = buy.value!.obligationsCreated
        .firstWhere((o) => o.assetIdentity.key == 'currency:USD')
        .obligationId;
    final beforeUsd = usdQty(h.repo);
    final beforeEur = h.repo.memoryStore.cashboxQuantity(
      cashboxId: cash,
      identity: ZarAssetIdentity.currency('EUR'),
    );
    final before = financialIdentity(h.db);
    final convert = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: usdObl, asset: 'currency:EUR'),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-n3-tx',
    );
    expect(convert.allowed, isFalse);
    expect(usdQty(h.repo), beforeUsd);
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('EUR'),
      ),
      beforeEur,
    );
    expect(financialIdentity(h.db), before);
    expect(
      h.repo.memoryStore.obligations[usdObl]!.remainingQuantity,
      '50',
    );
  });

  test('TX16-N4 native FX advance without recognized AR is rejected', () async {
    final h = await boot();
    h.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: openAt,
      idempotencyKey: 'tx16-n4-cash',
    );
    final before = financialIdentity(h.db);
    final posted = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        'personId': person,
        'cashboxId': cash,
        'obligationId': 'missing-ar',
        'assetIdentityKey': 'currency:USD',
        'quantity': '200',
        'agreedRateToman': '300000',
        'agreedRateAt': rateAt,
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-n4',
    );
    expect(posted.allowed, isFalse);
    expect(financialIdentity(h.db), before);
  });

  test('TX16-N5 accepted Toman POS rail remains Dr POS Clearing Cr AR', () async {
    final h = await boot();
    await seedOpening(h);
    final capture = h.cmds.postE2h(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.posCapture,
      payload: {
        'captureId': 'POS-TX16',
        'personId': person,
        'obligationId': arId(h.repo),
        'bankAccountId': 'A',
        'grossToman': '10000000',
        'feeToman': '0',
        'netToman': '10000000',
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-n5',
    );
    expect(capture.allowed, isTrue, reason: capture.denialFa);
    final journal = capture.value!.journals.single;
    expect(
      journal.lines.any(
        (l) =>
            l.debitToman == BigInt.from(10000000) &&
            (h.repo.memoryStore.accounts[l.accountId]?.systemRole ?? '') ==
                ZarAccountSystemRole.posClearing,
      ),
      isTrue,
    );
    expect(
      journal.lines.any(
        (l) =>
            l.creditToman == BigInt.from(10000000) && l.accountId == 'acct-1500',
      ),
      isTrue,
    );
  });

  test('TX16-N6 exact integer residual remains on original Toman AR', () async {
    final h = await boot();
    await seedOpening(h);
    final recv = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: arId(h.repo),
          qty: '199',
          equivalent: '59700000',
        ),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-n6',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    expect(ar(h.repo), BigInt.from(40300000));
    final over = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: arId(h.repo),
          qty: '200',
          equivalent: '60000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tCollect,
      idempotencyKey: 'tx16-n6-over',
    );
    expect(over.allowed, isFalse);
    expect(ar(h.repo), BigInt.from(40300000));
  });

  test('TX16-N7 outgoing AP conversion remains deferred', () async {
    final h = await boot();
    await seedOpening(h);
    h.writer.postOpeningPayable(
      personId: person,
      amountToman: BigInt.from(60000000),
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 4)),
      idempotencyKey: 'tx16-n7-ap',
    );
    final before = financialIdentity(h.db);
    final posted = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(h.repo)),
        'direction': 'pay',
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-n7',
    );
    expect(posted.allowed, isFalse);
    expect(financialIdentity(h.db), before);
    expect(pl(h.repo).otherIncomeExpense, BigInt.zero);
  });

  test('TX16-N8 fractional Toman is fail-closed', () async {
    final h = await boot();
    await seedOpening(h);
    final before = financialIdentity(h.db);
    final posted = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: arId(h.repo),
          qty: '0.01',
          rate: '300050',
          equivalent: null,
        ),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-n8',
    );
    expect(posted.allowed, isFalse);
    expect(financialIdentity(h.db), before);
  });

  test('TX16-N9 mixed receipt with invalid FX component rejects all', () async {
    final h = await boot();
    await seedOpening(h);
    final before = financialIdentity(h.db);
    final posted = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: arId(h.repo),
          cashPart: '40000000',
          rate: '',
        ),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-n9',
    );
    expect(posted.allowed, isFalse);
    expect(financialIdentity(h.db), before);
    expect(cashQty(h.repo), BigInt.from(50000000));
  });

  test('TX16-N10 agreement is not receipt', () async {
    final h = await boot();
    await seedOpening(h);
    final agree = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionAgreement,
      payload: agreementPayload(obligationId: arId(h.repo)),
      effectiveAt: tAgree,
      idempotencyKey: 'tx16-n10',
    );
    expect(agree.allowed, isTrue, reason: agree.denialFa);
    expect(ar(h.repo), BigInt.from(100000000));
    expect(usdQty(h.repo), '400');
    expect(carrying(h.repo), BigInt.from(40000000));
    expect(
      h.repo.memoryStore.journals.values.where(
        (j) => j.eventId == agree.value!.event.eventId,
      ),
      isEmpty,
    );
  });

  test('TX16-N11 reverse after WAC sale is HOLD', () async {
    final h = await boot();
    await seedOpening(h);
    final recv = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(h.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-n11-recv',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final sell = h.cmds.postSaleAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: 'fx-sale',
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '300',
      amountToman: BigInt.from(90000000),
      actorId: actor,
      effectiveAt: tCollect,
      tradeId: 'usd-n11',
      idempotencyKey: 'tx16-n11-sell',
    );
    expect(sell.allowed, isTrue, reason: sell.denialFa);
    final dlv = h.cmds.postDelivery(
      permissions: owner(),
      workspaceId: ws,
      obligationId: sell.value!.obligationsCreated
          .firstWhere(
            (o) =>
                o.assetIdentity.key == 'currency:USD' &&
                o.direction == ZarObligationDirection.deliver,
          )
          .obligationId,
      quantity: '300',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: tCollect,
      idempotencyKey: 'tx16-n11-dlv',
    );
    expect(dlv.allowed, isTrue, reason: dlv.denialFa);
    expect(usdQty(h.repo), '300');
    expect(carrying(h.repo), BigInt.from(50000000));
    expect(pl(h.repo).cogs, BigInt.from(50000000));
    final before = financialIdentity(h.db);
    final rev = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': recv.value!.event.eventId},
      effectiveAt: tCollect.add(const Duration(minutes: 1)),
      idempotencyKey: 'tx16-n11-rev',
    );
    expect(rev.allowed, isFalse);
    expect(usdQty(h.repo), '300');
    expect(carrying(h.repo), BigInt.from(50000000));
    expect(financialIdentity(h.db), before);
  });

  test('five-path consumers and Quick Add production path', () async {
    final h = await boot();
    await seedOpening(h);
    final qa = h.cmds.postQuickAdd(
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-tx16',
      operation: 'دریافت',
      assetLabel: 'ارز',
      personId: person,
      amount: '200',
      currencyCode: 'USD',
      goldFineness: null,
      totalToman: null,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: tRecv,
      tx16ObligationId: arId(h.repo),
      tx16AgreedRateToman: '300000',
      tx16AgreedRateAt: rateAt,
      tx16EquivalentToman: '60000000',
      tx16ConfirmReceipt: true,
    );
    expect(qa.allowed, isTrue, reason: qa.denialFa);
    expect(ar(h.repo), BigInt.from(40000000));
    expect(usdQty(h.repo), '600');
    expect(carrying(h.repo), BigInt.from(100000000));

    for (final mode in ZarAccountingUiMode.values) {
      expect(mode, isNotNull);
      final home = ZarTx16ProductionConsumers.home(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
      );
      final box = ZarTx16ProductionConsumers.cashbox(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
      );
      final personSnap = ZarTx16ProductionConsumers.person(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        personId: person,
      );
      final reports = ZarTx16ProductionConsumers.reports(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
      );
      expect(home.available, isTrue);
      expect(home.textFa.contains('600'), isTrue);
      expect(home.textFa.contains('100000000'), isTrue);
      expect(box.textFa.contains('600'), isTrue);
      expect(box.textFa.contains('100000000'), isTrue);
      expect(personSnap.textFa.contains('40000000'), isTrue);
      expect(personSnap.textFa.contains('100000000'), isTrue);
      expect(reports.textFa.contains('currency:USD'), isTrue);
      expect(
        ZarReportingEngine(h.repo.memoryStore).profitAndLoss().revenue,
        BigInt.zero,
      );
    }
    final restrictedSnap = ZarTx16ProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: restricted(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(restrictedSnap.textFa.contains('300000'), isFalse);
    expect(restrictedSnap.textFa.contains('بهای تاریخی'), isFalse);
  });

  test('replay, H2 crash reopen, mixed reverse fail-closed, flag off', () async {
    final dir = await Directory.systemTemp.createTemp('tx16-h2-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
    var h = await boot(path: path);
    await seedOpening(h);
    final first = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(h.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-replay',
    );
    expect(first.allowed, isTrue, reason: first.denialFa);
    final after = financialIdentity(h.db);
    final replay = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(h.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-replay',
    );
    expect(replay.allowed, isTrue);
    expect(replay.value!.replayed, isTrue);
    expect(financialIdentity(h.db), after);

    expect(
      () => h.writer.runAtomic(
        (postOne) {
          postOne(
            ZarPostAccountingCommand(
              workspaceId: ws,
              idempotencyKey: 'tx16-h2',
              actorId: actor,
              economicType: ZarSettlementEconomicType.fxArConversionReceipt,
              effectiveAt: tCollect,
              payload: {
                ...agreementPayload(
                  obligationId: arId(h.repo),
                  qty: '10',
                  equivalent: '3000000',
                ),
                'confirmed': true,
              },
            ),
          );
        },
        debugFailAt: 'before_commit',
      ),
      throwsA(anything),
    );
    h.db.close();
    h = await boot(path: path);
    h.repo.rehydrateFromSqlite();
    expect(usdQty(h.repo), '600');
    expect(ar(h.repo), BigInt.from(40000000));

    final mixed = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: arId(h.repo),
          qty: '10',
          equivalent: '3000000',
          cashPart: '1000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tCollect,
      idempotencyKey: 'tx16-mixed-rev-src',
    );
    expect(mixed.allowed, isTrue, reason: mixed.denialFa);
    final mixedRev = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': mixed.value!.event.eventId},
      effectiveAt: tCollect.add(const Duration(minutes: 1)),
      idempotencyKey: 'tx16-mixed-rev',
    );
    expect(mixedRev.allowed, isFalse);

    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
    final blocked = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(h.repo), qty: '1'),
        'confirmed': true,
      },
      effectiveAt: tCollect,
      idempotencyKey: 'tx16-flag-off',
    );
    expect(blocked.allowed, isFalse);
  });

  test('authorization and negative identity witnesses preserve books', () async {
    final h = await boot();
    await seedOpening(h);
    final before = financialIdentity(h.db);
    final denied = h.cmds.postTx16(
      permissions: ZarUserPermissionSnapshot.denied(actor),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(h.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-unauth',
    );
    expect(denied.allowed, isFalse);
    for (final payload in [
      {
        ...agreementPayload(obligationId: arId(h.repo)),
        'personId': 'OTHER',
        'confirmed': true,
      },
      {
        ...agreementPayload(obligationId: 'no-such-ar'),
        'confirmed': true,
      },
      {
        ...agreementPayload(obligationId: arId(h.repo), asset: 'gold:750'),
        'confirmed': true,
      },
      {
        ...agreementPayload(obligationId: arId(h.repo), qty: '0'),
        'confirmed': true,
      },
      {
        ...agreementPayload(obligationId: arId(h.repo), qty: '-1'),
        'confirmed': true,
      },
      {
        ...agreementPayload(
          obligationId: arId(h.repo),
          equivalent: '1',
        ),
        'confirmed': true,
      },
      {
        ...agreementPayload(obligationId: arId(h.repo)),
        'bankAccountId': 'A',
        'confirmed': true,
      },
    ]) {
      final posted = h.cmds.postTx16(
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: payload,
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-neg-${payload.hashCode}',
      );
      expect(posted.allowed, isFalse);
    }
    expect(financialIdentity(h.db), before);

    final recv = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(h.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-conflict-src',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final conflict = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: arId(h.repo),
          qty: '10',
          equivalent: '3000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-conflict-src',
    );
    expect(conflict.allowed, isFalse);
    expect(usdQty(h.repo), '600');
  });

  test('replay rejects mutated stored conversion content', () async {
    final h = await boot();
    await seedOpening(h);
    final recv = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(h.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-seal',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    h.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET payload_json = ? WHERE event_id = ?',
      [
        jsonEncode({
          ...agreementPayload(obligationId: arId(h.repo)),
          'equivalentToman': '1',
          'confirmed': true,
        }),
        recv.value!.event.eventId,
      ],
    );
    h.repo.rehydrateFromSqlite();
    final before = financialIdentity(h.db);
    final replay = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(h.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'tx16-seal',
    );
    expect(replay.allowed, isFalse);
    expect(replay.value?.replayed, isNot(true));
    expect(
      () => h.writer.postTx16(
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: {
          ...agreementPayload(obligationId: arId(h.repo)),
          'confirmed': true,
        },
        actorId: actor,
        effectiveAt: tRecv,
        idempotencyKey: 'tx16-seal',
      ),
      throwsFormatException,
    );
    expect(financialIdentity(h.db), before);
    expect(usdQty(h.repo), '600');
  });

  testWidgets('Quick Add production sheet shows TX-16 receipt fields', (
    tester,
  ) async {
    final h = await boot();
    await seedOpening(h);
    h.db.rawDatabase.execute(
      '''INSERT OR IGNORE INTO zar_people
         (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
         VALUES (?, ?, 0, 1, 1, ?)''',
      [person, person, actor],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-tx16-quick-add'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      body: ConfirmedQuickAddSheet(
                        people: [AppPerson(id: person, name: 'مشتری')],
                        preferenceStore: InMemoryQuickEntryPreferenceStore(),
                        initialOperation: 'دریافت',
                        initialAsset: 'ارز',
                        initialCurrencyCode: 'USD',
                        initialPersonId: person,
                        enabledTradingAssetLabels: const ['ارز'],
                        onSave: (_) async {},
                      ),
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-tx16-quick-add')));
    await tester.pumpAndSettle();
    expect(find.text('دریافت ارز بابت طلب تومانی'), findsOneWidget);
    expect(find.byKey(const ValueKey('tx16-obligation-id')), findsOneWidget);
    expect(find.byKey(const ValueKey('tx16-agreed-rate')), findsOneWidget);
    expect(find.byKey(const ValueKey('tx16-agreed-rate-at')), findsOneWidget);
    expect(find.byKey(const ValueKey('tx16-toman-cash')), findsOneWidget);
    expect(find.byKey(const ValueKey('tx16-confirm-receipt')), findsOneWidget);
    expect(find.text('توافق به‌تنهایی دریافت مالی نیست.'), findsOneWidget);
  });
}
