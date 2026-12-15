import '../industry/zar_security_permissions.dart';
import '../zar_domain_models.dart';
import 'zar_asset_identity.dart';
import 'zar_manufactured_piece.dart';

/// E2-B2 commercial labour mode (invoice worksheet only — no posting).
enum ZarManufacturedLabourMode { none, fixed, weight, percent }

/// E2-B2 commercial markup mode.
enum ZarManufacturedMarkupMode { none, fixed, percent }

/// Hypothetical tax preview only — never posts tax liabilities (ACC-21 OPEN).
enum ZarManufacturedTaxPreviewMode { none, percent }

/// Explicit base for percentage labour / markup / tax preview.
enum ZarManufacturedPercentBase {
  materialRef,
  materialPlusNonMetal,
  custom,
}

/// Pure deterministic manufactured commercial pricing (UI-independent).
///
/// Exact decimal / integer-scaled arithmetic only. One money round for material:
/// `M_ref = round_half_up_toman(N × F × R_ref / F_ref)`.
abstract final class ZarManufacturedPricingCalculator {
  /// Half-up to whole toman from a non-negative ExactDecimal.
  static BigInt roundHalfUpToman(ZarExactDecimal value) {
    if (value.unscaled.isNegative) {
      throw const FormatException('مبلغ تومان نمی‌تواند منفی باشد.');
    }
    return BigInt.from(value.roundToWhole());
  }

  /// Half-up integer division for positive rationals.
  static BigInt roundHalfUpQuotient(BigInt numerator, BigInt denominator) {
    if (denominator <= BigInt.zero) {
      throw const FormatException('مخرج محاسبه نامعتبر است.');
    }
    if (numerator < BigInt.zero) {
      throw const FormatException('صورت محاسبه نمی‌تواند منفی باشد.');
    }
    final q = numerator ~/ denominator;
    final r = numerator.remainder(denominator);
    if (r * BigInt.two >= denominator) {
      return q + BigInt.one;
    }
    return q;
  }

  /// `M_ref = round_half_up_toman(N × F × R_ref / F_ref)` — exact rational then one round.
  static BigInt materialRefToman({
    required String netAlloyGrams,
    required String fineness,
    required String referenceFineness,
    required BigInt referenceRateTomanPerGram,
  }) {
    if (referenceRateTomanPerGram < BigInt.zero) {
      throw const FormatException('نرخ مرجع نمی‌تواند منفی باشد.');
    }
    final n = ZarExactDecimal.parse(netAlloyGrams.trim());
    final f = ZarExactDecimal.parse(fineness.trim());
    final fRef = ZarExactDecimal.parse(referenceFineness.trim());
    if (n.unscaled <= BigInt.zero || f.unscaled <= BigInt.zero) {
      throw const FormatException('وزن خالص و عیار باید مثبت باشند.');
    }
    if (fRef.unscaled <= BigInt.zero) {
      throw const FormatException('عیار مرجع باید مثبت باشد.');
    }
    final cmp = f
        .add(ZarExactDecimal.parseSigned('-1000'))
        .unscaled;
    if (cmp > BigInt.zero) {
      throw const FormatException('عیار نمی‌تواند از ۱۰۰۰ بیشتر باشد.');
    }
    final cmpRef = fRef
        .add(ZarExactDecimal.parseSigned('-1000'))
        .unscaled;
    if (cmpRef > BigInt.zero) {
      throw const FormatException('عیار مرجع نمی‌تواند از ۱۰۰۰ بیشتر باشد.');
    }
    // (n.unscaled * f.unscaled * R * 10^fRef.scale) / (fRef.unscaled * 10^(n.scale+f.scale))
    final numerator = n.unscaled *
        f.unscaled *
        referenceRateTomanPerGram *
        BigInt.from(10).pow(fRef.scale);
    final denominator =
        fRef.unscaled * BigInt.from(10).pow(n.scale + f.scale);
    return roundHalfUpQuotient(numerator, denominator);
  }

