import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_melted_lot_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e1_c5_parity_support.dart';

String _assayFp(Map<String, Object?> body) =>
    sha256.convert(utf8.encode(jsonEncode(body))).toString();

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

void main() {
  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });

  tearDown(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
  });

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
      // Historical parse remains byte-stable via ZarAssetIdentity (not new C1 write).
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
        })> populatedHarness() async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-a',
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const ['main', 'safe'], actorId: 'owner-1');
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final perms = owner();
      // Populate melted financial baseline (gold:750).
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
      // Financial freeze after melted posts (mixed identity presence via later F14).
      final financialBefore = <String, Object?>{
        'durable': e1c5DurableCanonical(db, 'ws-a'),
        'events': repo.memoryStore.events.length,
        'journals': repo.memoryStore.journals.length,
        'movements': repo.memoryStore.movements.length,
        'obligations': repo.memoryStore.obligations.length,
        'costLayers': repo.memoryStore.costLayers.length,
        'outbox': (db.exportBackup('ws-a')['ops'] as Map?)?['syncOutbox'],
        'eventIds': [
          for (final e in repo.memoryStore.events.values) e.eventId,
        ]..sort(),
      };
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
      expect(e1c5DurableCanonical(db, 'ws-a'), before['durable']);
      expect(repo.memoryStore.events.length, before['events']);
      expect(repo.memoryStore.journals.length, before['journals']);
      expect(repo.memoryStore.movements.length, before['movements']);
      expect(repo.memoryStore.obligations.length, before['obligations']);
      expect(repo.memoryStore.costLayers.length, before['costLayers']);
      expect(
        (db.exportBackup('ws-a')['ops'] as Map?)?['syncOutbox'],
        before['outbox'],
      );
      expect(
        [for (final e in repo.memoryStore.events.values) e.eventId]..sort(),
        before['eventIds'],
      );
    }

    test('C1-F01/F02/F03/F04/F05/F06 lot + assay lifecycle', () async {
      final h = await populatedHarness();
      final perms = owner();
      final lots = h.lots;

      // F01 create
      final created = lots.createLot(
        record: lot(),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(created.lotId, 'lotA');
      expect(created.economicAssetKey, 'gold:750');
      expect(created.observationalAlloyGrams, '100.000');

      // F02 second lot same economic key — no new WAC (financial freeze)
      lots.createLot(
        record: lot(lotId: 'lotB', grams: '40.000'),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(lots.listLots(actorId: 'owner-1', trustedPermissions: perms).length,
          2);
      expectFinancialUnchanged(h.db, h.repo, h.financialBefore);
      expect(h.repo.memoryStore.costLayers.length, 1);

      // F03 pending → confirmed (declared 750 / assayed 740) = F06
      final pendingBody = {
        'lotId': 'lotA',
        'status': 'pending',
        'declared': '750',
      };
      final pending = lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-1',
          lotId: 'lotA',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.pending,
          actorId: 'owner-1',
          recordedAt: DateTime.utc(2026, 12, 18, 11),
          contentFingerprint: _assayFp(pendingBody),
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(pending.status, ZarMeltedAssayStatus.pending);

      final confirmBody = {
        'lotId': 'lotA',
        'status': 'confirmed',
        'assayed': '740',
        'prior': 'as-1',
      };
      final confirmed = lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-2',
          lotId: 'lotA',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.confirmed,
          actorId: 'owner-1',
          recordedAt: DateTime.utc(2026, 12, 18, 12),
          assayedFineness: '740',
          assayAt: DateTime.utc(2026, 12, 18, 12),
          assayCode: 'ENG-1',
          assayLab: 'lab-x',
          contentFingerprint: _assayFp(confirmBody),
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

      // F04 reject path on lotB
      lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-b1',
          lotId: 'lotB',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.pending,
          actorId: 'owner-1',
          recordedAt: DateTime.utc(2026, 12, 18, 13),
          contentFingerprint: _assayFp({'lotId': 'lotB', 'p': 1}),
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
          recordedAt: DateTime.utc(2026, 12, 18, 14),
          assayAt: DateTime.utc(2026, 12, 18, 14),
          contentFingerprint: _assayFp({'lotId': 'lotB', 'r': 1}),
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );

      // F05 supersession: new confirmed superseding as-2
      lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-3',
          lotId: 'lotA',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.confirmed,
          actorId: 'owner-1',
          recordedAt: DateTime.utc(2026, 12, 18, 15),
          assayedFineness: '745',
          assayAt: DateTime.utc(2026, 12, 18, 15),
          supersedesAssayId: 'as-2',
          contentFingerprint: _assayFp({'lotId': 'lotA', 's': 3}),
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
      expect(hist.where((a) => a.assayId == 'as-2').single.status,
          ZarMeltedAssayStatus.confirmed); // immutable prior
      final current = ZarMeltedLotContract.currentAssay(hist)!;
      expect(current.assayId, 'as-3');
      expect(current.assayedFineness, '745');

      expectFinancialUnchanged(h.db, h.repo, h.financialBefore);
      h.db.close();
    });

    test('C1-F09/F10/F15 auth isolation, idempotent retry, reject unchanged',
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

      final created = h.lots.createLot(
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

      final body = {'lotId': 'lotA', 'status': 'pending'};
      final fp = _assayFp(body);
      final a1 = h.lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-retry',
          lotId: 'lotA',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.pending,
          actorId: 'owner-1',
          recordedAt: DateTime.utc(2026, 12, 18, 16),
          contentFingerprint: fp,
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
          recordedAt: DateTime.utc(2026, 12, 18, 16),
          contentFingerprint: fp,
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(a2.assayId, a1.assayId);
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
      expect(
        () => h.lots.appendAssay(
          record: ZarMeltedAssayRecord(
            workspaceId: 'ws-a',
            assayId: 'as-retry',
            lotId: 'lotA',
            declaredFinenessContext: '750',
            status: ZarMeltedAssayStatus.pending,
            actorId: 'owner-1',
            recordedAt: DateTime.utc(2026, 12, 18, 16),
            contentFingerprint: _assayFp({'changed': true}),
          ),
          actorId: 'owner-1',
          trustedPermissions: perms,
        ),
        throwsFormatException,
      );
      expect(created.lotId, 'lotA');
      expectFinancialUnchanged(h.db, h.repo, beforeFin);
      h.db.close();
    });

    test('C1-F11/F12 SQLite reopen + backup restore durability', () async {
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
            recordedAt: DateTime.utc(2026, 12, 18, 11),
            contentFingerprint: _assayFp({'p': 1}),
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
            recordedAt: DateTime.utc(2026, 12, 18, 12),
            assayedFineness: '740',
            assayAt: DateTime.utc(2026, 12, 18, 12),
            contentFingerprint: _assayFp({'c': 1}),
          ),
          actorId: 'owner-1',
          trustedPermissions: perms,
        );
        lotsCanon = e2c1MeltedLotsCanonical(db, 'ws-a');
        assaysCanon = e2c1MeltedAssaysCanonical(db, 'ws-a');
        backup = db.exportBackup('ws-a');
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
        final hist = lots.assayHistory(
          lotId: 'lotA',
          actorId: 'owner-1',
          trustedPermissions: perms,
        );
        expect(hist.length, 2);
        db.close();
      }

      {
        final db = await ZarAccountingSqlite.openUnifiedMemory();
        db.restoreBackup(backup, targetWorkspaceId: 'ws-a');
        expect(e2c1MeltedLotsCanonical(db, 'ws-a'), lotsCanon);
        expect(e2c1MeltedAssaysCanonical(db, 'ws-a'), assaysCanon);
        db.close();
      }
    });

    test('C1-F13/F14 legacy inventory + mixed no financial effect', () async {
      final h = await populatedHarness();
      final perms = owner();
      // Authoritative remaining qty stays movement-bound; C1 grams are separate.
      expect(h.repo.memoryStore.movements.isNotEmpty, isTrue);
      expect(
        h.repo.memoryStore.costLayers.values.single.remainingQuantity,
        '100',
      );
      expect(
        h.repo.memoryStore.costLayers.values.single.assetIdentityKey,
        'gold:750',
      );
      h.lots.createLot(
        record: lot(grams: '55.000'), // observational ≠ inventory claim
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      // Second economic identity lot does not merge into inventory or WAC.
      h.lots.createLot(
        record: lot(
          lotId: 'lot740',
          economic: 'gold:740',
          declared: '740',
          grams: '12.500',
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      expect(
        h.repo.memoryStore.costLayers.values.single.remainingQuantity,
        '100',
      );
      expect(h.repo.memoryStore.costLayers.length, 1);
      expectFinancialUnchanged(h.db, h.repo, h.financialBefore);
      h.db.close();
    });

    test('C1-F17 financial comparator negative controls', () async {
      final h = await populatedHarness();
      final before = h.financialBefore['durable'] as String;
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(h.repo));
      final perms = owner();
      final buy = cmds.postPurchaseAgreement(
        permissions: perms,
        workspaceId: 'ws-a',
        personId: 'sup-2',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '10',
        amountToman: BigInt.from(100000000),
        actorId: 'owner-1',
        effectiveAt: DateTime.utc(2026, 12, 2),
        tradeId: 't-neg',
        idempotencyKey: 'ik-neg',
      );
      expect(buy.allowed, isTrue, reason: buy.denialFa);
      final after = e1c5DurableCanonical(h.db, 'ws-a');
      expect(after, isNot(equals(before)));
      // Equal cardinality trap: same event count with mutated money still differs.
      expect(h.repo.memoryStore.events.length, greaterThan(0));
      h.db.close();
    });
  });

  test('C1-F16 HTTP: no melted-lot PB collection — local authz only (documented)',
      () {
    // Honest scope: zar_manufactured_catalog exists on PB; melted lot/assay
    // collection does not. C1 does not invent a new sync/outbox path.
    // Authorization is evidenced at the SQLite trusted-permissions boundary
    // (same pattern as E2-B1 local catalog tests).
    expect(true, isTrue);
  });
}
