import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_melted_lot_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e1_c5_parity_support.dart';

String e2c1MeltedLotsCanonical(ZarAccountingSqlite db, String workspaceId) {
  final rows = db.rawDatabase.select(
    '''SELECT workspace_id, lot_id, payload_json, created_at, actor_id
       FROM zar_acct_melted_lots
       WHERE workspace_id = ?
       ORDER BY lot_id ASC''',
    [workspaceId],
  );
  return jsonEncode([
    for (final r in rows)
      {
        'workspace_id': r['workspace_id'],
        'lot_id': r['lot_id'],
        'payload_json': r['payload_json'],
        'created_at': r['created_at'],
        'actor_id': r['actor_id'],
      },
  ]);
}

String e2c1MeltedAssaysCanonical(ZarAccountingSqlite db, String workspaceId) {
  final rows = db.rawDatabase.select(
    '''SELECT workspace_id, assay_id, lot_id, payload_json,
              recorded_at, actor_id, content_fingerprint
       FROM zar_acct_melted_assays
       WHERE workspace_id = ?
       ORDER BY lot_id ASC, recorded_at ASC, assay_id ASC''',
    [workspaceId],
  );
  return jsonEncode([
    for (final r in rows)
      {
        'workspace_id': r['workspace_id'],
        'assay_id': r['assay_id'],
        'lot_id': r['lot_id'],
        'payload_json': r['payload_json'],
        'recorded_at': r['recorded_at'],
        'actor_id': r['actor_id'],
        'content_fingerprint': r['content_fingerprint'],
      },
  ]);
}

/// All-workspace raw melted lot dump (detects padded/orphan workspace rekeys).
String e2c1AllMeltedLotsRaw(ZarAccountingSqlite db) {
  final rows = db.rawDatabase.select(
    '''SELECT workspace_id, lot_id, payload_json, created_at, actor_id
       FROM zar_acct_melted_lots
       ORDER BY workspace_id ASC, lot_id ASC''',
  );
  return jsonEncode([
    for (final r in rows)
      {
        'workspace_id': r['workspace_id'],
        'lot_id': r['lot_id'],
        'payload_json': r['payload_json'],
        'created_at': r['created_at'],
        'actor_id': r['actor_id'],
      },
  ]);
}

/// All-workspace raw melted assay dump (detects orphaned assay rows).
String e2c1AllMeltedAssaysRaw(ZarAccountingSqlite db) {
  final rows = db.rawDatabase.select(
    '''SELECT workspace_id, assay_id, lot_id, payload_json,
              recorded_at, actor_id, content_fingerprint
       FROM zar_acct_melted_assays
       ORDER BY workspace_id ASC, lot_id ASC, recorded_at ASC, assay_id ASC''',
  );
  return jsonEncode([
    for (final r in rows)
      {
        'workspace_id': r['workspace_id'],
        'assay_id': r['assay_id'],
        'lot_id': r['lot_id'],
        'payload_json': r['payload_json'],
        'recorded_at': r['recorded_at'],
        'actor_id': r['actor_id'],
        'content_fingerprint': r['content_fingerprint'],
      },
  ]);
}

Map<String, Object?> e2c1FinancialFreeze(
  ZarAccountingSqlite db,
  ZarPersistentAccountingRepository repo,
) {
  final backup = db.exportBackup('ws-a');
  return {
    'durable': e1c5DurableCanonical(db, 'ws-a'),
    'events': repo.memoryStore.events.length,
    'journals': repo.memoryStore.journals.length,
    'movements': repo.memoryStore.movements.length,
    'obligations': repo.memoryStore.obligations.length,
    'costLayers': repo.memoryStore.costLayers.length,
    'accounts': backup['accounts'],
    'periods': backup['periods'],
    'policies': backup['policies'],
    'outbox': (backup['ops'] as Map?)?['syncOutbox'],
    'eventIds': [
      for (final e in repo.memoryStore.events.values) e.eventId,
    ]..sort(),
    'obligationIds': [
      for (final o in repo.memoryStore.obligations.values) o.obligationId,
    ]..sort(),
  };
}