  /// Exact `N_ref = N × F / F_ref` (ExactDecimal; no money round).
  static String netRefGrams({
    required String netAlloyGrams,
    required String fineness,
    required String referenceFineness,
  }) {
    final n = ZarExactDecimal.parse(netAlloyGrams.trim());
    final f = ZarExactDecimal.parse(fineness.trim());
    final fRef = ZarExactDecimal.parse(referenceFineness.trim());
    if (fRef.unscaled <= BigInt.zero) {
      throw const FormatException('عیار مرجع باید مثبت باشد.');
    }
    // Keep high precision; tests compare exact expected strings where needed.
    return n
        .multiply(f)
        .divide(fRef, decimalPlaces: 24)
        .toString();
  }

  static ZarManufacturedPricingResult compute(
    ZarManufacturedPricingInput input,
  ) {
    input.validate();
    final pure = ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: input.netAlloyGrams,
      fineness: input.fineness,
    );
    final nRef = netRefGrams(
      netAlloyGrams: input.netAlloyGrams,
      fineness: input.fineness,
      referenceFineness: input.referenceFineness,
    );
    final material = materialRefToman(
      netAlloyGrams: input.netAlloyGrams,
      fineness: input.fineness,
      referenceFineness: input.referenceFineness,
      referenceRateTomanPerGram: input.referenceRateTomanPerGram,
    );
    final nonMetal = input.nonMetalCommercialToman;
    final labour = _labourToman(input: input, material: material, nonMetal: nonMetal);
    final markup =
        _markupToman(input: input, material: material, nonMetal: nonMetal);
    final preDiscount = material + nonMetal + labour + markup;
    if (input.discountToman > preDiscount) {
      throw const FormatException(
        'تخفیف از مبلغ قابل تخفیف بیشتر است.',
      );
    }
    final preTax = preDiscount - input.discountToman;
    final tax = _taxPreviewToman(input: input, preTax: preTax);
    final previewInclusive = preTax + tax;
    final lines = allocateLinesWithResidual(
      authoritativeTotal: previewInclusive,
      provisionalLineAmounts: input.provisionalLineAmounts,
    );
    return ZarManufacturedPricingResult(
      identityKey: input.identity.key,
      netAlloyGrams: input.netAlloyGrams,
      fineness: input.fineness,
      pureMetalGrams: pure,
      referenceFineness: input.referenceFineness,
      referenceWeightUnit: input.referenceWeightUnit,
      referenceRateTomanPerGram: input.referenceRateTomanPerGram,
      netRefGrams: nRef,
      materialRefToman: material,
      nonMetalCommercialToman: nonMetal,
      labourToman: labour,
      markupToman: markup,
      discountToman: input.discountToman,
      preTaxCommercialToman: preTax,
      hypotheticalTaxToman: tax,
      taxInclusivePreviewToman: previewInclusive,
      allocatedLineAmounts: lines,
      labourMode: input.labourMode,
      markupMode: input.markupMode,
      taxPreviewMode: input.taxPreviewMode,
      pricingPolicyVersion: input.pricingPolicyVersion,
      taxPolicyVersion: input.taxPolicyVersion,
      isHypotheticalTaxPreview: tax > BigInt.zero ||
          input.taxPreviewMode != ZarManufacturedTaxPreviewMode.none,
    );
  }

  static BigInt _labourToman({
    required ZarManufacturedPricingInput input,
    required BigInt material,
    required BigInt nonMetal,
  }) {
    switch (input.labourMode) {
      case ZarManufacturedLabourMode.none:
        return BigInt.zero;
      case ZarManufacturedLabourMode.fixed:
        final v = input.labourFixedToman ?? BigInt.zero;
        if (v < BigInt.zero) {
          throw const FormatException('اجرت ثابت نمی‌تواند منفی باشد.');
        }
        return v;
      case ZarManufacturedLabourMode.weight:
        final rate = input.labourRateTomanPerGram;
        if (rate == null || rate < BigInt.zero) {
          throw const FormatException('نرخ اجرت وزنی نامعتبر است.');
        }
        final n = ZarExactDecimal.parse(input.netAlloyGrams);
        final product = n.multiply(ZarExactDecimal.parse(rate.toString()));
        return roundHalfUpToman(product);
      case ZarManufacturedLabourMode.percent:
        final pct = input.labourPercent;
        if (pct == null || pct.unscaled < BigInt.zero) {
          throw const FormatException('درصد اجرت نامعتبر است.');
        }
        final base = _percentBase(
          base: input.labourPercentBase,
          material: material,
          nonMetal: nonMetal,
          custom: input.labourCustomBaseToman,
          label: 'اجرت',
        );
        return _percentOf(base, pct);
    }
  }

  static BigInt _markupToman({
    required ZarManufacturedPricingInput input,
    required BigInt material,
    required BigInt nonMetal,
  }) {
    switch (input.markupMode) {
      case ZarManufacturedMarkupMode.none:
        return BigInt.zero;
      case ZarManufacturedMarkupMode.fixed:
        final v = input.markupFixedToman ?? BigInt.zero;
        if (v < BigInt.zero) {
          throw const FormatException('مارکاپ ثابت نمی‌تواند منفی باشد.');
        }
        return v;
      case ZarManufacturedMarkupMode.percent:
        final pct = input.markupPercent;
        if (pct == null || pct.unscaled < BigInt.zero) {
          throw const FormatException('درصد مارکاپ نامعتبر است.');
        }
        final base = _percentBase(
          base: input.markupPercentBase,
          material: material,
          nonMetal: nonMetal,
          custom: input.markupCustomBaseToman,
          label: 'مارکاپ',
        );
        return _percentOf(base, pct);
    }
  }

  static BigInt _taxPreviewToman({
    required ZarManufacturedPricingInput input,
    required BigInt preTax,
  }) {
    switch (input.taxPreviewMode) {
      case ZarManufacturedTaxPreviewMode.none:
        return BigInt.zero;
      case ZarManufacturedTaxPreviewMode.percent:
        final pct = input.taxPreviewPercent;
        if (pct == null || pct.unscaled < BigInt.zero) {
          throw const FormatException('درصد مالیات فرضی نامعتبر است.');
        }
        return _percentOf(preTax, pct);
    }
  }

  static BigInt _percentOf(BigInt base, ZarExactDecimal pct) {
    // round_half_up(base * pct / 100)
    final numerator = base * pct.unscaled;
    final denominator = BigInt.from(100) * BigInt.from(10).pow(pct.scale);
    return roundHalfUpQuotient(numerator, denominator);
  }

  static BigInt _percentBase({
    required ZarManufacturedPercentBase? base,
    required BigInt material,
    required BigInt nonMetal,
    BigInt? custom,
    required String label,
  }) {
    if (base == null) {
      throw FormatException('مبنای درصد $label الزامی است.');
    }
    switch (base) {
      case ZarManufacturedPercentBase.materialRef:
        return material;
      case ZarManufacturedPercentBase.materialPlusNonMetal:
        return material + nonMetal;
      case ZarManufacturedPercentBase.custom:
        if (custom == null || custom < BigInt.zero) {
          throw FormatException('مبنای سفارشی $label نامعتبر است.');
        }
        return custom;
    }
  }

  /// Deterministic multi-line allocation; residual toman on the last line.
  static List<BigInt> allocateLinesWithResidual({
    required BigInt authoritativeTotal,
    required List<BigInt>? provisionalLineAmounts,
  }) {
    if (authoritativeTotal < BigInt.zero) {
      throw const FormatException('جمع فاکتور نمی‌تواند منفی باشد.');
    }
    final lines = provisionalLineAmounts;
    if (lines == null || lines.isEmpty) {
      return [authoritativeTotal];
    }
    if (lines.any((l) => l < BigInt.zero)) {
      throw const FormatException('مبلغ سطر نمی‌تواند منفی باشد.');
    }
    if (lines.length == 1) {
      return [authoritativeTotal];
    }
    final head = lines.sublist(0, lines.length - 1);
    final headSum = head.fold<BigInt>(BigInt.zero, (a, b) => a + b);
    if (headSum > authoritativeTotal) {
      throw const FormatException(
        'جمع سطرهای تخصیص از مبلغ مرجع بیشتر است.',
      );
    }
    final last = authoritativeTotal - headSum;
    return [...head, last];
  }
}

