import 'dart:io';

import 'package:flutter_app/application/accounting/zar_financial_commands.dart';
import 'package:flutter_app/data/local/zar_accounting_sqlite.dart';
import 'package:flutter_app/data/local/zar_persistent_accounting_repository.dart';
import 'package:flutter_app/domain/accounting/zar_accounting.dart';
import 'package:flutter_app/domain/industry/zar_security_permissions.dart';
import 'package:flutter_app/domain/zar_domain_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'e1_c5_parity_support.dart';

/// Independent expected literals (oracles) — not derived from the calculator.
abstract final class _E2B2Oracle {
  static final materialA = BigInt.from(12000000);
  static final labourA = BigInt.from(800000);
  static final totalA = BigInt.from(12800000);

  static final materialB = BigInt.from(15000000);
  static final labourB = BigInt.from(1000000);
  static final totalB = BigInt.from(16000000);

  static final materialC = BigInt.from(20000000);
  static final labourC = BigInt.from(2000000);
  static final totalC = BigInt.from(22000000);

  static final materialD = BigInt.from(29600000);

  static final halfUp = BigInt.from(10000001);

  static final line1 = BigInt.from(5000000);
  static final line2 = BigInt.from(5000001);

  static final markupG = BigInt.from(1000000);

  static final stoneH = BigInt.from(500000);

  static final preTaxI = BigInt.from(18000000);
  static final taxI = BigInt.from(1800000);
  static final previewI = BigInt.from(19800000);
}