void main() {
  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });

  tearDown(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingSqlite.resetMeltedAssayClockForTest();
  });

  void configureMeltedIndustry(ZarAccountingSqlite db, {String ws = 'ws-a'}) {
    // I1: new C1 writes require authoritative melted-eligible industry config.
    db.saveIndustryConfig(
      ws,
      ZarWorkspaceCapabilities.meltedGoldOnly(fineness: '750').toMap(),
    );
  }

  ZarUserPermissionSnapshot owner({
    String userId = 'owner-1',
    String workspaceId = 'ws-a',
  }) =>
      ZarUserPermissionSnapshot.localOwner(
        userId: userId,
        workspaceId: workspaceId,
      );

  ZarMeltedLotRecord lot({
    String workspaceId = 'ws-a',
    String lotId = 'lotA',
    String economic = 'gold:750',
    String grams = '100.000',
    String declared = '750',
    ZarOwnershipKind ownership = ZarOwnershipKind.owned,
    String cashboxId = 'main',
    String actorId = 'owner-1',
    bool assayMismatchNoted = false,
    String? originalLotId,
  }) =>
      ZarMeltedLotRecord(
        workspaceId: workspaceId,
        lotId: lotId,
        economicAssetKey: economic,
        observationalAlloyGrams: grams,
        declaredFineness: declared,
        ownership: ownership,
        cashboxId: cashboxId,
        actorId: actorId,
        createdAt: DateTime.utc(2026, 12, 18, 10),
        assayMismatchNoted: assayMismatchNoted,
        originalLotId: originalLotId,
      );

  group('C1-F07/F08 canonical fineness', () {
    test('accepted and rejected economic keys', () {
      expect(
        ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey('gold:740').key,
        'gold:740',
      );
      expect(
        ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey('gold:075').key,
        'gold:075',
      );
      expect(
        ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey('gold:001').key,
        'gold:001',
      );
      expect(
        ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey('gold:1000').key,
        'gold:1000',
      );
      expect(
        () => ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey('gold:0740'),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey('gold:75'),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey('gold:000'),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey('gold:1001'),
        throwsFormatException,
      );
      expect(
        () =>
            ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey('gold:unknown'),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey(
          'mgold:piece:pA',
        ),
        throwsFormatException,
      );
      expect(ZarAssetIdentity.parse('gold:740').key, 'gold:740');
    });
  });

  group('C1 durable lot + assay fixtures', () {
    Future<
        ({
          ZarAccountingSqlite db,
          ZarPersistentAccountingRepository repo,
          ZarMeltedLotRepository lots,
          Map<String, Object?> financialBefore,
        })> populatedHarness({bool withManufactured = false}) async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-a',
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const ['main', 'safe'], actorId: 'owner-1');
      configureMeltedIndustry(db);
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = owner();
      final buy = cmds.postPurchaseAgreement(
        permissions: perms,
        workspaceId: 'ws-a',
        personId: 'sup-1',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '100',
        amountToman: BigInt.from(1000000000),
        actorId: 'owner-1',
        effectiveAt: DateTime.utc(2026, 12, 1),
        tradeId: 't-melt-base',
        idempotencyKey: 'ik-melt-agree',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      final obl = buy.value!.obligationsCreated.firstWhere(
        (o) => o.assetIdentity.key == 'gold:750',
      );
      final dlv = cmds.postDelivery(
        permissions: perms,
        workspaceId: 'ws-a',
        obligationId: obl.obligationId,
        quantity: '100',
        cashboxId: 'main',
        actorId: 'owner-1',
        effectiveAt: DateTime.utc(2026, 12, 1, 1),
        idempotencyKey: 'ik-melt-dlv',
      );
      expect(dlv.allowed, isTrue, reason: dlv.denialFa);

      if (withManufactured) {
        ZarAccountingFeatureFlags.enableManufacturedPurchaseForIsolatedTests();
        final piece = ZarManufacturedPieceRecord(
          workspaceId: 'ws-a',
          identity: ZarAssetIdentity.manufacturedPiece('pMix'),
          pieceCount: 1,
          grossGrams: '5.000',
          nonMetalGrams: '1.000',
          netAlloyGrams: '4.000',
          fineness: '750',
          pureMetalGrams: '3.000',
          ownership: ZarOwnershipKind.owned,
          cashboxId: 'main',
          sealedAt: DateTime.utc(2026, 12, 1),
        );
        db.insertAuthorizedManufacturedCatalogRow(
          record: piece,
          actorId: 'owner-1',
          trustedPermissions: perms,
          boundWorkspaceId: 'ws-a',
        );
        final snap = zarBuildManufacturedPricingSnapshot(
          workspaceId: 'ws-a',
          snapshotId: 'snap-mix',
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
          actorId: 'owner-1',
          capturedAt: DateTime.utc(2026, 12, 1, 2),
        );
        db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: snap,
          actorId: 'owner-1',
          trustedPermissions: perms,
          boundWorkspaceId: 'ws-a',
        );
        final live = ZarCanonicalLiveWriter(repo);
        live.postTradeAgreement(
          personId: 'sup-1',
          side: 'buy',
          asset: piece.identity,
          quantity: piece.netAlloyGrams,
          amountToman: BigInt.from(12800000),
          actorId: 'owner-1',
          effectiveAt: DateTime.utc(2026, 12, 1, 3),
          tradeId: 't-mgold-mix',
          idempotencyKey: 'ik-mgold-agree',
          pricingSnapshotId: 'snap-mix',
          catalogPiece: piece.toMap(),
          pricingSnapshot: snap.toMap(),
        );
        final mObl = repo.memoryStore.obligations.values.firstWhere(
          (o) => o.assetIdentity.key == 'mgold:piece:pMix',
        );
        live.postDelivery(
          obligationId: mObl.obligationId,
          quantity: piece.netAlloyGrams,
          cashboxId: 'main',
          actorId: 'owner-1',
          effectiveAt: DateTime.utc(2026, 12, 1, 4),
          idempotencyKey: 'ik-mgold-dlv',
        );
      }

      final financialBefore = e2c1FinancialFreeze(db, repo);
      final lots = ZarMeltedLotRepository(db, workspaceId: 'ws-a');
      return (
        db: db,
        repo: repo,
        lots: lots,
        financialBefore: financialBefore,
      );
    }

    void expectFinancialUnchanged(
      ZarAccountingSqlite db,
      ZarPersistentAccountingRepository repo,
      Map<String, Object?> before,
    ) {
      final after = e2c1FinancialFreeze(db, repo);
      expect(after['durable'], before['durable']);
      expect(after['events'], before['events']);
      expect(after['journals'], before['journals']);
      expect(after['movements'], before['movements']);
      expect(after['obligations'], before['obligations']);
      expect(after['costLayers'], before['costLayers']);
      expect(after['accounts'], before['accounts']);
      expect(after['periods'], before['periods']);
      expect(after['policies'], before['policies']);
      expect(after['outbox'], before['outbox']);
      expect(after['eventIds'], before['eventIds']);
      expect(after['obligationIds'], before['obligationIds']);
    }

    test('C1-F01/F02/F03/F04/F05/F06 lot + assay lifecycle', () async {
      final h = await populatedHarness();
      final perms = owner();
      final lots = h.lots;

      final created = lots.createLot(
        record: lot(),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(created.lotId, 'lotA');
      expect(created.economicAssetKey, 'gold:750');
      expect(created.observationalAlloyGrams, '100.000');

      lots.createLot(
        record: lot(lotId: 'lotB', grams: '40.000'),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(
        lots.listLots(actorId: 'owner-1', trustedPermissions: perms).length,
        2,
      );
      expectFinancialUnchanged(h.db, h.repo, h.financialBefore);
      expect(h.repo.memoryStore.costLayers.length, 1);

      final pending = lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-1',
          lotId: 'lotA',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.pending,
          actorId: 'owner-1',
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(pending.status, ZarMeltedAssayStatus.pending);
      expect(pending.contentFingerprint, isNotEmpty);

      final confirmed = lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-2',
          lotId: 'lotA',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.confirmed,
          actorId: 'owner-1',
          assayedFineness: '740',
          assayAt: DateTime.utc(2026, 12, 18, 12),
          assayCode: 'ENG-1',
          assayLab: 'lab-x',
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(confirmed.assayedFineness, '740');
      final afterConfirm = lots.readLot(
        lotId: 'lotA',
        actorId: 'owner-1',
        trustedPermissions: perms,
      )!;
      expect(afterConfirm.declaredFineness, '750');
      expect(afterConfirm.economicAssetKey, 'gold:750');
      expect(afterConfirm.assayMismatchNoted, isTrue);

      lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-b1',
          lotId: 'lotB',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.pending,
          actorId: 'owner-1',
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-b2',
          lotId: 'lotB',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.rejected,
          actorId: 'owner-1',
          assayAt: DateTime.utc(2026, 12, 18, 14),
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );

      lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-3',
          lotId: 'lotA',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.confirmed,
          actorId: 'owner-1',
          assayedFineness: '745',
          assayAt: DateTime.utc(2026, 12, 18, 15),
          supersedesAssayId: 'as-2',
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      final hist = lots.assayHistory(
        lotId: 'lotA',
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(hist.length, 3);
      expect(
        hist.where((a) => a.assayId == 'as-2').single.status,
        ZarMeltedAssayStatus.confirmed,
      );
      final current = ZarMeltedLotContract.currentAssay(hist)!;
      expect(current.assayId, 'as-3');
      expect(current.assayedFineness, '745');

      expectFinancialUnchanged(h.db, h.repo, h.financialBefore);
      h.db.close();
    });

    test('C1-R1/I1 eligibility / cashbox / forged flag / lineage / missing config',
        () async {
      final h = await populatedHarness();
      final perms = owner();
      final beforeLots = e2c1MeltedLotsCanonical(h.db, 'ws-a');
      final beforeFin = h.financialBefore;

      expect(
        () => h.lots.createLot(
          record: lot(cashboxId: 'no-such-box'),
          actorId: 'owner-1',
          trustedPermissions: perms,
        ),
        throwsFormatException,
      );
      expect(
        () => h.lots.createLot(
          record: lot(assayMismatchNoted: true),
          actorId: 'owner-1',
          trustedPermissions: perms,
        ),
        throwsFormatException,
      );
      expect(
        () => lot(originalLotId: 'parentX'),
        throwsFormatException,
      );

      // I1: missing industry config → fail closed for new C1 writes.
      h.db.rawDatabase.execute(
        'DELETE FROM zar_acct_industry_config WHERE workspace_id = ?',
        ['ws-a'],
      );
      expect(
        () => h.lots.createLot(
          record: lot(lotId: 'lotNoCfg'),
          actorId: 'owner-1',
          trustedPermissions: perms,
        ),
        throwsFormatException,
      );
      expect(e2c1MeltedLotsCanonical(h.db, 'ws-a'), beforeLots);

      // Configured industry without melted activity → reject.
      h.db.saveIndustryConfig(
        'ws-a',
        ZarWorkspaceCapabilities.currencyUsdOnly().toMap(),
      );
      expect(
        () => h.lots.createLot(
          record: lot(lotId: 'lotDenied'),
          actorId: 'owner-1',
          trustedPermissions: perms,
        ),
        throwsFormatException,
      );

      // Melted activity but gold:740 not in tradingAssets → reject.
      h.db.saveIndustryConfig(
        'ws-a',
        ZarWorkspaceCapabilities.meltedGoldOnly(fineness: '750').toMap(),
      );
      expect(
        () => h.lots.createLot(
          record: lot(
            lotId: 'lot740x',
            economic: 'gold:740',
            declared: '740',
          ),
          actorId: 'owner-1',
          trustedPermissions: perms,
        ),
        throwsFormatException,
      );

      // Eligible melted config accepts gold:750.
      h.lots.createLot(
        record: lot(lotId: 'lotOk'),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );

      expect(e2c1MeltedLotsCanonical(h.db, 'ws-a'), isNot(beforeLots));
      expectFinancialUnchanged(h.db, h.repo, beforeFin);
      h.db.close();
    });

    test('C1-F09/F10/F15/R2 auth, fingerprint replay, reject unchanged',
        () async {
      final h = await populatedHarness();
      final perms = owner();
      final denied = ZarUserPermissionSnapshot.denied('nobody');
      final foreign = owner(workspaceId: 'ws-b');
      final beforeLots = e2c1MeltedLotsCanonical(h.db, 'ws-a');
      final beforeFin = h.financialBefore;

      expect(
        () => h.lots.createLot(
          record: lot(),
          actorId: 'nobody',
          trustedPermissions: denied,
        ),
        throwsFormatException,
      );
      expect(
        () => h.lots.createLot(
          record: lot(workspaceId: 'ws-b'),
          actorId: 'owner-1',
          trustedPermissions: foreign,
        ),
        throwsFormatException,
      );
      expect(
        () => h.lots.createLot(
          record: lot(economic: 'mgold:piece:pA', declared: '750'),
          actorId: 'owner-1',
          trustedPermissions: perms,
        ),
        throwsA(anything),
      );
      expect(e2c1MeltedLotsCanonical(h.db, 'ws-a'), beforeLots);
      expectFinancialUnchanged(h.db, h.repo, beforeFin);

      h.lots.createLot(
        record: lot(),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(
        () => h.lots.createLot(
          record: lot(),
          actorId: 'owner-1',
          trustedPermissions: perms,
        ),
        throwsFormatException,
      );

      final a1 = h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-retry',
          lotId: 'lotA',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.pending,
          actorId: 'owner-1',
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      final a2 = h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-retry',
          lotId: 'lotA',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.pending,
          actorId: 'owner-1',
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(a2.assayId, a1.assayId);
      expect(a2.contentFingerprint, a1.contentFingerprint);
      expect(
        h.lots
            .assayHistory(
              lotId: 'lotA',
              actorId: 'owner-1',
              trustedPermissions: perms,
            )
            .length,
        1,
      );
      // Same assayId, changed logical payload → reject (even if caller forges fp).
      expect(
        () => h.lots.appendAssay(
          record: ZarMeltedAssayRecord(
            workspaceId: 'ws-a',
            assayId: 'as-retry',
            lotId: 'lotA',
            declaredFinenessContext: '750',
            status: ZarMeltedAssayStatus.confirmed,
            actorId: 'owner-1',
            assayedFineness: '740',
            assayAt: DateTime.utc(2026, 12, 18, 12),
            contentFingerprint: a1.contentFingerprint,
          ),
          actorId: 'owner-1',
          trustedPermissions: perms,
        ),
        throwsFormatException,
      );
      expect(
        h.lots
            .assayHistory(
              lotId: 'lotA',
              actorId: 'owner-1',
              trustedPermissions: perms,
            )
            .length,
        1,
      );
      expectFinancialUnchanged(h.db, h.repo, beforeFin);
      h.db.close();
    });

    test('C1-R3 lifecycle: no parallel pending, no re-supersede, order by recordedAt',
        () async {
      final h = await populatedHarness();
      final perms = owner();
      h.lots.createLot(
        record: lot(),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'p1',
          lotId: 'lotA',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.pending,
          actorId: 'owner-1',
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(
        () => h.lots.appendAssay(
          record: ZarMeltedAssayRecord(
            workspaceId: 'ws-a',
            assayId: 'p2',
            lotId: 'lotA',
            declaredFinenessContext: '750',
            status: ZarMeltedAssayStatus.pending,
            actorId: 'owner-1',
          ),
          actorId: 'owner-1',
          trustedPermissions: perms,
        ),
        throwsFormatException,
      );
      h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'c1',
          lotId: 'lotA',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.confirmed,
          actorId: 'owner-1',
          assayedFineness: '740',
          assayAt: DateTime.utc(2020, 1, 1), // backdated observation
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'c2',
          lotId: 'lotA',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.confirmed,
          actorId: 'owner-1',
          assayedFineness: '745',
          assayAt: DateTime.utc(2019, 1, 1), // older observation, newer append
          supersedesAssayId: 'c1',
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      final hist = h.lots.assayHistory(
        lotId: 'lotA',
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(ZarMeltedLotContract.currentAssay(hist)!.assayId, 'c2');
      // Re-supersede already-superseded c1 → reject.
      expect(
        () => h.lots.appendAssay(
          record: ZarMeltedAssayRecord(
            workspaceId: 'ws-a',
            assayId: 'c3',
            lotId: 'lotA',
            declaredFinenessContext: '750',
            status: ZarMeltedAssayStatus.confirmed,
            actorId: 'owner-1',
            assayedFineness: '746',
            assayAt: DateTime.utc(2026, 1, 1),
            supersedesAssayId: 'c1',
          ),
          actorId: 'owner-1',
          trustedPermissions: perms,
        ),
        throwsFormatException,
      );
      expectFinancialUnchanged(h.db, h.repo, h.financialBefore);
      h.db.close();
    });

    test('C1-I2 monotonic recordedAt under equal/backward clock + reopen',
        () async {
      final h = await populatedHarness();
      final perms = owner();
      final stuck = DateTime.utc(2020, 6, 1, 12);
      ZarAccountingSqlite.meltedAssayClockForTest = () => stuck;

      h.lots.createLot(
        record: lot(lotId: 'lotMono'),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'm-pending',
          lotId: 'lotMono',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.pending,
          actorId: 'owner-1',
          assayAt: DateTime.utc(2018, 1, 1),
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      // Same stuck clock → confirmation must still sort strictly after pending.
      ZarAccountingSqlite.meltedAssayClockForTest = () => stuck;
      h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'm-conf',
          lotId: 'lotMono',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.confirmed,
          actorId: 'owner-1',
          assayedFineness: '740',
          assayAt: DateTime.utc(2017, 1, 1), // backdated observation OK
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      // Backward clock relative to prior max.
      ZarAccountingSqlite.meltedAssayClockForTest =
          () => stuck.subtract(const Duration(days: 30));
      h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'm-super',
          lotId: 'lotMono',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.confirmed,
          actorId: 'owner-1',
          assayedFineness: '745',
          assayAt: DateTime.utc(2016, 1, 1),
          supersedesAssayId: 'm-conf',
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );

      final hist = h.lots.assayHistory(
        lotId: 'lotMono',
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(hist.length, 3);
      expect(hist[0].recordedAt.isBefore(hist[1].recordedAt), isTrue);
      expect(hist[1].recordedAt.isBefore(hist[2].recordedAt), isTrue);
      expect(
        hist.map((a) => a.assayId).toList(),
        ['m-pending', 'm-conf', 'm-super'],
      );
      expect(ZarMeltedLotContract.currentAssay(hist)!.assayId, 'm-super');
      final lotRec = h.lots.readLot(
        lotId: 'lotMono',
        actorId: 'owner-1',
        trustedPermissions: perms,
      )!;
      expect(lotRec.assayMismatchNoted, isTrue);

      final backup = h.db.exportBackup('ws-a');
      final lotsCanon = e2c1MeltedLotsCanonical(h.db, 'ws-a');
      final assaysCanon = e2c1MeltedAssaysCanonical(h.db, 'ws-a');
      h.db.close();

      final db2 = await ZarAccountingSqlite.openUnifiedMemory();
      db2.restoreBackup(backup, targetWorkspaceId: 'ws-a');
      expect(e2c1MeltedLotsCanonical(db2, 'ws-a'), lotsCanon);
      expect(e2c1MeltedAssaysCanonical(db2, 'ws-a'), assaysCanon);
      final lots2 = ZarMeltedLotRepository(db2, workspaceId: 'ws-a');
      final hist2 = lots2.assayHistory(
        lotId: 'lotMono',
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(ZarMeltedLotContract.currentAssay(hist2)!.assayId, 'm-super');
      expect(
        lots2
            .readLot(
              lotId: 'lotMono',
              actorId: 'owner-1',
              trustedPermissions: perms,
            )!
            .assayMismatchNoted,
        isTrue,
      );
      db2.close();
    });

    test('C1-I3 backup state-machine negatives on populated destination',
        () async {
      final h = await populatedHarness();
      final perms = owner();
      h.lots.createLot(
        record: lot(lotId: 'lotGood'),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'g-p',
          lotId: 'lotGood',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.pending,
          actorId: 'owner-1',
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'g-c',
          lotId: 'lotGood',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.confirmed,
          actorId: 'owner-1',
          assayedFineness: '750',
          assayAt: DateTime.utc(2026, 12, 18, 15),
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      final goodLots = e2c1MeltedLotsCanonical(h.db, 'ws-a');
      final goodAssays = e2c1MeltedAssaysCanonical(h.db, 'ws-a');
      final goodAllLots = e2c1AllMeltedLotsRaw(h.db);
      final goodAllAssays = e2c1AllMeltedAssaysRaw(h.db);
      final goodFin = e2c1FinancialFreeze(h.db, h.repo);
      final base = h.db.exportBackup('ws-a');

      Map<String, Object?> cloneBackup() =>
          jsonDecode(jsonEncode(base)) as Map<String, Object?>;

      Map<String, Object?> sealedAssayRow({
        required String assayId,
        required String lotId,
        required ZarMeltedAssayStatus status,
        required DateTime recordedAt,
        String declared = '750',
        String actorId = 'owner-1',
        String? assayedFineness,
        String? supersedesAssayId,
        DateTime? assayAt,
      }) {
        final at = assayAt ??
            (status == ZarMeltedAssayStatus.confirmed ||
                    status == ZarMeltedAssayStatus.rejected
                ? recordedAt
                : null);
        final fp = ZarMeltedLotContract.deriveAssayFingerprint(
          workspaceId: 'ws-a',
          assayId: assayId,
          lotId: lotId,
          declaredFinenessContext: declared,
          status: status,
          actorId: actorId,
          recordedAt: recordedAt,
          assayedFineness: assayedFineness,
          assayAt: at,
          supersedesAssayId: supersedesAssayId,
        );
        final rec = ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: assayId,
          lotId: lotId,
          declaredFinenessContext: declared,
          status: status,
          actorId: actorId,
          recordedAt: recordedAt,
          assayedFineness: assayedFineness,
          assayAt: at,
          supersedesAssayId: supersedesAssayId,
          contentFingerprint: fp,
        );
        return {
          'workspace_id': 'ws-a',
          'assay_id': assayId,
          'lot_id': lotId,
          'payload_json': jsonEncode(rec.toMap()),
          'recorded_at': recordedAt.toUtc().toIso8601String(),
          'actor_id': actorId,
          'content_fingerprint': fp,
        };
      }

      Map<String, Object?> sealedLotRow({
        required String lotId,
        bool mismatch = false,
        String actorId = 'owner-1',
      }) {
        final rec = lot(lotId: lotId, assayMismatchNoted: mismatch);
        // lot() rejects mismatch=true via create path; build via fromMap.
        final map = rec.toMap()..['assayMismatchNoted'] = mismatch;
        final sealed = ZarMeltedLotRecord.fromMap(map);
        return {
          'workspace_id': 'ws-a',
          'lot_id': lotId,
          'payload_json': jsonEncode(sealed.toMap()),
          'created_at': sealed.createdAt.toUtc().toIso8601String(),
          'actor_id': sealed.actorId,
        };
      }

      void expectRejectPreserves(Map<String, Object?> bad) {
        expect(
          () => h.db.restoreBackup(bad, targetWorkspaceId: 'ws-a'),
          throwsFormatException,
        );
        expect(e2c1MeltedLotsCanonical(h.db, 'ws-a'), goodLots);
        expect(e2c1MeltedAssaysCanonical(h.db, 'ws-a'), goodAssays);
        // Cross-workspace raw tables: no padded/orphan rekey after reject.
        expect(e2c1AllMeltedLotsRaw(h.db), goodAllLots);
        expect(e2c1AllMeltedAssaysRaw(h.db), goodAllAssays);
        expectFinancialUnchanged(h.db, h.repo, goodFin);
      }

      // Malformed / missing block shapes.
      expectRejectPreserves(
        cloneBackup()
          ..['meltedLots'] = null
          ..['meltedAssays'] = {'rows': <Object?>[]},
      );
      expectRejectPreserves(cloneBackup()..['meltedLots'] = <String, Object?>{});
      expectRejectPreserves(
        cloneBackup()..['meltedAssays'] = {'rows': null},
      );

      // Forged workspace on lot row.
      {
        final bad = cloneBackup();
        final rows = List<Map<String, Object?>>.from(
          ((bad['meltedLots'] as Map)['rows'] as List)
              .map((e) => Map<String, Object?>.from(e as Map)),
        );
        rows.first['workspace_id'] = 'ws-forged';
        bad['meltedLots'] = {'rows': rows};
        expectRejectPreserves(bad);
      }

      // Exact-identity: padded SQL workspace_id (not covered by ws-forged).
      {
        final bad = cloneBackup();
        final rows = List<Map<String, Object?>>.from(
          ((bad['meltedLots'] as Map)['rows'] as List)
              .map((e) => Map<String, Object?>.from(e as Map)),
        );
        rows.first['workspace_id'] = 'ws-a ';
        bad['meltedLots'] = {'rows': rows};
        expectRejectPreserves(bad);
      }

      // Exact-identity: padded SQL lot_id while assays still reference lotGood.
      {
        final bad = cloneBackup();
        final rows = List<Map<String, Object?>>.from(
          ((bad['meltedLots'] as Map)['rows'] as List)
              .map((e) => Map<String, Object?>.from(e as Map)),
        );
        rows.first['lot_id'] = 'lotGood ';
        bad['meltedLots'] = {'rows': rows};
        expectRejectPreserves(bad);
      }

      // Exact-identity: padded assay SQL assay_id.
      {
        final bad = cloneBackup();
        final rows = List<Map<String, Object?>>.from(
          ((bad['meltedAssays'] as Map)['rows'] as List)
              .map((e) => Map<String, Object?>.from(e as Map)),
        );
        rows.first['assay_id'] = 'g-p ';
        bad['meltedAssays'] = {'rows': rows};
        expectRejectPreserves(bad);
      }

      // Exact-identity: padded assay SQL lot_id reference.
      {
        final bad = cloneBackup();
        final rows = List<Map<String, Object?>>.from(
          ((bad['meltedAssays'] as Map)['rows'] as List)
              .map((e) => Map<String, Object?>.from(e as Map)),
        );
        rows.first['lot_id'] = 'lotGood ';
        bad['meltedAssays'] = {'rows': rows};
        expectRejectPreserves(bad);
      }

      // Forged row/payload actor mismatch.
      {
        final bad = cloneBackup();
        final rows = List<Map<String, Object?>>.from(
          ((bad['meltedAssays'] as Map)['rows'] as List)
              .map((e) => Map<String, Object?>.from(e as Map)),
        );
        rows.first['actor_id'] = 'forged-actor';
        bad['meltedAssays'] = {'rows': rows};
        expectRejectPreserves(bad);
      }

      // Orphan assay (valid fingerprint, missing lot).
      {
        final bad = cloneBackup();
        final rows = List<Map<String, Object?>>.from(
          ((bad['meltedAssays'] as Map)['rows'] as List)
              .map((e) => Map<String, Object?>.from(e as Map)),
        );
        rows.add(
          sealedAssayRow(
            assayId: 'orphan',
            lotId: 'missing-lot',
            status: ZarMeltedAssayStatus.pending,
            recordedAt: DateTime.utc(2026, 12, 19),
          ),
        );
        bad['meltedAssays'] = {'rows': rows};
        expectRejectPreserves(bad);
      }

      // Lone confirmed without pending (correct fingerprint).
      {
        final bad = cloneBackup();
        bad['meltedLots'] = {
          'rows': [sealedLotRow(lotId: 'lotLone')],
        };
        bad['meltedAssays'] = {
          'rows': [
            sealedAssayRow(
              assayId: 'lone-c',
              lotId: 'lotLone',
              status: ZarMeltedAssayStatus.confirmed,
              recordedAt: DateTime.utc(2026, 12, 19),
              assayedFineness: '750',
            ),
          ],
        };
        expectRejectPreserves(bad);
      }

      // Dangling supersession target (correct fingerprint).
      {
        final bad = cloneBackup();
        bad['meltedLots'] = {
          'rows': [sealedLotRow(lotId: 'lotDangle')],
        };
        bad['meltedAssays'] = {
          'rows': [
            sealedAssayRow(
              assayId: 'd1',
              lotId: 'lotDangle',
              status: ZarMeltedAssayStatus.confirmed,
              recordedAt: DateTime.utc(2026, 12, 19),
              assayedFineness: '750',
              supersedesAssayId: 'never-existed',
            ),
          ],
        };
        expectRejectPreserves(bad);
      }

      // Branched / duplicate supersession of same confirmed.
      {
        final t0 = DateTime.utc(2026, 12, 19, 1);
        final t1 = DateTime.utc(2026, 12, 19, 2);
        final t2 = DateTime.utc(2026, 12, 19, 3);
        final t3 = DateTime.utc(2026, 12, 19, 4);
        final bad = cloneBackup();
        bad['meltedLots'] = {
          'rows': [sealedLotRow(lotId: 'lotBranch')],
        };
        bad['meltedAssays'] = {
          'rows': [
            sealedAssayRow(
              assayId: 'b-p',
              lotId: 'lotBranch',
              status: ZarMeltedAssayStatus.pending,
              recordedAt: t0,
            ),
            sealedAssayRow(
              assayId: 'b-c',
              lotId: 'lotBranch',
              status: ZarMeltedAssayStatus.confirmed,
              recordedAt: t1,
              assayedFineness: '750',
            ),
            sealedAssayRow(
              assayId: 'b-s1',
              lotId: 'lotBranch',
              status: ZarMeltedAssayStatus.confirmed,
              recordedAt: t2,
              assayedFineness: '740',
              supersedesAssayId: 'b-c',
            ),
            sealedAssayRow(
              assayId: 'b-s2',
              lotId: 'lotBranch',
              status: ZarMeltedAssayStatus.confirmed,
              recordedAt: t3,
              assayedFineness: '745',
              supersedesAssayId: 'b-c',
            ),
          ],
        };
        expectRejectPreserves(bad);
      }

      // Wrong declared-fineness context (correct fingerprint).
      {
        final bad = cloneBackup();
        bad['meltedLots'] = {
          'rows': [sealedLotRow(lotId: 'lotCtx')],
        };
        bad['meltedAssays'] = {
          'rows': [
            sealedAssayRow(
              assayId: 'ctx1',
              lotId: 'lotCtx',
              status: ZarMeltedAssayStatus.pending,
              recordedAt: DateTime.utc(2026, 12, 19),
              declared: '740',
            ),
          ],
        };
        expectRejectPreserves(bad);
      }

      // Lot with no assays but forged mismatch=true.
      {
        final bad = cloneBackup();
        final rows = List<Map<String, Object?>>.from(
          ((bad['meltedLots'] as Map)['rows'] as List)
              .map((e) => Map<String, Object?>.from(e as Map)),
        );
        rows.add(sealedLotRow(lotId: 'lotForgeMis', mismatch: true));
        bad['meltedLots'] = {'rows': rows};
        expectRejectPreserves(bad);
      }

      // Corrupted fingerprint on otherwise legal pending.
      {
        final bad = cloneBackup();
        final rows = List<Map<String, Object?>>.from(
          ((bad['meltedAssays'] as Map)['rows'] as List)
              .map((e) => Map<String, Object?>.from(e as Map)),
        );
        rows.first['content_fingerprint'] = 'corrupted-fp';
        bad['meltedAssays'] = {'rows': rows};
        expectRejectPreserves(bad);
      }

      // Successful schema-7 roundtrip still holds after rejects.
      final reopen = await ZarAccountingSqlite.openUnifiedMemory();
      reopen.restoreBackup(base, targetWorkspaceId: 'ws-a');
      expect(e2c1MeltedLotsCanonical(reopen, 'ws-a'), goodLots);
      expect(e2c1MeltedAssaysCanonical(reopen, 'ws-a'), goodAssays);
      reopen.close();
      h.db.close();
    });

    test('C1-F11/F12/R4 SQLite reopen + backup restore + hydration preserve',
        () async {
      final dir = await Directory.systemTemp.createTemp('e2c1-dur-');
      final path = '${dir.path}/acct.db';
      final perms = owner();
      late String lotsCanon;
      late String assaysCanon;
      late Map<String, Object?> backup;

      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        final repo = ZarPersistentAccountingRepository(
          db: db,
          workspaceId: 'ws-a',
          enqueueOutbox: true,
        );
        repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'owner-1');
        configureMeltedIndustry(db);
        final lots = ZarMeltedLotRepository(db, workspaceId: 'ws-a');
        lots.createLot(
          record: lot(),
          actorId: 'owner-1',
          trustedPermissions: perms,
        );
        lots.appendAssay(
          record: ZarMeltedAssayRecord(
            workspaceId: 'ws-a',
            assayId: 'as-1',
            lotId: 'lotA',
            declaredFinenessContext: '750',
            status: ZarMeltedAssayStatus.pending,
            actorId: 'owner-1',
          ),
          actorId: 'owner-1',
          trustedPermissions: perms,
        );
        lots.appendAssay(
          record: ZarMeltedAssayRecord(
            workspaceId: 'ws-a',
            assayId: 'as-2',
            lotId: 'lotA',
            declaredFinenessContext: '750',
            status: ZarMeltedAssayStatus.confirmed,
            actorId: 'owner-1',
            assayedFineness: '740',
            assayAt: DateTime.utc(2026, 12, 18, 12),
          ),
          actorId: 'owner-1',
          trustedPermissions: perms,
        );
        lotsCanon = e2c1MeltedLotsCanonical(db, 'ws-a');
        assaysCanon = e2c1MeltedAssaysCanonical(db, 'ws-a');
        backup = db.exportBackup('ws-a');
        expect(backup.containsKey('meltedLots'), isTrue);
        expect(backup.containsKey('meltedAssays'), isTrue);
        db.close();
      }

      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        final lots = ZarMeltedLotRepository(db, workspaceId: 'ws-a');
        expect(e2c1MeltedLotsCanonical(db, 'ws-a'), lotsCanon);
        expect(e2c1MeltedAssaysCanonical(db, 'ws-a'), assaysCanon);
        final loaded = lots.readLot(
          lotId: 'lotA',
          actorId: 'owner-1',
          trustedPermissions: perms,
        )!;
        expect(loaded.observationalAlloyGrams, '100.000');
        expect(loaded.assayMismatchNoted, isTrue);
        expect(
          lots
              .assayHistory(
                lotId: 'lotA',
                actorId: 'owner-1',
                trustedPermissions: perms,
              )
              .length,
          2,
        );
        db.close();
      }

      {
        final db = await ZarAccountingSqlite.openUnifiedMemory();
        db.restoreBackup(backup, targetWorkspaceId: 'ws-a');
        expect(e2c1MeltedLotsCanonical(db, 'ws-a'), lotsCanon);
        expect(e2c1MeltedAssaysCanonical(db, 'ws-a'), assaysCanon);
        db.close();
      }

      // Incomplete schema-7 (missing melted blocks) → reject.
      {
        final db = await ZarAccountingSqlite.openUnifiedMemory();
        final bad = Map<String, Object?>.from(backup)
          ..remove('meltedLots')
          ..remove('meltedAssays');
        expect(
          () => db.restoreBackup(bad, targetWorkspaceId: 'ws-a'),
          throwsFormatException,
        );
        db.close();
      }

      // Orphan assay → reject.
      {
        final db = await ZarAccountingSqlite.openUnifiedMemory();
        final bad = Map<String, Object?>.from(backup);
        final assays = Map<String, Object?>.from(bad['meltedAssays']! as Map);
        final rows = List<Map<String, Object?>>.from(
          (assays['rows'] as List).map((e) => Map<String, Object?>.from(e as Map)),
        );
        rows.add({
          ...rows.first,
          'assay_id': 'orphan',
          'lot_id': 'missing-lot',
        });
        bad['meltedAssays'] = {'rows': rows};
        expect(
          () => db.restoreBackup(bad, targetWorkspaceId: 'ws-a'),
          throwsFormatException,
        );
        db.close();
      }

      // applyServerAccountingSnapshot preserves local melted when omitted.
      {
        final db = await ZarAccountingSqlite.openUnifiedMemory();
        final repo = ZarPersistentAccountingRepository(
          db: db,
          workspaceId: 'ws-a',
          enqueueOutbox: true,
        );
        repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'owner-1');
        configureMeltedIndustry(db);
        final lots = ZarMeltedLotRepository(db, workspaceId: 'ws-a');
        lots.createLot(
          record: lot(lotId: 'lotHyd'),
          actorId: 'owner-1',
          trustedPermissions: perms,
        );
        lots.appendAssay(
          record: ZarMeltedAssayRecord(
            workspaceId: 'ws-a',
            assayId: 'as-h',
            lotId: 'lotHyd',
            declaredFinenessContext: '750',
            status: ZarMeltedAssayStatus.pending,
            actorId: 'owner-1',
          ),
          actorId: 'owner-1',
          trustedPermissions: perms,
        );
        final before = e2c1MeltedLotsCanonical(db, 'ws-a');
        final beforeA = e2c1MeltedAssaysCanonical(db, 'ws-a');
        final local = db.exportBackup('ws-a');
        // Financial-only server snapshot shape (no melted keys).
        final server = <String, Object?>{
          'workspaceId': 'ws-a',
          'complete': true,
          'events': (local['events'] as Map?)?['rows'] ?? const [],
          'journals': const [],
          'movements': const [],
          'obligations': const [],
          'fulfilments': const [],
          'receipts': const [],
          'costBasis': const [],
          'accounts': const [],
          'periods': const [],
          'policies': const [],
          'audits': const [],
        };
        // Convert event rows to server-ish shape if needed — use empty events
        // and fall back local accounts via apply path.
        db.applyServerAccountingSnapshot(
          {
            ...server,
            'events': [
              for (final raw in ((local['events'] as Map?)?['rows'] as List?) ??
                  const [])
                {
                  'id': (raw as Map)['event_id'],
                  'idempotencyKey': raw['idempotency_key'],
                  'payloadFingerprint': raw['payload_fingerprint'],
                  'data': {
                    'economicType': raw['economic_type'],
                    'effectiveAt': raw['effective_at'],
                    'createdAt': raw['created_at'],
                    'actorId': raw['actor_id'],
                    'payload': jsonDecode(raw['payload_json'] as String),
                  },
                },
            ],
          },
          workspaceId: 'ws-a',
        );
        expect(e2c1MeltedLotsCanonical(db, 'ws-a'), before);
        expect(e2c1MeltedAssaysCanonical(db, 'ws-a'), beforeA);
        db.close();
      }
    });

    test('C1-F13/F14 mixed melted+manufactured no financial effect', () async {
      final h = await populatedHarness(withManufactured: true);
      final perms = owner();
      expect(
        h.repo.memoryStore.costLayers.values
            .any((l) => l.assetIdentityKey == 'gold:750'),
        isTrue,
      );
      expect(
        h.repo.memoryStore.costLayers.values
            .any((l) => l.assetIdentityKey == 'mgold:piece:pMix'),
        isTrue,
      );
      final beforeLayers = h.repo.memoryStore.costLayers.length;
      h.lots.createLot(
        record: lot(grams: '55.000'),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(h.repo.memoryStore.costLayers.length, beforeLayers);
      expectFinancialUnchanged(h.db, h.repo, h.financialBefore);
      h.db.close();
    });

    test('C1-F17 equal-cardinality comparator negative controls', () async {
      final h = await populatedHarness();
      final freeze = e2c1FinancialFreeze(h.db, h.repo);
      final backup = h.db.exportBackup('ws-a');
      final baseline = e1c5CanonicalFromBackup(backup);

      Map<String, Object?> clone() =>
          jsonDecode(jsonEncode(backup)) as Map<String, Object?>;

      int rowsOf(Map<String, Object?> b, String key) =>
          (((b[key] as Map?)?['rows'] as List?) ?? const []).length;

      List<Map<String, Object?>> mutableRows(
        Map<String, Object?> b,
        String key,
      ) =>
          [
            for (final raw
                in (((b[key] as Map?)?['rows'] as List?) ?? const []))
              Map<String, Object?>.from(raw as Map),
          ];

      void writeRows(Map<String, Object?> b, String key, List rows) {
        b[key] = {'rows': rows};
      }

      // Cardinality anchors — mutations below must keep these counts.
      final card = {
        for (final k in [
          'events',
          'journals',
          'lines',
          'movements',
          'obligations',
          'fulfilments',
          'costBasis',
          'accounts',
          'periods',
          'policies',
        ])
          k: rowsOf(backup, k),
      };
      expect(card['lines'], greaterThan(0));
      expect(card['movements'], greaterThan(0));
      expect(card['obligations'], greaterThan(0));
      expect(card['accounts'], greaterThan(0));
      expect(card['periods'], greaterThan(0));
      expect(card['policies'], greaterThan(0));

      // 1) Money — mutate debit_toman on an existing line (equal cardinality).
      final money = clone();
      final moneyLines = mutableRows(money, 'lines');
      final moneyLine = moneyLines.firstWhere(
        (r) => BigInt.parse('${r['debit_toman'] ?? '0'}') > BigInt.zero,
        orElse: () => moneyLines.first,
      );
      moneyLine['debit_toman'] =
          (BigInt.parse('${moneyLine['debit_toman'] ?? '0'}') + BigInt.one)
              .toString();
      writeRows(money, 'lines', moneyLines);
      expect(rowsOf(money, 'lines'), card['lines']);
      expect(e1c5CanonicalFromBackup(money), isNot(equals(baseline)));

      // 2) Quantity — mutate movement quantity_delta (equal cardinality).
      final qty = clone();
      final qtyMoves = mutableRows(qty, 'movements');
      qtyMoves.first['quantity_delta'] = '999.001';
      writeRows(qty, 'movements', qtyMoves);
      expect(rowsOf(qty, 'movements'), card['movements']);
      expect(e1c5CanonicalFromBackup(qty), isNot(equals(baseline)));

      // 3) Economic identity — mutate asset_identity_key (equal cardinality).
      final econ = clone();
      final econMoves = mutableRows(econ, 'movements');
      econMoves.first['asset_identity_key'] = 'gold:740';
      writeRows(econ, 'movements', econMoves);
      expect(rowsOf(econ, 'movements'), card['movements']);
      expect(e1c5CanonicalFromBackup(econ), isNot(equals(baseline)));

      // 4) Obligation identity — mutate obligation_id (equal cardinality).
      final obl = clone();
      final oblRows = mutableRows(obl, 'obligations');
      final priorOblId = '${oblRows.first['obligation_id']}';
      oblRows.first['obligation_id'] = 'mutated-obl-id';
      writeRows(obl, 'obligations', oblRows);
      expect(rowsOf(obl, 'obligations'), card['obligations']);
      expect(e1c5CanonicalFromBackup(obl), isNot(equals(baseline)));
      expect(oblRows.first['obligation_id'], isNot(equals(priorOblId)));

      // 5) Accounts / periods / policies — C1 extended freeze (not E1-C5 oracle).
      final acc = clone();
      final accRows = mutableRows(acc, 'accounts');
      accRows.first['name'] = 'MUTATED-ACCOUNT-NAME';
      writeRows(acc, 'accounts', accRows);
      expect(rowsOf(acc, 'accounts'), card['accounts']);
      expect(acc['accounts'], isNot(equals(freeze['accounts'])));

      final per = clone();
      final perRows = mutableRows(per, 'periods');
      perRows.first['locked'] =
          perRows.first['locked'] == 1 || perRows.first['locked'] == true
              ? 0
              : 1;
      writeRows(per, 'periods', perRows);
      expect(rowsOf(per, 'periods'), card['periods']);
      expect(per['periods'], isNot(equals(freeze['periods'])));

      final pol = clone();
      final polRows = mutableRows(pol, 'policies');
      polRows.first['payload_json'] = '{"mutated":true}';
      writeRows(pol, 'policies', polRows);
      expect(rowsOf(pol, 'policies'), card['policies']);
      expect(pol['policies'], isNot(equals(freeze['policies'])));

      // Live DB freeze still matches original (mutations were clone-only).
      expect(e2c1FinancialFreeze(h.db, h.repo)['durable'], freeze['durable']);
      h.db.close();
    });
  });

  test('C1-F16 local authz + hydration; PB melted sync NOT IMPLEMENTED', () async {
    // Cross-device PocketBase melted-lot collection / sync: NOT IMPLEMENTED /
    // DEFERRED (no new sync authority invented for F16).
    final db = await ZarAccountingSqlite.openUnifiedMemory();
    final repo = ZarPersistentAccountingRepository(
      db: db,
      workspaceId: 'ws-a',
      enqueueOutbox: true,
    );
    repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'owner-1');
    configureMeltedIndustry(db);
    final lots = ZarMeltedLotRepository(db, workspaceId: 'ws-a');
    final perms = owner();
    final denied = ZarUserPermissionSnapshot.denied('x');
    expect(
      () => lots.createLot(
        record: lot(),
        actorId: 'x',
        trustedPermissions: denied,
      ),
      throwsFormatException,
    );
    lots.createLot(
      record: lot(lotId: 'lotF16'),
      actorId: 'owner-1',
      trustedPermissions: perms,
    );
    lots.appendAssay(
      record: ZarMeltedAssayRecord(
        workspaceId: 'ws-a',
        assayId: 'as-f16',
        lotId: 'lotF16',
        declaredFinenessContext: '750',
        status: ZarMeltedAssayStatus.pending,
        actorId: 'owner-1',
      ),
      actorId: 'owner-1',
      trustedPermissions: perms,
    );
    final beforeL = e2c1MeltedLotsCanonical(db, 'ws-a');
    final beforeA = e2c1MeltedAssaysCanonical(db, 'ws-a');
    final local = db.exportBackup('ws-a');
    db.applyServerAccountingSnapshot(
      {
        'workspaceId': 'ws-a',
        'complete': true,
        'events': [
          for (final raw
              in ((local['events'] as Map?)?['rows'] as List?) ?? const [])
            {
              'id': (raw as Map)['event_id'],
              'idempotencyKey': raw['idempotency_key'],
              'payloadFingerprint': raw['payload_fingerprint'],
              'data': {
                'economicType': raw['economic_type'],
                'effectiveAt': raw['effective_at'],
                'createdAt': raw['created_at'],
                'actorId': raw['actor_id'],
                'payload': jsonDecode(raw['payload_json'] as String),
              },
            },
        ],
        'journals': const [],
        'movements': const [],
        'obligations': const [],
        'fulfilments': const [],
        'receipts': const [],
        'costBasis': const [],
        'accounts': const [],
        'periods': const [],
        'policies': const [],
        'audits': const [],
      },
      workspaceId: 'ws-a',
    );
    expect(e2c1MeltedLotsCanonical(db, 'ws-a'), beforeL);
    expect(e2c1MeltedAssaysCanonical(db, 'ws-a'), beforeA);
    expect(
      lots.readLot(
        lotId: 'lotF16',
        actorId: 'owner-1',
        trustedPermissions: perms,
      ),
      isNotNull,
    );
    db.close();
  });
}