/// Explicit pricing inputs — all modes and bases must be stated by the caller.
class ZarManufacturedPricingInput {
  ZarManufacturedPricingInput({
    required this.identity,
    required this.netAlloyGrams,
    required this.fineness,
    required this.referenceFineness,
    required this.referenceRateTomanPerGram,
    required this.pricingPolicyVersion,
    this.referenceWeightUnit = 'gram',
    BigInt? nonMetalCommercialToman,
    this.labourMode = ZarManufacturedLabourMode.none,
    this.labourFixedToman,
    this.labourRateTomanPerGram,
    this.labourPercent,
    this.labourPercentBase,
    this.labourCustomBaseToman,
    this.markupMode = ZarManufacturedMarkupMode.none,
    this.markupFixedToman,
    this.markupPercent,
    this.markupPercentBase,
    this.markupCustomBaseToman,
    BigInt? discountToman,
    this.taxPreviewMode = ZarManufacturedTaxPreviewMode.none,
    this.taxPreviewPercent,
    this.taxPolicyVersion,
    this.provisionalLineAmounts,
  })  : nonMetalCommercialToman = nonMetalCommercialToman ?? BigInt.zero,
        discountToman = discountToman ?? BigInt.zero;

  final ZarAssetIdentity identity;
  final String netAlloyGrams;
  final String fineness;
  final String referenceFineness;
  final String referenceWeightUnit;
  final BigInt referenceRateTomanPerGram;
  final BigInt nonMetalCommercialToman;
  final ZarManufacturedLabourMode labourMode;
  final BigInt? labourFixedToman;
  final BigInt? labourRateTomanPerGram;
  final ZarExactDecimal? labourPercent;
  final ZarManufacturedPercentBase? labourPercentBase;
  final BigInt? labourCustomBaseToman;
  final ZarManufacturedMarkupMode markupMode;
  final BigInt? markupFixedToman;
  final ZarExactDecimal? markupPercent;
  final ZarManufacturedPercentBase? markupPercentBase;
  final BigInt? markupCustomBaseToman;
  final BigInt discountToman;
  final ZarManufacturedTaxPreviewMode taxPreviewMode;
  final ZarExactDecimal? taxPreviewPercent;
  final String pricingPolicyVersion;
  final String? taxPolicyVersion;
  final List<BigInt>? provisionalLineAmounts;

