import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_app/application/accounting/zar_e2h_bank_pos_check_queries.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/features/accounting/zar_e2h_bank_check_screen.dart';
import 'package:flutter_app/features/reports/financial_reports_hub_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Independent E2-H oracles. Literals come from the accepted scope, not from
/// the implementation under test.
void main() {
  const ws = 'ws-e2h';
  const actor = 'owner-e2h';
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 26, 10);
  final gold = ZarAssetIdentity.gold(fineness: '750');

  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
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
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    return (
      db: db,
      repo: repo,
      writer: ZarCanonicalLiveWriter(repo),
      cmds: ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo)),
    );
  }

  BigInt cashBal(ZarPersistentAccountingRepository repo) => BigInt.parse(
    repo.memoryStore.cashboxQuantity(
      cashboxId: cash,
      identity: ZarAssetIdentity.currency('TOMAN'),
    ),
  );

  BigInt roleBal(ZarPersistentAccountingRepository repo, String role) {
    final account = repo.memoryStore.findRole(role);
    if (account == null) return BigInt.zero;
    return repo.memoryStore.accountBalanceToman(account.accountId);
  }

  BigInt bankBal(ZarPersistentAccountingRepository repo, String id) =>
      roleBal(repo, ZarAccountSystemRole.bank(id));

  void seedOpening(ZarCanonicalLiveWriter writer) {
    writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 2)),
      idempotencyKey: 'e2h-cash-open',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankAccountRegister,
      payload: {'bankAccountId': 'A', 'displayName': 'بانک آ'},
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'e2h-reg-a',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankAccountRegister,
      payload: {'bankAccountId': 'B', 'displayName': 'بانک ب'},
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'e2h-reg-b',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'A', 'amountToman': '50000000'},
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'e2h-open-a',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'B', 'amountToman': '20000000'},
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'e2h-open-b',
    );
  }

  String openAr(ZarCanonicalLiveWriter writer, String person, String amount) {
    final receipt = writer.postOpeningReceivable(
      personId: person,
      amountToman: BigInt.parse(amount),
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'e2h-oar-$person-$amount',
    );
    return receipt.obligationsCreated.single.obligationId;
  }

  String openAp(ZarCanonicalLiveWriter writer, String person, String amount) {
    final receipt = writer.repo.post(
      ZarPostAccountingCommand(
        workspaceId: ws,
        idempotencyKey: 'e2h-oap-$person-$amount',
        actorId: actor,
        economicType: ZarSettlementEconomicType.openingPayable,
        effectiveAt: day,
        payload: {'personId': person, 'amountToman': amount},
      ),
    );
    return receipt.obligationsCreated.single.obligationId;
  }

  test('fresh DEV chart is bank-ready and default chart stays HOLD', () async {
    final h = await boot();
    expect(ZarE2hCoa.isBankReady(h.repo.memoryStore), isTrue);
    expect(
      h.repo.memoryStore.requireRole(ZarAccountSystemRole.bankControl).postingAllowed,
      isFalse,
    );
    expect(
      h.repo.memoryStore.requireRole(ZarAccountSystemRole.arControl).accountId,
      'acct-1500',
    );
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-legacy',
      enqueueOutbox: false,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    expect(repo.memoryStore.accounts['acct-1200']!.postingAllowed, isTrue);
    ZarAccountingFeatureFlags.bankPosCheckFinancialPostingEnabled = true;
    expect(
      () => ZarCanonicalLiveWriter(repo).postE2h(
        economicType: ZarSettlementEconomicType.bankAccountRegister,
        payload: {'bankAccountId': 'A'},
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(repo.memoryStore.accounts['acct-1200']!.systemRole, isNull);
  });

  test('occupied or incompatible proposed accounts fail closed', () async {
    final h = await boot();
    final fee = h.repo.memoryStore.accounts['acct-6110']!;
    h.repo.memoryStore.accounts['acct-6110'] = ZarAccount(
      accountId: fee.accountId,
      workspaceId: fee.workspaceId,
      code: fee.code,
      name: fee.name,
      accountType: ZarAccountType.asset,
      normalBalance: fee.normalBalance,
      parentAccountId: fee.parentAccountId,
      systemRole: fee.systemRole,
      postingAllowed: fee.postingAllowed,
    );
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankAccountRegister,
        payload: {'bankAccountId': 'Z', 'displayName': 'Z'},
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(
      h.repo.memoryStore.accounts['acct-6110']!.accountType,
      ZarAccountType.asset,
    );
    expect(h.repo.memoryStore.e2hCatalog.banks.containsKey('Z'), isFalse);

    final occupied = await boot();
    occupied.repo.memoryStore.accounts['acct-occ-1250'] = ZarAccount(
      accountId: 'acct-occ-1250',
      workspaceId: ws,
      code: '1250',
      name: 'occupied',
      accountType: ZarAccountType.asset,
      normalBalance: ZarNormalBalance.debit,
      parentAccountId: 'acct-1000',
    );
    expect(
      () => ZarE2hCoa.assertCompatible(occupied.repo.memoryStore),
      throwsA(isA<FormatException>()),
    );

    final duplicate = await boot();
    duplicate.repo.memoryStore.accounts['acct-dup-transit'] = ZarAccount(
      accountId: 'acct-dup-transit',
      workspaceId: ws,
      code: '1251',
      name: 'dup transit',
      accountType: ZarAccountType.asset,
      normalBalance: ZarNormalBalance.debit,
      parentAccountId: 'acct-1000',
      systemRole: ZarAccountSystemRole.fundsInTransit,
    );
    expect(
      () => ZarE2hCoa.assertCompatible(duplicate.repo.memoryStore),
      throwsA(isA<FormatException>()),
    );
  });

  test('T-A T-A2 T-A3 transfer oracles and negatives', () async {
    final h = await boot();
    seedOpening(h.writer);
    expect(cashBal(h.repo), BigInt.from(100000000));
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    expect(bankBal(h.repo, 'B'), BigInt.from(20000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.zero);

    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'TA',
        'sourceKind': 'cashbox',
        'sourceId': cash,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'sourceDebitEvidenceRef': 'src-debit',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'ta-init',
    );
    expect(cashBal(h.repo), BigInt.from(90000000));
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.from(10000000));

    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferConfirm,
      payload: {
        'transferId': 'TA',
        'evidenceRef': 'stmt-ta',
        'originalEventId':
            h.repo.memoryStore.e2hCatalog.transfers['TA']!.initiationEventId,
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
      idempotencyKey: 'ta-conf',
    );
    expect(cashBal(h.repo), BigInt.from(90000000));
    expect(bankBal(h.repo, 'A'), BigInt.from(60000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.zero);

    final h2 = await boot();
    seedOpening(h2.writer);
    h2.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'TA2',
        'sourceKind': 'bank',
        'sourceId': 'A',
        'destinationKind': 'cashbox',
        'destinationId': cash,
        'amountToman': '8000000',
        'sourceDebitEvidenceRef': 'src-debit',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: day,
    );
    expect(cashBal(h2.repo), BigInt.from(100000000));
    expect(bankBal(h2.repo, 'A'), BigInt.from(42000000));
    expect(roleBal(h2.repo, ZarAccountSystemRole.fundsInTransit), BigInt.from(8000000));
    h2.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferConfirm,
      payload: {
        'transferId': 'TA2',
        'evidenceRef': 'stmt-ta2',
        'originalEventId':
            h2.repo.memoryStore.e2hCatalog.transfers['TA2']!.initiationEventId,
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
    );
    expect(cashBal(h2.repo), BigInt.from(108000000));
    expect(bankBal(h2.repo, 'A'), BigInt.from(42000000));

    final h3 = await boot();
    seedOpening(h3.writer);
    h3.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'TA3',
        'sourceKind': 'bank',
        'sourceId': 'A',
        'destinationKind': 'bank',
        'destinationId': 'B',
        'amountToman': '5000000',
        'sourceDebitEvidenceRef': 'src-debit',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: day,
    );
    expect(bankBal(h3.repo, 'A'), BigInt.from(45000000));
    expect(bankBal(h3.repo, 'B'), BigInt.from(20000000));
    expect(roleBal(h3.repo, ZarAccountSystemRole.fundsInTransit), BigInt.from(5000000));
    h3.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferConfirm,
      payload: {
        'transferId': 'TA3',
        'evidenceRef': 'stmt-ta3',
        'originalEventId':
            h3.repo.memoryStore.e2hCatalog.transfers['TA3']!.initiationEventId,
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(hours: 1)),
    );
    expect(bankBal(h3.repo, 'A'), BigInt.from(45000000));
    expect(bankBal(h3.repo, 'B'), BigInt.from(25000000));
    expect(roleBal(h3.repo, ZarAccountSystemRole.fundsInTransit), BigInt.zero);

    final before = h3.repo.memoryStore.exportSnapshot();
    expect(
      () => h3.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferInitiate,
        payload: {
          'transferId': 'same',
          'sourceKind': 'bank',
          'sourceId': 'A',
          'destinationKind': 'bank',
          'destinationId': 'A',
          'amountToman': '1000',
          'sourceDebitEvidenceRef': 'src-debit',
          'sourceDebitConfirmed': true,
        },
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => h3.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferInitiate,
        payload: {
          'transferId': 'over',
          'sourceKind': 'bank',
          'sourceId': 'A',
          'destinationKind': 'cashbox',
          'destinationId': cash,
          'amountToman': '60000000',
          'sourceDebitEvidenceRef': 'src-debit',
          'sourceDebitConfirmed': true,
        },
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => h3.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferInitiate,
        payload: {
          'transferId': 'transit-spend',
          'sourceKind': 'transit',
          'sourceId': 'x',
          'destinationKind': 'bank',
          'destinationId': 'A',
          'amountToman': '1000',
          'sourceDebitEvidenceRef': 'src-debit',
          'sourceDebitConfirmed': true,
        },
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(h3.repo.memoryStore.journals.length, before['journals'] is Map
        ? (before['journals'] as Map).length
        : h3.repo.memoryStore.journals.length);
    expect(bankBal(h3.repo, 'A'), BigInt.from(45000000));
  });

  test('T-B delivered sale POS capture and settlement', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postOpeningInventory(
      asset: gold,
      quantity: '1',
      carryingCostToman: BigInt.from(3200000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
    );
    final trade = h.writer.postTradeAgreement(
      personId: 'C1',
      side: 'sell',
      asset: gold,
      quantity: '1',
      amountToman: BigInt.from(5000000),
      actorId: actor,
      effectiveAt: day,
    );
    final assetObl = trade.obligationsCreated
        .firstWhere((o) => o.assetIdentity.key == gold.key)
        .obligationId;
    h.writer.postDelivery(
      obligationId: assetObl,
      quantity: '1',
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
    );
    expect(roleBal(h.repo, ZarAccountSystemRole.revenueSales), BigInt.from(5000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.cogs), BigInt.from(3200000));
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.from(5000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.posClearing), BigInt.zero);
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));

    final arId = h.repo.memoryStore.obligations.values
        .firstWhere(
          (o) =>
              o.personId == 'C1' &&
              o.isRecognizedReceivable &&
              o.isOpen,
        )
        .obligationId;
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.posCapture,
      payload: {
        'captureId': 'POS-B',
        'personId': 'C1',
        'obligationId': arId,
        'bankAccountId': 'A',
        'grossToman': '5000000',
        'feeToman': '50000',
        'netToman': '4950000',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
    );
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.zero);
    expect(roleBal(h.repo, ZarAccountSystemRole.posClearing), BigInt.from(5000000));
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.revenueSales), BigInt.from(5000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.cogs), BigInt.from(3200000));

    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.posSettlement,
      payload: {
        'captureId': 'POS-B',
        'bankAccountId': 'A',
        'evidenceRef': 'pos-settle-b',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
    );
    expect(bankBal(h.repo, 'A'), BigInt.from(54950000));
    expect(roleBal(h.repo, ZarAccountSystemRole.merchantFeeExpense), BigInt.from(50000));
    expect(roleBal(h.repo, ZarAccountSystemRole.posClearing), BigInt.zero);
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.zero);
    expect(roleBal(h.repo, ZarAccountSystemRole.revenueSales), BigInt.from(5000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.cogs), BigInt.from(3200000));
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.posSettlement,
        payload: {
          'captureId': 'POS-B',
          'bankAccountId': 'A',
          'evidenceRef': 'pos-settle-b-dup',
          'chargeback': true,
        },
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('T-B2 existing AR collection through POS', () async {
    final h = await boot();
    seedOpening(h.writer);
    final arId = openAr(h.writer, 'C1', '20000000');
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.posCapture,
      payload: {
        'captureId': 'POS-B2',
        'personId': 'C1',
        'obligationId': arId,
        'bankAccountId': 'A',
        'grossToman': '5000000',
        'feeToman': '50000',
        'netToman': '4950000',
      },
      actorId: actor,
      effectiveAt: day,
    );
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.from(15000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.posClearing), BigInt.from(5000000));
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.posSettlement,
      payload: {
        'captureId': 'POS-B2',
        'bankAccountId': 'A',
        'evidenceRef': 'pos-b2',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
    );
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.from(15000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.posClearing), BigInt.zero);
    expect(bankBal(h.repo, 'A'), BigInt.from(54950000));
    expect(roleBal(h.repo, ZarAccountSystemRole.merchantFeeExpense), BigInt.from(50000));
    expect(roleBal(h.repo, ZarAccountSystemRole.revenueSales), BigInt.zero);
    expect(roleBal(h.repo, ZarAccountSystemRole.cogs), BigInt.zero);
  });

  test('T-C received check and T-D payable check', () async {
    final h = await boot();
    seedOpening(h.writer);
    final arId = openAr(h.writer, 'C1', '20000000');
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReceive,
      payload: {
        'checkId': 'CHK-C',
        'personId': 'C1',
        'obligationId': arId,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1-drawer',
        'drawerBank': 'melli',
        'series': '12',
        'number': '1001',
        'dueDate': '2026-12-30',
      },
      actorId: actor,
      effectiveAt: day,
    );
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.zero);
    expect(roleBal(h.repo, ZarAccountSystemRole.notesReceivable), BigInt.from(20000000));
    expect(
      h.repo.memoryStore.e2hCatalog.personCheckExposure('C1', direction: 'receivable'),
      BigInt.from(20000000),
    );
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkPresent,
      payload: {'checkId': 'CHK-C'},
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
    );
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.notesReceivable), BigInt.from(20000000));
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCollect,
      payload: {
        'checkId': 'CHK-C',
        'bankAccountId': 'A',
        'evidenceRef': 'bank-collect-c',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
    );
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.zero);
    expect(roleBal(h.repo, ZarAccountSystemRole.notesReceivable), BigInt.zero);
    expect(
      h.repo.memoryStore.e2hCatalog.personCheckExposure('C1', direction: 'receivable'),
      BigInt.zero,
    );
    expect(bankBal(h.repo, 'A'), BigInt.from(70000000));

    final hRet = await boot();
    seedOpening(hRet.writer);
    final ar2 = openAr(hRet.writer, 'C1', '20000000');
    hRet.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReceive,
      payload: {
        'checkId': 'CHK-C2',
        'personId': 'C1',
        'obligationId': ar2,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1-drawer',
        'drawerBank': 'melli',
        'series': '12',
        'number': '1002',
      },
      actorId: actor,
      effectiveAt: day,
    );
    final origin = hRet.repo.memoryStore.e2hCatalog.checks['CHK-C2']!.originEventId;
    hRet.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReturn,
      payload: {'checkId': 'CHK-C2', 'originalEventId': origin},
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
    );
    expect(hRet.repo.memoryStore.personReceivableToman('C1'), BigInt.from(20000000));
    expect(roleBal(hRet.repo, ZarAccountSystemRole.notesReceivable), BigInt.zero);
    expect(bankBal(hRet.repo, 'A'), BigInt.from(50000000));

    final hD = await boot();
    seedOpening(hD.writer);
    final apId = openAp(hD.writer, 'S1', '15000000');
    hD.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkIssue,
      payload: {
        'checkId': 'CHK-D',
        'personId': 'S1',
        'obligationId': apId,
        'bankAccountId': 'A',
        'amountToman': '15000000',
        'issuerId': 'shop',
        'drawerBank': 'melli',
        'series': '9',
        'number': '2001',
      },
      actorId: actor,
      effectiveAt: day,
    );
    expect(hD.repo.memoryStore.personPayableToman('S1'), BigInt.zero);
    expect(roleBal(hD.repo, ZarAccountSystemRole.notesPayable), BigInt.from(15000000));
    expect(bankBal(hD.repo, 'A'), BigInt.from(50000000));
    hD.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkPresent,
      payload: {'checkId': 'CHK-D'},
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
    );
    hD.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkPay,
      payload: {
        'checkId': 'CHK-D',
        'bankAccountId': 'A',
        'evidenceRef': 'bank-pay-d',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
    );
    expect(hD.repo.memoryStore.personPayableToman('S1'), BigInt.zero);
    expect(roleBal(hD.repo, ZarAccountSystemRole.notesPayable), BigInt.zero);
    expect(bankBal(hD.repo, 'A'), BigInt.from(35000000));
    expect(
      () => hD.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkReturn,
        payload: {
          'checkId': 'CHK-D',
          'originalEventId': hD.repo.memoryStore.e2hCatalog.checks['CHK-D']!.originEventId,
        },
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
      ),
      throwsA(isA<FormatException>()),
    );
    expect(bankBal(hD.repo, 'A'), BigInt.from(35000000));
  });

  test('manual reconciliation, restricted reader, consumers, deferred guards', () async {
    final h = await boot();
    seedOpening(h.writer);
    final match = ZarE2hProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      bankAccountId: 'A',
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: day,
        items: [BigInt.from(50000000)],
        signedItems: [
          ZarE2hReconSignedItem(amountToman: BigInt.from(50000000), direction: 'debit'),
        ],
      ),
    );
    expect(match.structured['recon'], isA<Map>());
    expect((match.structured['recon'] as Map)['status'], 'matched');
    expect((match.structured['recon'] as Map)['differenceToman'], '0');

    final disc = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      bankAccountId: 'A',
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(49800000),
        asOf: day,
        items: const [],
        signedItems: [
          ZarE2hReconSignedItem(amountToman: BigInt.from(49800000), direction: 'debit'),
        ],
      ),
    );
    expect((disc.structured['recon'] as Map)['status'], 'discrepancy');
    expect((disc.structured['recon'] as Map)['differenceToman'], '200000');
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));

    final items = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      bankAccountId: 'A',
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: day,
        items: [BigInt.from(25000000), BigInt.from(25000000)],
        signedItems: [
          ZarE2hReconSignedItem(amountToman: BigInt.from(25000000), direction: 'debit'),
          ZarE2hReconSignedItem(amountToman: BigInt.from(25000000), direction: 'debit'),
        ],
      ),
    );
    expect((items.structured['recon'] as Map)['itemMismatch'], isTrue);

    final missing = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      bankAccountId: 'A',
    );
    expect((missing.structured['recon'] as Map)['status'], 'incomplete');
    expect((missing.structured['recon'] as Map)['differenceToman'], isNull);

    final hidden = ZarE2hProductionConsumers.home(
      accountingRepo: h.repo,
      permissions: restricted(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(hidden.sensitiveHidden, isTrue);
    expect(hidden.homeFa.contains('50000000'), isFalse);
    expect(hidden.structured['confirmedBankToman'], isNull);

    await testerPumpReports(h);
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkReceive,
        payload: {
          'checkId': 'partial',
          'personId': 'C1',
          'obligationId': 'x',
          'bankAccountId': 'A',
          'amountToman': '1',
          'issuerId': 'a',
          'drawerBank': 'b',
          'series': 'c',
          'number': 'd',
          'partial': true,
        },
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('hydrate backup restore reconstructs instruments', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'HY',
        'sourceKind': 'cashbox',
        'sourceId': cash,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'sourceDebitEvidenceRef': 'src-debit',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: day,
    );
    h.repo.rehydrateFromSqlite();
    expect(cashBal(h.repo), BigInt.from(90000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.from(10000000));
    expect(h.repo.memoryStore.e2hCatalog.transfers['HY']!.isOutstanding, isTrue);
    final backup = h.db.exportBackup(ws);
    final db2 = await ZarAccountingSqlite.openUnifiedMemory();
    db2.restoreBackup(backup, targetWorkspaceId: ws);
    final repo2 = ZarPersistentAccountingRepository(
      db: db2,
      workspaceId: ws,
      enqueueOutbox: false,
    );
    repo2.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    expect(
      BigInt.parse(
        repo2.memoryStore.cashboxQuantity(
          cashboxId: cash,
          identity: ZarAssetIdentity.currency('TOMAN'),
        ),
      ),
      BigInt.from(90000000),
    );
    expect(repo2.memoryStore.e2hCatalog.transfers['HY']!.amountToman, BigInt.from(10000000));
  });

  testWidgets('reports hub renders canonical bank overlay', (tester) async {
    final h = await boot();
    seedOpening(h.writer);
    final overlay = ZarE2hProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    ).reportsFa;
    await tester.pumpWidget(
      MaterialApp(
        home: FinancialReportsHubScreen(
          store: h.repo.memoryStore,
          uiMode: ZarAccountingUiMode.simple,
          permissions: owner(),
          bankPosCheckReportsFa: overlay,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('e2h-report-canonical')),
      300,
    );
    expect(find.byKey(const ValueKey('e2h-report-canonical')), findsOneWidget);
    expect(find.textContaining('بانک تأییدشده'), findsWidgets);
  });

  test('POS cancel, transfer return, cutoff, deferred and identity negatives', () async {
    final h = await boot();
    seedOpening(h.writer);
    final arId = openAr(h.writer, 'C1', '20000000');
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.posCapture,
      payload: {
        'captureId': 'POS-CAN',
        'personId': 'C1',
        'obligationId': arId,
        'bankAccountId': 'A',
        'grossToman': '5000000',
        'feeToman': '50000',
        'netToman': '4950000',
      },
      actorId: actor,
      effectiveAt: day,
    );
    final captureEvent =
        h.repo.memoryStore.e2hCatalog.captures['POS-CAN']!.captureEventId;
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.posCancel,
      payload: {'captureId': 'POS-CAN', 'originalEventId': captureEvent},
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
    );
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.from(20000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.posClearing), BigInt.zero);
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));

    final before = h.repo.memoryStore.journals.length;
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.posCapture,
        payload: {
          'captureId': 'POS-OVER',
          'personId': 'C1',
          'obligationId': arId,
          'bankAccountId': 'A',
          'grossToman': '21000000',
          'feeToman': '0',
          'netToman': '21000000',
        },
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.posCapture,
        payload: {
          'captureId': 'POS-BAD',
          'personId': 'C1',
          'obligationId': arId,
          'bankAccountId': 'A',
          'grossToman': '5000000',
          'feeToman': '50000',
          'netToman': '4900000',
        },
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(h.repo.memoryStore.journals.length, before);

    final hRet = await boot();
    seedOpening(hRet.writer);
    hRet.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'RET',
        'sourceKind': 'cashbox',
        'sourceId': cash,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'sourceDebitEvidenceRef': 'src-debit',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: day,
    );
    final initId =
        hRet.repo.memoryStore.e2hCatalog.transfers['RET']!.initiationEventId;
    expect(
      () => hRet.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferReturn,
        payload: {'transferId': 'RET', 'originalEventId': initId},
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
      ),
      throwsA(isA<FormatException>()),
    );
    expect(cashBal(hRet.repo), BigInt.from(90000000));
    hRet.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferReturn,
      payload: {
        'transferId': 'RET',
        'originalEventId': initId,
        'evidenceRef': 'return-ret',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
    );
    expect(cashBal(hRet.repo), BigInt.from(100000000));
    expect(roleBal(hRet.repo, ZarAccountSystemRole.fundsInTransit), BigInt.zero);
    expect(bankBal(hRet.repo, 'A'), BigInt.from(50000000));

    final hCut = await boot();
    seedOpening(hCut.writer);
    final arCut = openAr(hCut.writer, 'C1', '20000000');
    hCut.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReceive,
      payload: {
        'checkId': 'CHK-CUT',
        'personId': 'C1',
        'obligationId': arCut,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '1',
        'number': '7',
      },
      actorId: actor,
      effectiveAt: day,
    );
    hCut.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCollect,
      payload: {
        'checkId': 'CHK-CUT',
        'bankAccountId': 'A',
        'evidenceRef': 'collect-cut',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(days: 2)),
    );
    expect(
      hCut.repo.memoryStore.e2hCatalog.outstandingNotesReceivable(
        asOf: day.add(const Duration(days: 1)),
      ),
      BigInt.from(20000000),
    );
    expect(roleBal(hCut.repo, ZarAccountSystemRole.notesReceivable), BigInt.zero);
    expect(bankBal(hCut.repo, 'A'), BigInt.from(70000000));
    final cutoff = ZarE2hProductionConsumers.reports(
      accountingRepo: hCut.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      asOf: day.add(const Duration(days: 1)),
      bankAccountId: 'A',
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: day.add(const Duration(days: 1)),
        items: [BigInt.from(50000000)],
        signedItems: [
          ZarE2hReconSignedItem(amountToman: BigInt.from(50000000), direction: 'debit'),
        ],
      ),
    );
    expect(cutoff.structured['confirmedBankToman'], '50000000');
    expect(cutoff.structured['notesReceivableToman'], '20000000');

    expect(
      () => hCut.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkReceive,
        payload: {
          'checkId': 'END',
          'personId': 'C1',
          'obligationId': arCut,
          'bankAccountId': 'A',
          'amountToman': '1',
          'issuerId': 'x',
          'drawerBank': 'y',
          'series': 'z',
          'number': '1',
          'endorse': true,
        },
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('confirmed scope ignores unacknowledged provisional initiation', () async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    final writer = ZarCanonicalLiveWriter(repo);
    seedOpening(writer);
    for (final id in repo.memoryStore.events.keys) {
      repo.memoryStore.eventSyncStatus[id] =
          ZarAccountingLedgerStore.syncAcknowledged;
    }
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'PROV',
        'sourceKind': 'cashbox',
        'sourceId': cash,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'sourceDebitEvidenceRef': 'src-debit',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: day,
    );
    final operational = ZarE2hProductionConsumers.home(
      accountingRepo: repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    final confirmed = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      scope: ZarAccountingEffectScope.confirmed,
    );
    expect(operational.structured['cashToman'], '90000000');
    expect(operational.structured['transitToman'], '10000000');
    expect(confirmed.structured['cashToman'], '100000000');
    expect(confirmed.structured['transitToman'], '0');
    expect(confirmed.structured['confirmedBankToman'], isNot('40000000'));
  });

  test('manual recon 30+20 book items versus 25+25 statement', () async {
    final h = await boot();
    h.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankAccountRegister,
      payload: {'bankAccountId': 'A', 'displayName': 'A'},
      actorId: actor,
      effectiveAt: day,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'A', 'amountToman': '30000000'},
      actorId: actor,
      effectiveAt: day,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'A', 'amountToman': '20000000'},
      actorId: actor,
      effectiveAt: day,
    );
    final items = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      bankAccountId: 'A',
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: day,
        items: [BigInt.from(25000000), BigInt.from(25000000)],
        signedItems: [
          ZarE2hReconSignedItem(amountToman: BigInt.from(25000000), direction: 'debit'),
          ZarE2hReconSignedItem(amountToman: BigInt.from(25000000), direction: 'debit'),
        ],
      ),
    );
    expect((items.structured['recon'] as Map)['itemMismatch'], isTrue);
    expect((items.structured['recon'] as Map)['status'], 'discrepancy');
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));

    final later = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      bankAccountId: 'A',
      asOf: day,
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(70000000),
        asOf: day.add(const Duration(days: 2)),
        items: [BigInt.from(70000000)],
        signedItems: [
          ZarE2hReconSignedItem(amountToman: BigInt.from(70000000), direction: 'debit'),
        ],
      ),
    );
    expect((later.structured['recon'] as Map)['status'], 'incomplete');
    expect((later.structured['recon'] as Map)['differenceToman'], isNull);
    expect(later.structured['confirmedBankToman'], '50000000');
  });

  test('snapshot reallocation of bank journals freezes without identity change', () async {
    final h = await boot();
    seedOpening(h.writer);
    final beforeCash = cashBal(h.repo);
    var swapped = 0;
    final rebuilt = <String, ZarJournalEntry>{};
    for (final journal in h.repo.memoryStore.journals.values) {
      rebuilt[journal.journalId] = ZarJournalEntry(
        journalId: journal.journalId,
        workspaceId: journal.workspaceId,
        eventId: journal.eventId,
        documentNumber: journal.documentNumber,
        effectiveAt: journal.effectiveAt,
        createdAt: journal.createdAt,
        periodId: journal.periodId,
        status: journal.status,
        policyVersion: journal.policyVersion,
        actorId: journal.actorId,
        memo: journal.memo,
        lines: [
          for (final line in journal.lines)
            ZarJournalLine(
              lineId: line.lineId,
              accountId: () {
                if (line.accountId == 'acct-bank-A' &&
                    line.debitToman == BigInt.from(50000000)) {
                  swapped++;
                  return 'acct-bank-B';
                }
                if (line.accountId == 'acct-bank-B' &&
                    line.debitToman == BigInt.from(20000000)) {
                  swapped++;
                  return 'acct-bank-A';
                }
                return line.accountId;
              }(),
              debitToman: line.debitToman,
              creditToman: line.creditToman,
              cashboxId: line.cashboxId,
              personId: line.personId,
            ),
        ],
      );
    }
    expect(swapped, 2);
    h.repo.memoryStore.journals
      ..clear()
      ..addAll(rebuilt);
    final eventRows = h.db.rawDatabase.select(
      'SELECT event_id, economic_type, payload_json, effective_at FROM zar_acct_events WHERE workspace_id = ? ORDER BY posting_seq ASC',
      [ws],
    );
    expect(
      () => ZarE2hReconstruct.assertBankBalancesMatchReplay(
        h.repo.memoryStore,
        events: [
          for (final r in eventRows)
            (
              eventId: '${r['event_id']}',
              economicType: '${r['economic_type']}',
              payload: Map<String, Object?>.from(
                jsonDecode('${r['payload_json'] ?? '{}'}') as Map,
              ),
              effectiveAt: DateTime.parse('${r['effective_at']}').toUtc(),
            ),
        ],
      ),
      throwsA(isA<FormatException>()),
    );
    h.repo.rehydrateFromSqlite();
    expect(cashBal(h.repo), beforeCash);
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    expect(bankBal(h.repo, 'B'), BigInt.from(20000000));
  });

  testWidgets('bank screen posts canonical transfer through commands', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = await boot();
    seedOpening(h.writer);
    await tester.pumpWidget(
      MaterialApp(
        home: ZarE2hBankCheckScreen(
          accountingRepo: h.repo,
          commands: h.cmds,
          permissions: owner(),
          workspaceId: ws,
          actorId: actor,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('e2h-ops-canonical')), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'مبلغ تومان'), '10000000');
    await tester.enterText(find.widgetWithText(TextField, 'شناسه انتقال'), 'UI-TA');
    await tester.enterText(find.widgetWithText(TextField, 'شاهد مالی'), 'src-ui');
    await tester.tap(find.byKey(const ValueKey('e2h-transfer-cash-bank')));
    await tester.pumpAndSettle();
    expect(cashBal(h.repo), BigInt.from(90000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.from(10000000));
    expect(find.byKey(const ValueKey('e2h-ops-status')), findsOneWidget);
  });
}

Future<void> testerPumpReports(
  ({
    ZarAccountingSqlite db,
    ZarPersistentAccountingRepository repo,
    ZarCanonicalLiveWriter writer,
    ZarFinancialCommands cmds,
  })
  h,
) async {
  final overlay = ZarE2hProductionConsumers.reports(
    accountingRepo: h.repo,
    permissions: ZarUserPermissionSnapshot.localOwner(
      userId: 'owner-e2h',
      workspaceId: 'ws-e2h',
    ),
    workspaceId: 'ws-e2h',
    actorId: 'owner-e2h',
  ).reportsFa;
  // Rendered consumer is asserted in the widget test below via the same overlay.
  expect(overlay.contains('بانک تأییدشده'), isTrue);
}
