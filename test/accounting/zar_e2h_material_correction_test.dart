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

/// H-R1–H-R6 local witnesses. Oracle numbers are independent of implementation.
void main() {
  const ws = 'ws-e2h-corr';
  const actor = 'owner-e2h-corr';
  const cash = 'main';
  final day = DateTime.utc(2026, 12, 26, 10);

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
  boot({bool enqueueOutbox = false}) async {
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: enqueueOutbox,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    final writer = ZarCanonicalLiveWriter(repo);
    return (
      db: db,
      repo: repo,
      writer: writer,
      cmds: ZarFinancialCommands(writer: writer),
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
      idempotencyKey: 'corr-cash',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankAccountRegister,
      payload: {'bankAccountId': 'A', 'displayName': 'A'},
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'corr-reg-a',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankAccountRegister,
      payload: {'bankAccountId': 'B', 'displayName': 'B'},
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'corr-reg-b',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'A', 'amountToman': '50000000'},
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'corr-open-a',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'B', 'amountToman': '20000000'},
      actorId: actor,
      effectiveAt: day.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'corr-open-b',
    );
  }

  Map<String, Object?> durable(ZarAccountingSqlite db) {
    final backup = db.exportBackup(ws);
    return {
      'events': (backup['events'] as Map)['rows'],
      'journals': (backup['journals'] as Map)['rows'],
      'lines': (backup['lines'] as Map)['rows'],
      'movements': (backup['movements'] as Map)['rows'],
      'obligations': (backup['obligations'] as Map)['rows'],
      'fulfilments': (backup['fulfilments'] as Map)['rows'],
    };
  }

  test('H-R1 failed initiation without source debit leaves books unchanged', () async {
    final h = await boot();
    seedOpening(h.writer);
    final before = durable(h.db);
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferInitiate,
        payload: {
          'transferId': 'FAIL',
          'sourceKind': 'cashbox',
          'sourceId': cash,
          'destinationKind': 'bank',
          'destinationId': 'A',
          'amountToman': '10000000',
          'status': 'failed',
        },
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferInitiate,
        payload: {
          'transferId': 'NOEV',
          'sourceKind': 'cashbox',
          'sourceId': cash,
          'destinationKind': 'bank',
          'destinationId': 'A',
          'amountToman': '10000000',
        },
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(cashBal(h.repo), BigInt.from(100000000));
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.zero);
    expect(durable(h.db).toString(), before.toString());
  });

  test('H-R1 contradictory confirmation is rejected atomically', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'TA',
        'sourceKind': 'cashbox',
        'sourceId': cash,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'sourceDebitEvidenceRef': 'src-ta',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: day,
    );
    expect(cashBal(h.repo), BigInt.from(90000000));
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.from(10000000));
    final before = durable(h.db);
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferConfirm,
        payload: {
          'transferId': 'TA',
          'originalEventId': 'wrong',
          'destinationId': 'B',
          'amountToman': '1',
          'evidenceRef': 'stmt-bad',
        },
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 1)),
      ),
      throwsA(isA<FormatException>()),
    );
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.from(10000000));
    expect(durable(h.db).toString(), before.toString());
  });

  test('H-R1 failure branches and POS failed capture', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'RET',
        'sourceKind': 'cashbox',
        'sourceId': cash,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'sourceDebitEvidenceRef': 'src-ret',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: day,
    );
    expect(cashBal(h.repo), BigInt.from(90000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.from(10000000));
    final origin =
        h.repo.memoryStore.e2hCatalog.transfers['RET']!.initiationEventId;
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferReturn,
      payload: {
        'transferId': 'RET',
        'originalEventId': origin,
        'evidenceRef': 'return-ret',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
    );
    expect(cashBal(h.repo), BigInt.from(100000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.zero);
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));

    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'CONF',
        'sourceKind': 'cashbox',
        'sourceId': cash,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'sourceDebitEvidenceRef': 'src-conf',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
    );
    final confOrigin =
        h.repo.memoryStore.e2hCatalog.transfers['CONF']!.initiationEventId;
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferConfirm,
      payload: {
        'transferId': 'CONF',
        'originalEventId': confOrigin,
        'sourceKind': 'cashbox',
        'sourceId': cash,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'evidenceRef': 'stmt-conf',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
    );
    expect(bankBal(h.repo, 'A'), BigInt.from(60000000));
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferReturn,
      payload: {
        'transferId': 'CONF',
        'originalEventId': confOrigin,
        'evidenceRef': 'rev-conf',
        'bankEvidenceRef': 'bank-rev',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
    );
    expect(cashBal(h.repo), BigInt.from(100000000));
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));

    final ar = h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'corr-oar',
    );
    final beforeJ = h.repo.memoryStore.journals.length;
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.posCapture,
        payload: {
          'captureId': 'POS-FAIL',
          'personId': 'C1',
          'obligationId': ar.obligationsCreated.single.obligationId,
          'bankAccountId': 'A',
          'grossToman': '5000000',
          'feeToman': '50000',
          'netToman': '4950000',
          'status': 'failed',
        },
        actorId: actor,
        effectiveAt: day,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.from(20000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.posClearing), BigInt.zero);
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.revenueSales), BigInt.zero);
    expect(roleBal(h.repo, ZarAccountSystemRole.merchantFeeExpense), BigInt.zero);
    expect(roleBal(h.repo, ZarAccountSystemRole.cogs), BigInt.zero);
    expect(h.repo.memoryStore.journals.length, beforeJ);
  });

  test('H-R2 duplicate return after return cancel and clearance is atomic', () async {
    Future<String> receive(ZarCanonicalLiveWriter w, String id, String obl) async {
      w.postE2h(
        economicType: ZarSettlementEconomicType.checkReceive,
        payload: {
          'checkId': id,
          'personId': 'C1',
          'obligationId': obl,
          'bankAccountId': 'A',
          'amountToman': '20000000',
          'issuerId': 'c1',
          'drawerBank': 'melli',
          'series': '1',
          'number': id,
        },
        actorId: actor,
        effectiveAt: day,
      );
      return w.repo.memoryStore.e2hCatalog.checks[id]!.originEventId;
    }

    final h = await boot();
    seedOpening(h.writer);
    final ar = h.writer
        .postOpeningReceivable(
          personId: 'C1',
          amountToman: BigInt.from(20000000),
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'corr-tc-ar',
        )
        .obligationsCreated
        .single
        .obligationId;
    final origin = await receive(h.writer, 'CHK-R', ar);
    expect(roleBal(h.repo, ZarAccountSystemRole.notesReceivable), BigInt.from(20000000));
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReturn,
      payload: {'checkId': 'CHK-R', 'originalEventId': origin},
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
    );
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.from(20000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.notesReceivable), BigInt.zero);
    final before = durable(h.db);
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkReturn,
        payload: {
          'checkId': 'CHK-R',
          'originalEventId': origin,
          'evidenceRef': 'x',
          'bankEvidenceRef': 'y',
        },
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
        idempotencyKey: 'corr-return-again',
      ),
      throwsA(isA<FormatException>()),
    );
    expect(durable(h.db).toString(), before.toString());
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.from(20000000));
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));

    final hC = await boot();
    seedOpening(hC.writer);
    final arC = hC.writer
        .postOpeningReceivable(
          personId: 'C1',
          amountToman: BigInt.from(20000000),
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'corr-can-ar',
        )
        .obligationsCreated
        .single
        .obligationId;
    final originC = await receive(hC.writer, 'CHK-CAN', arC);
    hC.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCancel,
      payload: {'checkId': 'CHK-CAN', 'originalEventId': originC},
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
    );
    expect(
      () => hC.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkReturn,
        payload: {
          'checkId': 'CHK-CAN',
          'originalEventId': originC,
          'evidenceRef': 'x',
          'bankEvidenceRef': 'y',
        },
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 2)),
      ),
      throwsA(isA<FormatException>()),
    );

    final hP = await boot();
    seedOpening(hP.writer);
    final arP = hP.writer
        .postOpeningReceivable(
          personId: 'C1',
          amountToman: BigInt.from(20000000),
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'corr-post-ar',
        )
        .obligationsCreated
        .single
        .obligationId;
    final originP = await receive(hP.writer, 'CHK-POST', arP);
    hP.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCollect,
      payload: {
        'checkId': 'CHK-POST',
        'bankAccountId': 'A',
        'evidenceRef': 'collect',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
    );
    expect(bankBal(hP.repo, 'A'), BigInt.from(70000000));
    hP.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReturn,
      payload: {
        'checkId': 'CHK-POST',
        'originalEventId': originP,
        'evidenceRef': 'ret',
        'bankEvidenceRef': 'bank-ret',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
    );
    expect(bankBal(hP.repo, 'A'), BigInt.from(50000000));
    expect(hP.repo.memoryStore.personReceivableToman('C1'), BigInt.from(20000000));
    expect(
      () => hP.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkReturn,
        payload: {
          'checkId': 'CHK-POST',
          'originalEventId': originP,
          'evidenceRef': 'ret2',
          'bankEvidenceRef': 'bank-ret2',
        },
        actorId: actor,
        effectiveAt: day.add(const Duration(minutes: 3)),
        idempotencyKey: 'corr-post-again',
      ),
      throwsA(isA<FormatException>()),
    );
    expect(bankBal(hP.repo, 'A'), BigInt.from(50000000));

    final replay = hP.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCollect,
      payload: {
        'checkId': 'CHK-POST',
        'bankAccountId': 'A',
        'evidenceRef': 'collect',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      idempotencyKey: hP.repo.memoryStore.events.values
          .firstWhere(
            (e) => e.economicType == ZarSettlementEconomicType.checkCollect,
          )
          .idempotencyKey,
    );
    expect(replay.replayed, isTrue);
  });

  test('H-R3 ACC-23/24 confirmed operational historical check scope', () async {
    final h = await boot(enqueueOutbox: true);
    seedOpening(h.writer);
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: day,
      idempotencyKey: 'corr-acc-ar',
    );
    for (final id in h.repo.memoryStore.events.keys) {
      h.repo.memoryStore.eventSyncStatus[id] =
          ZarAccountingLedgerStore.syncAcknowledged;
    }
    final arId = h.repo.memoryStore.obligations.values
        .firstWhere((o) => o.personId == 'C1' && o.isRecognizedReceivable)
        .obligationId;
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReceive,
      payload: {
        'checkId': 'CHK-ACC',
        'personId': 'C1',
        'obligationId': arId,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '2',
        'number': 'acc',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
    );
    final confirmed = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: 'C1',
      scope: ZarAccountingEffectScope.confirmed,
    );
    final operational = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: 'C1',
      scope: ZarAccountingEffectScope.operational,
    );
    expect(confirmed.structured['recognizedArToman'], '20000000');
    expect(confirmed.structured['notesReceivableToman'], '0');
    expect(confirmed.structured['receivedCheckExposureToman'], '0');
    expect(operational.structured['recognizedArToman'], '0');
    expect(operational.structured['notesReceivableToman'], '20000000');
    expect(operational.structured['receivedCheckExposureToman'], '20000000');

    for (final id in h.repo.memoryStore.events.keys) {
      h.repo.memoryStore.eventSyncStatus[id] =
          ZarAccountingLedgerStore.syncAcknowledged;
    }
    final afterAck = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: 'C1',
      scope: ZarAccountingEffectScope.confirmed,
    );
    expect(afterAck.structured['recognizedArToman'], '0');
    expect(afterAck.structured['notesReceivableToman'], '20000000');

    final before = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      scope: ZarAccountingEffectScope.confirmed,
      asOf: day,
    );
    expect(before.structured['recognizedArToman'], '20000000');
    expect(before.structured['notesReceivableToman'], '0');
    final afterRecv = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      scope: ZarAccountingEffectScope.confirmed,
      asOf: day.add(const Duration(minutes: 1)),
    );
    expect(afterRecv.structured['recognizedArToman'], '0');
    expect(afterRecv.structured['notesReceivableToman'], '20000000');
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkCollect,
      payload: {
        'checkId': 'CHK-ACC',
        'bankAccountId': 'A',
        'evidenceRef': 'collect-acc',
      },
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 2)),
    );
    for (final id in h.repo.memoryStore.events.keys) {
      h.repo.memoryStore.eventSyncStatus[id] =
          ZarAccountingLedgerStore.syncAcknowledged;
    }
    final stillBeforeClear = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      scope: ZarAccountingEffectScope.confirmed,
      asOf: day.add(const Duration(minutes: 1)),
    );
    expect(stillBeforeClear.structured['notesReceivableToman'], '20000000');
    expect(
      bankBal(h.repo, 'A'),
      BigInt.from(70000000),
    );
    final afterClear = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      bankAccountId: 'A',
      scope: ZarAccountingEffectScope.confirmed,
      asOf: day.add(const Duration(minutes: 2)),
    );
    expect(afterClear.structured['notesReceivableToman'], '0');
    expect(afterClear.structured['confirmedBankToman'], '70000000');
  });

  test('H-R4 recon R1-R7 and restricted reader', () async {
    final h = await boot();
    seedOpening(h.writer);
    ZarE2hConsumerSnapshot recon({
      required String bank,
      required ZarE2hReconEvidence? statement,
      DateTime? asOf,
      ZarUserPermissionSnapshot? permissions,
    }) => const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: permissions ?? owner(),
      workspaceId: ws,
      actorId: actor,
      bankAccountId: bank,
      statement: statement,
      asOf: asOf,
    );

    final r1 = recon(
      bank: 'A',
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: day,
        items: const [],
        signedItems: [
          ZarE2hReconSignedItem(
            amountToman: BigInt.from(50000000),
            direction: 'debit',
          ),
        ],
      ),
    );
    expect((r1.structured['recon'] as Map)['status'], 'matched');

    final r2 = recon(
      bank: 'A',
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(49800000),
        asOf: day,
        items: const [],
        signedItems: [
          ZarE2hReconSignedItem(
            amountToman: BigInt.from(49800000),
            direction: 'debit',
          ),
        ],
      ),
    );
    expect((r2.structured['recon'] as Map)['status'], 'discrepancy');
    expect((r2.structured['recon'] as Map)['differenceToman'], '200000');
    expect(h.repo.memoryStore.journals.values.where((j) => j.memo == 'plug'), isEmpty);

    final hItems = await boot();
    hItems.writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: day,
    );
    hItems.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankAccountRegister,
      payload: {'bankAccountId': 'A'},
      actorId: actor,
      effectiveAt: day,
    );
    hItems.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'A', 'amountToman': '30000000'},
      actorId: actor,
      effectiveAt: day,
    );
    hItems.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'A', 'amountToman': '20000000'},
      actorId: actor,
      effectiveAt: day,
    );
    final r3 = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: hItems.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      bankAccountId: 'A',
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: day,
        items: const [],
        signedItems: [
          ZarE2hReconSignedItem(
            amountToman: BigInt.from(25000000),
            direction: 'debit',
          ),
          ZarE2hReconSignedItem(
            amountToman: BigInt.from(25000000),
            direction: 'debit',
          ),
        ],
      ),
    );
    expect((r3.structured['recon'] as Map)['status'], 'discrepancy');
    expect((r3.structured['recon'] as Map)['itemMismatch'], isTrue);

    final r4 = recon(
      bank: 'A',
      statement: ZarE2hReconEvidence(
        bankAccountId: 'B',
        statementToman: BigInt.from(50000000),
        asOf: day,
        items: const [],
        signedItems: [
          ZarE2hReconSignedItem(
            amountToman: BigInt.from(50000000),
            direction: 'debit',
          ),
        ],
      ),
    );
    expect((r4.structured['recon'] as Map)['status'], isNot('matched'));

    final r5 = recon(
      bank: 'A',
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: day,
        items: const [],
      ),
    );
    expect((r5.structured['recon'] as Map)['status'], 'incomplete');

    final r6 = recon(
      bank: 'A',
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: day,
        items: const [],
        signedItems: [
          ZarE2hReconSignedItem(
            amountToman: BigInt.from(50000000),
            direction: 'credit',
          ),
        ],
      ),
    );
    expect((r6.structured['recon'] as Map)['status'], isNot('matched'));

    final r7 = recon(
      bank: 'A',
      asOf: day,
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: day.add(const Duration(days: 1)),
        items: const [],
        signedItems: [
          ZarE2hReconSignedItem(
            amountToman: BigInt.from(50000000),
            direction: 'debit',
          ),
        ],
      ),
    );
    expect((r7.structured['recon'] as Map)['status'], 'incomplete');

    final hidden = recon(
      bank: 'A',
      permissions: restricted(),
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: day,
        items: const [],
        signedItems: [
          ZarE2hReconSignedItem(
            amountToman: BigInt.from(50000000),
            direction: 'debit',
          ),
        ],
      ),
    );
    expect(hidden.sensitiveHidden, isTrue);
    expect(hidden.structured['confirmedBankToman'], isNull);
    expect(hidden.homeFa.contains('0'), isFalse);
  });

  test('H-R5 historical 1200 HOLD and per-instrument corruption freeze', () async {
    final h = await boot();
    seedOpening(h.writer);
    expect(h.repo.memoryStore.accounts['acct-1200']!.postingAllowed, isFalse);
    h.db.rawDatabase.execute(
      '''INSERT INTO zar_acct_events(
        event_id, workspace_id, idempotency_key, payload_fingerprint,
        economic_type, effective_at, created_at, actor_id, payload_json, sync_status,
        posting_seq
      ) VALUES (?,?,?,?,?,?,?,?,?,?,?)''',
      [
        'evt-hist-1200',
        ws,
        'hist-1200',
        'hist',
        'manualJournal',
        day.toIso8601String(),
        day.toIso8601String(),
        actor,
        '{}',
        'acknowledged',
        9999,
      ],
    );
    h.db.rawDatabase.execute(
      '''INSERT INTO zar_acct_journals(
        journal_id, workspace_id, event_id, document_number, effective_at,
        created_at, period_id, status, policy_version, engine_version,
        actor_id, reverses_journal_id, memo
      ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)''',
      [
        'j-hist-1200',
        ws,
        'evt-hist-1200',
        'HIST',
        day.toIso8601String(),
        day.toIso8601String(),
        h.repo.memoryStore.journals.values.first.periodId,
        'posted',
        'v1',
        'v1',
        actor,
        null,
        'historical-1200',
      ],
    );
    h.db.rawDatabase.execute(
      '''INSERT INTO zar_acct_journal_lines(
        line_id, journal_id, workspace_id, account_id, debit_toman, credit_toman,
        person_id, cashbox_id, branch_id, asset_identity_key, quantity_json,
        original_currency_code, valuation_rate, valuation_date, valuation_basis,
        source_document_id, memo, position
      ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)''',
      [
        'jl-hist-1200',
        'j-hist-1200',
        ws,
        'acct-1200',
        '1',
        '0',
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
        null,
        0,
      ],
    );
    expect(
      () => h.repo.rehydrateFromSqlite(),
      throwsA(anything),
    );

    final h2 = await boot();
    seedOpening(h2.writer);
    final ar1 = h2.writer
        .postOpeningReceivable(
          personId: 'C1',
          amountToman: BigInt.from(20000000),
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'corr-a',
        )
        .obligationsCreated
        .single
        .obligationId;
    final ar2 = h2.writer
        .postOpeningReceivable(
          personId: 'C1',
          amountToman: BigInt.from(15000000),
          actorId: actor,
          effectiveAt: day,
          idempotencyKey: 'corr-b',
        )
        .obligationsCreated
        .single
        .obligationId;
    h2.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReceive,
      payload: {
        'checkId': 'CA',
        'personId': 'C1',
        'obligationId': ar1,
        'bankAccountId': 'A',
        'amountToman': '20000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '1',
        'number': 'a',
      },
      actorId: actor,
      effectiveAt: day,
    );
    h2.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReceive,
      payload: {
        'checkId': 'CB',
        'personId': 'C1',
        'obligationId': ar2,
        'bankAccountId': 'A',
        'amountToman': '15000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '1',
        'number': 'b',
      },
      actorId: actor,
      effectiveAt: day,
    );
    expect(roleBal(h2.repo, ZarAccountSystemRole.notesReceivable), BigInt.from(35000000));
    final before = durable(h2.db);
    h2.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '19000000' WHERE account_id = 'acct-1510' AND debit_toman = '20000000'",
    );
    h2.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '16000000' WHERE account_id = 'acct-1510' AND debit_toman = '15000000'",
    );
    h2.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '19000000' WHERE account_id = 'acct-1500' AND credit_toman = '20000000'",
    );
    h2.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '16000000' WHERE account_id = 'acct-1500' AND credit_toman = '15000000'",
    );
    expect(() => h2.repo.rehydrateFromSqlite(), throwsA(anything));
    expect(bankBal(h2.repo, 'A'), BigInt.from(50000000));
    expect(
      ((before['journals'] as List).length),
      ((h2.db.exportBackup(ws)['journals'] as Map)['rows'] as List).length,
    );
  });

  testWidgets('H-R6 product screen and consumers', (tester) async {
    final h = await boot();
    seedOpening(h.writer);
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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

    Future<void> fill(String label, String value) async {
      final field = find.widgetWithText(TextField, label);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
    }

    Future<void> tapKey(String key) async {
      final button = find.byKey(ValueKey(key));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await fill('مبلغ تومان', '10000000');
    await fill('شناسه انتقال', 'UI-TA');
    await fill('شاهد مالی', 'src-ui');
    await tapKey('e2h-transfer-cash-bank');
    expect(cashBal(h.repo), BigInt.from(90000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.fundsInTransit), BigInt.from(10000000));
    expect(bankBal(h.repo, 'A'), BigInt.from(50000000));

    final buy = ZarQuickAddCanonicalBridge(h.writer).postFromQuickAddDraft(
      opsDocumentId: 'e2h-tb-buy',
      operation: 'خرید',
      assetLabel: 'طلا',
      personId: 'S1',
      amount: '1',
      currencyCode: null,
      goldFineness: '750',
      totalToman: BigInt.from(3200000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day,
      deliveredQuantity: '1',
      settledToman: BigInt.from(3200000),
    );
    expect(buy.receipts, isNotEmpty);
    expect(cashBal(h.repo), BigInt.from(86800000));

    final sale = ZarQuickAddCanonicalBridge(h.writer).postFromQuickAddDraft(
      opsDocumentId: 'e2h-tb',
      operation: 'فروش',
      assetLabel: 'طلا',
      personId: 'C1',
      amount: '1',
      currencyCode: null,
      goldFineness: '750',
      totalToman: BigInt.from(5000000),
      cashboxId: cash,
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 1)),
      deliveredQuantity: '1',
      settledToman: BigInt.zero,
    );
    expect(sale.receipts, isNotEmpty);
    expect(roleBal(h.repo, ZarAccountSystemRole.revenueSales), BigInt.from(5000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.cogs), BigInt.from(3200000));
    expect(
      roleBal(h.repo, ZarAccountSystemRole.revenueSales) -
          roleBal(h.repo, ZarAccountSystemRole.cogs),
      BigInt.from(1800000),
    );
    final arId = h.repo.memoryStore.obligations.values
        .firstWhere(
          (o) => o.personId == 'C1' && o.isRecognizedReceivable && o.isOpen,
        )
        .obligationId;
    await fill('شخص', 'C1');
    await fill('تعهد', arId);
    await fill('شناسه کارتخوان', 'POS-TB');
    await fill('مبلغ تومان', '5000000');
    await fill('کارمزد کارتخوان', '50000');
    await tapKey('e2h-pos-capture');
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.zero);
    expect(roleBal(h.repo, ZarAccountSystemRole.posClearing), BigInt.from(5000000));
    await fill('شاهد مالی', 'pos-tb');
    await tapKey('e2h-pos-settle');
    expect(roleBal(h.repo, ZarAccountSystemRole.merchantFeeExpense), BigInt.from(50000));
    expect(
      roleBal(h.repo, ZarAccountSystemRole.revenueSales) -
          roleBal(h.repo, ZarAccountSystemRole.cogs) -
          roleBal(h.repo, ZarAccountSystemRole.merchantFeeExpense),
      BigInt.from(1750000),
    );
    expect(bankBal(h.repo, 'A'), BigInt.from(54950000));
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.zero);
    expect(roleBal(h.repo, ZarAccountSystemRole.revenueSales), BigInt.from(5000000));
    expect(roleBal(h.repo, ZarAccountSystemRole.cogs), BigInt.from(3200000));

    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 3)),
      idempotencyKey: 'e2h-tc-ar',
    );
    final tcAr = h.repo.memoryStore.obligations.values
        .firstWhere(
          (o) =>
              o.personId == 'C1' &&
              o.isRecognizedReceivable &&
              o.isOpen &&
              o.remainingQuantity == '20000000',
        )
        .obligationId;
    await fill('شخص', 'C1');
    await fill('تعهد', tcAr);
    await fill('شناسه چک', 'CHK-C');
    await fill('مبلغ تومان', '20000000');
    await fill('صادرکننده چک', 'c1-drawer');
    await fill('بانک چک', 'melli');
    await fill('سری', '12');
    await fill('شماره', '1001');
    await fill('سررسید چک', '2026-12-30');
    await tapKey('e2h-check-receive');
    expect(h.repo.memoryStore.personReceivableToman('C1'), BigInt.zero);
    expect(roleBal(h.repo, ZarAccountSystemRole.notesReceivable), BigInt.from(20000000));
    expect(bankBal(h.repo, 'A'), BigInt.from(54950000));
    expect(h.repo.memoryStore.e2hCatalog.checks['CHK-C']!.dueDate, '2026-12-30');

    h.writer.postOpeningPayable(
      personId: 'S1',
      amountToman: BigInt.from(15000000),
      actorId: actor,
      effectiveAt: day.add(const Duration(minutes: 4)),
      idempotencyKey: 'e2h-td-ap',
    );
    final tdAp = h.repo.memoryStore.obligations.values
        .firstWhere(
          (o) => o.personId == 'S1' && o.isRecognizedPayable && o.isOpen,
        )
        .obligationId;
    await fill('شخص', 'S1');
    await fill('تعهد', tdAp);
    await fill('شناسه چک', 'CHK-D');
    await fill('مبلغ تومان', '15000000');
    await fill('صادرکننده چک', 'shop');
    await fill('بانک چک', 'melli');
    await fill('سری', '9');
    await fill('شماره', '2001');
    await fill('سررسید چک', '2026-12-31');
    await tapKey('e2h-check-issue');
    expect(h.repo.memoryStore.personPayableToman('S1'), BigInt.zero);
    expect(roleBal(h.repo, ZarAccountSystemRole.notesPayable), BigInt.from(15000000));
    expect(bankBal(h.repo, 'A'), BigInt.from(54950000));
    expect(h.repo.memoryStore.e2hCatalog.checks['CHK-D']!.dueDate, '2026-12-31');

    final home = ZarE2hProductionConsumers.home(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    final cashbox = ZarE2hProductionConsumers.cashbox(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
    );
    final person = ZarE2hProductionConsumers.person(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      personId: 'C1',
    );
    final simple = ZarE2hProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    final professional = const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      scope: ZarAccountingEffectScope.confirmed,
    );
    expect(home.structured['available'], isTrue);
    expect(cashbox.cashboxFa.contains('صندوق'), isTrue);
    expect(person.personFa.contains('طلب'), isTrue);
    expect(simple.structured['confirmedBankToman'], professional.structured['confirmedBankToman']);
    expect(simple.structured['recognizedArToman'], professional.structured['recognizedArToman']);
    expect(simple.reportsFa, professional.reportsFa);

    await tester.pumpWidget(
      MaterialApp(
        home: FinancialReportsHubScreen(
          store: h.repo.memoryStore,
          uiMode: ZarAccountingUiMode.simple,
          permissions: owner(),
          bankPosCheckReportsFa: simple.reportsFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('e2h-report-canonical')),
      300,
    );
    expect(find.textContaining('بانک تأییدشده'), findsWidgets);

    ZarAccountingFeatureFlags.bankPosCheckFinancialPostingEnabled = false;
    final disabled = ZarE2hProductionConsumers.home(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(disabled.homeFa, 'ناموجود');
    expect(disabled.structured['confirmedBankToman'], isNull);
  });
}