  void validate() {
    if (!identity.isManufacturedGold) {
      throw const FormatException(
        'قیمت‌گذاری تجاری فقط برای هویت mgold مجاز است.',
      );
    }
    if (referenceWeightUnit.trim() != 'gram') {
      throw const FormatException(
        'واحد وزن مرجع در B2 فقط gram است.',
      );
    }
    if (pricingPolicyVersion.trim().isEmpty) {
      throw const FormatException('نسخه سیاست قیمت‌گذاری الزامی است.');
    }
    if (nonMetalCommercialToman < BigInt.zero || discountToman < BigInt.zero) {
      throw const FormatException('مبالغ تجاری نمی‌توانند منفی باشند.');
    }
    if (taxPreviewMode != ZarManufacturedTaxPreviewMode.none &&
        (taxPolicyVersion == null || taxPolicyVersion!.trim().isEmpty)) {
      throw const FormatException(
        'نسخه سیاست مالیات فرضی برای پیش‌نمایش الزامی است.',
      );
    }
    // Validate weights/fineness via piece contract pure-metal path.
    ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: netAlloyGrams,
      fineness: fineness,
    );
  }
}

/// Deterministic pricing output — never an AccountingEvent / tax journal.
class ZarManufacturedPricingResult {
  const ZarManufacturedPricingResult({
    required this.identityKey,
    required this.netAlloyGrams,
    required this.fineness,
    required this.pureMetalGrams,
    required this.referenceFineness,
    required this.referenceWeightUnit,
    required this.referenceRateTomanPerGram,
    required this.netRefGrams,
    required this.materialRefToman,
    required this.nonMetalCommercialToman,
    required this.labourToman,
    required this.markupToman,
    required this.discountToman,
    required this.preTaxCommercialToman,
    required this.hypotheticalTaxToman,
    required this.taxInclusivePreviewToman,
    required this.allocatedLineAmounts,
    required this.labourMode,
    required this.markupMode,
    required this.taxPreviewMode,
    required this.pricingPolicyVersion,
    required this.taxPolicyVersion,
    required this.isHypotheticalTaxPreview,
  });

