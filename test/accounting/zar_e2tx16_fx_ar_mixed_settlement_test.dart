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
    expect(personT1.textFa.contains('مانده قطعی 100000000'), isTrue);
    expect(personT2.textFa.contains('مانده قطعی 40000000'), isTrue);
    expect(personT1.textFa.contains('currency:USD 400'), isTrue);
    expect(personT1.textFa.contains('بهای تاریخی 40000000'), isTrue);
    expect(personT1.textFa.contains('currency:USD 400 · قطعی 400 · بهای تاریخی 100000000'), isFalse);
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

  testWidgets('Quick Add sheet submits selected Toman AR through production bridge', (
    tester,
  ) async {
    final h = await boot();
    await seedOpening(h);
    h.writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.from(70000000),
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 3)),
      idempotencyKey: 'tx16-sheet-ar2',
    );
    final ars = h.repo.memoryStore.obligations.values
        .where(
          (o) =>
              o.personId == person &&
              o.isRecognizedReceivable &&
              o.assetIdentity.key == 'currency:TOMAN',
        )
        .toList();
    expect(ars, hasLength(2));
    final selected = ars.first;
    final other = ars.last;
    h.db.rawDatabase.execute(
      '''INSERT OR IGNORE INTO zar_people
         (id, display_name, archived, created_at_micros, updated_at_micros, created_by)
         VALUES (?, ?, 0, 1, 1, ?)''',
      [person, person, actor],
    );
    QuickAddDraft? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-tx16-quick-add-submit'),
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
                        tx16ObligationRemainingFor: (personId, obligationId) {
                          final obligation =
                              h.repo.memoryStore.obligations[obligationId];
                          if (obligation == null ||
                              obligation.personId != personId) {
                            return null;
                          }
                          return obligation.remainingQuantity;
                        },
                        onSave: (draft) async {
                          saved = draft;
                          final posted = h.cmds.postQuickAdd(
                            permissions: owner(),
                            workspaceId: ws,
                            opsDocumentId: 'qa-sheet',
                            operation: draft.operation,
                            assetLabel: draft.asset,
                            personId: draft.personId,
                            amount: draft.amount,
                            currencyCode: draft.currencyCode,
                            goldFineness: draft.goldFineness,
                            totalToman: null,
                            cashboxId: cash,
                            actorId: actor,
                            effectiveAt: tRecv,
                            tx16ObligationId: draft.tx16ObligationId,
                            tx16AgreedRateToman: draft.tx16AgreedRateToman,
                            tx16AgreedRateAt: draft.tx16AgreedRateAt,
                            tx16EquivalentToman: draft.tx16EquivalentToman,
                            tx16TomanCashAmount: draft.tx16TomanCashAmount,
                            tx16ConfirmReceipt: draft.tx16ConfirmReceipt,
                          );
                          if (!posted.allowed) {
                            throw FormatException(posted.denialFa ?? 'denied');
                          }
                        },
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
    tester.view.physicalSize = const Size(1200, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.tap(find.byKey(const ValueKey('open-tx16-quick-add-submit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'مقدار'), '200');
    await tester.enterText(
      find.byKey(const ValueKey('tx16-obligation-id')),
      selected.obligationId,
    );
    await tester.enterText(
      find.byKey(const ValueKey('tx16-agreed-rate')),
      '300000',
    );
    await tester.enterText(
      find.byKey(const ValueKey('tx16-agreed-rate-at')),
      rateAt,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('tx16-confirm-receipt')));
    await tester.tap(find.byKey(const ValueKey('tx16-confirm-receipt')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ثبت دریافت ارز'));
    await tester.tap(find.text('ثبت دریافت ارز'));
    await tester.pumpAndSettle();
    expect(find.textContaining('مانده طلب انتخاب‌شده'), findsOneWidget);
    await tester.tap(find.text('تأیید و ثبت'));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    expect(saved!.tx16ObligationId, selected.obligationId);
    expect(saved!.tx16ConfirmReceipt, isTrue);
    expect(saved!.tx16TomanCashAmount, isNull);
    h.repo.rehydrateFromSqlite();
    expect(
      BigInt.parse(
        h.repo.memoryStore.obligations[selected.obligationId]!.remainingQuantity,
      ),
      BigInt.parse(selected.remainingQuantity) - BigInt.from(60000000),
    );
    expect(
      h.repo.memoryStore.obligations[other.obligationId]!.remainingQuantity,
      other.remainingQuantity,
    );
  });

  test('TX16-R1 eligibility, scale, and confirmation fail closed', () async {
    final h = await boot();
    await seedOpening(h);
    final before = financialIdentity(h.db);
    final ar = arId(h.repo);
    Future<void> reject(Map<String, Object?> payload, String key) async {
      final posted = h.cmds.postTx16(
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: payload,
        effectiveAt: tRecv,
        idempotencyKey: key,
      );
      expect(posted.allowed, isFalse, reason: key);
      expect(financialIdentity(h.db), before);
    }

    await reject({
      ...agreementPayload(
        obligationId: ar,
        asset: 'currency:ZZZ',
        qty: '200',
        rate: '300000',
        equivalent: '60000000',
      ),
      'confirmed': true,
    }, 'r1-zzz');
    await reject({
      ...agreementPayload(
        obligationId: ar,
        qty: '0.001',
        rate: '300000',
        equivalent: '300',
      ),
      'confirmed': true,
    }, 'r1-scale');
    await reject(agreementPayload(obligationId: ar), 'r1-missing-confirm');
    await reject({
      ...agreementPayload(obligationId: ar),
      'confirmed': false,
    }, 'r1-false');
    await reject({
      ...agreementPayload(obligationId: ar),
      'confirmed': 'true',
    }, 'r1-invalid');
    await reject({
      ...agreementPayload(obligationId: ar),
      'confirmed': true,
      'receiptState': 'pending',
    }, 'r1-pending');
    await reject({
      ...agreementPayload(obligationId: ar, asset: 'gold:750'),
      'confirmed': true,
    }, 'r1-gold');
    await reject({
      ...agreementPayload(obligationId: ar),
      'unit': 'mithqal',
      'confirmed': true,
    }, 'r1-unit');
    await reject({
      ...agreementPayload(
        obligationId: ar,
        qty: '0.01',
        rate: '300050',
        equivalent: null,
      ),
      'confirmed': true,
    }, 'r1-n8');

    final ok = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: ar),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r1-valid',
    );
    expect(ok.allowed, isTrue, reason: ok.denialFa);
    expect(usdQty(h.repo), '600');
    expect(
      BigInt.parse(h.repo.memoryStore.obligations[ar]!.remainingQuantity),
      BigInt.from(40000000),
    );
  });

  test('TX16-R2 chronology, sealed consumption, replay, reverse provenance', () async {
    final h = await boot();
    await seedOpening(h);
    final firstAr = arId(h.repo);
    h.writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 3)),
      idempotencyKey: 'tx16-r2-ar2',
    );
    final agree = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionAgreement,
      payload: agreementPayload(
        obligationId: firstAr,
        qty: '50',
        equivalent: '15000000',
      ),
      effectiveAt: tRecv,
      idempotencyKey: 'r2-agree',
    );
    expect(agree.allowed, isTrue, reason: agree.denialFa);
    final beforeEarly = financialIdentity(h.db);
    final early = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: firstAr,
          qty: '50',
          equivalent: '15000000',
        ),
        'agreementEventId': agree.value!.event.eventId,
        'confirmed': true,
      },
      effectiveAt: tAgree,
      idempotencyKey: 'r2-early',
    );
    expect(early.allowed, isFalse);
    expect(financialIdentity(h.db), beforeEarly);

    final futureRate = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: firstAr),
        'agreedRateAt': tCollect.toIso8601String(),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r2-future-rate',
    );
    expect(futureRate.allowed, isFalse);

    final first = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: firstAr,
          qty: '50',
          equivalent: '15000000',
        ),
        'agreementEventId': agree.value!.event.eventId,
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r2-first',
    );
    expect(first.allowed, isTrue, reason: first.denialFa);
    expect(
      BigInt.parse(h.repo.memoryStore.obligations[firstAr]!.remainingQuantity),
      BigInt.from(85000000),
    );
    final afterFirst = financialIdentity(h.db);
    final reuse = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: firstAr,
          qty: '50',
          equivalent: '15000000',
        ),
        'agreementEventId': agree.value!.event.eventId,
        'confirmed': true,
      },
      effectiveAt: tCollect,
      idempotencyKey: 'r2-reuse',
    );
    expect(reuse.allowed, isFalse);
    expect(financialIdentity(h.db), afterFirst);
    expect(
      BigInt.parse(h.repo.memoryStore.obligations[firstAr]!.remainingQuantity),
      BigInt.from(85000000),
    );

    final replay = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: firstAr,
          qty: '50',
          equivalent: '15000000',
        ),
        'agreementEventId': agree.value!.event.eventId,
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r2-first',
    );
    expect(replay.allowed, isTrue);
    expect(replay.value!.replayed, isTrue);
    expect(financialIdentity(h.db), afterFirst);

    final earlyRev = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': first.value!.event.eventId},
      effectiveAt: tAgree,
      idempotencyKey: 'r2-early-rev',
    );
    expect(earlyRev.allowed, isFalse);
    expect(financialIdentity(h.db), afterFirst);

    final legalRev = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': first.value!.event.eventId},
      effectiveAt: tCollect,
      idempotencyKey: 'r2-legal-rev',
    );
    expect(legalRev.allowed, isTrue, reason: legalRev.denialFa);
    expect(usdQty(h.repo), '400');
    expect(carrying(h.repo), BigInt.from(40000000));
    expect(
      BigInt.parse(h.repo.memoryStore.obligations[firstAr]!.remainingQuantity),
      BigInt.from(100000000),
    );
  });

  test('TX16-R3 persisted lineage corruption fail closed', () async {
    final h = await boot();
    await seedOpening(h);
    h.writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 3)),
      idempotencyKey: 'tx16-r3-ar2',
    );
    final ars = h.repo.memoryStore.obligations.values
        .where(
          (o) =>
              o.personId == person &&
              o.isRecognizedReceivable &&
              o.assetIdentity.key == 'currency:TOMAN',
        )
        .toList();
    expect(ars, hasLength(2));
    final recv = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: ars.first.obligationId),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3-recv',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final before = financialIdentity(h.db);
    final otherAr = ars.last.obligationId;
    final mutated = {
      ...agreementPayload(obligationId: otherAr),
      'confirmed': true,
    };
    h.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET payload_json = ?, payload_fingerprint = ? WHERE event_id = ?',
      [
        jsonEncode(mutated),
        ZarCanonicalAccountingCommand.fingerprint(
          workspaceId: ws,
          economicType: ZarSettlementEconomicType.fxArConversionReceipt,
          effectiveAt: tRecv,
          payload: mutated,
        ),
        recv.value!.event.eventId,
      ],
    );
    h.repo.rehydrateFromSqlite();
    expect(
      () => ZarTx16Conversion.requirePersistedIntegrity(
        h.repo.memoryStore,
        h.repo.memoryStore.events[recv.value!.event.eventId]!,
      ),
      throwsFormatException,
    );
    final replay = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: ars.first.obligationId),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3-recv',
    );
    expect(replay.allowed, isFalse);
    expect(replay.value?.replayed, isNot(true));
    expect(usdQty(h.repo), '600');

    final backup = h.db.exportBackup(ws);
    expect(
      () => h.db.restoreBackup(backup, targetWorkspaceId: ws),
      throwsFormatException,
    );
    expect(usdQty(h.repo), '600');
    expect(before, isNotEmpty);
  });

  test('TX16-R3 remaining lineage corruptions fail closed including gate off', () async {
    Future<({dynamic h, String eventId})> postMixed() async {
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
          'tomanCashAmount': '10000000',
        },
        effectiveAt: tRecv,
        idempotencyKey: 'r3-extra',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      return (h: h, eventId: recv.value!.event.eventId);
    }

    Future<void> expectCorrupt(dynamic h, String eventId) async {
      h.repo.rehydrateFromSqlite();
      expect(
        () => ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore),
        throwsFormatException,
      );
      expect(
        () => h.db.restoreBackup(h.db.exportBackup(ws), targetWorkspaceId: ws),
        throwsFormatException,
      );
    }

    final agreeCase = await postMixed();
    final agreePayload = {
      ...agreementPayload(obligationId: arId(agreeCase.h.repo)),
      'confirmed': true,
      'tomanCashAmount': '10000000',
      'agreementEventId': 'forged-agreement',
    };
    agreeCase.h.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET payload_json = ?, payload_fingerprint = ? WHERE event_id = ?',
      [
        jsonEncode(agreePayload),
        ZarCanonicalAccountingCommand.fingerprint(
          workspaceId: ws,
          economicType: ZarSettlementEconomicType.fxArConversionReceipt,
          effectiveAt: tRecv,
          payload: agreePayload,
        ),
        agreeCase.eventId,
      ],
    );
    await expectCorrupt(agreeCase.h, agreeCase.eventId);

    final missingFul = await postMixed();
    missingFul.h.db.rawDatabase.execute(
      'DELETE FROM zar_acct_obligation_fulfilments WHERE event_id = ?',
      [missingFul.eventId],
    );
    await expectCorrupt(missingFul.h, missingFul.eventId);

    final dupFul = await postMixed();
    dupFul.h.db.rawDatabase.execute(
      '''INSERT INTO zar_acct_obligation_fulfilments(
           fulfilment_id, obligation_id, workspace_id, event_id, quantity, at, payload_json
         )
         SELECT fulfilment_id || '-dup', obligation_id, workspace_id, event_id, quantity, at, payload_json
         FROM zar_acct_obligation_fulfilments WHERE event_id = ?''',
      [dupFul.eventId],
    );
    await expectCorrupt(dupFul.h, dupFul.eventId);

    final personCase = await postMixed();
    final personPayload = {
      ...agreementPayload(obligationId: arId(personCase.h.repo)),
      'confirmed': true,
      'tomanCashAmount': '10000000',
      'personId': 'OTHER',
    };
    personCase.h.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET payload_json = ?, payload_fingerprint = ? WHERE event_id = ?',
      [
        jsonEncode(personPayload),
        ZarCanonicalAccountingCommand.fingerprint(
          workspaceId: ws,
          economicType: ZarSettlementEconomicType.fxArConversionReceipt,
          effectiveAt: tRecv,
          payload: personPayload,
        ),
        personCase.eventId,
      ],
    );
    await expectCorrupt(personCase.h, personCase.eventId);

    final cashMove = await postMixed();
    cashMove.h.db.rawDatabase.execute(
      '''UPDATE zar_acct_movements SET quantity_delta = ?
         WHERE event_id = ? AND asset_identity_key = ?''',
      ['999', cashMove.eventId, 'currency:TOMAN'],
    );
    await expectCorrupt(cashMove.h, cashMove.eventId);

    final journalCase = await postMixed();
    final journalId = journalCase.h.repo.memoryStore.journals.values
        .singleWhere((j) => j.eventId == journalCase.eventId)
        .journalId;
    journalCase.h.db.rawDatabase.execute(
      '''UPDATE zar_acct_journal_lines SET account_id = ?
         WHERE journal_id = ? AND debit_toman > 0 AND account_id LIKE ?''',
      ['acct-1500', journalId, '%1300'],
    );
    await expectCorrupt(journalCase.h, journalCase.eventId);

    final fpCase = await postMixed();
    final fpPayload = {
      ...agreementPayload(obligationId: arId(fpCase.h.repo)),
      'confirmed': true,
      'tomanCashAmount': '10000000',
      'equivalentToman': '1',
    };
    fpCase.h.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET payload_json = ? WHERE event_id = ?',
      [jsonEncode(fpPayload), fpCase.eventId],
    );
    await expectCorrupt(fpCase.h, fpCase.eventId);

    final gateOff = await postMixed();
    ZarAccountingFeatureFlags.fxArConversionSettlementEnabled = false;
    final gatePayload = {
      ...agreementPayload(obligationId: arId(gateOff.h.repo)),
      'confirmed': true,
      'tomanCashAmount': '10000000',
      'quantity': '1',
    };
    gateOff.h.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET payload_json = ? WHERE event_id = ?',
      [jsonEncode(gatePayload), gateOff.eventId],
    );
    await expectCorrupt(gateOff.h, gateOff.eventId);
    ZarAccountingFeatureFlags.enableFxArConversionForIsolatedTests();

    final revCase = await boot();
    await seedOpening(revCase);
    final recv = revCase.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(revCase.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3-rev-src',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final rev = revCase.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': recv.value!.event.eventId},
      effectiveAt: tCollect,
      idempotencyKey: 'r3-rev',
    );
    expect(rev.allowed, isTrue, reason: rev.denialFa);
    revCase.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET payload_json = ? WHERE event_id = ?',
      [
        jsonEncode({'originalEventId': 'missing-original'}),
        rev.value!.event.eventId,
      ],
    );
    await expectCorrupt(revCase, rev.value!.event.eventId);
  });

  test('TX16-R4 Quick Add selects one Toman AR and rejects fractional cash', () async {
    final h = await boot();
    await seedOpening(h);
    h.writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.from(70000000),
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 3)),
      idempotencyKey: 'tx16-r4-ar2',
    );
    final buy = h.cmds.postPurchaseAgreement(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '25',
      amountToman: BigInt.from(7500000),
      actorId: actor,
      effectiveAt: tAgree,
      tradeId: 'usd-r4',
      idempotencyKey: 'tx16-r4-usd-buy',
    );
    expect(buy.allowed, isTrue, reason: buy.denialFa);
    final ars = h.repo.memoryStore.obligations.values
        .where(
          (o) =>
              o.personId == person &&
              o.isRecognizedReceivable &&
              o.assetIdentity.key == 'currency:TOMAN',
        )
        .toList();
    expect(ars.length, 2);
    final selected = ars.first;
    final other = ars.last;
    final usdObl = h.repo.memoryStore.obligations.values.singleWhere(
      (o) =>
          o.personId == person &&
          o.assetIdentity.key == 'currency:USD' &&
          o.direction == ZarObligationDirection.receive,
    );
    final usdBefore = usdObl.remainingQuantity;
    final otherBefore = other.remainingQuantity;
    final selectedBefore = selected.remainingQuantity;
    final ambiguous = h.cmds.postQuickAdd(
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-r4-amb',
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
      tx16AgreedRateToman: '300000',
      tx16ConfirmReceipt: false,
    );
    expect(ambiguous.allowed, isFalse);
    final fractional = h.cmds.postQuickAdd(
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-r4-frac',
      operation: 'دریافت',
      assetLabel: 'ارز',
      personId: person,
      amount: '10',
      currencyCode: 'USD',
      goldFineness: null,
      totalToman: null,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: tRecv,
      tx16ObligationId: selected.obligationId,
      tx16AgreedRateToman: '300000',
      tx16AgreedRateAt: rateAt,
      tx16TomanCashAmount: '10000000.5',
      tx16ConfirmReceipt: true,
    );
    expect(fractional.allowed, isFalse);
    expect(selected.remainingQuantity, selectedBefore);

    final posted = h.cmds.postQuickAdd(
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-r4',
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
      tx16ObligationId: selected.obligationId,
      tx16AgreedRateToman: '300000',
      tx16AgreedRateAt: rateAt,
      tx16EquivalentToman: '60000000',
      tx16ConfirmReceipt: true,
    );
    expect(posted.allowed, isTrue, reason: posted.denialFa);
    h.repo.rehydrateFromSqlite();
    expect(
      BigInt.parse(
        h.repo.memoryStore.obligations[selected.obligationId]!.remainingQuantity,
      ),
      BigInt.parse(selectedBefore) - BigInt.from(60000000),
    );
    expect(
      h.repo.memoryStore.obligations[other.obligationId]!.remainingQuantity,
      otherBefore,
    );
    expect(
      h.repo.memoryStore.obligations[usdObl.obligationId]!.remainingQuantity,
      usdBefore,
    );

    final native = h.cmds.postQuickAdd(
      permissions: owner(),
      workspaceId: ws,
      opsDocumentId: 'qa-r4-native',
      operation: 'دریافت',
      assetLabel: 'ارز',
      personId: person,
      amount: '5',
      currencyCode: 'USD',
      goldFineness: null,
      totalToman: null,
      cashboxId: cash,
      actorId: actor,
      effectiveAt: tCollect,
    );
    expect(native.allowed, isTrue, reason: native.denialFa);
    expect(
      h.repo.memoryStore.obligations[usdObl.obligationId]!.remainingQuantity,
      '20',
    );
  });

  test('TX16-R5 historical cutoff, reversal labels, fulfilled agreement', () async {
    final h = await boot();
    await seedOpening(h);
    final agree = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionAgreement,
      payload: agreementPayload(obligationId: arId(h.repo)),
      effectiveAt: tAgree,
      idempotencyKey: 'r5-agree',
    );
    expect(agree.allowed, isTrue, reason: agree.denialFa);
    final pending = ZarTx16ProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      asOf: tAgree,
    );
    expect(pending.textFa.contains('توافق در انتظار'), isTrue);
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
      idempotencyKey: 'r5-recv',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final before = ZarTx16ProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      asOf: tAgree,
    );
    expect(before.textFa.contains('currency:USD 400'), isTrue);
    expect(before.textFa.contains('بهای تاریخی 40000000'), isTrue);
    expect(
      before.textFa.contains('currency:USD 400') &&
          before.textFa.contains('بهای تاریخی 100000000'),
      isFalse,
    );
    final after = ZarTx16ProductionConsumers.home(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(after.textFa.contains('توافق دریافت‌شده'), isTrue);
    expect(after.textFa.contains('توافق در انتظار'), isFalse);
    final rev = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': recv.value!.event.eventId},
      effectiveAt: tCollect,
      idempotencyKey: 'r5-rev',
    );
    expect(rev.allowed, isTrue, reason: rev.denialFa);
    final earlier = ZarTx16ProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      asOf: tRecv,
    );
    expect(earlier.textFa.contains('برگشت‌شده'), isFalse);
    expect(earlier.textFa.contains('برگشت دریافت'), isFalse);
    expect(earlier.textFa.contains('دریافت تأییدشده'), isTrue);
    final now = ZarTx16ProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(now.textFa.contains('برگشت دریافت'), isTrue);
    expect(now.textFa.contains('دریافت تأییدشده برگشت‌شده'), isTrue);
    expect(now.textFa.contains('دریافت تأییدشده · قطعی'), isFalse);
    final restrictedSnap = ZarTx16ProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: restricted(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(restrictedSnap.textFa.contains('300000'), isFalse);
    expect(restrictedSnap.textFa.contains('بهای تاریخی'), isFalse);

    h.repo.bootstrapLab(cashboxIds: const [cash, 'till-b'], actorId: actor);
    final boxA = ZarTx16ProductionConsumers.cashbox(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
    );
    final boxB = ZarTx16ProductionConsumers.cashbox(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: 'till-b',
    );
    expect(boxA.textFa.contains('currency:USD 400'), isTrue);
    expect(boxA.textFa.contains('بهای تاریخی 40000000'), isTrue);
    expect(boxA.textFa.contains('بهای فضای کاری'), isTrue);
    expect(boxB.textFa.contains('currency:USD 0'), isTrue);
    expect(boxB.textFa.contains('currency:USD 400'), isFalse);
    expect(boxB.textFa.contains('بهای فضای کاری'), isTrue);
    expect(boxB.textFa.contains('بهای تاریخی 40000000'), isTrue);
    expect(now.textFa.contains('توافق مصرف‌شده برگشت‌شده'), isTrue);
    expect(now.textFa.contains('توافق در انتظار'), isFalse);
  });

  test('TX16-R1a canonical FX identity rejects alias pools', () async {
    final h = await boot();
    await seedOpening(h);
    final before = financialIdentity(h.db);
    final ar = arId(h.repo);
    Future<void> reject(String asset, String key) async {
      final posted = h.cmds.postTx16(
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: {
          ...agreementPayload(obligationId: ar, asset: asset),
          'confirmed': true,
        },
        effectiveAt: tRecv,
        idempotencyKey: key,
      );
      expect(posted.allowed, isFalse, reason: key);
      expect(financialIdentity(h.db), before);
    }

    await reject('currency:usd', 'r1a-lower');
    await reject('currency: USD', 'r1a-space');
    await reject('currency:Usd', 'r1a-mixed');

    final ok = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: ar),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r1a-valid',
    );
    expect(ok.allowed, isTrue, reason: ok.denialFa);
    expect(usdQty(h.repo), '600');
    expect(carrying(h.repo), BigInt.from(100000000));
    expect(
      BigInt.parse(h.repo.memoryStore.obligations[ar]!.remainingQuantity),
      BigInt.from(40000000),
    );
    final pools = h.repo.memoryStore.costLayers.values
        .where((l) => l.assetIdentityKey.toUpperCase().contains('USD'))
        .map((l) => l.assetIdentityKey)
        .toSet();
    expect(pools, {'currency:USD'});
    expect(
      h.repo.memoryStore.movements.values.any(
        (m) => m.assetIdentity.key == 'currency:usd',
      ),
      isFalse,
    );
  });

  test('TX16-R3a classification and exact financial effects fail closed', () async {
    Future<({dynamic h, String eventId})> postReceipt({
      bool mixed = false,
    }) async {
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
            cashPart: mixed ? '10000000' : '0',
          ),
          'confirmed': true,
        },
        effectiveAt: tRecv,
        idempotencyKey: mixed ? 'r3a-mixed' : 'r3a-recv',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      return (h: h, eventId: recv.value!.event.eventId);
    }

    Future<void> expectCorrupt(dynamic h, {bool replay = false}) async {
      h.repo.rehydrateFromSqlite();
      expect(
        () => ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore),
        throwsFormatException,
      );
      expect(
        () => h.db.restoreBackup(h.db.exportBackup(ws), targetWorkspaceId: ws),
        throwsFormatException,
      );
      if (!replay) return;
      final replayed = h.cmds.postTx16(
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        economicType: ZarSettlementEconomicType.fxArConversionReceipt,
        payload: {
          ...agreementPayload(obligationId: arId(h.repo)),
          'confirmed': true,
        },
        effectiveAt: tRecv,
        idempotencyKey: 'r3a-recv',
      );
      expect(replayed.allowed, isFalse);
      expect(replayed.value?.replayed, isNot(true));
    }

    final typeCase = await postReceipt();
    typeCase.h.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET economic_type = ? WHERE event_id = ?',
      ['collection', typeCase.eventId],
    );
    await expectCorrupt(typeCase.h, replay: true);
    ZarAccountingFeatureFlags.fxArConversionSettlementEnabled = false;
    expect(
      () => typeCase.h.db.restoreBackup(
        typeCase.h.db.exportBackup(ws),
        targetWorkspaceId: ws,
      ),
      throwsFormatException,
    );
    ZarAccountingFeatureFlags.enableFxArConversionForIsolatedTests();

    final afterCase = await postReceipt();
    afterCase.h.db.rawDatabase.execute(
      '''UPDATE zar_acct_obligation_fulfilments
         SET payload_json = ? WHERE event_id = ?''',
      [jsonEncode({'before': '100000000', 'after': '90000000'}), afterCase.eventId],
    );
    await expectCorrupt(afterCase.h);

    final moveDate = await postReceipt();
    moveDate.h.db.rawDatabase.execute(
      'UPDATE zar_acct_movements SET effective_at = ? WHERE event_id = ?',
      [openAt.toIso8601String(), moveDate.eventId],
    );
    await expectCorrupt(moveDate.h);

    final journalDate = await postReceipt();
    journalDate.h.db.rawDatabase.execute(
      '''UPDATE zar_acct_journals SET effective_at = ?
         WHERE event_id = ?''',
      [openAt.toIso8601String(), journalDate.eventId],
    );
    await expectCorrupt(journalDate.h);

    final personCase = await postReceipt();
    final journalId = personCase.h.repo.memoryStore.journals.values
        .singleWhere((j) => j.eventId == personCase.eventId)
        .journalId;
    personCase.h.db.rawDatabase.execute(
      '''UPDATE zar_acct_journal_lines SET person_id = NULL
         WHERE journal_id = ? AND account_id = ?''',
      [journalId, 'acct-1500'],
    );
    await expectCorrupt(personCase.h);

    final accountCase = await postReceipt();
    final accountJournal = accountCase.h.repo.memoryStore.journals.values
        .singleWhere((j) => j.eventId == accountCase.eventId)
        .journalId;
    accountCase.h.db.rawDatabase.execute(
      '''UPDATE zar_acct_journal_lines SET account_id = ?
         WHERE journal_id = ? AND account_id = ?''',
      ['acct-1100', accountJournal, 'acct-1300'],
    );
    await expectCorrupt(accountCase.h);

    final extraMove = await postReceipt();
    extraMove.h.db.rawDatabase.execute(
      '''INSERT INTO zar_acct_movements(
           movement_id, workspace_id, event_id, cashbox_id, asset_identity_key,
           quantity_delta, ownership, effective_at
         ) VALUES (?,?,?,?,?,?,?,?)''',
      [
        'pam-eur-extra',
        ws,
        extraMove.eventId,
        cash,
        'currency:EUR',
        '1',
        'owned',
        tRecv.toIso8601String(),
      ],
    );
    await expectCorrupt(extraMove.h);

    final ownerCase = await postReceipt(mixed: true);
    ownerCase.h.db.rawDatabase.execute(
      '''UPDATE zar_acct_movements SET ownership = ?
         WHERE event_id = ? AND asset_identity_key = ?''',
      ['consignment', ownerCase.eventId, 'currency:TOMAN'],
    );
    ownerCase.h.repo.rehydrateFromSqlite();
    expect(
      () => ZarTx16Conversion.assertSnapshotIntegrity(ownerCase.h.repo.memoryStore),
      throwsFormatException,
    );

    final revCase = await boot();
    await seedOpening(revCase);
    final recv = revCase.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(revCase.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a-rev-src',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final rev = revCase.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': recv.value!.event.eventId},
      effectiveAt: tCollect,
      idempotencyKey: 'r3a-rev',
    );
    expect(rev.allowed, isTrue, reason: rev.denialFa);
    revCase.repo.rehydrateFromSqlite();
    ZarTx16Conversion.assertSnapshotIntegrity(revCase.repo.memoryStore);
    revCase.db.rawDatabase.execute(
      '''UPDATE zar_acct_journals SET document_number = ?
         WHERE event_id = ?''',
      ['TX16REV-${rev.value!.event.eventId}', rev.value!.event.eventId],
    );
    revCase.db.rawDatabase.execute(
      'DELETE FROM zar_acct_obligation_fulfilments WHERE event_id = ?',
      [rev.value!.event.eventId],
    );
    revCase.repo.rehydrateFromSqlite();
    expect(
      () => ZarTx16Conversion.assertSnapshotIntegrity(revCase.repo.memoryStore),
      throwsFormatException,
    );
    revCase.db.rawDatabase.execute(
      '''INSERT INTO zar_acct_obligation_fulfilments(
           fulfilment_id, obligation_id, workspace_id, event_id, quantity, at, payload_json
         ) VALUES (?,?,?,?,?,?,?)''',
      [
        'ful-rev-1',
        arId(revCase.repo),
        ws,
        rev.value!.event.eventId,
        '60000000',
        tCollect.toIso8601String(),
        jsonEncode({'before': '40000000', 'after': '100000000'}),
      ],
    );
    revCase.db.rawDatabase.execute(
      '''INSERT INTO zar_acct_obligation_fulfilments(
           fulfilment_id, obligation_id, workspace_id, event_id, quantity, at, payload_json
         ) VALUES (?,?,?,?,?,?,?)''',
      [
        'ful-rev-2',
        arId(revCase.repo),
        ws,
        rev.value!.event.eventId,
        '60000000',
        tCollect.toIso8601String(),
        jsonEncode({'before': '40000000', 'after': '100000000'}),
      ],
    );
    revCase.repo.rehydrateFromSqlite();
    expect(
      () => ZarTx16Conversion.assertSnapshotIntegrity(revCase.repo.memoryStore),
      throwsFormatException,
    );
  });

  test('TX16-R5a cashbox market scope and confirmed operational status', () async {
    final h = await boot();
    h.repo.bootstrapLab(cashboxIds: const [cash, 'till-b'], actorId: actor);
    h.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: openAt,
      idempotencyKey: 'r5a-cash',
    );
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '200',
      carryingCostToman: BigInt.from(20000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 1)),
      idempotencyKey: 'r5a-usd-a',
    );
    h.writer.postOpeningInventory(
      asset: ZarAssetIdentity.currency('USD'),
      quantity: '400',
      carryingCostToman: BigInt.from(40000000),
      cashboxId: 'till-b',
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 1)),
      idempotencyKey: 'r5a-usd-b',
    );
    h.writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 2)),
      idempotencyKey: 'r5a-ar',
    );
    final quotes = [
      ZarMarketRateQuote(
        quoteId: 'q-r5a',
        workspaceId: ws,
        assetIdentity: ZarAssetIdentity.currency('USD'),
        unitPriceToman: BigInt.from(310000),
        quotedAt: tRecv,
        sourceKind: ZarMarketRateSourceKind.manual,
        unitLabel: 'USD',
      ),
    ];
    final beforeBooks = financialIdentity(h.db);
    final boxA = ZarTx16ProductionConsumers.cashbox(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
    );
    // cashbox consumer does not take quotes; use project via reports+filter through home.
    final scopedA = const ZarTx16FivePathQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
      quotes: quotes,
    );
    final scopedB = const ZarTx16FivePathQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: 'till-b',
      quotes: quotes,
    );
    final workspace = ZarTx16ProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      quotes: quotes,
    );
    expect(scopedA.textFa.contains('currency:USD 200'), isTrue);
    expect(scopedA.textFa.contains('ارزش بازار صندوق 62000000'), isTrue);
    expect(scopedA.textFa.contains('ارزش بازار صندوق 186000000'), isFalse);
    expect(scopedB.textFa.contains('currency:USD 400'), isTrue);
    expect(scopedB.textFa.contains('ارزش بازار صندوق 124000000'), isTrue);
    expect(workspace.textFa.contains('currency:USD 600'), isTrue);
    expect(workspace.textFa.contains('ارزش بازار فضای کاری 186000000'), isTrue);
    expect(financialIdentity(h.db), beforeBooks);
    expect(boxA.available, isTrue);
    final homeA = const ZarTx16FivePathQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
      quotes: quotes,
    );
    expect(homeA.textFa.contains('ارزش بازار صندوق 62000000'), isTrue);
    final personA = ZarTx16ProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(personA.textFa.contains('مانده قطعی 100000000'), isTrue);
    final restrictedBox = const ZarTx16FivePathQueries().project(
      accountingRepo: h.repo,
      permissions: restricted(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
      quotes: quotes,
    );
    expect(restrictedBox.textFa.contains('62000000'), isFalse);
    expect(restrictedBox.textFa.contains('186000000'), isFalse);
    expect(restrictedBox.textFa.contains('بهای تاریخی'), isFalse);

    final status = await boot();
    await seedOpening(status);
    final agree = status.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionAgreement,
      payload: agreementPayload(obligationId: arId(status.repo)),
      effectiveAt: tAgree,
      idempotencyKey: 'r5a-agree',
    );
    expect(agree.allowed, isTrue, reason: agree.denialFa);
    final recv = status.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(status.repo)),
        'agreementEventId': agree.value!.event.eventId,
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r5a-recv',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    status.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['provisional', recv.value!.event.eventId],
    );
    status.repo.rehydrateFromSqlite();
    final personProv = ZarTx16ProductionConsumers.person(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(personProv.textFa.contains('مانده قطعی 100000000'), isTrue);
    expect(personProv.textFa.contains('مانده عملیاتی 40000000'), isTrue);
    final reportsProv = ZarTx16ProductionConsumers.reports(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(reportsProv.textFa.contains('currency:USD 400'), isTrue);
    expect(reportsProv.textFa.contains('عملیاتی 600'), isTrue);

    status.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['acknowledged', recv.value!.event.eventId],
    );
    status.repo.rehydrateFromSqlite();
    final personConf = ZarTx16ProductionConsumers.person(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(personConf.textFa.contains('مانده قطعی 40000000'), isTrue);
    expect(personConf.textFa.contains('مانده عملیاتی'), isFalse);
    final reportsConf = ZarTx16ProductionConsumers.reports(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(reportsConf.textFa.contains('currency:USD 600'), isTrue);
    expect(reportsConf.textFa.contains('توافق دریافت‌شده'), isTrue);

    final restrictedSnap = ZarTx16ProductionConsumers.reports(
      accountingRepo: status.repo,
      permissions: restricted(),
      workspaceId: ws,
      actorId: actor,
      quotes: quotes,
    );
    expect(restrictedSnap.textFa.contains('310000'), isFalse);
    expect(restrictedSnap.textFa.contains('بهای تاریخی'), isFalse);
    expect(restrictedSnap.textFa.contains('ارزش بازار'), isFalse);

    final rev = status.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': recv.value!.event.eventId},
      effectiveAt: tCollect,
      idempotencyKey: 'r5a-rev',
    );
    expect(rev.allowed, isTrue, reason: rev.denialFa);
    status.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['provisional', rev.value!.event.eventId],
    );
    status.repo.rehydrateFromSqlite();
    final pendingRev = ZarTx16ProductionConsumers.person(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(pendingRev.textFa.contains('مانده قطعی 40000000'), isTrue);

    status.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['rejected', rev.value!.event.eventId],
    );
    status.repo.rehydrateFromSqlite();
    final rejectedRev = ZarTx16ProductionConsumers.person(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(rejectedRev.textFa.contains('مانده قطعی 40000000'), isTrue);

    status.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['acknowledged', rev.value!.event.eventId],
    );
    status.repo.rehydrateFromSqlite();
    expect(
      BigInt.parse(
        status.repo.memoryStore.obligations[arId(status.repo)]!.remainingQuantity,
      ),
      BigInt.from(100000000),
    );
    expect(usdQty(status.repo), '400');
    expect(carrying(status.repo), BigInt.from(40000000));
    final afterRev = ZarTx16ProductionConsumers.reports(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(afterRev.textFa.contains('توافق مصرف‌شده برگشت‌شده'), isTrue);
    expect(afterRev.textFa.contains('توافق در انتظار'), isFalse);
    final reuse = status.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(status.repo)),
        'agreementEventId': agree.value!.event.eventId,
        'confirmed': true,
      },
      effectiveAt: tCollect.add(const Duration(minutes: 1)),
      idempotencyKey: 'r5a-reuse',
    );
    expect(reuse.allowed, isFalse);
  });

  test('TX16-R3a-final-1 equal effectiveAt preserves causal remaining', () async {
    final dir = await Directory.systemTemp.createTemp('tx16-r3a1-');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may keep the SQLite handle until process teardown.
      }
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
    var h = await boot(path: path);
    await seedOpening(h);
    final obligationId = arId(h.repo);
    final first = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: obligationId),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1-recv-1',
    );
    expect(first.allowed, isTrue, reason: first.denialFa);
    expect(ar(h.repo), BigInt.from(40000000));
    final firstFul = h.repo.memoryStore.obligationFulfilments.singleWhere(
      (f) => f.eventId == first.value!.event.eventId,
    );
    expect(firstFul.quantity, '60000000');
    final second = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: obligationId,
          qty: '100',
          equivalent: '30000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1-recv-2',
    );
    expect(second.allowed, isTrue, reason: second.denialFa);
    expect(ar(h.repo), BigInt.from(10000000));
    final secondFul = h.repo.memoryStore.obligationFulfilments.singleWhere(
      (f) => f.eventId == second.value!.event.eventId,
    );
    expect(secondFul.quantity, '30000000');
    expect(usdQty(h.repo), '700');
    expect(carrying(h.repo), BigInt.from(130000000));
    expect(ar(h.repo), BigInt.from(10000000));
    ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);
    final replay1 = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: obligationId),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1-recv-1',
    );
    expect(replay1.allowed, isTrue, reason: replay1.denialFa);
    expect(replay1.value!.replayed, isTrue);
    final replay2 = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: obligationId,
          qty: '100',
          equivalent: '30000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1-recv-2',
    );
    expect(replay2.allowed, isTrue, reason: replay2.denialFa);
    expect(replay2.value!.replayed, isTrue);
    expect(usdQty(h.repo), '700');
    h.db.close();
    h = await boot(path: path);
    h.repo.rehydrateFromSqlite();
    expect(usdQty(h.repo), '700');
    expect(carrying(h.repo), BigInt.from(130000000));
    expect(ar(h.repo), BigInt.from(10000000));
    ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);
    h.db.restoreBackup(h.db.exportBackup(ws), targetWorkspaceId: ws);
    h.repo.rehydrateFromSqlite();
    expect(usdQty(h.repo), '700');
    expect(ar(h.repo), BigInt.from(10000000));
    h.db.close();

    final sameRev = await boot();
    await seedOpening(sameRev);
    final recv = sameRev.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(sameRev.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1-rev-src',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    final rev = sameRev.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': recv.value!.event.eventId},
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1-rev',
    );
    expect(rev.allowed, isTrue, reason: rev.denialFa);
    expect(
      BigInt.parse(
        sameRev.repo.memoryStore.obligations[arId(sameRev.repo)]!.remainingQuantity,
      ),
      BigInt.from(100000000),
    );
    ZarTx16Conversion.assertSnapshotIntegrity(sameRev.repo.memoryStore);

    final sameCollect = await boot();
    await seedOpening(sameCollect);
    final collectRecv = sameCollect.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(sameCollect.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1-collect-src',
    );
    expect(collectRecv.allowed, isTrue, reason: collectRecv.denialFa);
    final collect = sameCollect.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(10000000),
      actorId: actor,
      effectiveAt: tRecv,
      obligationId: arId(sameCollect.repo),
      idempotencyKey: 'r3a1-collect',
    );
    expect(collect.allowed, isTrue, reason: collect.denialFa);
    expect(ar(sameCollect.repo), BigInt.from(30000000));
    ZarTx16Conversion.assertSnapshotIntegrity(sameCollect.repo.memoryStore);
  });

  test('TX16-R3a-final-2 exact journal and recognized AR remaining', () async {
    Future<({dynamic h, String eventId, String journalId})> postReceipt({
      bool mixed = false,
    }) async {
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
            cashPart: mixed ? '10000000' : '0',
          ),
          'confirmed': true,
        },
        effectiveAt: tRecv,
        idempotencyKey: mixed ? 'r3a2-mixed' : 'r3a2-recv',
      );
      expect(recv.allowed, isTrue, reason: recv.denialFa);
      final journalId = h.repo.memoryStore.journals.values
          .singleWhere((j) => j.eventId == recv.value!.event.eventId)
          .journalId;
      return (h: h, eventId: recv.value!.event.eventId, journalId: journalId);
    }

    final extra = await postReceipt();
    extra.h.db.rawDatabase.execute(
      '''INSERT INTO zar_acct_journal_lines(
           line_id, journal_id, workspace_id, account_id, debit_toman, credit_toman,
           person_id, cashbox_id, branch_id, asset_identity_key, quantity_json,
           original_currency_code, valuation_rate, valuation_date, valuation_basis,
           source_document_id, memo, position
         ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)''',
      [
        'jl-extra-ar',
        extra.journalId,
        ws,
        'acct-1500',
        '10000000',
        '0',
        person,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        8,
      ],
    );
    extra.h.db.rawDatabase.execute(
      '''INSERT INTO zar_acct_journal_lines(
           line_id, journal_id, workspace_id, account_id, debit_toman, credit_toman,
           person_id, cashbox_id, branch_id, asset_identity_key, quantity_json,
           original_currency_code, valuation_rate, valuation_date, valuation_basis,
           source_document_id, memo, position
         ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)''',
      [
        'jl-extra-fx',
        extra.journalId,
        ws,
        'acct-1300',
        '0',
        '10000000',
        person,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        9,
      ],
    );
    extra.h.repo.rehydrateFromSqlite();
    expect(
      () => ZarTx16Conversion.assertSnapshotIntegrity(extra.h.repo.memoryStore),
      throwsFormatException,
    );
    expect(
      () => extra.h.db.restoreBackup(
        extra.h.db.exportBackup(ws),
        targetWorkspaceId: ws,
      ),
      throwsFormatException,
    );

    final mixedExtra = await postReceipt(mixed: true);
    mixedExtra.h.db.rawDatabase.execute(
      '''INSERT INTO zar_acct_journal_lines(
           line_id, journal_id, workspace_id, account_id, debit_toman, credit_toman,
           person_id, cashbox_id, branch_id, asset_identity_key, quantity_json,
           original_currency_code, valuation_rate, valuation_date, valuation_basis,
           source_document_id, memo, position
         ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)''',
      [
        'jl-mixed-extra-ar',
        mixedExtra.journalId,
        ws,
        'acct-1500',
        '10000000',
        '0',
        person,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        8,
      ],
    );
    mixedExtra.h.db.rawDatabase.execute(
      '''INSERT INTO zar_acct_journal_lines(
           line_id, journal_id, workspace_id, account_id, debit_toman, credit_toman,
           person_id, cashbox_id, branch_id, asset_identity_key, quantity_json,
           original_currency_code, valuation_rate, valuation_date, valuation_basis,
           source_document_id, memo, position
         ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)''',
      [
        'jl-mixed-extra-fx',
        mixedExtra.journalId,
        ws,
        'acct-1300',
        '0',
        '10000000',
        person,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        9,
      ],
    );
    mixedExtra.h.repo.rehydrateFromSqlite();
    expect(
      () =>
          ZarTx16Conversion.assertSnapshotIntegrity(mixedExtra.h.repo.memoryStore),
      throwsFormatException,
    );

    final rem = await postReceipt();
    expect(ar(rem.h.repo), BigInt.from(40000000));
    final beforeBooks = financialIdentity(rem.h.db);
    final payloadRow = rem.h.db.rawDatabase.select(
      'SELECT payload_json FROM zar_acct_obligations WHERE obligation_id = ?',
      [arId(rem.h.repo)],
    );
    final payload = Map<String, Object?>.from(
      jsonDecode(payloadRow.first['payload_json'] as String) as Map,
    );
    payload['remainingQuantity'] = '90000000';
    rem.h.db.rawDatabase.execute(
      '''UPDATE zar_acct_obligations
         SET remaining_quantity = ?, payload_json = ?, is_open = 1
         WHERE obligation_id = ?''',
      ['90000000', jsonEncode(payload), arId(rem.h.repo)],
    );
    rem.h.repo.rehydrateFromSqlite();
    expect(
      () => ZarTx16Conversion.assertSnapshotIntegrity(rem.h.repo.memoryStore),
      throwsFormatException,
    );
    expect(
      () => rem.h.db.restoreBackup(
        rem.h.db.exportBackup(ws),
        targetWorkspaceId: ws,
      ),
      throwsFormatException,
    );
    rem.h.repo.rehydrateFromSqlite();
    final afterMutation = financialIdentity(rem.h.db);
    expect(afterMutation, isNot(beforeBooks));
    final mutated = rem.h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(rem.h.repo)),
        'confirmed': true,
      },
      effectiveAt: tCollect,
      idempotencyKey: 'r3a2-mutated-post',
    );
    expect(mutated.allowed, isFalse);
    expect(financialIdentity(rem.h.db), afterMutation);
    final replay = rem.h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(rem.h.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a2-recv',
    );
    expect(replay.allowed, isFalse);
    expect(replay.value?.replayed, isNot(true));
    expect(financialIdentity(rem.h.db), afterMutation);
  });

  test('TX16-R5a-final confirmed versus operational status', () async {
    final status = await boot();
    await seedOpening(status);
    final agree = status.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionAgreement,
      payload: agreementPayload(obligationId: arId(status.repo)),
      effectiveAt: tAgree,
      idempotencyKey: 'r5af-agree',
    );
    expect(agree.allowed, isTrue, reason: agree.denialFa);
    final recv = status.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(status.repo)),
        'agreementEventId': agree.value!.event.eventId,
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r5af-recv',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    status.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['provisional', recv.value!.event.eventId],
    );
    status.repo.rehydrateFromSqlite();
    for (final snap in [
      ZarTx16ProductionConsumers.home(
        accountingRepo: status.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
      ),
      ZarTx16ProductionConsumers.cashbox(
        accountingRepo: status.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
      ),
      ZarTx16ProductionConsumers.person(
        accountingRepo: status.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        personId: person,
      ),
      ZarTx16ProductionConsumers.reports(
        accountingRepo: status.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
      ),
    ]) {
      expect(snap.textFa.contains('توافق دریافت‌شده · قطعی'), isFalse);
      expect(snap.textFa.contains('توافق در انتظار'), isTrue);
      expect(snap.textFa.contains('مصرف عملیاتی در انتظار تأیید'), isTrue);
      expect(snap.textFa.contains('دریافت عملیاتی'), isTrue);
    }
    final personProvFinal = ZarTx16ProductionConsumers.person(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(personProvFinal.textFa.contains('مانده قطعی 100000000'), isTrue);
    expect(personProvFinal.textFa.contains('مانده عملیاتی 40000000'), isTrue);

    status.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['acknowledged', recv.value!.event.eventId],
    );
    status.repo.rehydrateFromSqlite();
    final confirmed = ZarTx16ProductionConsumers.reports(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(confirmed.textFa.contains('توافق دریافت‌شده'), isTrue);
    expect(confirmed.textFa.contains('دریافت تأییدشده'), isTrue);
    final personAck = ZarTx16ProductionConsumers.person(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(personAck.textFa.contains('مانده قطعی 40000000'), isTrue);

    final rev = status.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': recv.value!.event.eventId},
      effectiveAt: tCollect,
      idempotencyKey: 'r5af-rev',
    );
    expect(rev.allowed, isTrue, reason: rev.denialFa);
    status.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['provisional', rev.value!.event.eventId],
    );
    status.repo.rehydrateFromSqlite();
    final pendingRev = ZarTx16ProductionConsumers.reports(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(pendingRev.textFa.contains('توافق دریافت‌شده'), isTrue);
    expect(pendingRev.textFa.contains('توافق مصرف‌شده برگشت‌شده'), isFalse);
    final pendingRevPerson = ZarTx16ProductionConsumers.person(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(pendingRevPerson.textFa.contains('مانده قطعی 40000000'), isTrue);

    status.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['rejected', rev.value!.event.eventId],
    );
    status.repo.rehydrateFromSqlite();
    final rejectedRev = ZarTx16ProductionConsumers.reports(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(rejectedRev.textFa.contains('توافق دریافت‌شده'), isTrue);
    expect(rejectedRev.textFa.contains('توافق مصرف‌شده برگشت‌شده'), isFalse);
    final rejectedRevPerson = ZarTx16ProductionConsumers.person(
      accountingRepo: status.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(rejectedRevPerson.textFa.contains('مانده قطعی 40000000'), isTrue);

    final origin = await boot();
    origin.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: openAt,
      idempotencyKey: 'r5af-origin-cash',
    );
    origin.writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 2)),
      idempotencyKey: 'r5af-origin-ar',
    );
    final originEvent = origin.repo.memoryStore.events.values.singleWhere(
      (e) => e.idempotencyKey == 'r5af-origin-ar',
    );
    origin.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['provisional', originEvent.eventId],
    );
    origin.repo.rehydrateFromSqlite();
    final originPerson = ZarTx16ProductionConsumers.person(
      accountingRepo: origin.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(originPerson.textFa.contains('مانده قطعی 0'), isTrue);
    expect(originPerson.textFa.contains('مانده عملیاتی 100000000'), isTrue);

    final firstFx = await boot();
    firstFx.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: openAt,
      idempotencyKey: 'r5af-fx-cash',
    );
    firstFx.writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 2)),
      idempotencyKey: 'r5af-fx-ar',
    );
    final firstRecv = firstFx.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(firstFx.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r5af-fx-recv',
    );
    expect(firstRecv.allowed, isTrue, reason: firstRecv.denialFa);
    firstFx.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['provisional', firstRecv.value!.event.eventId],
    );
    firstFx.repo.rehydrateFromSqlite();
    final firstReports = ZarTx16ProductionConsumers.reports(
      accountingRepo: firstFx.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(firstReports.textFa.contains('currency:USD'), isTrue);
    expect(firstReports.textFa.contains('عملیاتی 200'), isTrue);

    final restrictedSnap = ZarTx16ProductionConsumers.reports(
      accountingRepo: firstFx.repo,
      permissions: restricted(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(restrictedSnap.textFa.contains('بهای تاریخی'), isFalse);
    expect(restrictedSnap.textFa.contains('ارزش بازار'), isFalse);
  });

  test('TX16-R3a-final-c1 equal createdAt reconstructs causal remaining', () async {
    final dir = await Directory.systemTemp.createTemp('tx16-r3a1c-');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may keep the SQLite handle until process teardown.
      }
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
    var h = await boot(path: path);
    await seedOpening(h);
    final obligationId = arId(h.repo);
    final first = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: obligationId),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1c-recv-1',
    );
    expect(first.allowed, isTrue, reason: first.denialFa);
    final second = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: obligationId,
          qty: '100',
          equivalent: '30000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1c-recv-2',
    );
    expect(second.allowed, isTrue, reason: second.denialFa);
    const tied = '2026-12-29T10:00:00.000Z';
    h.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET created_at = ? WHERE event_id IN (?, ?)',
      [tied, first.value!.event.eventId, second.value!.event.eventId],
    );
    h.repo.rehydrateFromSqlite();
    expect(ar(h.repo), BigInt.from(10000000));
    expect(usdQty(h.repo), '700');
    expect(carrying(h.repo), BigInt.from(130000000));
    ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);
    final replay1 = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: obligationId),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1c-recv-1',
    );
    expect(replay1.allowed, isTrue, reason: replay1.denialFa);
    expect(replay1.value!.replayed, isTrue);
    final replay2 = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: obligationId,
          qty: '100',
          equivalent: '30000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1c-recv-2',
    );
    expect(replay2.allowed, isTrue, reason: replay2.denialFa);
    expect(replay2.value!.replayed, isTrue);
    h.db.close();
    h = await boot(path: path);
    h.repo.rehydrateFromSqlite();
    expect(ar(h.repo), BigInt.from(10000000));
    expect(usdQty(h.repo), '700');
    ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);
    h.db.restoreBackup(h.db.exportBackup(ws), targetWorkspaceId: ws);
    h.repo.rehydrateFromSqlite();
    expect(ar(h.repo), BigInt.from(10000000));
    final collect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(10000000),
      actorId: actor,
      effectiveAt: tRecv,
      obligationId: obligationId,
      idempotencyKey: 'r3a1c-collect',
    );
    expect(collect.allowed, isTrue, reason: collect.denialFa);
    expect(ar(h.repo), BigInt.zero);
    h.db.close();

    final reverseCase = await boot();
    await seedOpening(reverseCase);
    final recv = reverseCase.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: arId(reverseCase.repo)),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1c-rev-src',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    reverseCase.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET created_at = ? WHERE event_id = ?',
      [tied, recv.value!.event.eventId],
    );
    reverseCase.repo.rehydrateFromSqlite();
    final rev = reverseCase.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': recv.value!.event.eventId},
      effectiveAt: tRecv,
      idempotencyKey: 'r3a1c-rev',
    );
    expect(rev.allowed, isTrue, reason: rev.denialFa);
    reverseCase.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET created_at = ? WHERE event_id IN (?, ?)',
      [tied, recv.value!.event.eventId, rev.value!.event.eventId],
    );
    reverseCase.repo.rehydrateFromSqlite();
    expect(
      BigInt.parse(
        reverseCase.repo.memoryStore.obligations[arId(reverseCase.repo)]!
            .remainingQuantity,
      ),
      BigInt.from(100000000),
    );
    ZarTx16Conversion.assertSnapshotIntegrity(reverseCase.repo.memoryStore);
  });

  test('TX16-R3a-final-c2 ordinary fulfilment and mixed cashbox identity', () async {
    final h = await boot();
    await seedOpening(h);
    final obligationId = arId(h.repo);
    final first = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: obligationId),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a2c-recv-1',
    );
    expect(first.allowed, isTrue, reason: first.denialFa);
    final second = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: obligationId,
          qty: '100',
          equivalent: '30000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a2c-recv-2',
    );
    expect(second.allowed, isTrue, reason: second.denialFa);
    final collect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      obligationId: obligationId,
      idempotencyKey: 'r3a2c-collect',
    );
    expect(collect.allowed, isTrue, reason: collect.denialFa);
    expect(ar(h.repo), BigInt.from(5000000));
    final beforeBooks = financialIdentity(h.db);
    final collectEvent = collect.value!.event.eventId;
    final fulfilmentRows = h.db.rawDatabase.select(
      '''SELECT fulfilment_id, quantity, payload_json
         FROM zar_acct_obligation_fulfilments
         WHERE event_id = ?''',
      [collectEvent],
    );
    expect(fulfilmentRows, hasLength(1));
    expect('${fulfilmentRows.first['quantity']}', '5000000');
    final payload = Map<String, Object?>.from(
      jsonDecode('${fulfilmentRows.first['payload_json']}') as Map,
    );
    payload['after'] = '9000000';
    h.db.rawDatabase.execute(
      '''UPDATE zar_acct_obligation_fulfilments
         SET quantity = ?, payload_json = ?
         WHERE fulfilment_id = ?''',
      ['1000000', jsonEncode(payload), fulfilmentRows.first['fulfilment_id']],
    );
    final obligationPayloadRow = h.db.rawDatabase.select(
      'SELECT payload_json FROM zar_acct_obligations WHERE obligation_id = ?',
      [obligationId],
    );
    final obligationPayload = Map<String, Object?>.from(
      jsonDecode('${obligationPayloadRow.first['payload_json']}') as Map,
    );
    obligationPayload['remainingQuantity'] = '9000000';
    h.db.rawDatabase.execute(
      '''UPDATE zar_acct_obligations
         SET remaining_quantity = ?, payload_json = ?, is_open = 1
         WHERE obligation_id = ?''',
      ['9000000', jsonEncode(obligationPayload), obligationId],
    );
    h.repo.rehydrateFromSqlite();
    expect(
      () => ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore),
      throwsFormatException,
    );
    expect(
      () => h.db.restoreBackup(h.db.exportBackup(ws), targetWorkspaceId: ws),
      throwsFormatException,
    );
    h.repo.rehydrateFromSqlite();
    final afterMutation = financialIdentity(h.db);
    expect(afterMutation, isNot(beforeBooks));
    final replayCollect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      obligationId: obligationId,
      idempotencyKey: 'r3a2c-collect',
    );
    expect(replayCollect.allowed, isFalse);
    expect(financialIdentity(h.db), afterMutation);
    final extra = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: obligationId,
          qty: '30',
          equivalent: '9000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tCollect.add(const Duration(minutes: 1)),
      idempotencyKey: 'r3a2c-overcollect',
    );
    expect(extra.allowed, isFalse);
    expect(financialIdentity(h.db), afterMutation);

    final mixed = await boot();
    await seedOpening(mixed);
    final mixedRecv = mixed.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: arId(mixed.repo),
          cashPart: '10000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a2c-mixed',
    );
    expect(mixedRecv.allowed, isTrue, reason: mixedRecv.denialFa);
    final mixedJournal = mixed.repo.memoryStore.journals.values.singleWhere(
      (j) => j.eventId == mixedRecv.value!.event.eventId,
    );
    mixed.db.rawDatabase.execute(
      '''UPDATE zar_acct_journal_lines
         SET cashbox_id = ?
         WHERE journal_id = ? AND cashbox_id = ?''',
      ['vault', mixedJournal.journalId, cash],
    );
    mixed.repo.rehydrateFromSqlite();
    expect(
      () => ZarTx16Conversion.assertSnapshotIntegrity(mixed.repo.memoryStore),
      throwsFormatException,
    );
    final mixedReplay = mixed.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: arId(mixed.repo),
          cashPart: '10000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a2c-mixed',
    );
    expect(mixedReplay.allowed, isFalse);
  });

  test('TX16-R5a-final-c operational zero after full reverse', () async {
    final h = await boot();
    h.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: openAt,
      idempotencyKey: 'r5c-cash',
    );
    h.writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 2)),
      idempotencyKey: 'r5c-ar',
    );
    expect(usdQty(h.repo), '0');
    expect(ar(h.repo), BigInt.from(100000000));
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
      idempotencyKey: 'r5c-recv',
    );
    expect(recv.allowed, isTrue, reason: recv.denialFa);
    expect(usdQty(h.repo), '200');
    expect(carrying(h.repo), BigInt.from(60000000));
    expect(ar(h.repo), BigInt.from(40000000));
    final afterReceipt = ZarTx16ProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(afterReceipt.textFa.contains('بهای تاریخی 60000000'), isTrue);
    final rev = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceiptReversal,
      payload: {'originalEventId': recv.value!.event.eventId},
      effectiveAt: tCollect,
      idempotencyKey: 'r5c-rev',
    );
    expect(rev.allowed, isTrue, reason: rev.denialFa);
    h.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['provisional', rev.value!.event.eventId],
    );
    h.repo.rehydrateFromSqlite();
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('USD'),
        scope: ZarAccountingEffectScope.confirmed,
      ),
      '200',
    );
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('USD'),
        scope: ZarAccountingEffectScope.operational,
      ),
      '0',
    );
    for (final snap in [
      ZarTx16ProductionConsumers.home(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
      ),
      ZarTx16ProductionConsumers.cashbox(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        cashboxId: cash,
      ),
      ZarTx16ProductionConsumers.person(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
        personId: person,
      ),
      ZarTx16ProductionConsumers.reports(
        accountingRepo: h.repo,
        permissions: owner(),
        workspaceId: ws,
        actorId: actor,
      ),
    ]) {
      expect(snap.textFa.contains('currency:USD 200'), isTrue, reason: snap.textFa);
      expect(snap.textFa.contains('عملیاتی 0'), isTrue, reason: snap.textFa);
      expect(snap.textFa.contains('عملیاتی 200'), isFalse, reason: snap.textFa);
      expect(snap.textFa.contains('بهای تاریخی'), isTrue, reason: snap.textFa);
      expect(snap.textFa.contains('بهای تاریخی 0'), isFalse, reason: snap.textFa);
      if (!snap.textFa.contains('بهای تاریخی 60000000')) {
        expect(
          snap.textFa.contains('بهای تاریخی ناموجود'),
          isTrue,
          reason: snap.textFa,
        );
      }
    }
    final personProv = ZarTx16ProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(personProv.textFa.contains('مانده قطعی 40000000'), isTrue);
    expect(personProv.textFa.contains('مانده عملیاتی 100000000'), isTrue);
    final cutoff = ZarTx16ProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      asOf: tRecv,
    );
    expect(cutoff.textFa.contains('currency:USD 200'), isTrue, reason: cutoff.textFa);
    expect(cutoff.textFa.contains('عملیاتی 0'), isFalse, reason: cutoff.textFa);
    final restrictedSnap = ZarTx16ProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: restricted(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(restrictedSnap.textFa.contains('بهای تاریخی'), isFalse);
    expect(restrictedSnap.textFa.contains('ارزش بازار'), isFalse);
    expect(restrictedSnap.textFa.contains('عملیاتی 0'), isTrue);

    h.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['rejected', rev.value!.event.eventId],
    );
    h.repo.rehydrateFromSqlite();
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('USD'),
        scope: ZarAccountingEffectScope.confirmed,
      ),
      '200',
    );
    final rejectedPerson = ZarTx16ProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(rejectedPerson.textFa.contains('مانده قطعی 40000000'), isTrue);

    h.db.rawDatabase.execute(
      'UPDATE zar_acct_events SET sync_status = ? WHERE event_id = ?',
      ['acknowledged', rev.value!.event.eventId],
    );
    h.repo.rehydrateFromSqlite();
    expect(usdQty(h.repo), '0');
    expect(
      h.repo.memoryStore.cashboxQuantity(
        cashboxId: cash,
        identity: ZarAssetIdentity.currency('USD'),
        scope: ZarAccountingEffectScope.operational,
      ),
      '0',
    );
    expect(ar(h.repo), BigInt.from(100000000));
    final personAck = ZarTx16ProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: person,
    );
    expect(personAck.textFa.contains('مانده قطعی 100000000'), isTrue);
  });

  test('TX16-R3a-final-c2-residual A complete AR lineage and ordinary accounts', () async {
    final h = await boot();
    await seedOpening(h);
    final obligationId = arId(h.repo);
    expect(
      h.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(obligationId: obligationId),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'r3a2r-a-recv-1',
          )
          .allowed,
      isTrue,
    );
    expect(
      h.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(
                obligationId: obligationId,
                qty: '100',
                equivalent: '30000000',
              ),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'r3a2r-a-recv-2',
          )
          .allowed,
      isTrue,
    );
    final collect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      obligationId: obligationId,
      idempotencyKey: 'r3a2r-a-collect',
    );
    expect(collect.allowed, isTrue, reason: collect.denialFa);
    expect(ar(h.repo), BigInt.from(5000000));
    final beforeBooks = financialIdentity(h.db);
    h.db.rawDatabase.execute(
      'DELETE FROM zar_acct_obligation_fulfilments WHERE event_id = ?',
      [collect.value!.event.eventId],
    );
    final obligationPayloadRow = h.db.rawDatabase.select(
      'SELECT payload_json FROM zar_acct_obligations WHERE obligation_id = ?',
      [obligationId],
    );
    final obligationPayload = Map<String, Object?>.from(
      jsonDecode('${obligationPayloadRow.first['payload_json']}') as Map,
    );
    obligationPayload['remainingQuantity'] = '10000000';
    h.db.rawDatabase.execute(
      '''UPDATE zar_acct_obligations
         SET remaining_quantity = ?, payload_json = ?, is_open = 1
         WHERE obligation_id = ?''',
      ['10000000', jsonEncode(obligationPayload), obligationId],
    );
    h.repo.rehydrateFromSqlite();
    expect(
      () => ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore),
      throwsFormatException,
    );
    expect(
      () => h.db.restoreBackup(h.db.exportBackup(ws), targetWorkspaceId: ws),
      throwsFormatException,
    );
    h.repo.rehydrateFromSqlite();
    final afterMutation = financialIdentity(h.db);
    expect(afterMutation, isNot(beforeBooks));
    final replayCollect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      obligationId: obligationId,
      idempotencyKey: 'r3a2r-a-collect',
    );
    expect(replayCollect.allowed, isFalse);
    expect(financialIdentity(h.db), afterMutation);
    final extra = h.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: obligationId,
          qty: '30',
          equivalent: '9000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tCollect.add(const Duration(minutes: 1)),
      idempotencyKey: 'r3a2r-a-overcollect',
    );
    expect(extra.allowed, isFalse);
    expect(financialIdentity(h.db), afterMutation);

    final acct = await boot();
    await seedOpening(acct);
    final acctObligation = arId(acct.repo);
    expect(
      acct.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(obligationId: acctObligation),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'r3a2r-a2-recv',
          )
          .allowed,
      isTrue,
    );
    final acctCollect = acct.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      obligationId: acctObligation,
      idempotencyKey: 'r3a2r-a2-collect',
    );
    expect(acctCollect.allowed, isTrue, reason: acctCollect.denialFa);
    final collectJournal = acct.repo.memoryStore.journals.values.singleWhere(
      (j) => j.eventId == acctCollect.value!.event.eventId,
    );
    acct.db.rawDatabase.execute(
      '''UPDATE zar_acct_journal_lines SET account_id = ?
         WHERE journal_id = ? AND debit_toman > 0''',
      ['acct-1500', collectJournal.journalId],
    );
    acct.repo.rehydrateFromSqlite();
    expect(
      () => ZarTx16Conversion.assertSnapshotIntegrity(acct.repo.memoryStore),
      throwsFormatException,
    );
    final acctReplay = acct.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      obligationId: acctObligation,
      idempotencyKey: 'r3a2r-a2-collect',
    );
    expect(acctReplay.allowed, isFalse);
  });

  test('TX16-R3a-final-c2-residual B shared AR POS and whole-check', () async {
    BigInt posClearing(ZarPersistentAccountingRepository repo) {
      final acct = repo.memoryStore.requireRole(ZarAccountSystemRole.posClearing);
      return repo.memoryStore.accountBalanceToman(acct.accountId);
    }

    final b1 = await boot();
    await seedOpening(b1);
    final arB1 = arId(b1.repo);
    final usdBefore = usdQty(b1.repo);
    final cashBefore = cashQty(b1.repo);
    final carryingBefore = carrying(b1.repo);
    expect(
      b1.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(obligationId: arB1),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'r3a2r-b1-recv',
          )
          .allowed,
      isTrue,
    );
    expect(ar(b1.repo), BigInt.from(40000000));
    final pos = b1.cmds.postE2h(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.posCapture,
      payload: {
        'captureId': 'POS-TX16-B1',
        'personId': person,
        'obligationId': arB1,
        'bankAccountId': 'A',
        'grossToman': '10000000',
        'feeToman': '0',
        'netToman': '10000000',
      },
      effectiveAt: tCollect,
      idempotencyKey: 'r3a2r-b1-pos',
    );
    expect(pos.allowed, isTrue, reason: pos.denialFa);
    expect(ar(b1.repo), BigInt.from(30000000));
    expect(posClearing(b1.repo), BigInt.from(10000000));
    final cancel = b1.cmds.postE2h(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.posCancel,
      payload: {
        'captureId': 'POS-TX16-B1',
        'originalEventId': pos.value!.event.eventId,
      },
      effectiveAt: tCollect.add(const Duration(minutes: 1)),
      idempotencyKey: 'r3a2r-b1-pos-cancel',
    );
    expect(cancel.allowed, isTrue, reason: cancel.denialFa);
    expect(ar(b1.repo), BigInt.from(40000000));
    expect(posClearing(b1.repo), BigInt.zero);
    expect(usdQty(b1.repo), usdBefore == '400' ? '600' : usdQty(b1.repo));
    expect(usdQty(b1.repo), '600');
    expect(cashQty(b1.repo), cashBefore);
    expect(carrying(b1.repo), carryingBefore + BigInt.from(60000000));
    ZarTx16Conversion.assertSnapshotIntegrity(b1.repo.memoryStore);
    b1.repo.rehydrateFromSqlite();
    expect(ar(b1.repo), BigInt.from(40000000));
    expect(
      b1.cmds
          .postE2h(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.posCapture,
            payload: {
              'captureId': 'POS-TX16-B1',
              'personId': person,
              'obligationId': arB1,
              'bankAccountId': 'A',
              'grossToman': '10000000',
              'feeToman': '0',
              'netToman': '10000000',
            },
            effectiveAt: tCollect,
            idempotencyKey: 'r3a2r-b1-pos',
          )
          .allowed,
      isTrue,
    );

    final posFul = b1.repo.memoryStore.obligationFulfilments.singleWhere(
      (f) => f.eventId == pos.value!.event.eventId,
    );
    b1.db.rawDatabase.execute(
      'DELETE FROM zar_acct_obligation_fulfilments WHERE fulfilment_id = ?',
      [posFul.fulfilmentId],
    );
    b1.repo.rehydrateFromSqlite();
    expect(
      () => ZarTx16Conversion.assertSnapshotIntegrity(b1.repo.memoryStore),
      throwsFormatException,
    );

    final b2 = await boot();
    await seedOpening(b2);
    final arB2 = arId(b2.repo);
    final posFirst = b2.cmds.postE2h(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.posCapture,
      payload: {
        'captureId': 'POS-TX16-B2',
        'personId': person,
        'obligationId': arB2,
        'bankAccountId': 'A',
        'grossToman': '10000000',
        'feeToman': '0',
        'netToman': '10000000',
      },
      effectiveAt: tRecv,
      idempotencyKey: 'r3a2r-b2-pos',
    );
    expect(posFirst.allowed, isTrue, reason: posFirst.denialFa);
    expect(ar(b2.repo), BigInt.from(90000000));
    expect(
      b2.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(obligationId: arB2),
              'confirmed': true,
            },
            effectiveAt: tCollect,
            idempotencyKey: 'r3a2r-b2-recv',
          )
          .allowed,
      isTrue,
    );
    expect(ar(b2.repo), BigInt.from(30000000));
    ZarTx16Conversion.assertSnapshotIntegrity(b2.repo.memoryStore);

    final b3 = await boot();
    await seedOpening(b3);
    final arB3 = arId(b3.repo);
    expect(
      b3.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(obligationId: arB3),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'r3a2r-b3-recv',
          )
          .allowed,
      isTrue,
    );
    expect(ar(b3.repo), BigInt.from(40000000));
    final check = b3.cmds.postE2h(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.checkReceive,
      payload: {
        'checkId': 'CHK-TX16-B3',
        'personId': person,
        'obligationId': arB3,
        'bankAccountId': 'A',
        'amountToman': '40000000',
        'issuerId': 'c1-drawer',
        'drawerBank': 'melli',
        'series': '12',
        'number': '1601',
        'dueDate': '2026-12-30',
      },
      effectiveAt: tCollect,
      idempotencyKey: 'r3a2r-b3-check',
    );
    expect(check.allowed, isTrue, reason: check.denialFa);
    expect(ar(b3.repo), BigInt.zero);
    final checkCancel = b3.cmds.postE2h(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.checkCancel,
      payload: {
        'checkId': 'CHK-TX16-B3',
        'originalEventId': check.value!.event.eventId,
      },
      effectiveAt: tCollect.add(const Duration(minutes: 1)),
      idempotencyKey: 'r3a2r-b3-check-cancel',
    );
    expect(checkCancel.allowed, isTrue, reason: checkCancel.denialFa);
    expect(ar(b3.repo), BigInt.from(40000000));
    ZarTx16Conversion.assertSnapshotIntegrity(b3.repo.memoryStore);

    final b3r = await boot();
    await seedOpening(b3r);
    final arB3r = arId(b3r.repo);
    expect(
      b3r.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(obligationId: arB3r),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'r3a2r-b3r-recv',
          )
          .allowed,
      isTrue,
    );
    final checkR = b3r.cmds.postE2h(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.checkReceive,
      payload: {
        'checkId': 'CHK-TX16-B3R',
        'personId': person,
        'obligationId': arB3r,
        'bankAccountId': 'A',
        'amountToman': '40000000',
        'issuerId': 'c1-drawer',
        'drawerBank': 'melli',
        'series': '12',
        'number': '1602',
      },
      effectiveAt: tCollect,
      idempotencyKey: 'r3a2r-b3r-check',
    );
    expect(checkR.allowed, isTrue, reason: checkR.denialFa);
    expect(
      b3r.cmds
          .postE2h(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.checkCollect,
            payload: {
              'checkId': 'CHK-TX16-B3R',
              'bankAccountId': 'A',
              'evidenceRef': 'collect-b3r',
            },
            effectiveAt: tCollect.add(const Duration(minutes: 1)),
            idempotencyKey: 'r3a2r-b3r-collect',
          )
          .allowed,
      isTrue,
    );
    final checkReturn = b3r.cmds.postE2h(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.checkReturn,
      payload: {
        'checkId': 'CHK-TX16-B3R',
        'originalEventId': checkR.value!.event.eventId,
        'evidenceRef': 'return-b3r',
        'bankEvidenceRef': 'bank-return-b3r',
      },
      effectiveAt: tCollect.add(const Duration(minutes: 2)),
      idempotencyKey: 'r3a2r-b3r-return',
    );
    expect(checkReturn.allowed, isTrue, reason: checkReturn.denialFa);
    expect(ar(b3r.repo), BigInt.from(40000000));
    ZarTx16Conversion.assertSnapshotIntegrity(b3r.repo.memoryStore);
    b3r.repo.rehydrateFromSqlite();
    final checkFul = b3r.repo.memoryStore.obligationFulfilments.singleWhere(
      (f) => f.eventId == checkR.value!.event.eventId,
    );
    b3r.db.rawDatabase.execute(
      '''UPDATE zar_acct_obligation_fulfilments SET quantity = ?
         WHERE fulfilment_id = ?''',
      ['1', checkFul.fulfilmentId],
    );
    expect(b3r.repo.rehydrateFromSqlite, throwsFormatException);
  });

  test('TX16-R3a-final-c2-residual A-implicit ordinary collection lineage', () async {
    final dir = await Directory.systemTemp.createTemp('tx16-aimpl-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
    var h = await boot(path: path);
    await seedOpening(h);
    final obligationId = arId(h.repo);
    expect(
      h.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(obligationId: obligationId),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'aimpl-a-recv-1',
          )
          .allowed,
      isTrue,
    );
    expect(
      h.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(
                obligationId: obligationId,
                qty: '100',
                equivalent: '30000000',
              ),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'aimpl-a-recv-2',
          )
          .allowed,
      isTrue,
    );
    final collect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      idempotencyKey: 'aimpl-a-collect',
    );
    expect(collect.allowed, isTrue, reason: collect.denialFa);
    expect(ar(h.repo), BigInt.from(5000000));
    final collectEvent = collect.value!.event.eventId;
    final storedPayload =
        h.repo.memoryStore.eventCommandPayloads[collectEvent] ?? const {};
    expect(storedPayload.containsKey('obligationId'), isFalse);
    expect('${storedPayload['obligationId'] ?? ''}', '');
    final storedFingerprint = collect.value!.event.payloadFingerprint;
    expect(storedFingerprint, isNotEmpty);
    final collectFulfilment = h.repo.memoryStore.obligationFulfilments
        .singleWhere((f) => f.eventId == collectEvent);
    expect(collectFulfilment.obligationId, obligationId);
    expect(collectFulfilment.quantity, '5000000');
    ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);
    final afterCollect = financialIdentity(h.db);
    final replay = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      idempotencyKey: 'aimpl-a-collect',
    );
    expect(replay.allowed, isTrue, reason: replay.denialFa);
    expect(replay.value!.replayed, isTrue);
    expect(financialIdentity(h.db), afterCollect);
    expect(
      h.repo.memoryStore.events[collectEvent]!.payloadFingerprint,
      storedFingerprint,
    );
    expect(
      (h.repo.memoryStore.eventCommandPayloads[collectEvent] ?? const {})
          .containsKey('obligationId'),
      isFalse,
    );
    h.repo.rehydrateFromSqlite();
    expect(ar(h.repo), BigInt.from(5000000));
    ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);
    h.db.close();
    h = await boot(path: path);
    h.repo.rehydrateFromSqlite();
    expect(ar(h.repo), BigInt.from(5000000));
    ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);
    expect(
      (h.repo.memoryStore.eventCommandPayloads.values
              .singleWhere(
                (payload) => '${payload['amountToman'] ?? ''}' == '5000000',
              )
              .containsKey('obligationId')),
      isFalse,
    );

    final beforeB = await boot();
    await seedOpening(beforeB);
    final beforeAr = arId(beforeB.repo);
    final beforeCollect = beforeB.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tAgree,
      idempotencyKey: 'aimpl-b-collect',
    );
    expect(beforeCollect.allowed, isTrue, reason: beforeCollect.denialFa);
    expect(ar(beforeB.repo), BigInt.from(95000000));
    expect(
      (beforeB.repo.memoryStore.eventCommandPayloads[
                  beforeCollect.value!.event.eventId] ??
              const {})
          .containsKey('obligationId'),
      isFalse,
    );
    final beforeRecv = beforeB.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(obligationId: beforeAr),
        'confirmed': true,
      },
      effectiveAt: tRecv,
      idempotencyKey: 'aimpl-b-recv',
    );
    expect(beforeRecv.allowed, isTrue, reason: beforeRecv.denialFa);
    expect(ar(beforeB.repo), BigInt.from(35000000));
    ZarTx16Conversion.assertSnapshotIntegrity(beforeB.repo.memoryStore);
    final beforeReplay = beforeB.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tAgree,
      idempotencyKey: 'aimpl-b-collect',
    );
    expect(beforeReplay.allowed, isTrue, reason: beforeReplay.denialFa);
    expect(beforeReplay.value!.replayed, isTrue);
    expect(ar(beforeB.repo), BigInt.from(35000000));
    expect(
      (beforeB.repo.memoryStore.eventCommandPayloads[
                  beforeCollect.value!.event.eventId] ??
              const {})
          .containsKey('obligationId'),
      isFalse,
    );
    beforeB.repo.rehydrateFromSqlite();
    expect(ar(beforeB.repo), BigInt.from(35000000));
    ZarTx16Conversion.assertSnapshotIntegrity(beforeB.repo.memoryStore);

    final corrupt = await boot();
    await seedOpening(corrupt);
    final corruptAr = arId(corrupt.repo);
    expect(
      corrupt.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(obligationId: corruptAr),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'aimpl-c-recv-1',
          )
          .allowed,
      isTrue,
    );
    expect(
      corrupt.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(
                obligationId: corruptAr,
                qty: '100',
                equivalent: '30000000',
              ),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'aimpl-c-recv-2',
          )
          .allowed,
      isTrue,
    );
    final corruptCollect = corrupt.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      idempotencyKey: 'aimpl-c-collect',
    );
    expect(corruptCollect.allowed, isTrue, reason: corruptCollect.denialFa);
    expect(ar(corrupt.repo), BigInt.from(5000000));
    final corruptEvent = corruptCollect.value!.event.eventId;
    final originalPayload = Map<String, Object?>.from(
      corrupt.repo.memoryStore.eventCommandPayloads[corruptEvent] ?? const {},
    );
    final originalFingerprint =
        corrupt.repo.memoryStore.events[corruptEvent]!.payloadFingerprint;
    final originalJournal = jsonEncode(
      corrupt.repo.memoryStore.journals.values
          .where((j) => j.eventId == corruptEvent)
          .map((j) => j.toMap())
          .toList(),
    );
    final originalMovement = jsonEncode(
      corrupt.repo.memoryStore.movements.values
          .where((m) => m.eventId == corruptEvent)
          .map((m) => m.toMap())
          .toList(),
    );
    final beforeBooks = financialIdentity(corrupt.db);
    corrupt.db.rawDatabase.execute(
      'DELETE FROM zar_acct_obligation_fulfilments WHERE event_id = ?',
      [corruptEvent],
    );
    final obligationPayloadRow = corrupt.db.rawDatabase.select(
      'SELECT payload_json FROM zar_acct_obligations WHERE obligation_id = ?',
      [corruptAr],
    );
    final obligationPayload = Map<String, Object?>.from(
      jsonDecode('${obligationPayloadRow.first['payload_json']}') as Map,
    );
    obligationPayload['remainingQuantity'] = '10000000';
    corrupt.db.rawDatabase.execute(
      '''UPDATE zar_acct_obligations
         SET remaining_quantity = ?, payload_json = ?, is_open = 1
         WHERE obligation_id = ?''',
      ['10000000', jsonEncode(obligationPayload), corruptAr],
    );
    corrupt.repo.rehydrateFromSqlite();
    expect(
      corrupt.repo.memoryStore.eventCommandPayloads[corruptEvent],
      originalPayload,
    );
    expect(
      corrupt.repo.memoryStore.events[corruptEvent]!.payloadFingerprint,
      originalFingerprint,
    );
    expect(
      jsonEncode(
        corrupt.repo.memoryStore.journals.values
            .where((j) => j.eventId == corruptEvent)
            .map((j) => j.toMap())
            .toList(),
      ),
      originalJournal,
    );
    expect(
      jsonEncode(
        corrupt.repo.memoryStore.movements.values
            .where((m) => m.eventId == corruptEvent)
            .map((m) => m.toMap())
            .toList(),
      ),
      originalMovement,
    );
    expect(
      () => ZarTx16Conversion.assertSnapshotIntegrity(corrupt.repo.memoryStore),
      throwsFormatException,
    );
    expect(
      () => corrupt.db.restoreBackup(
        corrupt.db.exportBackup(ws),
        targetWorkspaceId: ws,
      ),
      throwsFormatException,
    );
    corrupt.repo.rehydrateFromSqlite();
    final afterMutation = financialIdentity(corrupt.db);
    expect(afterMutation, isNot(beforeBooks));
    final corruptReplay = corrupt.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      idempotencyKey: 'aimpl-c-collect',
    );
    expect(corruptReplay.allowed, isFalse);
    expect(financialIdentity(corrupt.db), afterMutation);
    final extra = corrupt.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: corruptAr,
          qty: '30',
          equivalent: '9000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tCollect.add(const Duration(minutes: 1)),
      idempotencyKey: 'aimpl-c-overcollect',
    );
    expect(extra.allowed, isFalse);
    expect(financialIdentity(corrupt.db), afterMutation);

    final multi = await boot();
    await seedOpening(multi);
    multi.writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: openAt.add(const Duration(minutes: 3)),
      idempotencyKey: 'aimpl-d-ar2',
    );
    final ars = multi.repo.memoryStore.obligations.values
        .where(
          (o) =>
              o.personId == person &&
              o.isRecognizedReceivable &&
              o.assetIdentity.key == 'currency:TOMAN',
        )
        .toList();
    expect(ars, hasLength(2));
    expect(
      multi.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(obligationId: ars.first.obligationId),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'aimpl-d-recv',
          )
          .allowed,
      isTrue,
    );
    final beforeMulti = financialIdentity(multi.db);
    final missingTarget = multi.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      idempotencyKey: 'aimpl-d-missing',
    );
    expect(missingTarget.allowed, isFalse);
    expect(financialIdentity(multi.db), beforeMulti);
    final explicitTarget = multi.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      obligationId: ars.first.obligationId,
      idempotencyKey: 'aimpl-d-explicit',
    );
    expect(explicitTarget.allowed, isTrue, reason: explicitTarget.denialFa);
    expect(
      BigInt.parse(
        multi.repo.memoryStore.obligations[ars.first.obligationId]!
            .remainingQuantity,
      ),
      BigInt.from(35000000),
    );
    expect(
      BigInt.parse(
        multi.repo.memoryStore.obligations[ars.last.obligationId]!
            .remainingQuantity,
      ),
      BigInt.from(100000000),
    );
    ZarTx16Conversion.assertSnapshotIntegrity(multi.repo.memoryStore);
  });

  test('TX16 A-implicit-causal-opening later AR same effectiveAt', () async {
    final dir = await Directory.systemTemp.createTemp('tx16-aicausal-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.sqlite';
    var h = await boot(path: path);
    await seedOpening(h);
    final ar1 = arId(h.repo);
    expect(
      h.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(obligationId: ar1),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'aicausal-a-recv-1',
          )
          .allowed,
      isTrue,
    );
    expect(
      h.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(
                obligationId: ar1,
                qty: '100',
                equivalent: '30000000',
              ),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'aicausal-a-recv-2',
          )
          .allowed,
      isTrue,
    );
    final collect = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      idempotencyKey: 'aicausal-a-collect',
    );
    expect(collect.allowed, isTrue, reason: collect.denialFa);
    expect(
      BigInt.parse(h.repo.memoryStore.obligations[ar1]!.remainingQuantity),
      BigInt.from(5000000),
    );
    final collectEvent = collect.value!.event.eventId;
    final storedPayload =
        h.repo.memoryStore.eventCommandPayloads[collectEvent] ?? const {};
    expect(storedPayload.containsKey('obligationId'), isFalse);
    final storedFingerprint = collect.value!.event.payloadFingerprint;
    expect(storedFingerprint, isNotEmpty);
    final collectFulfilment = h.repo.memoryStore.obligationFulfilments
        .singleWhere((f) => f.eventId == collectEvent);
    expect(collectFulfilment.obligationId, ar1);
    expect(collectFulfilment.quantity, '5000000');
    final collectCreated = h.repo.memoryStore.events[collectEvent]!.createdAt
        .toUtc();
    h.writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: tCollect,
      idempotencyKey: 'aicausal-a-ar2',
    );
    final ars = h.repo.memoryStore.obligations.values
        .where(
          (o) =>
              o.personId == person &&
              o.isRecognizedReceivable &&
              o.assetIdentity.key == 'currency:TOMAN',
        )
        .toList();
    expect(ars, hasLength(2));
    final ar2 = ars.singleWhere((o) => o.obligationId != ar1);
    expect(
      BigInt.parse(h.repo.memoryStore.obligations[ar1]!.remainingQuantity),
      BigInt.from(5000000),
    );
    expect(BigInt.parse(ar2.remainingQuantity), BigInt.from(100000000));
    expect(ar2.openedAt.toUtc(), tCollect);
    expect(h.repo.memoryStore.obligations[ar1]!.openedAt.toUtc().isBefore(tCollect), isTrue);
    final ar2Event = h.repo.memoryStore.events[ar2.eventId]!;
    expect(ar2Event.createdAt.toUtc().isAfter(collectCreated), isTrue);
    expect(
      h.repo.memoryStore.events[collectEvent]!.effectiveAt.toUtc(),
      tCollect,
    );
    ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);
    final afterOpen = financialIdentity(h.db);
    final replay = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      idempotencyKey: 'aicausal-a-collect',
    );
    expect(replay.allowed, isTrue, reason: replay.denialFa);
    expect(replay.value!.replayed, isTrue);
    expect(financialIdentity(h.db), afterOpen);
    expect(
      h.repo.memoryStore.events[collectEvent]!.payloadFingerprint,
      storedFingerprint,
    );
    expect(
      (h.repo.memoryStore.eventCommandPayloads[collectEvent] ?? const {})
          .containsKey('obligationId'),
      isFalse,
    );
    expect(
      h.repo.memoryStore.obligationFulfilments
          .singleWhere((f) => f.eventId == collectEvent)
          .obligationId,
      ar1,
    );
    h.repo.rehydrateFromSqlite();
    expect(
      BigInt.parse(h.repo.memoryStore.obligations[ar1]!.remainingQuantity),
      BigInt.from(5000000),
    );
    expect(
      BigInt.parse(
        h.repo.memoryStore.obligations.values
            .singleWhere((o) => o.obligationId != ar1 && o.personId == person)
            .remainingQuantity,
      ),
      BigInt.from(100000000),
    );
    ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);
    h.db.close();
    h = await boot(path: path);
    h.repo.rehydrateFromSqlite();
    expect(
      BigInt.parse(h.repo.memoryStore.obligations[ar1]!.remainingQuantity),
      BigInt.from(5000000),
    );
    ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);
    expect(
      (h.repo.memoryStore.eventCommandPayloads[collectEvent] ?? const {})
          .containsKey('obligationId'),
      isFalse,
    );

    final beforeMulti = financialIdentity(h.db);
    final missingWhenOnlyOneCovers = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: tCollect.add(const Duration(minutes: 1)),
      idempotencyKey: 'aicausal-b-missing',
    );
    expect(missingWhenOnlyOneCovers.allowed, isFalse);
    expect(financialIdentity(h.db), beforeMulti);
    final explicitAr2 = h.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(50000000),
      actorId: actor,
      effectiveAt: tCollect.add(const Duration(minutes: 1)),
      obligationId: ar2.obligationId,
      idempotencyKey: 'aicausal-b-explicit',
    );
    expect(explicitAr2.allowed, isTrue, reason: explicitAr2.denialFa);
    expect(
      BigInt.parse(h.repo.memoryStore.obligations[ar1]!.remainingQuantity),
      BigInt.from(5000000),
    );
    expect(
      BigInt.parse(
        h.repo.memoryStore.obligations[ar2.obligationId]!.remainingQuantity,
      ),
      BigInt.from(50000000),
    );
    ZarTx16Conversion.assertSnapshotIntegrity(h.repo.memoryStore);

    final corrupt = await boot();
    await seedOpening(corrupt);
    final corruptAr = arId(corrupt.repo);
    expect(
      corrupt.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(obligationId: corruptAr),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'aicausal-c-recv-1',
          )
          .allowed,
      isTrue,
    );
    expect(
      corrupt.cmds
          .postTx16(
            permissions: owner(),
            workspaceId: ws,
            actorId: actor,
            economicType: ZarSettlementEconomicType.fxArConversionReceipt,
            payload: {
              ...agreementPayload(
                obligationId: corruptAr,
                qty: '100',
                equivalent: '30000000',
              ),
              'confirmed': true,
            },
            effectiveAt: tRecv,
            idempotencyKey: 'aicausal-c-recv-2',
          )
          .allowed,
      isTrue,
    );
    final corruptCollect = corrupt.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      idempotencyKey: 'aicausal-c-collect',
    );
    expect(corruptCollect.allowed, isTrue, reason: corruptCollect.denialFa);
    final corruptEvent = corruptCollect.value!.event.eventId;
    final originalPayload = Map<String, Object?>.from(
      corrupt.repo.memoryStore.eventCommandPayloads[corruptEvent] ?? const {},
    );
    final originalFingerprint =
        corrupt.repo.memoryStore.events[corruptEvent]!.payloadFingerprint;
    final originalJournal = jsonEncode(
      corrupt.repo.memoryStore.journals.values
          .where((j) => j.eventId == corruptEvent)
          .map((j) => j.toMap())
          .toList(),
    );
    final originalMovement = jsonEncode(
      corrupt.repo.memoryStore.movements.values
          .where((m) => m.eventId == corruptEvent)
          .map((m) => m.toMap())
          .toList(),
    );
    final beforeBooks = financialIdentity(corrupt.db);
    corrupt.db.rawDatabase.execute(
      'DELETE FROM zar_acct_obligation_fulfilments WHERE event_id = ?',
      [corruptEvent],
    );
    final obligationPayloadRow = corrupt.db.rawDatabase.select(
      'SELECT payload_json FROM zar_acct_obligations WHERE obligation_id = ?',
      [corruptAr],
    );
    final obligationPayload = Map<String, Object?>.from(
      jsonDecode('${obligationPayloadRow.first['payload_json']}') as Map,
    );
    obligationPayload['remainingQuantity'] = '10000000';
    corrupt.db.rawDatabase.execute(
      '''UPDATE zar_acct_obligations
         SET remaining_quantity = ?, payload_json = ?, is_open = 1
         WHERE obligation_id = ?''',
      ['10000000', jsonEncode(obligationPayload), corruptAr],
    );
    corrupt.repo.rehydrateFromSqlite();
    expect(
      corrupt.repo.memoryStore.eventCommandPayloads[corruptEvent],
      originalPayload,
    );
    expect(
      corrupt.repo.memoryStore.events[corruptEvent]!.payloadFingerprint,
      originalFingerprint,
    );
    expect(
      jsonEncode(
        corrupt.repo.memoryStore.journals.values
            .where((j) => j.eventId == corruptEvent)
            .map((j) => j.toMap())
            .toList(),
      ),
      originalJournal,
    );
    expect(
      jsonEncode(
        corrupt.repo.memoryStore.movements.values
            .where((m) => m.eventId == corruptEvent)
            .map((m) => m.toMap())
            .toList(),
      ),
      originalMovement,
    );
    expect(
      () => ZarTx16Conversion.assertSnapshotIntegrity(corrupt.repo.memoryStore),
      throwsFormatException,
    );
    expect(
      () => corrupt.db.restoreBackup(
        corrupt.db.exportBackup(ws),
        targetWorkspaceId: ws,
      ),
      throwsFormatException,
    );
    corrupt.repo.rehydrateFromSqlite();
    final afterMutation = financialIdentity(corrupt.db);
    expect(afterMutation, isNot(beforeBooks));
    final corruptReplay = corrupt.cmds.postCollection(
      permissions: owner(),
      workspaceId: ws,
      personId: person,
      cashboxId: cash,
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: tCollect,
      idempotencyKey: 'aicausal-c-collect',
    );
    expect(corruptReplay.allowed, isFalse);
    expect(financialIdentity(corrupt.db), afterMutation);
    final extra = corrupt.cmds.postTx16(
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      economicType: ZarSettlementEconomicType.fxArConversionReceipt,
      payload: {
        ...agreementPayload(
          obligationId: corruptAr,
          qty: '30',
          equivalent: '9000000',
        ),
        'confirmed': true,
      },
      effectiveAt: tCollect.add(const Duration(minutes: 1)),
      idempotencyKey: 'aicausal-c-overcollect',
    );
    expect(extra.allowed, isFalse);
    expect(financialIdentity(corrupt.db), afterMutation);
  });
}
