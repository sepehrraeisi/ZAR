import 'dart:convert';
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

  /// > JS MAX_SAFE_INTEGER (2^53-1)
  static final beyondJsSafe = BigInt.parse('9007199254740993');

  /// > signed 64-bit max
  static final beyondI64 = BigInt.parse('9223372036854775808');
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
    String workspaceId = 'ws-a',
    String pieceId = 'pA',
    String n = '4.000',
    String f = '750',
    String gross = '5.000',
    String nonMetal = '1.000',
  }) {
    final p = ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: n,
      fineness: f,
    );
    return ZarManufacturedPieceRecord(
      workspaceId: workspaceId,
      identity: ZarAssetIdentity.manufacturedPiece(pieceId),
      pieceCount: 1,
      grossGrams: gross,
      nonMetalGrams: nonMetal,
      netAlloyGrams: n,
      fineness: f,
      pureMetalGrams: p,
      ownership: ZarOwnershipKind.owned,
      cashboxId: 'main',
    );
  }

  ZarManufacturedPricingInput weightLabourInput({
    required ZarAssetIdentity identity,
    String n = '4',
    String f = '750',
    BigInt? rate,
  }) {
    return ZarManufacturedPricingInput(
      identity: identity,
      netAlloyGrams: n,
      fineness: f,
      referenceFineness: '750',
      referenceRateTomanPerGram: rate ?? BigInt.from(3000000),
      labourMode: ZarManufacturedLabourMode.weight,
      labourRateTomanPerGram: BigInt.from(200000),
      pricingPolicyVersion: 'pp-v1',
    );
  }

  int pricingSnapshotCount(ZarAccountingSqlite db, String ws) {
    return db.rawDatabase.select(
      'SELECT COUNT(*) AS c FROM zar_acct_mgold_pricing_snapshots WHERE workspace_id = ?',
      [ws],
    ).first['c'] as int;
  }

  int catalogCount(ZarAccountingSqlite db, String ws) {
    return db.rawDatabase.select(
      'SELECT COUNT(*) AS c FROM zar_acct_mgold_catalog WHERE workspace_id = ?',
      [ws],
    ).first['c'] as int;
  }

  group('E2-B2 independent numerical fixtures', () {
    test('A weight labour', () {
      expect(_E2B2Oracle.materialA, BigInt.from(12000000));
      expect(_E2B2Oracle.labourA, BigInt.from(800000));
      expect(_E2B2Oracle.totalA, BigInt.from(12800000));
      final r = ZarManufacturedPricingCalculator.compute(
        weightLabourInput(
          identity: ZarAssetIdentity.manufacturedPiece('pA'),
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
      final m = ZarManufacturedPricingCalculator.materialRefToman(
        netAlloyGrams: '1',
        fineness: '1',
        referenceFineness: '2',
        referenceRateTomanPerGram: BigInt.from(20000001),
      );
      expect(m, _E2B2Oracle.halfUp);
    });

    test('F multi-line residual', () {
      // Exact 5,000,000.4 + 5,000,000.4 → round lines 5M+5M; header 10,000,001.
      final alloc = ZarManufacturedPricingCalculator.allocateLinesWithResidual(
        authoritativeTotal: _E2B2Oracle.halfUp,
        exactLineAmounts: const ['5000000.4', '5000000.4'],
        contractualConsiderationToman: _E2B2Oracle.halfUp,
        discountToman: BigInt.zero,
        hypotheticalTaxToman: BigInt.zero,
        discountAllocationPolicy:
            ZarManufacturedDiscountAllocationPolicy.invoiceLevel,
      );
      expect(alloc.independentlyRoundedLineAmounts, [
        _E2B2Oracle.line1,
        _E2B2Oracle.line1,
      ]);
      expect(alloc.allocatedLineAmounts, [_E2B2Oracle.line1, _E2B2Oracle.line2]);
      expect(
        alloc.allocatedLineAmounts
            .fold<BigInt>(BigInt.zero, (a, b) => a + b),
        _E2B2Oracle.halfUp,
      );
      expect(alloc.roundingResidualToman, BigInt.one);
      expect(alloc.lineIds, ['line-0', 'line-1']);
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
      expect(r.toMap()['acc21Open'], isTrue);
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
      expect(m, BigInt.from(1334000));
      expect(
        ZarManufacturedPricingCalculator.roundHalfUpToman(
          ZarExactDecimal.parse('10000000.5'),
        ),
        _E2B2Oracle.halfUp,
      );
    });
  });

  group('E2-B2 R1 catalog binding', () {
    test('R1 rejects N/F mismatch, missing catalog, foreign ws, fabricated seal',
        () async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-a',
      );
      final piece = sealedPiece(n: '4.000', f: '750');
      db.insertAuthorizedManufacturedCatalogRow(
        record: piece,
        actorId: 'owner-1',
        trustedPermissions: owner,
        boundWorkspaceId: 'ws-a',
      );
      final beforeSnaps = pricingSnapshotCount(db, 'ws-a');
      final beforeCat = catalogCount(db, 'ws-a');
      final beforeDurable = e1c5DurableCanonical(db, 'ws-a');

      // Same identity but N=10 must reject at bind/build.
      expect(
        () => zarBuildManufacturedPricingSnapshot(
          workspaceId: 'ws-a',
          snapshotId: 'snap-bad-n',
          sealedPiece: piece,
          policyInput: weightLabourInput(
            identity: piece.identity,
            n: '10',
          ),
          actorId: 'owner-1',
        ),
        throwsFormatException,
      );

      expect(
        () => zarBuildManufacturedPricingSnapshot(
          workspaceId: 'ws-a',
          snapshotId: 'snap-bad-f',
          sealedPiece: piece,
          policyInput: weightLabourInput(
            identity: piece.identity,
            f: '740',
          ),
          actorId: 'owner-1',
        ),
        throwsFormatException,
      );

      // Missing catalog identity.
      final missing = sealedPiece(pieceId: 'missing');
      final missingSnap = zarBuildManufacturedPricingSnapshot(
        workspaceId: 'ws-a',
        snapshotId: 'snap-missing',
        sealedPiece: missing,
        policyInput: weightLabourInput(identity: missing.identity),
        actorId: 'owner-1',
      );
      expect(
        () => db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: missingSnap,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        ),
        throwsFormatException,
      );

      // Foreign workspace sealed piece.
      final foreignPiece = sealedPiece(workspaceId: 'ws-b');
      expect(
        () => zarBuildManufacturedPricingSnapshot(
          workspaceId: 'ws-a',
          snapshotId: 'snap-foreign',
          sealedPiece: foreignPiece,
          policyInput: weightLabourInput(identity: foreignPiece.identity),
          actorId: 'owner-1',
        ),
        throwsFormatException,
      );

      // Fabricated sealed attributes (gross mismatch vs catalog after insert attempt
      // with a lookalike piece that is not the durable catalog row).
      final fabricated = sealedPiece(gross: '9.000', nonMetal: '5.000');
      final fabSnap = zarBuildManufacturedPricingSnapshot(
        workspaceId: 'ws-a',
        snapshotId: 'snap-fab',
        sealedPiece: fabricated,
        policyInput: weightLabourInput(identity: fabricated.identity),
        actorId: 'owner-1',
      );
      // Catalog has gross=5; fabricated seal fingerprint differs → persist rejects.
      expect(
        () => db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: fabSnap,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        ),
        throwsFormatException,
      );

      expect(pricingSnapshotCount(db, 'ws-a'), beforeSnaps);
      expect(catalogCount(db, 'ws-a'), beforeCat);
      expect(e1c5DurableCanonical(db, 'ws-a'), beforeDurable);
      await db.closeAsync();
    });
  });

  group('E2-B2 R2 policy persistence', () {
    test('R2 full policy round-trip; same money different policy distinguishable',
        () async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-a',
      );
      final piece = sealedPiece(n: '20.000', f: '750', gross: '21.000', nonMetal: '1.000');
      db.insertAuthorizedManufacturedCatalogRow(
        record: piece,
        actorId: 'owner-1',
        trustedPermissions: owner,
        boundWorkspaceId: 'ws-a',
      );

      final inputA = ZarManufacturedPricingInput(
        identity: piece.identity,
        netAlloyGrams: piece.netAlloyGrams,
        fineness: piece.fineness,
        referenceFineness: '750',
        referenceRateTomanPerGram: BigInt.from(1000000),
        labourMode: ZarManufacturedLabourMode.percent,
        labourPercent: ZarExactDecimal.parse('10'),
        labourPercentBase: ZarManufacturedPercentBase.materialRef,
        pricingPolicyVersion: 'pp-v1',
      );
      // Same monetary labour via custom base 20M @ 10% — distinct policy.
      final inputB = ZarManufacturedPricingInput(
        identity: piece.identity,
        netAlloyGrams: piece.netAlloyGrams,
        fineness: piece.fineness,
        referenceFineness: '750',
        referenceRateTomanPerGram: BigInt.from(1000000),
        labourMode: ZarManufacturedLabourMode.percent,
        labourPercent: ZarExactDecimal.parse('10'),
        labourPercentBase: ZarManufacturedPercentBase.custom,
        labourCustomBaseToman: BigInt.from(20000000),
        pricingPolicyVersion: 'pp-v1',
      );
      final rA = ZarManufacturedPricingCalculator.compute(inputA);
      final rB = ZarManufacturedPricingCalculator.compute(inputB);
      expect(rA.labourToman, rB.labourToman);
      expect(rA.preTaxCommercialToman, rB.preTaxCommercialToman);
      expect(
        rA.policyInput.toCanonicalMap().toString(),
        isNot(rB.policyInput.toCanonicalMap().toString()),
      );

      final snapA = zarBuildManufacturedPricingSnapshot(
        workspaceId: 'ws-a',
        snapshotId: 'pol-a',
        sealedPiece: piece,
        policyInput: inputA,
        actorId: 'owner-1',
        capturedAt: DateTime.utc(2026, 12, 15),
      );
      final snapB = zarBuildManufacturedPricingSnapshot(
        workspaceId: 'ws-a',
        snapshotId: 'pol-b',
        sealedPiece: piece,
        policyInput: inputB,
        actorId: 'owner-1',
        capturedAt: DateTime.utc(2026, 12, 15),
      );
      expect(snapA.contentFingerprint, isNot(snapB.contentFingerprint));

      db.insertAuthorizedManufacturedPricingSnapshot(
        snapshot: snapA,
        actorId: 'owner-1',
        trustedPermissions: owner,
        boundWorkspaceId: 'ws-a',
      );
      await db.closeAsync();

      final db2 = await ZarAccountingSqlite.openUnifiedMemory();
      // reopen path covered in R3; here verify policy map round-trip in-memory
      final again = ZarManufacturedPricingInput.fromCanonicalMap(
        snapA.pricing.policyInput.toCanonicalMap(),
      );
      final recomputed = ZarManufacturedPricingCalculator.compute(again);
      expect(recomputed.labourToman, _E2B2Oracle.labourC);
      expect(recomputed.labourMode, ZarManufacturedLabourMode.percent);
      expect(
        recomputed.policyInput.labourPercentBase,
        ZarManufacturedPercentBase.materialRef,
      );
      await db2.closeAsync();
    });

    test('R2 rejects missing fixed labour/markup and conflicting policy', () {
      expect(
        () => ZarManufacturedPricingCalculator.compute(
          ZarManufacturedPricingInput(
            identity: ZarAssetIdentity.manufacturedPiece('x'),
            netAlloyGrams: '4',
            fineness: '750',
            referenceFineness: '750',
            referenceRateTomanPerGram: BigInt.from(1),
            labourMode: ZarManufacturedLabourMode.fixed,
            pricingPolicyVersion: 'pp-v1',
          ),
        ),
        throwsFormatException,
      );
      expect(
        () => ZarManufacturedPricingCalculator.compute(
          ZarManufacturedPricingInput(
            identity: ZarAssetIdentity.manufacturedPiece('x'),
            netAlloyGrams: '4',
            fineness: '750',
            referenceFineness: '750',
            referenceRateTomanPerGram: BigInt.from(1),
            markupMode: ZarManufacturedMarkupMode.fixed,
            pricingPolicyVersion: 'pp-v1',
          ),
        ),
        throwsFormatException,
      );
      expect(
        () => ZarManufacturedPricingCalculator.compute(
          ZarManufacturedPricingInput(
            identity: ZarAssetIdentity.manufacturedPiece('x'),
            netAlloyGrams: '4',
            fineness: '750',
            referenceFineness: '750',
            referenceRateTomanPerGram: BigInt.from(3000000),
            labourMode: ZarManufacturedLabourMode.none,
            labourFixedToman: BigInt.from(1),
            pricingPolicyVersion: 'pp-v1',
          ),
        ),
        throwsFormatException,
      );
    });
  });

  group('E2-B2 R3/R4/R5 immutable allocation arithmetic', () {
    test('R3 immutable lines + fingerprint integrity regressions', () async {
      final dir = await Directory.systemTemp.createTemp('e2b2-r3-');
      final path = '${dir.path}/acct.db';
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-a',
      );
      final denied = ZarUserPermissionSnapshot.denied('nobody');
      final piece = sealedPiece();
      final input = weightLabourInput(
        identity: piece.identity,
        n: piece.netAlloyGrams,
      );

      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        db.insertAuthorizedManufacturedCatalogRow(
          record: piece,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        );
        final snap = zarBuildManufacturedPricingSnapshot(
          workspaceId: 'ws-a',
          snapshotId: 'snap-1',
          sealedPiece: piece,
          policyInput: input,
          actorId: 'owner-1',
          capturedAt: DateTime.utc(2026, 12, 15),
        );

        // 1. Mutating allocated lines after creation must fail.
        expect(
          () => snap.pricing.allocatedLineAmounts.add(BigInt.one),
          throwsUnsupportedError,
        );

        final saved = db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: snap,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        );
        expect(saved.contentFingerprint, snap.contentFingerprint);

        // 2. Identical valid replay returns prior.
        final again = db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: snap,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        );
        expect(again.contentFingerprint, snap.contentFingerprint);

        // 3. Same id + changed content + copied original fingerprint → reject.
        final changedInput = weightLabourInput(
          identity: piece.identity,
          n: piece.netAlloyGrams,
          rate: BigInt.from(3100000),
        );
        final changed = zarBuildManufacturedPricingSnapshot(
          workspaceId: 'ws-a',
          snapshotId: 'snap-1',
          sealedPiece: piece,
          policyInput: changedInput,
          actorId: 'owner-1',
          capturedAt: DateTime.utc(2026, 12, 15),
        );
        final staleMap = changed.toMap();
        staleMap['contentFingerprint'] = snap.contentFingerprint;
        expect(
          () => ZarManufacturedPricingSnapshot.fromMap(staleMap),
          throwsFormatException,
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

        // 4. Same money, different labour policy → distinct fingerprint.
        final piece20 = sealedPiece(
          pieceId: 'p20',
          n: '20.000',
          gross: '21.000',
          nonMetal: '1.000',
        );
        db.insertAuthorizedManufacturedCatalogRow(
          record: piece20,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        );
        final polMat = ZarManufacturedPricingInput(
          identity: piece20.identity,
          netAlloyGrams: piece20.netAlloyGrams,
          fineness: piece20.fineness,
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(1000000),
          labourMode: ZarManufacturedLabourMode.percent,
          labourPercent: ZarExactDecimal.parse('10'),
          labourPercentBase: ZarManufacturedPercentBase.materialRef,
          pricingPolicyVersion: 'pp-v1',
        );
        final polCustom = ZarManufacturedPricingInput(
          identity: piece20.identity,
          netAlloyGrams: piece20.netAlloyGrams,
          fineness: piece20.fineness,
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(1000000),
          labourMode: ZarManufacturedLabourMode.percent,
          labourPercent: ZarExactDecimal.parse('10'),
          labourPercentBase: ZarManufacturedPercentBase.custom,
          labourCustomBaseToman: BigInt.from(20000000),
          pricingPolicyVersion: 'pp-v1',
        );
        final sMat = zarBuildManufacturedPricingSnapshot(
          workspaceId: 'ws-a',
          snapshotId: 'same-money-a',
          sealedPiece: piece20,
          policyInput: polMat,
          actorId: 'owner-1',
          capturedAt: DateTime.utc(2026, 12, 15),
        );
        final sCustom = zarBuildManufacturedPricingSnapshot(
          workspaceId: 'ws-a',
          snapshotId: 'same-money-b',
          sealedPiece: piece20,
          policyInput: polCustom,
          actorId: 'owner-1',
          capturedAt: DateTime.utc(2026, 12, 15),
        );
        expect(sMat.pricing.labourToman, sCustom.pricing.labourToman);
        expect(sMat.contentFingerprint, isNot(sCustom.contentFingerprint));

        // 5. Malformed stored pricing result.
        final badMap = snap.toMap();
        final pricingMap = Map<String, Object?>.from(badMap['pricing']! as Map);
        pricingMap['materialRefToman'] = '1';
        badMap['pricing'] = pricingMap;
        expect(
          () => ZarManufacturedPricingSnapshot.fromMap(badMap),
          throwsFormatException,
        );

        // 6. Corrupt fingerprint mismatch.
        final corrupt = snap.toMap();
        corrupt['contentFingerprint'] = '0' * 64;
        expect(
          () => ZarManufacturedPricingSnapshot.fromMap(corrupt),
          throwsFormatException,
        );

        // 7. Unauthorized read/write.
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

      // 8. Exact close/reopen durability.
      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        final loaded = db.loadAuthorizedManufacturedPricingSnapshot(
          boundWorkspaceId: 'ws-a',
          snapshotId: 'snap-1',
          actorId: 'owner-1',
          trustedPermissions: owner,
        )!;
        expect(loaded.pricing.preTaxCommercialToman, _E2B2Oracle.totalA);
        expect(
          loaded.pricing.policyInput.labourRateTomanPerGram,
          BigInt.from(200000),
        );
        await db.closeAsync();
      }
      await dir.delete(recursive: true);
    });

    test('R4 allocation integrity fixtures', () {
      final valid = ZarManufacturedPricingCalculator.allocateLinesWithResidual(
        authoritativeTotal: _E2B2Oracle.halfUp,
        exactLineAmounts: const ['5000000.4', '5000000.4'],
        contractualConsiderationToman: _E2B2Oracle.halfUp,
        discountToman: BigInt.zero,
        hypotheticalTaxToman: BigInt.zero,
        discountAllocationPolicy:
            ZarManufacturedDiscountAllocationPolicy.invoiceLevel,
      );
      expect(valid.allocatedLineAmounts, [
        BigInt.from(5000000),
        BigInt.from(5000001),
      ]);

      expect(
        () => ZarManufacturedPricingCalculator.allocateLinesWithResidual(
          authoritativeTotal: _E2B2Oracle.halfUp,
          exactLineAmounts: const ['1', '1'],
          contractualConsiderationToman: _E2B2Oracle.halfUp,
          discountToman: BigInt.zero,
          hypotheticalTaxToman: BigInt.zero,
          discountAllocationPolicy:
              ZarManufacturedDiscountAllocationPolicy.invoiceLevel,
        ),
        throwsFormatException,
      );

      expect(
        () => ZarManufacturedPricingCalculator.allocateLinesWithResidual(
          authoritativeTotal: BigInt.from(10),
          exactLineAmounts: const ['-1', '11'],
          contractualConsiderationToman: BigInt.from(10),
          discountToman: BigInt.zero,
          hypotheticalTaxToman: BigInt.zero,
          discountAllocationPolicy:
              ZarManufacturedDiscountAllocationPolicy.invoiceLevel,
        ),
        throwsFormatException,
      );

      expect(
        () => ZarManufacturedPricingCalculator.allocateLinesWithResidual(
          authoritativeTotal: BigInt.from(10),
          exactLineAmounts: const ['0', '10'],
          contractualConsiderationToman: BigInt.from(10),
          discountToman: BigInt.zero,
          hypotheticalTaxToman: BigInt.zero,
          discountAllocationPolicy:
              ZarManufacturedDiscountAllocationPolicy.invoiceLevel,
        ),
        throwsFormatException,
      );

      // Unsupported: independently rounded integer lines with residual ≠
      // round(sum(exact)) − sum(round(exact)) (here header 10000002 vs sum 10M).
      expect(
        () => ZarManufacturedPricingCalculator.allocateLinesWithResidual(
          authoritativeTotal: BigInt.from(10000002),
          exactLineAmounts: const ['1000000', '2000000', '7000000'],
          contractualConsiderationToman: BigInt.from(10000002),
          discountToman: BigInt.zero,
          hypotheticalTaxToman: BigInt.zero,
          discountAllocationPolicy:
              ZarManufacturedDiscountAllocationPolicy.invoiceLevel,
        ),
        throwsFormatException,
      );

      // Excessive discount still rejected at compute.
      expect(
        () => ZarManufacturedPricingCalculator.compute(
          ZarManufacturedPricingInput(
            identity: ZarAssetIdentity.manufacturedPiece('d'),
            netAlloyGrams: '4',
            fineness: '750',
            referenceFineness: '750',
            referenceRateTomanPerGram: BigInt.from(3000000),
            discountToman: BigInt.from(999999999),
            pricingPolicyVersion: 'pp-v1',
          ),
        ),
        throwsFormatException,
      );
    });

    test('R5 BigInt half-up + large values + fractional percent', () {
      // Weight labour half-toman: N=0.5 * rate 200001 = 100000.5 → 100001
      final labour = ZarManufacturedPricingCalculator.compute(
        ZarManufacturedPricingInput(
          identity: ZarAssetIdentity.manufacturedPiece('r5'),
          netAlloyGrams: '0.5',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(1000),
          labourMode: ZarManufacturedLabourMode.weight,
          labourRateTomanPerGram: BigInt.from(200001),
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      expect(labour.labourToman, BigInt.from(100001));

      // Fractional percent: 2.5% of 20_000_000 = 500_000
      final pct = ZarManufacturedPricingCalculator.compute(
        ZarManufacturedPricingInput(
          identity: ZarAssetIdentity.manufacturedPiece('r5p'),
          netAlloyGrams: '20',
          fineness: '750',
          referenceFineness: '750',
          referenceRateTomanPerGram: BigInt.from(1000000),
          labourMode: ZarManufacturedLabourMode.percent,
          labourPercent: ZarExactDecimal.parse('2.5'),
          labourPercentBase: ZarManufacturedPercentBase.materialRef,
          pricingPolicyVersion: 'pp-v1',
        ),
      );
      expect(pct.labourToman, BigInt.from(500000));

      // Large toman beyond JS safe / i64 — accepted as BigInt string path.
      final large = ZarManufacturedPricingCalculator.roundHalfUpToman(
        ZarExactDecimal.parse('${_E2B2Oracle.beyondJsSafe}.0'),
      );
      expect(large, _E2B2Oracle.beyondJsSafe);
      final large2 = ZarManufacturedPricingCalculator.roundHalfUpToman(
        ZarExactDecimal.parse('${_E2B2Oracle.beyondI64}.4'),
      );
      expect(large2, _E2B2Oracle.beyondI64);

      // Explicit rejection beyond product digit ceiling.
      final tooMany = '1${'0' * ZarManufacturedPricingCalculator.maxTomanDigits}';
      expect(
        () => ZarManufacturedPricingCalculator.roundHalfUpToman(
          ZarExactDecimal.parse(tooMany),
        ),
        throwsFormatException,
      );

      // roundHalfUpToman must not use platform int narrowing (BigInt path).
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
      final input = weightLabourInput(
        identity: piece.identity,
        n: piece.netAlloyGrams,
      );
      final snap = zarBuildManufacturedPricingSnapshot(
        workspaceId: 'ws-a',
        snapshotId: 'snap-1',
        sealedPiece: piece,
        policyInput: input,
        actorId: 'owner-1',
        capturedAt: DateTime.utc(2026, 12, 15),
      );

      {
        final db = await ZarAccountingSqlite.openUnifiedFile(path);
        db.insertAuthorizedManufacturedCatalogRow(
          record: piece,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        );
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

        final again = db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: snap,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        );
        expect(again.contentFingerprint, snap.contentFingerprint);

        final changedInput = weightLabourInput(
          identity: piece.identity,
          n: piece.netAlloyGrams,
          rate: BigInt.from(3100000),
        );
        final changed = zarBuildManufacturedPricingSnapshot(
          workspaceId: 'ws-a',
          snapshotId: 'snap-1',
          sealedPiece: piece,
          policyInput: changedInput,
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

        final snap2 = zarBuildManufacturedPricingSnapshot(
          workspaceId: 'ws-a',
          snapshotId: 'snap-2',
          sealedPiece: piece,
          policyInput: changedInput,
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
        expect(
          loaded.pricing.policyInput.labourMode,
          ZarManufacturedLabourMode.weight,
        );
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
      final beforeSnaps = pricingSnapshotCount(db, 'ws-a');

      final piece = sealedPiece();
      db.insertAuthorizedManufacturedCatalogRow(
        record: piece,
        actorId: 'owner-1',
        trustedPermissions: owner,
        boundWorkspaceId: 'ws-a',
      );
      final input = ZarManufacturedPricingInput(
        identity: piece.identity,
        netAlloyGrams: piece.netAlloyGrams,
        fineness: piece.fineness,
        referenceFineness: '750',
        referenceRateTomanPerGram: BigInt.from(3000000),
        labourMode: ZarManufacturedLabourMode.fixed,
        labourFixedToman: BigInt.from(1000000),
        pricingPolicyVersion: 'pp-v1',
      );
      final snap = zarBuildManufacturedPricingSnapshot(
        workspaceId: 'ws-a',
        snapshotId: 'snap-fx',
        sealedPiece: piece,
        policyInput: input,
        actorId: 'owner-1',
      );
      db.insertAuthorizedManufacturedPricingSnapshot(
        snapshot: snap,
        actorId: 'owner-1',
        trustedPermissions: owner,
        boundWorkspaceId: 'ws-a',
      );

      expect(pricingSnapshotCount(db, 'ws-a'), beforeSnaps + 1);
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

      final denySnaps = pricingSnapshotCount(db, 'ws-a');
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
      expect(pricingSnapshotCount(db, 'ws-a'), denySnaps);
      expect(e1c5DurableCanonical(db, 'ws-a'), beforeDurable);

      await db.closeAsync();
    });
  });

  group('E2-B2 F1–F3 final integrity', () {
    test('F1 snapshot always binds recomputed policyInput (no substitution)',
        () async {
      final piece = sealedPiece(
        pieceId: 'pF1',
        n: '20.000',
        gross: '21.000',
        nonMetal: '1.000',
      );
      final policyA = ZarManufacturedPricingInput(
        identity: piece.identity,
        netAlloyGrams: piece.netAlloyGrams,
        fineness: piece.fineness,
        referenceFineness: '750',
        referenceRateTomanPerGram: BigInt.from(1000000),
        labourMode: ZarManufacturedLabourMode.percent,
        labourPercent: ZarExactDecimal.parse('10'),
        labourPercentBase: ZarManufacturedPercentBase.materialRef,
        pricingPolicyVersion: 'pp-v1',
      );
      final policyB = ZarManufacturedPricingInput(
        identity: piece.identity,
        netAlloyGrams: piece.netAlloyGrams,
        fineness: piece.fineness,
        referenceFineness: '750',
        referenceRateTomanPerGram: BigInt.from(1000000),
        labourMode: ZarManufacturedLabourMode.percent,
        labourPercent: ZarExactDecimal.parse('20'),
        labourPercentBase: ZarManufacturedPercentBase.custom,
        labourCustomBaseToman: BigInt.from(10000000),
        pricingPolicyVersion: 'pp-v1',
      );
      final rA = ZarManufacturedPricingCalculator.compute(policyA);
      final rB = ZarManufacturedPricingCalculator.compute(policyB);
      expect(rA.labourToman, BigInt.from(2000000));
      expect(rB.labourToman, BigInt.from(2000000));
      expect(rA.labourToman, rB.labourToman);
      expect(
        rA.policyInput.toCanonicalMap().toString(),
        isNot(rB.policyInput.toCanonicalMap().toString()),
      );

      final snapA = zarBuildManufacturedPricingSnapshot(
        workspaceId: 'ws-a',
        snapshotId: 'f1-a',
        sealedPiece: piece,
        policyInput: policyA,
        actorId: 'owner-1',
        capturedAt: DateTime.utc(2026, 12, 15),
      );
      expect(
        snapA.pricing.policyInput.labourPercentBase,
        ZarManufacturedPercentBase.materialRef,
      );
      expect(snapA.pricing.policyInput.labourPercent.toString(), '10');
      expect(
        snapA.pricing.policyInput.labourCustomBaseToman,
        isNull,
      );
      // Builder API no longer accepts a precomputed pricing argument — snapshot
      // content is exclusively from policyA recomputation.
      expect(snapA.contentFingerprint, isNot(equals('')));
      final snapB = zarBuildManufacturedPricingSnapshot(
        workspaceId: 'ws-a',
        snapshotId: 'f1-b',
        sealedPiece: piece,
        policyInput: policyB,
        actorId: 'owner-1',
        capturedAt: DateTime.utc(2026, 12, 15),
      );
      expect(snapA.contentFingerprint, isNot(snapB.contentFingerprint));
    });

    test('F2 SQLite durable-row corruption rejected on read and replay',
        () async {
      final db = await ZarAccountingSqlite.openUnifiedMemory();
      final owner = ZarUserPermissionSnapshot.localOwner(
        userId: 'owner-1',
        workspaceId: 'ws-a',
      );
      final piece = sealedPiece();
      db.insertAuthorizedManufacturedCatalogRow(
        record: piece,
        actorId: 'owner-1',
        trustedPermissions: owner,
        boundWorkspaceId: 'ws-a',
      );
      final input = weightLabourInput(
        identity: piece.identity,
        n: piece.netAlloyGrams,
      );
      final snap = zarBuildManufacturedPricingSnapshot(
        workspaceId: 'ws-a',
        snapshotId: 'f2-1',
        sealedPiece: piece,
        policyInput: input,
        actorId: 'owner-1',
        capturedAt: DateTime.utc(2026, 12, 15, 12),
      );
      db.insertAuthorizedManufacturedPricingSnapshot(
        snapshot: snap,
        actorId: 'owner-1',
        trustedPermissions: owner,
        boundWorkspaceId: 'ws-a',
      );

      String durableCanon() {
        final rows = db.rawDatabase.select(
          '''SELECT workspace_id, snapshot_id, identity_key, payload_json,
                    content_fingerprint, captured_at, actor_id
             FROM zar_acct_mgold_pricing_snapshots
             WHERE workspace_id = ? ORDER BY snapshot_id''',
          ['ws-a'],
        );
        return rows.map((r) => r.toString()).join('|');
      }

      final before = durableCanon();
      final beforeCat = catalogCount(db, 'ws-a');
      final beforeDurable = e1c5DurableCanonical(db, 'ws-a');

      void expectUnchanged() {
        expect(durableCanon(), before);
        expect(catalogCount(db, 'ws-a'), beforeCat);
        expect(e1c5DurableCanonical(db, 'ws-a'), beforeDurable);
      }

      // 1. Fingerprint column mismatch.
      db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_pricing_snapshots
           SET content_fingerprint = ?
           WHERE workspace_id = ? AND snapshot_id = ?''',
        ['0' * 64, 'ws-a', 'f2-1'],
      );
      expect(
        () => db.loadAuthorizedManufacturedPricingSnapshot(
          boundWorkspaceId: 'ws-a',
          snapshotId: 'f2-1',
          actorId: 'owner-1',
          trustedPermissions: owner,
        ),
        throwsFormatException,
      );
      expect(
        () => db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: snap,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        ),
        throwsFormatException,
      );
      // Restore for next corruption.
      db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_pricing_snapshots
           SET content_fingerprint = ?
           WHERE workspace_id = ? AND snapshot_id = ?''',
        [snap.contentFingerprint, 'ws-a', 'f2-1'],
      );

      // 2. Actor column mismatch.
      db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_pricing_snapshots
           SET actor_id = ?
           WHERE workspace_id = ? AND snapshot_id = ?''',
        ['intruder', 'ws-a', 'f2-1'],
      );
      expect(
        () => db.loadAuthorizedManufacturedPricingSnapshot(
          boundWorkspaceId: 'ws-a',
          snapshotId: 'f2-1',
          actorId: 'owner-1',
          trustedPermissions: owner,
        ),
        throwsFormatException,
      );
      db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_pricing_snapshots
           SET actor_id = ?
           WHERE workspace_id = ? AND snapshot_id = ?''',
        ['owner-1', 'ws-a', 'f2-1'],
      );

      // 3. Captured timestamp column mismatch.
      db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_pricing_snapshots
           SET captured_at = ?
           WHERE workspace_id = ? AND snapshot_id = ?''',
        ['2020-01-01T00:00:00.000Z', 'ws-a', 'f2-1'],
      );
      expect(
        () => db.loadAuthorizedManufacturedPricingSnapshot(
          boundWorkspaceId: 'ws-a',
          snapshotId: 'f2-1',
          actorId: 'owner-1',
          trustedPermissions: owner,
        ),
        throwsFormatException,
      );
      db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_pricing_snapshots
           SET captured_at = ?
           WHERE workspace_id = ? AND snapshot_id = ?''',
        [snap.capturedAt.toUtc().toIso8601String(), 'ws-a', 'f2-1'],
      );

      // 4. Changed duplicated reference rate in payload, original fingerprint.
      final badRate = Map<String, Object?>.from(snap.toMap());
      final pricing = Map<String, Object?>.from(badRate['pricing']! as Map);
      pricing['referenceRateTomanPerGram'] = '3100000';
      final policy = Map<String, Object?>.from(pricing['policyInput']! as Map);
      policy['referenceRateTomanPerGram'] = '3100000';
      pricing['policyInput'] = policy;
      badRate['pricing'] = pricing;
      // Keep original fingerprint (stale).
      badRate['contentFingerprint'] = snap.contentFingerprint;
      db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_pricing_snapshots
           SET payload_json = ?
           WHERE workspace_id = ? AND snapshot_id = ?''',
        [
          // ignore: depend_on_referenced_packages
          const JsonEncoder().convert(badRate),
          'ws-a',
          'f2-1',
        ],
      );
      expect(
        () => db.loadAuthorizedManufacturedPricingSnapshot(
          boundWorkspaceId: 'ws-a',
          snapshotId: 'f2-1',
          actorId: 'owner-1',
          trustedPermissions: owner,
        ),
        throwsFormatException,
      );
      expect(
        () => db.insertAuthorizedManufacturedPricingSnapshot(
          snapshot: snap,
          actorId: 'owner-1',
          trustedPermissions: owner,
          boundWorkspaceId: 'ws-a',
        ),
        throwsFormatException,
      );
      // Restore valid payload.
      db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_pricing_snapshots
           SET payload_json = ?, content_fingerprint = ?, captured_at = ?, actor_id = ?
           WHERE workspace_id = ? AND snapshot_id = ?''',
        [
          const JsonEncoder().convert(snap.toMap()),
          snap.contentFingerprint,
          snap.capturedAt.toUtc().toIso8601String(),
          'owner-1',
          'ws-a',
          'f2-1',
        ],
      );

      // 5. Changed tax-preview / non-financial markers.
      final badFlags = Map<String, Object?>.from(snap.toMap());
      final pFlags = Map<String, Object?>.from(badFlags['pricing']! as Map);
      pFlags['notPostedTaxLiability'] = false;
      pFlags['notFinancialSale'] = false;
      badFlags['pricing'] = pFlags;
      badFlags['contentFingerprint'] = snap.contentFingerprint;
      db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_pricing_snapshots SET payload_json = ?
           WHERE workspace_id = ? AND snapshot_id = ?''',
        [const JsonEncoder().convert(badFlags), 'ws-a', 'f2-1'],
      );
      expect(
        () => db.loadAuthorizedManufacturedPricingSnapshot(
          boundWorkspaceId: 'ws-a',
          snapshotId: 'f2-1',
          actorId: 'owner-1',
          trustedPermissions: owner,
        ),
        throwsFormatException,
      );
      db.rawDatabase.execute(
        '''UPDATE zar_acct_mgold_pricing_snapshots SET payload_json = ?
           WHERE workspace_id = ? AND snapshot_id = ?''',
        [const JsonEncoder().convert(snap.toMap()), 'ws-a', 'f2-1'],
      );

      // 6/7. Valid identical replay succeeds; durable equality after rejections.
      final again = db.insertAuthorizedManufacturedPricingSnapshot(
        snapshot: snap,
        actorId: 'owner-1',
        trustedPermissions: owner,
        boundWorkspaceId: 'ws-a',
      );
      expect(again.contentFingerprint, snap.contentFingerprint);
      expectUnchanged();

      await db.closeAsync();
    });

    test('F3 pre-rounding witnesses; reject unsupported residual-2', () {
      final valid = ZarManufacturedPricingCalculator.allocateLinesWithResidual(
        authoritativeTotal: _E2B2Oracle.halfUp,
        exactLineAmounts: const ['5000000.4', '5000000.4'],
        contractualConsiderationToman: _E2B2Oracle.halfUp,
        discountToman: BigInt.zero,
        hypotheticalTaxToman: BigInt.zero,
        discountAllocationPolicy:
            ZarManufacturedDiscountAllocationPolicy.invoiceLevel,
      );
      expect(valid.roundingResidualToman, BigInt.one);
      expect(valid.allocatedLineAmounts, [
        BigInt.from(5000000),
        BigInt.from(5000001),
      ]);

      expect(
        () => ZarManufacturedPricingCalculator.allocateLinesWithResidual(
          authoritativeTotal: _E2B2Oracle.halfUp,
          exactLineAmounts: const ['1', '1'],
          contractualConsiderationToman: _E2B2Oracle.halfUp,
          discountToman: BigInt.zero,
          hypotheticalTaxToman: BigInt.zero,
          discountAllocationPolicy:
              ZarManufacturedDiscountAllocationPolicy.invoiceLevel,
        ),
        throwsFormatException,
      );

      expect(
        () => ZarManufacturedPricingCalculator.allocateLinesWithResidual(
          authoritativeTotal: BigInt.from(10000002),
          exactLineAmounts: const ['1000000', '2000000', '7000000'],
          contractualConsiderationToman: BigInt.from(10000002),
          discountToman: BigInt.zero,
          hypotheticalTaxToman: BigInt.zero,
          discountAllocationPolicy:
              ZarManufacturedDiscountAllocationPolicy.invoiceLevel,
        ),
        throwsFormatException,
      );
    });
  });
}