  final String identityKey;
  final String netAlloyGrams;
  final String fineness;
  final String pureMetalGrams;
  final String referenceFineness;
  final String referenceWeightUnit;
  final BigInt referenceRateTomanPerGram;
  final String netRefGrams;
  final BigInt materialRefToman;
  final BigInt nonMetalCommercialToman;
  final BigInt labourToman;
  final BigInt markupToman;
  final BigInt discountToman;
  final BigInt preTaxCommercialToman;
  final BigInt hypotheticalTaxToman;
  final BigInt taxInclusivePreviewToman;
  final List<BigInt> allocatedLineAmounts;
  final ZarManufacturedLabourMode labourMode;
  final ZarManufacturedMarkupMode markupMode;
  final ZarManufacturedTaxPreviewMode taxPreviewMode;
  final String pricingPolicyVersion;
  final String? taxPolicyVersion;
  final bool isHypotheticalTaxPreview;

  Map<String, Object?> toMap() => {
        'identityKey': identityKey,
        'netAlloyGrams': netAlloyGrams,
        'fineness': fineness,
        'pureMetalGrams': pureMetalGrams,
        'referenceFineness': referenceFineness,
        'referenceWeightUnit': referenceWeightUnit,
        'referenceRateTomanPerGram': referenceRateTomanPerGram.toString(),
        'netRefGrams': netRefGrams,
        'materialRefToman': materialRefToman.toString(),
        'nonMetalCommercialToman': nonMetalCommercialToman.toString(),
        'labourToman': labourToman.toString(),
        'markupToman': markupToman.toString(),
        'discountToman': discountToman.toString(),
        'preTaxCommercialToman': preTaxCommercialToman.toString(),
        'hypotheticalTaxToman': hypotheticalTaxToman.toString(),
        'taxInclusivePreviewToman': taxInclusivePreviewToman.toString(),
        'allocatedLineAmounts': [
          for (final a in allocatedLineAmounts) a.toString(),
        ],
        'labourMode': labourMode.name,
        'markupMode': markupMode.name,
        'taxPreviewMode': taxPreviewMode.name,
        'pricingPolicyVersion': pricingPolicyVersion,
        'taxPolicyVersion': taxPolicyVersion,
        'isHypotheticalTaxPreview': isHypotheticalTaxPreview,
        'roundingRule': 'round_half_up_toman',
        'notPostedTaxLiability': true,
        'notFinancialSale': true,
      };
}

/// Immutable versioned commercial pricing snapshot (B2) — no financial side effects.
class ZarManufacturedPricingSnapshot {
  ZarManufacturedPricingSnapshot({
    required this.workspaceId,
    required this.snapshotId,
    required this.identityKey,
    required this.pricing,
    required this.sealedAttributeFingerprint,
    required this.capturedAt,
    required this.actorId,
    required this.contentFingerprint,
  }) {
    if (workspaceId.trim().isEmpty || snapshotId.trim().isEmpty) {
      throw const FormatException('شناسه فضای کاری/اسنپ‌شات الزامی است.');
    }
    if (!ZarAssetIdentity.parse(identityKey).isManufacturedGold) {
      throw const FormatException('اسنپ‌شات فقط برای هویت mgold مجاز است.');
    }
    if (pricing.identityKey != identityKey) {
      throw const FormatException('هویت قیمت با اسنپ‌شات ناسازگار است.');
    }
  }