void main() {
  setUp(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
    ZarAccountingFeatureFlags.enableFoundationForIsolatedTests();
  });

  tearDown(() {
    ZarAccountingFeatureFlags.resetToSafeDefaults();
  });

  ZarManufacturedPieceRecord sealedPiece({
    String pieceId = 'pA',
    String n = '4.000',
    String f = '750',
  }) {
    final p = ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: n,
      fineness: f,
    );
    return ZarManufacturedPieceRecord(
      workspaceId: 'ws-a',
      identity: ZarAssetIdentity.manufacturedPiece(pieceId),
      pieceCount: 1,
      grossGrams: '5.000',
      nonMetalGrams: '1.000',
      netAlloyGrams: n,
      fineness: f,
      pureMetalGrams: p,
      ownership: ZarOwnershipKind.owned,
      cashboxId: 'main',
    );
  }

  group('E2-B2 independent numerical fixtures', () {
    test('A weight labour', () {
      // Independent: 4*750*3000000/750 = 12000000; labour 4*200000 = 800000.
      expect(_E2B2Oracle.materialA, BigInt.from(12000000));
      expect(_E2B2Oracle.labourA, BigInt.from(800000));
      expect(_E2B2Oracle.totalA, BigInt.from(12800000));
      final r = ZarManufacturedPricingCalculator.compute(
        ZarManufacturedPricingInput(
          identity: ZarAssetIdentity.manufacturedPiece('pA'),
          netAlloyGrams: '4',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(3000000),
          labourMode: ZarManufacturedLabourMode.weight,
          labourRateTomanPerGram: BigInt.from(200000),
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      expect(r.materialRefToman, _E2B2Oracle.materialA);
      expect(r.labourToman, _E2B2Oracle.labourA);
      expect(r.preTaxCommercialToman, _E2B2Oracle.totalA);
      expect(r.taxInclusivePreviewToman, _E2B2Oracle.totalA);
    });

    test('B fixed labour', () {
      final r = ZarManufacturedPricingCalculator.compute(
        ZarManufacturedPricingInput(
          identity: ZarAssetIdentity.manufacturedPiece('pB'),
          netAlloyGrams: '5',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(3000000),
          labourMode: ZarManufacturedLabourMode.fixed,
          labourFixedToman: _E2B2Oracle.labourB,
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      expect(r.materialRefToman, _E2B2Oracle.materialB);
      expect(r.labourToman, _E2B2Oracle.labourB);
      expect(r.preTaxCommercialToman, _E2B2Oracle.totalB);
    });

    test('C percentage labour', () {
      // Independent oracle: material base 20_000_000; 10% labour = 2_000_000.
      // Inputs chosen so M_ref = 20_000_000 (N=20, R=1_000_000 at F=F_ref).
      final r = ZarManufacturedPricingCalculator.compute(
        ZarManufacturedPricingInput(
          identity: ZarAssetIdentity.manufacturedPiece('pC'),
          netAlloyGrams: '20',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(1000000),
          labourMode: ZarManufacturedLabourMode.percent,
          labourPercent: ZarExactDecimal.parse('10'),
          labourPercentBase: ZarManufacturedPercentBase.materialRef,
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      expect(r.materialRefToman, _E2B2Oracle.materialC);
      expect(r.labourToman, _E2B2Oracle.labourC);
      expect(r.preTaxCommercialToman, _E2B2Oracle.totalC);
    });

    test('D fineness normalization', () {
      final r = ZarManufacturedPricingCalculator.compute(
        ZarManufacturedPricingInput(
          identity: ZarAssetIdentity.manufacturedPiece('pD'),
          netAlloyGrams: '10',
          fineness: '740',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(3000000),
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      expect(r.materialRefToman, _E2B2Oracle.materialD);
    });

    test('E half-toman rounding', () {
      // 1*1*20000001/2 = 10000000.5 → 10000001
      final m = ZarManufacturedPricingCalculator.materialRefToman(
        netAlloyGrams: '1',
        fineness: '1',
        referenceFineness: '2',
        referenceRateTomanPerGram: BigInt.from(20000001),
      );
      expect(m, _E2B2Oracle.halfUp);
    });

    test('F multi-line residual', () {
      final lines = ZarManufacturedPricingCalculator.allocateLinesWithResidual(
        authoritativeTotal: _E2B2Oracle.halfUp,
        provisionalLineAmounts: [
          _E2B2Oracle.line1,
          _E2B2Oracle.line1,
        ],
      );
      expect(lines, [_E2B2Oracle.line1, _E2B2Oracle.line2]);
      expect(lines.fold<BigInt>(BigInt.zero, (a, b) => a + b), _E2B2Oracle.halfUp);
    });

    test('G seller markup 5%', () {
      final r = ZarManufacturedPricingCalculator.compute(
        ZarManufacturedPricingInput(
          identity: ZarAssetIdentity.manufacturedPiece('pG'),
          netAlloyGrams: '20',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(1000000),
          markupMode: ZarManufacturedMarkupMode.percent,
          markupPercent: ZarExactDecimal.parse('5'),
          markupPercentBase: ZarManufacturedPercentBase.materialRef,
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      expect(r.materialRefToman, BigInt.from(20000000));
      expect(r.markupToman, _E2B2Oracle.markupG);
    });

    test('H non-metal commercial value', () {
      final r = ZarManufacturedPricingCalculator.compute(
        ZarManufacturedPricingInput(
          identity: ZarAssetIdentity.manufacturedPiece('pH'),
          netAlloyGrams: '4',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(3000000),
          nonMetalCommercialToman: _E2B2Oracle.stoneH,
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      expect(r.materialRefToman, BigInt.from(12000000));
      expect(r.nonMetalCommercialToman, _E2B2Oracle.stoneH);
      expect(r.preTaxCommercialToman, BigInt.from(12500000));
    });

    test('I hypothetical tax preview — no posting claim', () {
      final r = ZarManufacturedPricingCalculator.compute(
        ZarManufacturedPricingInput(
          identity: ZarAssetIdentity.manufacturedPiece('pI'),
          netAlloyGrams: '20',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(1000000),
          discountToman: BigInt.from(2000000),
          taxPreviewMode: ZarManufacturedTaxPreviewMode.percent,
          taxPreviewPercent: ZarExactDecimal.parse('10'),
          taxPolicyVersion: 'tax-preview-v1',
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      expect(r.preTaxCommercialToman, _E2B2Oracle.preTaxI);
      expect(r.hypotheticalTaxToman, _E2B2Oracle.taxI);
      expect(r.taxInclusivePreviewToman, _E2B2Oracle.previewI);
      expect(r.isHypotheticalTaxPreview, isTrue);
      expect(r.toMap()['notPostedTaxLiability'], isTrue);
      expect(r.toMap()['notFinancialSale'], isTrue);
    });

    test('J zero labour markup tax', () {
      final r = ZarManufacturedPricingCalculator.compute(
        ZarManufacturedPricingInput(
          identity: ZarAssetIdentity.manufacturedPiece('pJ'),
          netAlloyGrams: '4',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(3000000),
          labourMode: ZarManufacturedLabourMode.none,
          markupMode: ZarManufacturedMarkupMode.none,
          taxPreviewMode: ZarManufacturedTaxPreviewMode.none,
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      expect(r.labourToman, BigInt.zero);
      expect(r.markupToman, BigInt.zero);
      expect(r.hypotheticalTaxToman, BigInt.zero);
      expect(r.preTaxCommercialToman, BigInt.from(12000000));
    });

    test('K invalid discount / bases / monetary inputs', () {
      expect(
        () => ZarManufacturedPricingCalculator.compute(
          ZarManufacturedPricingInput(
            identity: ZarAssetIdentity.manufacturedPiece('pK'),
            netAlloyGrams: '4',
            fineness: '750',
            referenceFineness: '750',
            referenceRateTomanPerGram: BigInt.from(3000000),
            discountToman: BigInt.from(99999999),
            pricingPolicyVersion: 'pp-v1',
          ),
        ),
        throwsFormatException,
      );
      expect(
        () => ZarManufacturedPricingCalculator.compute(
          ZarManufacturedPricingInput(
            identity: ZarAssetIdentity.manufacturedPiece('pK2'),
            netAlloyGrams: '4',
            fineness: '750',
            referenceFineness: '750',
            referenceRateTomanPerGram: BigInt.from(3000000),
            labourMode: ZarManufacturedLabourMode.percent,
            labourPercent: ZarExactDecimal.parse('10'),
            // missing base
            pricingPolicyVersion: 'pp-v1',
          ),
        ),
        throwsFormatException,
      );
      expect(
        () => ZarManufacturedPricingCalculator.materialRefToman(
          netAlloyGrams: '-1',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(1),
        ),
        throwsFormatException,
      );
    });

    test('L high-precision fineness + rounding boundary', () {
      final m = ZarManufacturedPricingCalculator.materialRefToman(
        netAlloyGrams: '1',
        fineness: '333.5',
        referenceFineness: '750',
        referenceRateTomanPerGram: BigInt.from(3000000),
      );
      // Independent: round_half_up(1*333.5*3000000/750) = round_half_up(1334000) = 1334000
      expect(m, BigInt.from(1334000));
      expect(
        ZarManufacturedPricingCalculator.roundHalfUpToman(
          ZarExactDecimal.parse('10000000.5'),
        ),
        _E2B2Oracle.halfUp,
      );
    });
  });

  group('E2-B2 immutable snapshots + authz + zero side effects', () {
    test('M/N/O/P snapshot immutability authz duplicate reopen', () async {
      final dir = await Directory.systemTemp.createTemp('e2b2-snap-');
      final path = '${dir.path}/acct.db';
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-a',
      );
      final denied = ZarUserPermissionSnapshot.denied('nobody');
      final foreign = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-b',
      );
      final piece = sealedPiece();
      final pricing = ZarManufacturedPricingCalculator.compute(
        ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: piece.netAlloyGrams,
          fineness: piece.fineness,
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(3000000),
          labourMode: ZarManufacturedLabourMode.weight,
          labourRateTomanPerGram: BigInt.from(200000),
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      final snap = zarBuildManufacturedPricingSnapshot(
        workspaceId: 'ws-a',
        snapshotId: 'snap-1',
        sealedPiece: piece,
        pricing: pricing,
        actorId: 'owner-1',
        capturedAt: DateTime.utc(2026, 12, 15),
      );

      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        expect(
          () => db.insertAuthorizedManufacturedPricingSnapshot(
            snapshot: snap,
            actorId: 'nobody',
            trustedPermissions: denied,
            boundWorkspaceId: 'ws-a',
          ),
          throwsFormatException,
        );
        expect(
          () => db.insertAuthorizedManufacturedPricingSnapshot(
            snapshot: snap,
            actorId: 'owner-1',
            trustedPermissions: foreign,
            boundWorkspaceId: 'ws-a',
          ),
          throwsFormatException,
        );
        final saved = db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: snap,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        );
        expect(saved.contentFingerprint, snap.contentFingerprint);

        // Identical replay OK.
        final again = db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: snap,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        );
        expect(again.contentFingerprint, snap.contentFingerprint);

        // Changed content same id rejected.
        final changedPricing = ZarManufacturedPricingCalculator.compute(
          ZarManufacturedPricingInput(
            identity: piece.identity,
            netAlloyGrams: piece.netAlloyGrams,
            fineness: piece.fineness,
            referenceFineness: '750',
            referenceRateTomanPerGram: BigInt.from(3100000), // market move
            labourMode: ZarManufacturedLabourMode.weight,
            labourRateTomanPerGram: BigInt.from(200000),
            pricingPolicyVersion: 'pp-v1',
          ),
        );
        final changed = zarBuildManufacturedPricingSnapshot(
          workspaceId: 'ws-a',
          snapshotId: 'snap-1',
          sealedPiece: piece,
          pricing: changedPricing,
          actorId: 'owner-1',
          capturedAt: DateTime.utc(2026, 12, 15),
        );
        expect(
          () => db.insertAuthorizedManufacturedPricingSnapshot(
            snapshot: changed,
            actorId: 'owner-1',
            trustedPermissions: owner,
            boundWorkspaceId: 'ws-a',
          ),
          throwsFormatException,
        );

        // New snapshot id captures new market rate; prior unchanged.
        final snap2 = zarBuildManufacturedPricingSnapshot(
          workspaceId: 'ws-a',
          snapshotId: 'snap-2',
          sealedPiece: piece,
          pricing: changedPricing,
          actorId: 'owner-1',
          capturedAt: DateTime.utc(2026, 12, 15, 1),
        );
        db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: snap2,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        );
        final prior = db.loadAuthorizedManufacturedPricingSnapshot(
          boundWorkspaceId: 'ws-a',
          snapshotId: 'snap-1',
          actorId: 'owner-1',
          trustedPermissions: owner,
        )!;
        expect(prior.pricing.referenceRateTomanPerGram, BigInt.from(3000000));
        expect(prior.pricing.materialRefToman, _E2B2Oracle.materialA);

        expect(
          () => db.loadAuthorizedManufacturedPricingSnapshot(
            boundWorkspaceId: 'ws-a',
            snapshotId: 'snap-1',
            actorId: 'nobody',
            trustedPermissions: denied,
          ),
          throwsFormatException,
        );
        await db.closeAsync();
      }

      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        final loaded = db.loadAuthorizedManufacturedPricingSnapshot(
          boundWorkspaceId: 'ws-a',
          snapshotId: 'snap-1',
          actorId: 'owner-1',
          trustedPermissions: owner,
        )!;
        expect(loaded.pricing.preTaxCommercialToman, _E2B2Oracle.totalA);
        expect(loaded.pricing.referenceRateTomanPerGram, BigInt.from(3000000));
        await db.closeAsync();
      }
      await dir.delete(recursive: true);
    });

    test('Q pricing/snapshot create has zero financial side effects; posting still denied',
        () async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      final repo = ZarPersistentAccountingRepository(
        db: db,
        workspaceId: 'ws-a',
        enqueueOutbox: true,
      );
      repo.bootstrapLab(cashboxIds: const ['main'], actorId: 'owner-1');
      final cmds = ZarFinancialCommands(
        writer: ZarCanonicalLiveWriter(repo),
      );
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-a',
      );
      final beforeDurable = e1c5DurableCanonical(db, 'ws-a');
      final beforeEvents = repo.memoryStore.events.length;
      final beforeJournals = repo.memoryStore.journals.length;
      final beforeMovements = repo.memoryStore.movements.length;
      final beforeObl = repo.memoryStore.obligations.length;
      final beforeCost = repo.memoryStore.costLayers.length;
      final beforeOutbox = db.rawDatabase.select(
        "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
      ).first['c'] as int;
      final beforeDeals = db.rawDatabase
          .select('SELECT COUNT(*) AS c FROM zar_deals')
          .first['c'] as int;

      final piece = sealedPiece();
      final pricing = ZarManufacturedPricingCalculator.compute(
        ZarManufacturedPricingInput(
          identity: piece.identity,
          netAlloyGrams: piece.netAlloyGrams,
          fineness: piece.fineness,
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(3000000),
          labourMode: ZarManufacturedLabourMode.fixed,
          labourFixedToman: BigInt.from(1000000),
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      final snap = zarBuildManufacturedPricingSnapshot(
        workspaceId: 'ws-a',
        snapshotId: 'snap-fx',
        sealedPiece: piece,
        pricing: pricing,
        actorId: 'owner-1',
      );
      db.insertAuthorizedManufacturedPricingSnapshot(
        snapshot: snap,
        actorId: 'owner-1',
        trustedPermissions: owner,
        boundWorkspaceId: 'ws-a',
      );

      expect(e1c5DurableCanonical(db, 'ws-a'), beforeDurable);
      expect(repo.memoryStore.events.length, beforeEvents);
      expect(repo.memoryStore.journals.length, beforeJournals);
      expect(repo.memoryStore.movements.length, beforeMovements);
      expect(repo.memoryStore.obligations.length, beforeObl);
      expect(repo.memoryStore.costLayers.length, beforeCost);
      expect(
        db.rawDatabase.select(
          "SELECT COUNT(*) AS c FROM zar_sync_outbox_entries WHERE status = 'pending'",
        ).first['c'] as int,
        beforeOutbox,
      );
      expect(
        db.rawDatabase.select('SELECT COUNT(*) AS c FROM zar_deals').first['c']
            as int,
        beforeDeals,
      );

      final buy = cmds.postPurchaseAgreement(
        permissions: owner,
        workspaceId: 'ws-a',
        personId: 'sup-1',
        asset: piece.identity,
        quantity: '4.000',
        amountToman: BigInt.from(12800000),
        actorId: 'owner-1',
        effectiveAt: DateTime.utc(2026, 12, 15),
        tradeId: 't-b2-mgold',
      );
      expect(buy.allowed, isFalse);
      expect(buy.denialCode, 'manufactured_financial_unavailable');
      expect(e1c5DurableCanonical(db, 'ws-a'), beforeDurable);

      // Rejected calc leaves durable unchanged.
      expect(
        () => ZarManufacturedPricingCalculator.compute(
          ZarManufacturedPricingInput(
            identity: piece.identity,
            netAlloyGrams: piece.netAlloyGrams,
            fineness: piece.fineness,
            referenceFineness: '750',
            referenceRateTomanPerGram: BigInt.from(3000000),
            discountToman: BigInt.from(999999999),
            pricingPolicyVersion: 'pp-v1',
          ),
        ),
        throwsFormatException,
      );
      expect(e1c5DurableCanonical(db, 'ws-a'), beforeDurable);

      await db.closeAsync();
    });
  });
}
