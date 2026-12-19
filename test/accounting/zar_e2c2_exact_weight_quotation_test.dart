import 'dart:convert';
import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_melted_lot_repository.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/industry/zar_workspace_capabilities.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e1_c5_parity_support.dart';

String _meltedLotsCanonical(ZarAccountingSqlite db, String workspaceId) {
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

String _meltedAssaysCanonical(ZarAccountingSqlite db, String workspaceId) {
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

Map<String, Object?> _financialFreeze(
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
  });

  group('C2 metal oracles O1–O3 (ACC-14 preserved)', () {
    test('O1 physical mithqal = 4.6083 g once', () {
      expect(ZarMeltedQuotationMath.physicalMithqalToGrams('1'), '4.6083');
      expect(ZarMeltedQuotationMath.physicalMithqalGrams, '4.6083');
      // No second conversion: grams string is already canonical.
      expect(
        ZarExactDecimal.parse(
          ZarMeltedQuotationMath.physicalMithqalToGrams('1'),
        ).toString(),
        '4.6083',
      );
    });

    test('O2 100 g @ 740 → 74 g pure', () {
      expect(
        ZarMeltedQuotationMath.pureGoldGrams(
          actualAlloyGrams: '100',
          fineness: 740,
        ),
        '74',
      );
    });

    test('O3 100 g @ 740 → 98.666666666667 g @750 display-only', () {
      expect(
        ZarMeltedQuotationMath.equivalentGramsDisplay(
          actualAlloyGrams: '100',
          fineness: 740,
          referenceFineness: 750,
        ),
        '98.666666666667',
      );
    });
  });

  group('C2 quotation oracles Q1–Q7', () {
    test('Q1 N=100 F=740 F_ref=750 W_ref=1 Q=3000000 → 296000000', () {
      final exact = ZarMeltedQuotationMath.exactConsiderationRational(
        actualAlloyGramsN: '100',
        finenessF: 740,
        referenceFinenessFRef: 750,
        referenceWeightGramsWRef: '1',
        quotationTomanQ: BigInt.from(3000000),
      );
      expect(exact.numerator, BigInt.from(296000000));
      expect(exact.denominator, BigInt.one);
      expect(exact.terminatingDecimalString, '296000000');
      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '100',
          finenessF: 740,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.from(3000000),
        ),
        BigInt.from(296000000),
      );
    });

    test('Q2 equivalent mithqal-gram ref basis → same 296000000', () {
      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '100',
          finenessF: 740,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '4.6083',
          quotationTomanQ: BigInt.from(13824900),
        ),
        BigInt.from(296000000),
      );
    });

    test('Q3 N=2.5 F=250 → exact 2.5; half-up money 3', () {
      final exact = ZarMeltedQuotationMath.exactConsiderationRational(
        actualAlloyGramsN: '2.5',
        finenessF: 250,
        referenceFinenessFRef: 750,
        referenceWeightGramsWRef: '1',
        quotationTomanQ: BigInt.from(3),
      );
      expect(exact.numerator, BigInt.from(5));
      expect(exact.denominator, BigInt.two);
      expect(exact.terminatingDecimalString, '2.5');
      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '2.5',
          finenessF: 250,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.from(3),
        ),
        BigInt.from(3),
      );
    });

    test('Q3-neg premature display round must not yield 2', () {
      final forbidden = _forbiddenPrematureDisplayRoundMoney(
        actualAlloyGramsN: '2.5',
        finenessF: 250,
        referenceFinenessFRef: 750,
        quotationTomanQ: BigInt.from(3),
      );
      // Trap path yields 2; authoritative money path must remain 3 (not 2).
      expect(forbidden, BigInt.from(2));
      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '2.5',
          finenessF: 250,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.from(3),
        ),
        BigInt.from(3),
      );
    });

    test('Q4 missing/zero/negative W_ref or Q reject', () {
      expect(
        () => ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '100',
          finenessF: 740,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '0',
          quotationTomanQ: BigInt.from(3000000),
        ),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '100',
          finenessF: 740,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '-1',
          quotationTomanQ: BigInt.from(3000000),
        ),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '100',
          finenessF: 740,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.zero,
        ),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '100',
          finenessF: 740,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '',
          quotationTomanQ: BigInt.from(3000000),
        ),
        throwsFormatException,
      );
    });

    test('Q5 invalid fineness reject', () {
      expect(
        () => ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '100',
          finenessF: 0,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.from(3000000),
        ),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '100',
          finenessF: 740,
          referenceFinenessFRef: 1001,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.from(3000000),
        ),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap({
          'quoteId': 'q',
          'actualAlloyGramsN': '100',
          'finenessF': 'bad',
          'quotationTomanQ': '3000000',
          'referenceWeightGramsWRef': '1',
          'referenceFinenessFRef': 750,
          'referenceBasis': 'explicitGrams',
          'quoteCurrency': 'TOMAN',
          'quoteSource': 'board',
          'quotedAt': '2026-12-18T10:00:00.000Z',
          'roundingPolicyVersion': ZarMeltedQuotationMath.roundingPolicyVersion,
          'previewConsiderationToman': '296000000',
          'contentFingerprint': 'x',
        }),
        throwsFormatException,
      );
    });

    test('Q6 mithqal label with contradictory 1-gram basis reject', () {
      expect(
        () => ZarMeltedQuotationEnvelope.preview(
          quoteId: 'q6',
          actualAlloyGramsN: '100',
          finenessF: 740,
          quotationTomanQ: BigInt.from(13824900),
          referenceWeightGramsWRef: '1',
          referenceFinenessFRef: 750,
          referenceBasis: ZarMeltedQuoteReferenceBasis.physicalMithqalLabeled,
          quoteSource: 'board',
          quotedAt: DateTime.utc(2026, 12, 18, 10),
        ),
        throwsFormatException,
      );
      // Valid: mithqal-labeled with explicit 4.6083 g basis.
      final ok = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'q6ok',
        actualAlloyGramsN: '100',
        finenessF: 740,
        quotationTomanQ: BigInt.from(13824900),
        referenceWeightGramsWRef: '4.6083',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.physicalMithqalLabeled,
        quoteSource: 'board',
        quotedAt: DateTime.utc(2026, 12, 18, 10),
      );
      expect(ok.previewConsiderationToman, BigInt.from(296000000));
    });

    test('Q7 preview 296M; agreed 295M authoritative', () {
      final preview = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'q7',
        actualAlloyGramsN: '100',
        finenessF: 740,
        quotationTomanQ: BigInt.from(3000000),
        referenceWeightGramsWRef: '1',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: DateTime.utc(2026, 12, 18, 10),
      );
      expect(preview.previewConsiderationToman, BigInt.from(296000000));
      final accepted = preview.accept(
        agreedConsiderationToman: BigInt.from(295000000),
        negotiationNote: 'مذاکره حضوری',
        acceptedAt: DateTime.utc(2026, 12, 18, 11),
      );
      expect(accepted.agreedConsiderationToman, BigInt.from(295000000));
      expect(accepted.previewConsiderationToman, BigInt.from(296000000));
      expect(accepted.negotiationNote, 'مذاکره حضوری');
      final roundTrip = ZarMeltedQuotationEnvelope.fromMap(accepted.toMap());
      expect(roundTrip.agreedConsiderationToman, BigInt.from(295000000));
      expect(roundTrip.contentFingerprint, accepted.contentFingerprint);
    });
  });

  group('C2 envelope / fingerprint / boundaries', () {
    test('fineness boundaries 1 and 1000; fractional grams', () {
      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '0.001',
          finenessF: 1,
          referenceFinenessFRef: 1000,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.from(1000000),
        ),
        BigInt.one, // (0.001*1*1e6)/(1000*1)=1 exact
      );
      expect(
        ZarMeltedQuotationMath.pureGoldGrams(
          actualAlloyGrams: '1',
          fineness: 1000,
        ),
        '1',
      );
    });

    test('half-toman monetary rounding below/at/above', () {
      // C_exact = 2.4 → 2; 2.5 → 3; 2.6 → 3
      // Use N*F*Q/(F_ref*W_ref) crafted via N=2.4/2.5/2.6, F=F_ref=750, W=1, Q=1
      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '2.4',
          finenessF: 750,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.one,
        ),
        BigInt.from(2),
      );
      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '2.5',
          finenessF: 750,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.one,
        ),
        BigInt.from(3),
      );
      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '2.6',
          finenessF: 750,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.one,
        ),
        BigInt.from(3),
      );
    });

    test('very large BigInt-safe monetary value', () {
      final q = BigInt.parse('900000000000000000000000000000000000'); // 36 digits
      final c = ZarMeltedQuotationMath.previewConsiderationToman(
        actualAlloyGramsN: '1',
        finenessF: 750,
        referenceFinenessFRef: 750,
        referenceWeightGramsWRef: '1',
        quotationTomanQ: q,
      );
      expect(c, q);
      expect(c.toString().length, lessThanOrEqualTo(38));
    });

    test('changed-payload fingerprint negative; identity lock after accept', () {
      final a = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'fp1',
        actualAlloyGramsN: '100',
        finenessF: 740,
        quotationTomanQ: BigInt.from(3000000),
        referenceWeightGramsWRef: '1',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: DateTime.utc(2026, 12, 18, 10),
      );
      final b = a.withIdentityFields(finenessF: 741);
      expect(b.contentFingerprint, isNot(a.contentFingerprint));
      final accepted = a.accept(
        agreedConsiderationToman: a.previewConsiderationToman,
        acceptedAt: DateTime.utc(2026, 12, 18, 11),
      );
      expect(
        () => accepted.withIdentityFields(finenessF: 741),
        throwsFormatException,
      );
      final forged = Map<String, Object?>.from(accepted.toMap())
        ..['finenessF'] = 741;
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(forged),
        throwsFormatException,
      );
    });

    test('unsupported currency / empty source reject', () {
      final good = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'cur',
        actualAlloyGramsN: '100',
        finenessF: 740,
        quotationTomanQ: BigInt.from(3000000),
        referenceWeightGramsWRef: '1',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: DateTime.utc(2026, 12, 18, 10),
      );
      final map = good.toMap()..['quoteCurrency'] = 'USD';
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(map),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedQuotationEnvelope.preview(
          quoteId: 'x',
          actualAlloyGramsN: '100',
          finenessF: 740,
          quotationTomanQ: BigInt.from(3000000),
          referenceWeightGramsWRef: '1',
          referenceFinenessFRef: 750,
          referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
          quoteSource: '  ',
          quotedAt: DateTime.utc(2026, 12, 18, 10),
        ),
        throwsFormatException,
      );
    });
  });

  group('C2 zero financial effect + Q7 command boundary', () {
    Future<({ZarAccountingSqlite db, ZarPersistentAccountingRepository repo})>
        populated() async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-a',
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'owner-1');
      db.saveIndustryConfig(
        'ws-a',
        ZarWorkspaceCapabilities.meltedGoldOnly(fineness: '750').toMap(),
      );
      final perms = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-a',
      );
      final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
      final buy = cmds.postPurchaseAgreement(
        permissions: perms,
        workspaceId: 'ws-a',
        personId: 'sup-1',
        asset: ZarAssetIdentity.gold(fineness: '750'),
        quantity: '100',
        amountToman: BigInt.from(1000000000),
        actorId: 'owner-1',
        effectiveAt: DateTime.utc(2026, 12, 1),
        tradeId: 't-c2-base',
        idempotencyKey: 'ik-c2-agree',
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
        idempotencyKey: 'ik-c2-dlv',
      );
      expect(dlv.allowed, isTrue, reason: dlv.denialFa);
      final lots = ZarMeltedLotRepository(db, workspaceId: 'ws-a');
      lots.createLot(
        record: ZarMeltedLotRecord(
          workspaceId: 'ws-a',
          lotId: 'lotC2',
          economicAssetKey: 'gold:750',
          observationalAlloyGrams: '100.000',
          declaredFineness: '750',
          ownership: ZarOwnershipKind.owned,
          cashboxId: 'main',
          actorId: 'owner-1',
          createdAt: DateTime.utc(2026, 12, 18, 10),
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-c2-pending',
          lotId: 'lotC2',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.pending,
          actorId: 'owner-1',
          recordedAt: DateTime.utc(2026, 12, 18, 10, 4),
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      lots.appendAssay(
        record: ZarMeltedAssayRecord(
          workspaceId: 'ws-a',
          assayId: 'as-c2-1',
          lotId: 'lotC2',
          declaredFinenessContext: '750',
          status: ZarMeltedAssayStatus.confirmed,
          actorId: 'owner-1',
          assayedFineness: '740',
          recordedAt: DateTime.utc(2026, 12, 18, 10, 5),
          assayAt: DateTime.utc(2026, 12, 18, 10, 5),
          assayCode: 'ENG-C2',
          assayLab: 'lab-c2',
        ),
        actorId: 'owner-1',
        trustedPermissions: perms,
      );
      return (db: db, repo: repo);
    }

    test('quote calc / envelope accept leave financial+C1 freeze unchanged',
        () async {
      final h = await populated();
      final before = _financialFreeze(h.db, h.repo);
      final lotsBefore = _meltedLotsCanonical(h.db, 'ws-a');
      final assaysBefore = _meltedAssaysCanonical(h.db, 'ws-a');
      expect(h.repo.memoryStore.events, isNotEmpty);
      expect(h.repo.memoryStore.journals, isNotEmpty);
      expect(h.repo.memoryStore.obligations, isNotEmpty);
      expect(h.repo.memoryStore.costLayers, isNotEmpty);
      final outbox = before['outbox'];
      expect(outbox, isA<List>());
      expect(outbox as List<dynamic>, isNotEmpty);
      final firstOutbox = Map<String, Object?>.from(outbox.first as Map);
      expect(
        jsonDecode(firstOutbox['payload_json'] as String),
        containsPair('command', isA<Map>()),
      );
      expect(
        ((jsonDecode(firstOutbox['payload_json'] as String) as Map)['command']
            as Map)['workspaceId'],
        'ws-a',
      );
      expect(jsonDecode(lotsBefore), isNotEmpty);
      expect(jsonDecode(assaysBefore), isNotEmpty);

      ZarMeltedQuotationMath.previewConsiderationToman(
        actualAlloyGramsN: '100',
        finenessF: 740,
        referenceFinenessFRef: 750,
        referenceWeightGramsWRef: '1',
        quotationTomanQ: BigInt.from(3000000),
      );
      ZarMeltedQuotationMath.equivalentGramsDisplay(
        actualAlloyGrams: '100',
        fineness: 740,
        referenceFineness: 750,
      );
      ZarMeltedQuotationMath.physicalMithqalToGrams('2.5');
      final env = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'freeze',
        actualAlloyGramsN: '100',
        finenessF: 740,
        quotationTomanQ: BigInt.from(3000000),
        referenceWeightGramsWRef: '1',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: DateTime.utc(2026, 12, 18, 10),
      ).accept(
        agreedConsiderationToman: BigInt.from(295000000),
        negotiationNote: 'مذاکره',
        acceptedAt: DateTime.utc(2026, 12, 18, 11),
      );
      expect(env.agreedConsiderationToman, BigInt.from(295000000));

      expect(_financialFreeze(h.db, h.repo), before);
      expect(_meltedLotsCanonical(h.db, 'ws-a'), lotsBefore);
      expect(_meltedAssaysCanonical(h.db, 'ws-a'), assaysBefore);
      expect(e1c5DurableCanonical(h.db, 'ws-a'), before['durable']);
      final restored = ZarMeltedQuotationEnvelope.fromMap(env.toMap());
      expect(restored.contentFingerprint, env.contentFingerprint);
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(
          Map<String, Object?>.from(env.toMap())
            ..['quotationTomanQ'] = 3000000,
        ),
        throwsFormatException,
      );
      expect(_financialFreeze(h.db, h.repo), before);
      expect(_meltedLotsCanonical(h.db, 'ws-a'), lotsBefore);
      expect(_meltedAssaysCanonical(h.db, 'ws-a'), assaysBefore);
      h.db.close();
    });

    test('Q7 agreed amount at canonical financial command (separate from quote)',
        () async {
      final dir = await Directory.systemTemp.createTemp('e2c2-q7-');
      final path = '${dir.path}/acct.db';
      late Map<String, Object?> quoteMap;
      late String lotsAfter;
      late String assaysAfter;
      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        final repo = ZarPersistentAccountingRepository(
          db: db,
          workspaceId: 'ws-a',
          enqueueOutbox: true,
        );
        repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'owner-1');
        db.saveIndustryConfig(
          'ws-a',
          ZarWorkspaceCapabilities.meltedGoldOnly(fineness: '750').toMap(),
        );
        final perms = ZarUserPermissionSnapshot.localOwner(
          userId: 'owner-1',
          workspaceId: 'ws-a',
        );
        final cmds = ZarFinancialCommands(writer: ZarCanonicalLiveWriter(repo));
        final baseline = cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: 'ws-a',
          personId: 'sup-1',
          asset: ZarAssetIdentity.gold(fineness: '750'),
          quantity: '100',
          amountToman: BigInt.from(1000000000),
          actorId: 'owner-1',
          effectiveAt: DateTime.utc(2026, 12, 1),
          tradeId: 't-c2-base',
          idempotencyKey: 'ik-c2-agree',
        );
        expect(baseline.allowed, isTrue, reason: baseline.denialFa);
        final obl = baseline.value!.obligationsCreated.firstWhere(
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
          idempotencyKey: 'ik-c2-dlv',
        );
        expect(dlv.allowed, isTrue, reason: dlv.denialFa);
        final lots = ZarMeltedLotRepository(db, workspaceId: 'ws-a');
        lots.createLot(
          record: ZarMeltedLotRecord(
            workspaceId: 'ws-a',
            lotId: 'lotC2',
            economicAssetKey: 'gold:750',
            observationalAlloyGrams: '100.000',
            declaredFineness: '750',
            ownership: ZarOwnershipKind.owned,
            cashboxId: 'main',
            actorId: 'owner-1',
            createdAt: DateTime.utc(2026, 12, 18, 10),
          ),
          actorId: 'owner-1',
          trustedPermissions: perms,
        );
        lots.appendAssay(
          record: ZarMeltedAssayRecord(
            workspaceId: 'ws-a',
            assayId: 'as-c2-pending',
            lotId: 'lotC2',
            declaredFinenessContext: '750',
            status: ZarMeltedAssayStatus.pending,
            actorId: 'owner-1',
            recordedAt: DateTime.utc(2026, 12, 18, 10, 4),
          ),
          actorId: 'owner-1',
          trustedPermissions: perms,
        );
        lots.appendAssay(
          record: ZarMeltedAssayRecord(
            workspaceId: 'ws-a',
            assayId: 'as-c2-1',
            lotId: 'lotC2',
            declaredFinenessContext: '750',
            status: ZarMeltedAssayStatus.confirmed,
            actorId: 'owner-1',
            assayedFineness: '740',
            recordedAt: DateTime.utc(2026, 12, 18, 10, 5),
            assayAt: DateTime.utc(2026, 12, 18, 10, 5),
          ),
          actorId: 'owner-1',
          trustedPermissions: perms,
        );

        final quote = ZarMeltedQuotationEnvelope.preview(
          quoteId: 'q7fin',
          actualAlloyGramsN: '100',
          finenessF: 740,
          quotationTomanQ: BigInt.from(3000000),
          referenceWeightGramsWRef: '1',
          referenceFinenessFRef: 750,
          referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
          quoteSource: 'board',
          quotedAt: DateTime.utc(2026, 12, 18, 10),
        ).accept(
          agreedConsiderationToman: BigInt.from(295000000),
          negotiationNote: 'مذاکره',
          acceptedAt: DateTime.utc(2026, 12, 18, 11),
        );
        quoteMap = quote.toMap();
        final beforePost = _financialFreeze(db, repo);
        expect(quote.agreedConsiderationToman, BigInt.from(295000000));
        expect(_financialFreeze(db, repo), beforePost);

        final buy = cmds.postPurchaseAgreement(
          permissions: perms,
          workspaceId: 'ws-a',
          personId: 'sup-q7',
          asset: ZarAssetIdentity.gold(fineness: '740'),
          quantity: '100',
          amountToman: quote.agreedConsiderationToman!,
          actorId: 'owner-1',
          effectiveAt: DateTime.utc(2026, 12, 18, 12),
          tradeId: 't-c2-q7',
          idempotencyKey: 'ik-c2-q7',
        );
        expect(buy.allowed, isTrue, reason: buy.denialFa);
        expect(quote.previewConsiderationToman, BigInt.from(296000000));
        expect(quote.agreedConsiderationToman, BigInt.from(295000000));

        final moneyObl = buy.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'currency:TOMAN',
        );
        final goldObl = buy.value!.obligationsCreated.firstWhere(
          (o) => o.assetIdentity.key == 'gold:740',
        );
        expect(moneyObl.originalQuantity, '295000000');
        expect(moneyObl.totalConsiderationToman, '295000000');
        expect(goldObl.originalQuantity, '100');
        expect(goldObl.totalConsiderationToman, '295000000');
        expect(
          buy.value!.obligationsCreated.any(
            (o) => o.totalConsiderationToman == '296000000',
          ),
          isFalse,
        );

        final deliver = cmds.postDelivery(
          permissions: perms,
          workspaceId: 'ws-a',
          obligationId: goldObl.obligationId,
          quantity: '100',
          cashboxId: 'main',
          actorId: 'owner-1',
          effectiveAt: DateTime.utc(2026, 12, 18, 13),
          idempotencyKey: 'ik-c2-q7-dlv',
        );
        expect(deliver.allowed, isTrue, reason: deliver.denialFa);
        expect(deliver.value!.journals, isNotEmpty);
        final journalAmounts = <BigInt>{
          for (final j in deliver.value!.journals)
            for (final line in j.lines) ...[line.debitToman, line.creditToman],
        };
        expect(journalAmounts, contains(BigInt.from(295000000)));
        expect(journalAmounts, isNot(contains(BigInt.from(296000000))));
        final payable = repo.memoryStore.obligations.values.where(
          (o) =>
              o.linkedTradeId == 't-c2-q7' &&
              o.assetIdentity.key == 'currency:TOMAN' &&
              o.isRecognizedPayable,
        );
        expect(payable, isNotEmpty);
        expect(payable.first.originalQuantity, '295000000');
        expect(payable.first.remainingQuantity, '295000000');

        lotsAfter = _meltedLotsCanonical(db, 'ws-a');
        assaysAfter = _meltedAssaysCanonical(db, 'ws-a');
        db.close();
      }

      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        final repo = ZarPersistentAccountingRepository(
          db: db,
          workspaceId: 'ws-a',
          enqueueOutbox: true,
        );
        repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'owner-1');
        final restoredQuote = ZarMeltedQuotationEnvelope.fromMap(quoteMap);
        expect(restoredQuote.agreedConsiderationToman, BigInt.from(295000000));
        expect(restoredQuote.previewConsiderationToman, BigInt.from(296000000));
        final toman = repo.memoryStore.obligations.values.where(
          (o) =>
              o.linkedTradeId == 't-c2-q7' &&
              o.assetIdentity.key == 'currency:TOMAN',
        );
        expect(
          toman.any((o) => o.originalQuantity == '295000000'),
          isTrue,
        );
        expect(
          toman.any((o) => o.originalQuantity == '296000000'),
          isFalse,
        );
        final journalHit = repo.memoryStore.journals.values.any(
          (j) => j.lines.any(
            (l) =>
                l.debitToman == BigInt.from(295000000) ||
                l.creditToman == BigInt.from(295000000),
          ),
        );
        expect(journalHit, isTrue);
        expect(
          repo.memoryStore.journals.values.any(
            (j) => j.lines.any(
              (l) =>
                  l.debitToman == BigInt.from(296000000) ||
                  l.creditToman == BigInt.from(296000000),
            ),
          ),
          isFalse,
        );
        expect(_meltedLotsCanonical(db, 'ws-a'), lotsAfter);
        expect(_meltedAssaysCanonical(db, 'ws-a'), assaysAfter);
        db.close();
      }
      await dir.delete(recursive: true);
    });
  });

  group('C2 residual R1–R3', () {
    ZarMeltedQuotationEnvelope q1Preview() => ZarMeltedQuotationEnvelope.preview(
          quoteId: 'r1',
          actualAlloyGramsN: '100',
          finenessF: 740,
          quotationTomanQ: BigInt.from(3000000),
          referenceWeightGramsWRef: '1',
          referenceFinenessFRef: 750,
          referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
          quoteSource: 'board',
          quotedAt: DateTime.utc(2026, 12, 18, 10),
        );

    test('R1 identical JSON roundtrip including >JS-safe money', () {
      final q = BigInt.parse('9007199254740993');
      final env = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'js-safe',
        actualAlloyGramsN: '1',
        finenessF: 750,
        quotationTomanQ: q,
        referenceWeightGramsWRef: '1',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: DateTime.utc(2026, 12, 18, 10),
      );
      final encoded = jsonEncode(env.toMap());
      final decoded = Map<String, Object?>.from(jsonDecode(encoded) as Map);
      final restored = ZarMeltedQuotationEnvelope.fromMap(decoded);
      expect(jsonEncode(restored.toMap()), encoded);
      expect(restored.quotationTomanQ, q);
      expect(restored.previewConsiderationToman, q);
    });

    test('R1 malformed equivalent wire rejected even with retained fingerprint',
        () {
      final env = q1Preview();
      final good = env.toMap();
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(
          Map<String, Object?>.from(good)..['quotationTomanQ'] = 3000000,
        ),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(
          Map<String, Object?>.from(good)..['actualAlloyGramsN'] = 100,
        ),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(
          Map<String, Object?>.from(good)..['finenessF'] = '740',
        ),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(
          Map<String, Object?>.from(good)..['actualAlloyGramsN'] = '100.0',
        ),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(
          Map<String, Object?>.from(good)..['quotationTomanQ'] = '03000000',
        ),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(
          Map<String, Object?>.from(good)
            ..['quotedAt'] = '2026-12-18T10:00:00Z',
        ),
        throwsFormatException,
      );
    });

    test('R1 unknown policy rejected even with recomputed fingerprint', () {
      expect(
        () => ZarMeltedQuotationEnvelope.preview(
          quoteId: 'pol',
          actualAlloyGramsN: '100',
          finenessF: 740,
          quotationTomanQ: BigInt.from(3000000),
          referenceWeightGramsWRef: '1',
          referenceFinenessFRef: 750,
          referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
          quoteSource: 'board',
          quotedAt: DateTime.utc(2026, 12, 18, 10),
          roundingPolicyVersion: 'unknown',
        ),
        throwsFormatException,
      );
      final env = q1Preview();
      final forged = Map<String, Object?>.from(env.toMap())
        ..['roundingPolicyVersion'] = 'unknown';
      final body = Map<String, Object?>.from(forged)..remove('contentFingerprint');
      forged['contentFingerprint'] =
          ZarCanonicalAccountingCommand.fingerprintEnvelope(body);
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(forged),
        throwsFormatException,
      );
    });

    test('R1 equal-preview identity/source change with stale fingerprint', () {
      final a = q1Preview();
      final b = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'r1',
        actualAlloyGramsN: '100',
        finenessF: 740,
        quotationTomanQ: BigInt.from(3000000),
        referenceWeightGramsWRef: '1',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'other-board',
        quotedAt: DateTime.utc(2026, 12, 18, 10),
      );
      expect(b.previewConsiderationToman, a.previewConsiderationToman);
      expect(b.contentFingerprint, isNot(a.contentFingerprint));
      final stale = Map<String, Object?>.from(b.toMap())
        ..['contentFingerprint'] = a.contentFingerprint;
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(stale),
        throwsFormatException,
      );
    });

    test('R2 physical mithqal label requires exact 4.6083 g', () {
      expect(
        () => ZarMeltedQuotationEnvelope.preview(
          quoteId: 'r2a',
          actualAlloyGramsN: '100',
          finenessF: 740,
          quotationTomanQ: BigInt.from(3000000),
          referenceWeightGramsWRef: '2',
          referenceFinenessFRef: 750,
          referenceBasis: ZarMeltedQuoteReferenceBasis.physicalMithqalLabeled,
          quoteSource: 'board',
          quotedAt: DateTime.utc(2026, 12, 18, 10),
        ),
        throwsFormatException,
      );
      expect(
        () => ZarMeltedQuotationEnvelope.preview(
          quoteId: 'r2b',
          actualAlloyGramsN: '100',
          finenessF: 740,
          quotationTomanQ: BigInt.from(3000000),
          referenceWeightGramsWRef: '4.6',
          referenceFinenessFRef: 750,
          referenceBasis: ZarMeltedQuoteReferenceBasis.physicalMithqalLabeled,
          quoteSource: 'board',
          quotedAt: DateTime.utc(2026, 12, 18, 10),
        ),
        throwsFormatException,
      );
      final grams = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'r2c',
        actualAlloyGramsN: '100',
        finenessF: 740,
        quotationTomanQ: BigInt.from(13824900),
        referenceWeightGramsWRef: '2',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: DateTime.utc(2026, 12, 18, 10),
      );
      final forged = Map<String, Object?>.from(grams.toMap())
        ..['referenceBasis'] = 'physicalMithqalLabeled';
      final body = Map<String, Object?>.from(forged)..remove('contentFingerprint');
      forged['contentFingerprint'] =
          ZarCanonicalAccountingCommand.fingerprintEnvelope(body);
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(forged),
        throwsFormatException,
      );
      final ok = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'r2ok',
        actualAlloyGramsN: '100',
        finenessF: 740,
        quotationTomanQ: BigInt.from(13824900),
        referenceWeightGramsWRef: '4.6083',
        referenceFinenessFRef: 750,
        referenceBasis: ZarMeltedQuoteReferenceBasis.physicalMithqalLabeled,
        quoteSource: 'board',
        quotedAt: DateTime.utc(2026, 12, 18, 10),
      );
      expect(ok.previewConsiderationToman, BigInt.from(296000000));
      expect(
        ZarMeltedQuotationEnvelope.fromMap(ok.toMap()).referenceWeightGramsWRef,
        '4.6083',
      );
    });

    test('R3 nonterminating rational is exact 1/3 not a 24-decimal approx', () {
      final exact = ZarMeltedQuotationMath.exactConsiderationRational(
        actualAlloyGramsN: '1',
        finenessF: 1,
        referenceFinenessFRef: 3,
        referenceWeightGramsWRef: '1',
        quotationTomanQ: BigInt.one,
      );
      expect(exact.numerator, BigInt.one);
      expect(exact.denominator, BigInt.from(3));
      expect(exact.terminatingDecimalString, isNull);
      expect(exact.toString(), '1/3');
      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '1',
          finenessF: 1,
          referenceFinenessFRef: 3,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.from(10),
        ),
        BigInt.from(3),
      );
    });

    test('R3 high-precision half-boundary does not change single money round',
        () {
      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '2.499999999999',
          finenessF: 750,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.one,
        ),
        BigInt.from(2),
      );
      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '2.5',
          finenessF: 750,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.one,
        ),
        BigInt.from(3),
      );
      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '2.500000000001',
          finenessF: 750,
          referenceFinenessFRef: 750,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.one,
        ),
        BigInt.from(3),
      );
      final below = ZarMeltedQuotationMath.exactConsiderationRational(
        actualAlloyGramsN: '2.499999999999',
        finenessF: 750,
        referenceFinenessFRef: 750,
        referenceWeightGramsWRef: '1',
        quotationTomanQ: BigInt.one,
      );
      expect(below.terminatingDecimalString, '2.499999999999');
    });

    test('R1a zero-rounded preview survives canonical JSON roundtrip', () {
      final exact = ZarMeltedQuotationMath.exactConsiderationRational(
        actualAlloyGramsN: '1',
        finenessF: 1,
        referenceFinenessFRef: 3,
        referenceWeightGramsWRef: '1',
        quotationTomanQ: BigInt.one,
      );
      expect(exact.numerator, BigInt.one);
      expect(exact.denominator, BigInt.from(3));
      final preview = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'r1a-preview',
        actualAlloyGramsN: '1',
        finenessF: 1,
        quotationTomanQ: BigInt.one,
        referenceWeightGramsWRef: '1',
        referenceFinenessFRef: 3,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: DateTime.utc(2026, 12, 18, 10),
      );
      expect(preview.previewConsiderationToman, BigInt.zero);
      expect(preview.toMap()['previewConsiderationToman'], '0');
      final decoded = Map<String, Object?>.from(
        jsonDecode(jsonEncode(preview.toMap())) as Map,
      );
      final restored = ZarMeltedQuotationEnvelope.fromMap(decoded);
      expect(restored.previewConsiderationToman, BigInt.zero);
      expect(restored.contentFingerprint, preview.contentFingerprint);

      final accepted = preview.accept(
        agreedConsiderationToman: BigInt.one,
        negotiationNote: 'مذاکره روی پیش‌نمایش صفرگرد',
        acceptedAt: DateTime.utc(2026, 12, 18, 11),
      );
      expect(accepted.agreedConsiderationToman, BigInt.one);
      expect(accepted.previewConsiderationToman, BigInt.zero);
      final acceptedDecoded = Map<String, Object?>.from(
        jsonDecode(jsonEncode(accepted.toMap())) as Map,
      );
      final acceptedRestored =
          ZarMeltedQuotationEnvelope.fromMap(acceptedDecoded);
      expect(acceptedRestored.agreedConsiderationToman, BigInt.one);
      expect(acceptedRestored.previewConsiderationToman, BigInt.zero);
      expect(acceptedRestored.contentFingerprint, accepted.contentFingerprint);
    });

    test('R1a malformed zero preview and zero Q/agreed remain rejected', () {
      final preview = ZarMeltedQuotationEnvelope.preview(
        quoteId: 'r1a-neg',
        actualAlloyGramsN: '1',
        finenessF: 1,
        quotationTomanQ: BigInt.one,
        referenceWeightGramsWRef: '1',
        referenceFinenessFRef: 3,
        referenceBasis: ZarMeltedQuoteReferenceBasis.explicitGrams,
        quoteSource: 'board',
        quotedAt: DateTime.utc(2026, 12, 18, 10),
      );
      void rejectPreview(Object? raw) {
        final forged = Map<String, Object?>.from(preview.toMap())
          ..['previewConsiderationToman'] = raw;
        final body = Map<String, Object?>.from(forged)
          ..remove('contentFingerprint');
        forged['contentFingerprint'] =
            ZarCanonicalAccountingCommand.fingerprintEnvelope(body);
        expect(
          () => ZarMeltedQuotationEnvelope.fromMap(forged),
          throwsFormatException,
        );
      }

      rejectPreview(0);
      rejectPreview('00');
      rejectPreview('-0');
      rejectPreview('0.0');

      final zeroQ = Map<String, Object?>.from(preview.toMap())
        ..['quotationTomanQ'] = '0';
      final zeroQBody = Map<String, Object?>.from(zeroQ)
        ..remove('contentFingerprint');
      zeroQ['contentFingerprint'] =
          ZarCanonicalAccountingCommand.fingerprintEnvelope(zeroQBody);
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(zeroQ),
        throwsFormatException,
      );

      expect(
        () => preview.accept(agreedConsiderationToman: BigInt.zero),
        throwsFormatException,
      );
      final zeroAgreed = Map<String, Object?>.from(
        preview.accept(
          agreedConsiderationToman: BigInt.one,
          negotiationNote: 'توافق مثبت',
          acceptedAt: DateTime.utc(2026, 12, 18, 11),
        ).toMap(),
      )..['agreedConsiderationToman'] = '0';
      final zeroAgreedBody = Map<String, Object?>.from(zeroAgreed)
        ..remove('contentFingerprint');
      zeroAgreed['contentFingerprint'] =
          ZarCanonicalAccountingCommand.fingerprintEnvelope(zeroAgreedBody);
      expect(
        () => ZarMeltedQuotationEnvelope.fromMap(zeroAgreed),
        throwsFormatException,
      );

      expect(
        ZarMeltedQuotationMath.previewConsiderationToman(
          actualAlloyGramsN: '1',
          finenessF: 1,
          referenceFinenessFRef: 2,
          referenceWeightGramsWRef: '1',
          quotationTomanQ: BigInt.one,
        ),
        BigInt.one,
      );
    });
  });
}

/// Test-only Q3-neg witness. Not a production money API.
BigInt _forbiddenPrematureDisplayRoundMoney({
  required String actualAlloyGramsN,
  required int finenessF,
  required int referenceFinenessFRef,
  required BigInt quotationTomanQ,
}) {
  final display = ZarMeltedQuotationMath.equivalentGramsDisplay(
    actualAlloyGrams: actualAlloyGramsN,
    fineness: finenessF,
    referenceFineness: referenceFinenessFRef,
  );
  final approx = ZarExactDecimal.parse(display);
  final product = approx.multiply(
    ZarExactDecimal.parse(quotationTomanQ.toString()),
  );
  return ZarManufacturedPricingCalculator.roundHalfUpToman(product);
}