  final String workspaceId;
  final String snapshotId;
  final String identityKey;
  final ZarManufacturedPricingResult pricing;
  final String sealedAttributeFingerprint;
  final DateTime capturedAt;
  final String actorId;
  final String contentFingerprint;

  Map<String, Object?> toMap() => {
        'workspaceId': workspaceId,
        'snapshotId': snapshotId,
        'identityKey': identityKey,
        'sealedAttributeFingerprint': sealedAttributeFingerprint,
        'capturedAt': capturedAt.toUtc().toIso8601String(),
        'actorId': actorId,
        'contentFingerprint': contentFingerprint,
        'pricing': pricing.toMap(),
      };

  factory ZarManufacturedPricingSnapshot.fromMap(Map<String, Object?> map) {
    final pricingMap = Map<String, Object?>.from(map['pricing']! as Map);
    final allocated = [
      for (final a in pricingMap['allocatedLineAmounts']! as List)
        BigInt.parse('$a'),
    ];
    final pricing = ZarManufacturedPricingResult(
      identityKey: pricingMap['identityKey']! as String,
      netAlloyGrams: pricingMap['netAlloyGrams']! as String,
      fineness: pricingMap['fineness']! as String,
      pureMetalGrams: pricingMap['pureMetalGrams']! as String,
      referenceFineness: pricingMap['referenceFineness']! as String,
      referenceWeightUnit: pricingMap['referenceWeightUnit']! as String,
      referenceRateTomanPerGram:
          BigInt.parse('${pricingMap['referenceRateTomanPerGram']}'),
      netRefGrams: pricingMap['netRefGrams']! as String,
      materialRefToman: BigInt.parse('${pricingMap['materialRefToman']}'),
      nonMetalCommercialToman:
          BigInt.parse('${pricingMap['nonMetalCommercialToman']}'),
      labourToman: BigInt.parse('${pricingMap['labourToman']}'),
      markupToman: BigInt.parse('${pricingMap['markupToman']}'),
      discountToman: BigInt.parse('${pricingMap['discountToman']}'),
      preTaxCommercialToman:
          BigInt.parse('${pricingMap['preTaxCommercialToman']}'),
      hypotheticalTaxToman:
          BigInt.parse('${pricingMap['hypotheticalTaxToman']}'),
      taxInclusivePreviewToman:
          BigInt.parse('${pricingMap['taxInclusivePreviewToman']}'),
      allocatedLineAmounts: allocated,
      labourMode: ZarManufacturedLabourMode.values
          .byName(pricingMap['labourMode']! as String),
      markupMode: ZarManufacturedMarkupMode.values
          .byName(pricingMap['markupMode']! as String),
      taxPreviewMode: ZarManufacturedTaxPreviewMode.values
          .byName(pricingMap['taxPreviewMode']! as String),
      pricingPolicyVersion: pricingMap['pricingPolicyVersion']! as String,
      taxPolicyVersion: pricingMap['taxPolicyVersion'] as String?,
      isHypotheticalTaxPreview:
          pricingMap['isHypotheticalTaxPreview'] == true,
    );
    return ZarManufacturedPricingSnapshot(
      workspaceId: map['workspaceId']! as String,
      snapshotId: map['snapshotId']! as String,
      identityKey: map['identityKey']! as String,
      pricing: pricing,
      sealedAttributeFingerprint:
          map['sealedAttributeFingerprint']! as String,
      capturedAt: DateTime.parse(map['capturedAt']! as String),
      actorId: map['actorId']! as String,
      contentFingerprint: map['contentFingerprint']! as String,
    );
  }

  static String fingerprintPayload(Map<String, Object?> payload) {
    // Stable deterministic JSON-ish string for duplicate detection.
    return payload.toString();
  }
}

