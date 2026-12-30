import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_app/app_core.dart';
import 'package:flutter_app/application/accounting/zar_e2h_bank_pos_check_queries.dart';
import 'package:flutter_app/application/zar_legacy_presentation_bridge.dart';
import 'package:flutter_app/application/zar_phase_a2_store.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/data/zar_domain_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_industry_types.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/features/home/zar_home_widget_dashboard.dart';
import 'package:flutter_app/features/home/zar_home_widget_registry.dart';
import 'package:flutter_app/features/inventory/cashbox_screen.dart';
import 'package:flutter_app/features/reports/financial_reports_hub_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Independent H-R2a / H-R4a / H-R5a / H-R5b / H-R6a witnesses.
/// Oracle numbers are literals, not aliases of production output.
void main() {
  const ws = 'ws-e2h-res';
  const actor = 'owner-e2h-res';
  const cash = 'main';
  final d0 = DateTime.utc(2026, 12, 26, 10);
  final d1 = DateTime.utc(2026, 12, 27, 10);
  final d2 = DateTime.utc(2026, 12, 28, 10);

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
      String? path,
    })
  >
  boot({bool enqueueOutbox = false, String? path}) async {
    final db = path == null
        ? await ZarAccountingSqlite.openUnifiedMemory()
        : await ZarAccountingSqlite.openUnifiedFile(path);
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: ws,
      enqueueOutbox: enqueueOutbox,
    );
    repo.bootstrapLab(cashboxIds: const [cash], actorId: actor);
    return (
      db: db,
      repo: repo,
      writer: ZarCanonicalLiveWriter(repo),
      path: path,
    );
  }

  void seedOpening(ZarCanonicalLiveWriter writer) {
    writer.postContribution(
      cashboxId: cash,
      amountToman: BigInt.from(100000000),
      actorId: actor,
      effectiveAt: d0.subtract(const Duration(minutes: 2)),
      idempotencyKey: 'res-cash',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankAccountRegister,
      payload: {'bankAccountId': 'A', 'displayName': 'A'},
      actorId: actor,
      effectiveAt: d0.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'res-reg-a',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankAccountRegister,
      payload: {'bankAccountId': 'B', 'displayName': 'B'},
      actorId: actor,
      effectiveAt: d0.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'res-reg-b',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'A', 'amountToman': '50000000'},
      actorId: actor,
      effectiveAt: d0.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'res-open-a',
    );
    writer.postE2h(
      economicType: ZarSettlementEconomicType.bankOpening,
      payload: {'bankAccountId': 'B', 'amountToman': '20000000'},
      actorId: actor,
      effectiveAt: d0.subtract(const Duration(minutes: 1)),
      idempotencyKey: 'res-open-b',
    );
  }

  void ackOpenings(ZarAccountingSqlite db, ZarPersistentAccountingRepository repo) {
    db.rawDatabase.execute(
      "UPDATE zar_acct_events SET sync_status = 'acknowledged' WHERE economic_type IN ('contribution','bankAccountRegister','bankOpening')",
    );
    repo.rehydrateFromSqlite();
  }

  BigInt bankConfirmed(ZarPersistentAccountingRepository repo, String id) {
    final account = repo.memoryStore.findRole(ZarAccountSystemRole.bank(id));
    return repo.memoryStore.accountBalanceToman(
      account!.accountId,
      scope: ZarAccountingEffectScope.confirmed,
    );
  }

  BigInt bankOperational(ZarPersistentAccountingRepository repo, String id) {
    final account = repo.memoryStore.findRole(ZarAccountSystemRole.bank(id));
    return repo.memoryStore.accountBalanceToman(
      account!.accountId,
      scope: ZarAccountingEffectScope.operational,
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

  test('H-R2a pending outgoing reservations keep remaining headroom 10000000', () async {
    final dir = await Directory.systemTemp.createTemp('e2h-hr2a-');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = '${dir.path}${Platform.pathSeparator}acct.db';
    var h = await boot(enqueueOutbox: true, path: path);
    seedOpening(h.writer);
    ackOpenings(h.db, h.repo);
    expect(bankConfirmed(h.repo, 'A'), BigInt.from(50000000));

    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'OUT1',
        'sourceKind': 'bank',
        'sourceId': 'A',
        'destinationKind': 'cashbox',
        'destinationId': cash,
        'amountToman': '40000000',
        'sourceDebitEvidenceRef': 'src-out1',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'res-out1',
    );
    expect(bankConfirmed(h.repo, 'A'), BigInt.from(50000000));
    expect(bankOperational(h.repo, 'A'), BigInt.from(10000000));
    expect(
      ZarE2hPosting(h.repo.memoryStore).spendableBalance(
        h.repo.memoryStore.findRole(ZarAccountSystemRole.bank('A'))!.accountId,
        asOf: d0,
      ),
      BigInt.from(10000000),
    );

    final before = durable(h.db);
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferInitiate,
        payload: {
          'transferId': 'OUT2',
          'sourceKind': 'bank',
          'sourceId': 'A',
          'destinationKind': 'cashbox',
          'destinationId': cash,
          'amountToman': '40000000',
          'sourceDebitEvidenceRef': 'src-out2',
          'sourceDebitConfirmed': true,
        },
        actorId: actor,
        effectiveAt: d0,
        idempotencyKey: 'res-out2',
      ),
      throwsA(isA<FormatException>()),
    );
    expect(durable(h.db).toString(), before.toString());
    expect(
      ZarE2hPosting(h.repo.memoryStore).spendableBalance(
        h.repo.memoryStore.findRole(ZarAccountSystemRole.bank('A'))!.accountId,
        asOf: d0,
      ),
      BigInt.from(10000000),
    );

    h.db.close();
    h = await boot(enqueueOutbox: true, path: path);
    expect(
      ZarE2hPosting(h.repo.memoryStore).spendableBalance(
        h.repo.memoryStore.findRole(ZarAccountSystemRole.bank('A'))!.accountId,
        asOf: d0,
      ),
      BigInt.from(10000000),
    );
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferInitiate,
        payload: {
          'transferId': 'OUT2B',
          'sourceKind': 'bank',
          'sourceId': 'A',
          'destinationKind': 'cashbox',
          'destinationId': cash,
          'amountToman': '40000000',
          'sourceDebitEvidenceRef': 'src-out2b',
          'sourceDebitConfirmed': true,
        },
        actorId: actor,
        effectiveAt: d0,
      ),
      throwsA(isA<FormatException>()),
    );

    h.db.rawDatabase.execute(
      "UPDATE zar_acct_events SET sync_status = 'acknowledged' WHERE economic_type = 'bankTransferInitiate'",
    );
    h.repo.rehydrateFromSqlite();
    expect(bankConfirmed(h.repo, 'A'), BigInt.from(10000000));
    expect(
      ZarE2hPosting(h.repo.memoryStore).spendableBalance(
        h.repo.memoryStore.findRole(ZarAccountSystemRole.bank('A'))!.accountId,
        asOf: d0,
      ),
      BigInt.from(10000000),
    );
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferInitiate,
        payload: {
          'transferId': 'OUT2C',
          'sourceKind': 'bank',
          'sourceId': 'A',
          'destinationKind': 'cashbox',
          'destinationId': cash,
          'amountToman': '40000000',
          'sourceDebitEvidenceRef': 'src-out2c',
          'sourceDebitConfirmed': true,
        },
        actorId: actor,
        effectiveAt: d0,
      ),
      throwsA(isA<FormatException>()),
    );
    h.db.close();
  });

  test('H-R2a backdated debit cannot create a later negative bank balance', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'D2',
        'sourceKind': 'bank',
        'sourceId': 'A',
        'destinationKind': 'cashbox',
        'destinationId': cash,
        'amountToman': '40000000',
        'sourceDebitEvidenceRef': 'src-d2',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: d2,
    );
    final before = durable(h.db);
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferInitiate,
        payload: {
          'transferId': 'D1',
          'sourceKind': 'bank',
          'sourceId': 'A',
          'destinationKind': 'cashbox',
          'destinationId': cash,
          'amountToman': '30000000',
          'sourceDebitEvidenceRef': 'src-d1',
          'sourceDebitConfirmed': true,
        },
        actorId: actor,
        effectiveAt: d1,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(bankConfirmed(h.repo, 'A'), BigInt.from(10000000));
    expect(durable(h.db).toString(), before.toString());
    h.db.close();
  });

  test('H-R2a confirmation and POS/check chronology before origin is rejected', () async {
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
      effectiveAt: d1,
    );
    final initId = h.repo.memoryStore.e2hCatalog.transfers['TA']!.initiationEventId;
    final before = durable(h.db);
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferConfirm,
        payload: {
          'transferId': 'TA',
          'originalEventId': initId,
          'destinationKind': 'bank',
          'destinationId': 'A',
          'amountToman': '10000000',
          'evidenceRef': 'stmt',
        },
        actorId: actor,
        effectiveAt: d0,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(durable(h.db).toString(), before.toString());

    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'res-ar',
    );
    final ar = h.repo.memoryStore.obligations.values
        .firstWhere((o) => o.personId == 'C1' && o.isOpen)
        .obligationId;
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.posCapture,
      payload: {
        'captureId': 'POS1',
        'personId': 'C1',
        'obligationId': ar,
        'bankAccountId': 'A',
        'grossToman': '5000000',
        'feeToman': '0',
        'netToman': '5000000',
      },
      actorId: actor,
      effectiveAt: d1,
    );
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.posSettlement,
        payload: {
          'captureId': 'POS1',
          'bankAccountId': 'A',
          'evidenceRef': 'pos',
        },
        actorId: actor,
        effectiveAt: d0,
      ),
      throwsA(isA<FormatException>()),
    );

    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(15000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'res-ar2',
    );
    final ar2 = h.repo.memoryStore.obligations.values
        .firstWhere(
          (o) => o.personId == 'C1' && o.isOpen && o.remainingQuantity == '15000000',
        )
        .obligationId;
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.checkReceive,
      payload: {
        'checkId': 'CHK1',
        'personId': 'C1',
        'obligationId': ar2,
        'bankAccountId': 'A',
        'amountToman': '15000000',
        'issuerId': 'c1',
        'drawerBank': 'melli',
        'series': '1',
        'number': '1',
      },
      actorId: actor,
      effectiveAt: d1,
    );
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkCollect,
        payload: {
          'checkId': 'CHK1',
          'bankAccountId': 'A',
          'evidenceRef': 'clr',
        },
        actorId: actor,
        effectiveAt: d0,
      ),
      throwsA(isA<FormatException>()),
    );
    h.db.close();
  });

  test('H-R4a statement cutoff ignores later book items and rejects false match', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'IN',
        'sourceKind': 'cashbox',
        'sourceId': cash,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'sourceDebitEvidenceRef': 'src-in',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: d1,
    );
    final initId = h.repo.memoryStore.e2hCatalog.transfers['IN']!.initiationEventId;
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferConfirm,
      payload: {
        'transferId': 'IN',
        'originalEventId': initId,
        'destinationKind': 'bank',
        'destinationId': 'A',
        'amountToman': '10000000',
        'evidenceRef': 'stmt-in',
      },
      actorId: actor,
      effectiveAt: d2,
    );
    expect(bankConfirmed(h.repo, 'A'), BigInt.from(60000000));

    ZarE2hConsumerSnapshot recon({
      DateTime? asOf,
      required ZarE2hReconEvidence statement,
      ZarUserPermissionSnapshot? permissions,
    }) => const ZarE2hBankPosCheckQueries().project(
      accountingRepo: h.repo,
      permissions: permissions ?? owner(),
      workspaceId: ws,
      actorId: actor,
      bankAccountId: 'A',
      asOf: asOf,
      statement: statement,
    );

    final d1Match = recon(
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: d1,
        items: const [],
        signedItems: [
          ZarE2hReconSignedItem(
            amountToman: BigInt.from(50000000),
            direction: 'debit',
          ),
        ],
      ),
    );
    expect((d1Match.structured['recon'] as Map)['status'], 'matched');
    expect((d1Match.structured['recon'] as Map)['bookToman'], '50000000');

    final d1False = recon(
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(60000000),
        asOf: d1,
        items: const [],
        signedItems: [
          ZarE2hReconSignedItem(
            amountToman: BigInt.from(50000000),
            direction: 'debit',
          ),
          ZarE2hReconSignedItem(
            amountToman: BigInt.from(10000000),
            direction: 'debit',
          ),
        ],
      ),
    );
    expect((d1False.structured['recon'] as Map)['status'], isNot('matched'));

    final incompatible = recon(
      asOf: d2,
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: d1,
        items: const [],
        signedItems: [
          ZarE2hReconSignedItem(
            amountToman: BigInt.from(50000000),
            direction: 'debit',
          ),
        ],
      ),
    );
    expect((incompatible.structured['recon'] as Map)['status'], isNot('matched'));

    final hidden = recon(
      permissions: restricted(),
      statement: ZarE2hReconEvidence(
        bankAccountId: 'A',
        statementToman: BigInt.from(50000000),
        asOf: d1,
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
    expect((hidden.structured['recon'] as Map)['bookToman'], isNull);
    h.db.close();
  });

  test('H-R5a wrong-parent bank child cannot confirm or settle', () async {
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
      effectiveAt: d0,
    );
    final current = h.repo.memoryStore.accounts['acct-bank-A']!;
    h.repo.memoryStore.accounts['acct-bank-A'] = ZarAccount(
      accountId: current.accountId,
      workspaceId: current.workspaceId,
      code: current.code,
      name: current.name,
      accountType: current.accountType,
      normalBalance: current.normalBalance,
      parentAccountId: 'acct-1000',
      controlAccount: current.controlAccount,
      systemRole: current.systemRole,
      postingAllowed: current.postingAllowed,
      active: current.active,
    );
    final before = durable(h.db);
    final initId = h.repo.memoryStore.e2hCatalog.transfers['TA']!.initiationEventId;
    expect(
      () => h.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferConfirm,
        payload: {
          'transferId': 'TA',
          'originalEventId': initId,
          'destinationKind': 'bank',
          'destinationId': 'A',
          'amountToman': '10000000',
          'evidenceRef': 'stmt',
        },
        actorId: actor,
        effectiveAt: d1,
      ),
      throwsA(isA<FormatException>()),
    );
    expect(durable(h.db).toString(), before.toString());
    expect(
      () => h.writer.postContribution(
        cashboxId: cash,
        amountToman: BigInt.from(1000),
        actorId: actor,
        effectiveAt: d1,
        idempotencyKey: 'res-unaffected',
      ),
      returnsNormally,
    );
    h.db.close();
  });

  test('H-R5b same-aggregate collection corruption freezes hydrate and restore', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'res-ca',
    );
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(15000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'res-cb',
    );
    final arA = h.repo.memoryStore.obligations.values
        .firstWhere((o) => o.remainingQuantity == '20000000')
        .obligationId;
    final arB = h.repo.memoryStore.obligations.values
        .firstWhere((o) => o.remainingQuantity == '15000000')
        .obligationId;
    for (final row in [
      ('CA', arA, '20000000', 'a'),
      ('CB', arB, '15000000', 'b'),
    ]) {
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkReceive,
        payload: {
          'checkId': row.$1,
          'personId': 'C1',
          'obligationId': row.$2,
          'bankAccountId': 'A',
          'amountToman': row.$3,
          'issuerId': 'c1',
          'drawerBank': 'melli',
          'series': '1',
          'number': row.$4,
        },
        actorId: actor,
        effectiveAt: d0,
      );
      h.writer.postE2h(
        economicType: ZarSettlementEconomicType.checkCollect,
        payload: {
          'checkId': row.$1,
          'bankAccountId': 'A',
          'evidenceRef': 'clr-${row.$1}',
        },
        actorId: actor,
        effectiveAt: d1,
      );
    }
    expect(bankConfirmed(h.repo, 'A'), BigInt.from(85000000));
    final before = durable(h.db);
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '19000000' WHERE account_id = 'acct-bank-A' AND debit_toman = '20000000'",
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '16000000' WHERE account_id = 'acct-bank-A' AND debit_toman = '15000000'",
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '19000000' WHERE account_id = 'acct-1510' AND credit_toman = '20000000'",
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '16000000' WHERE account_id = 'acct-1510' AND credit_toman = '15000000'",
    );
    expect(() => h.repo.rehydrateFromSqlite(), throwsA(anything));
    expect(
      ((before['journals'] as List).length),
      ((h.db.exportBackup(ws)['journals'] as Map)['rows'] as List).length,
    );

    final corrupted = h.db.exportBackup(ws);
    final db2 = await ZarAccountingSqlite.openUnifiedMemory();
    expect(
      () => db2.restoreBackup(corrupted, targetWorkspaceId: ws),
      throwsA(anything),
    );
    db2.close();
    h.db.close();
  });

  test('H-R5b same-aggregate POS and transfer closing corruption freezes', () async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'res-pos-a',
    );
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(15000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'res-pos-b',
    );
    final arA = h.repo.memoryStore.obligations.values
        .firstWhere((o) => o.remainingQuantity == '20000000')
        .obligationId;
    final arB = h.repo.memoryStore.obligations.values
        .firstWhere((o) => o.remainingQuantity == '15000000')
        .obligationId;
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.posCapture,
      payload: {
        'captureId': 'PA',
        'personId': 'C1',
        'obligationId': arA,
        'bankAccountId': 'A',
        'grossToman': '20000000',
        'feeToman': '0',
        'netToman': '20000000',
      },
      actorId: actor,
      effectiveAt: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.posCapture,
      payload: {
        'captureId': 'PB',
        'personId': 'C1',
        'obligationId': arB,
        'bankAccountId': 'A',
        'grossToman': '15000000',
        'feeToman': '0',
        'netToman': '15000000',
      },
      actorId: actor,
      effectiveAt: d0,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.posSettlement,
      payload: {'captureId': 'PA', 'bankAccountId': 'A', 'evidenceRef': 'sa'},
      actorId: actor,
      effectiveAt: d1,
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.posSettlement,
      payload: {'captureId': 'PB', 'bankAccountId': 'A', 'evidenceRef': 'sb'},
      actorId: actor,
      effectiveAt: d1,
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '19000000' WHERE account_id = 'acct-bank-A' AND debit_toman = '20000000'",
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '16000000' WHERE account_id = 'acct-bank-A' AND debit_toman = '15000000'",
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '19000000' WHERE account_id = 'acct-1260' AND credit_toman = '20000000'",
    );
    h.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '16000000' WHERE account_id = 'acct-1260' AND credit_toman = '15000000'",
    );
    expect(() => h.repo.rehydrateFromSqlite(), throwsA(anything));
    h.db.close();

    final x = await boot();
    seedOpening(x.writer);
    for (final row in [('XA', '10000000'), ('XB', '5000000')]) {
      x.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferInitiate,
        payload: {
          'transferId': row.$1,
          'sourceKind': 'cashbox',
          'sourceId': cash,
          'destinationKind': 'bank',
          'destinationId': 'A',
          'amountToman': row.$2,
          'sourceDebitEvidenceRef': 'src-${row.$1}',
          'sourceDebitConfirmed': true,
        },
        actorId: actor,
        effectiveAt: d0,
      );
      final initId =
          x.repo.memoryStore.e2hCatalog.transfers[row.$1]!.initiationEventId;
      x.writer.postE2h(
        economicType: ZarSettlementEconomicType.bankTransferConfirm,
        payload: {
          'transferId': row.$1,
          'originalEventId': initId,
          'destinationKind': 'bank',
          'destinationId': 'A',
          'amountToman': row.$2,
          'evidenceRef': 'stmt-${row.$1}',
        },
        actorId: actor,
        effectiveAt: d1,
      );
    }
    x.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '9000000' WHERE account_id = 'acct-bank-A' AND debit_toman = '10000000'",
    );
    x.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET debit_toman = '6000000' WHERE account_id = 'acct-bank-A' AND debit_toman = '5000000'",
    );
    x.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '9000000' WHERE account_id = 'acct-1250' AND credit_toman = '10000000'",
    );
    x.db.rawDatabase.execute(
      "UPDATE zar_acct_journal_lines SET credit_toman = '6000000' WHERE account_id = 'acct-1250' AND credit_toman = '5000000'",
    );
    expect(() => x.repo.rehydrateFromSqlite(), throwsA(anything));
    x.db.close();
  });

  testWidgets('H-R6a Home Cashbox Person Reports Simple/Professional independent oracles', (
    tester,
  ) async {
    final h = await boot();
    seedOpening(h.writer);
    h.writer.postOpeningReceivable(
      personId: 'C1',
      amountToman: BigInt.from(20000000),
      actorId: actor,
      effectiveAt: d0,
      idempotencyKey: 'res-ui-ar',
    );
    h.writer.postE2h(
      economicType: ZarSettlementEconomicType.bankTransferInitiate,
      payload: {
        'transferId': 'PEND',
        'sourceKind': 'bank',
        'sourceId': 'A',
        'destinationKind': 'cashbox',
        'destinationId': cash,
        'amountToman': '40000000',
        'sourceDebitEvidenceRef': 'src-pend',
        'sourceDebitConfirmed': true,
      },
      actorId: actor,
      effectiveAt: d1,
    );
    // Default boot acknowledges immediately, so both scopes show 10000000 on A.
    expect(bankConfirmed(h.repo, 'A'), BigInt.from(10000000));
    expect(bankOperational(h.repo, 'A'), BigInt.from(10000000));

    const expectedHomeConfirmedBank = '30000000';
    const expectedCash = '100000000';
    const expectedPersonAr = '20000000';

    final home = ZarE2hProductionConsumers.home(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      cashboxId: cash,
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
      scope: ZarAccountingEffectScope.operational,
    );
    final professional = ZarE2hProductionConsumers.reports(
      accountingRepo: h.repo,
      permissions: owner(),
      workspaceId: ws,
      actorId: actor,
      scope: ZarAccountingEffectScope.confirmed,
    );
    expect(home.structured['cashToman'], expectedCash);
    expect(home.structured['confirmedBankToman'], expectedHomeConfirmedBank);
    expect(home.homeFa.contains(expectedHomeConfirmedBank), isTrue);
    expect(cashbox.cashboxFa.contains(expectedCash), isTrue);
    expect(person.structured['recognizedArToman'], expectedPersonAr);
    expect(person.personFa.contains(expectedPersonAr), isTrue);
    expect(simple.structured['operationalBankToman'], expectedHomeConfirmedBank);
    expect(professional.structured['confirmedBankToman'], expectedHomeConfirmedBank);
    expect(simple.reportsFa.contains(expectedHomeConfirmedBank), isTrue);
    expect(professional.reportsFa.contains(expectedHomeConfirmedBank), isTrue);

    final hiddenHome = ZarE2hProductionConsumers.home(
      accountingRepo: h.repo,
      permissions: restricted(),
      workspaceId: ws,
      actorId: actor,
    );
    expect(hiddenHome.homeFa.contains('مخفی'), isTrue);
    expect(hiddenHome.homeFa.contains(expectedHomeConfirmedBank), isFalse);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ZarHomeWidgetDashboard(
              layout: ZarHomeWidgetRegistry.defaultLayoutFor(
                activities: {ZarBusinessActivity.manufacturedGold},
                permissions: owner(),
              ),
              values: ZarHomeWidgetValues(
                cashToman: BigInt.from(100000000),
                bankPosCheckFa: home.homeFa,
              ),
              permissions: owner(),
              activities: {ZarBusinessActivity.manufacturedGold},
              formatToman: (v) => v.toString(),
              onSaveLayout: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining(expectedHomeConfirmedBank), findsWidgets);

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
          bankPosCheckFa: (_) => cashbox.cashboxFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cashbox-bank-pos-check')), findsOneWidget);
    expect(find.textContaining(expectedCash), findsWidgets);

    await tester.pumpWidget(
      MaterialApp(
        home: PersonDetailScreen(
          person: AppPerson(id: 'C1', name: 'C1'),
          records: const [],
          personName: (id) => 'C1',
          onTapRecord: (_) {},
          onEditPerson: (_) {},
          onArchivePerson: (_) {},
          bankPosCheckFa: person.personFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('person-bank-pos-check')), findsOneWidget);
    expect(find.textContaining(expectedPersonAr), findsWidgets);

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('hub-simple'),
        home: FinancialReportsHubScreen(
          store: h.repo.memoryStore,
          uiMode: ZarAccountingUiMode.simple,
          permissions: owner(),
          bankPosCheckReportsFa: simple.reportsFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('حالت نمایش: ساده'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('e2h-report-canonical')),
      300,
    );
    expect(find.textContaining(expectedHomeConfirmedBank), findsWidgets);

    ZarAccountingFeatureFlags.professionalUiSurfacesEnabled = true;
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('hub-professional'),
        home: FinancialReportsHubScreen(
          store: h.repo.memoryStore,
          uiMode: ZarAccountingUiMode.professional,
          permissions: owner(),
          bankPosCheckReportsFa: professional.reportsFa,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('حالت نمایش: حرفه‌ای'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('e2h-report-canonical')),
      300,
    );
    expect(find.textContaining(expectedHomeConfirmedBank), findsWidgets);
    h.db.close();
  });
}