/// Builds an immutable snapshot from a computed result + sealed piece attrs.
ZarManufacturedPricingSnapshot zarBuildManufacturedPricingSnapshot({
  required String workspaceId,
  required String snapshotId,
  required ZarManufacturedPieceRecord sealedPiece,
  required ZarManufacturedPricingResult pricing,
  required String actorId,
  DateTime? capturedAt,
}) {
  if (sealedPiece.identity.key != pricing.identityKey) {
    throw const FormatException('هویت قطعه با نتیجه قیمت ناسازگار است.');
  }
  if (sealedPiece.workspaceId.trim() != workspaceId.trim()) {
    throw const FormatException('قطعه متعلق به فضای کاری دیگری است.');
  }
  final sealedFp =
      '${sealedPiece.identity.key}|${sealedPiece.netAlloyGrams}|${sealedPiece.fineness}|${sealedPiece.pureMetalGrams}|${sealedPiece.grossGrams}|${sealedPiece.nonMetalGrams}|${sealedPiece.pieceCount}|${sealedPiece.cashboxId}|${sealedPiece.ownership.name}';
  final at = (capturedAt ?? DateTime.now()).toUtc();
  final body = <String, Object?>{
    'workspaceId': workspaceId,
    'snapshotId': snapshotId,
    'identityKey': pricing.identityKey,
    'sealedAttributeFingerprint': sealedFp,
    'capturedAt': at.toIso8601String(),
    'actorId': actorId,
    'pricing': pricing.toMap(),
  };
  final fp = ZarManufacturedPricingSnapshot.fingerprintPayload(body);
  return ZarManufacturedPricingSnapshot(
    workspaceId: workspaceId,
    snapshotId: snapshotId,
    identityKey: pricing.identityKey,
    pricing: pricing,
    sealedAttributeFingerprint: sealedFp,
    capturedAt: at,
    actorId: actorId,
    contentFingerprint: fp,
  );
}

/// Authz helper shared with catalog-style ownership for snapshot writes.
void zarRequireManufacturedPricingOwnerWrite({
  required String boundWorkspaceId,
  required String actorId,
  required ZarUserPermissionSnapshot trustedPermissions,
}) {
  final ws = boundWorkspaceId.trim();
  if (ws.isEmpty) {
    throw const FormatException('شناسه فضای کاری نامعتبر است.');
  }
  if (actorId.trim().isEmpty) {
    throw const FormatException('شناسهٔ عامل الزامی است.');
  }
  final bound = trustedPermissions.workspaceId;
  if (bound == null || bound.trim().isEmpty) {
    throw const FormatException('مجوز بدون workspace معتبر رد شد.');
  }
  if (bound.trim() != ws) {
    throw const FormatException('دسترسی بین workspace مجاز نیست.');
  }
  if (trustedPermissions.userId.trim() != actorId.trim()) {
    throw const FormatException('شناسهٔ عامل با مجوز هم‌خوان نیست.');
  }
  if (trustedPermissions.role != 'owner' ||
      !trustedPermissions.canPostManualJournal) {
    throw const FormatException(
      'ثبت اسنپ‌شات قیمت فقط برای مالک مجاز است.',
    );
  }
}

void zarRequireManufacturedPricingRead({
  required String boundWorkspaceId,
  required String actorId,
  required ZarUserPermissionSnapshot trustedPermissions,
}) {
  final ws = boundWorkspaceId.trim();
  if (ws.isEmpty) {
    throw const FormatException('شناسه فضای کاری نامعتبر است.');
  }
  if (actorId.trim().isEmpty) {
    throw const FormatException('شناسهٔ عامل الزامی است.');
  }
  final bound = trustedPermissions.workspaceId;
  if (bound == null || bound.trim().isEmpty) {
    throw const FormatException('مجوز بدون workspace معتبر رد شد.');
  }
  if (bound.trim() != ws) {
    throw const FormatException('دسترسی بین workspace مجاز نیست.');
  }
  if (trustedPermissions.userId.trim() != actorId.trim()) {
    throw const FormatException('شناسهٔ عامل با مجوز هم‌خوان نیست.');
  }
  final role = trustedPermissions.role?.trim();
  if (role == null || role.isEmpty) {
    throw const FormatException('عضویت workspace معتبر نیست.');
  }
  if (!trustedPermissions.canViewSensitiveFinancial) {
    throw const FormatException(
      'خواندن اسنپ‌شات قیمت بدون مجوز مالی رد شد.',
    );
  }
}
