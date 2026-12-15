import 'dart:collection';

import '../industry/zar_security_permissions.dart';
import '../zar_domain_models.dart';
import 'zar_asset_identity.dart';
import 'zar_canonical_command.dart';
import 'zar_manufactured_piece.dart';

/// E2-B2 commercial labour mode (invoice worksheet only — no posting).
enum ZarManufacturedLabourMode { none, fixed, weight, percent }

/// E2-B2 commercial markup mode.
enum ZarManufacturedMarkupMode { none, fixed, percent }

/// Hypothetical tax preview only — never posts tax liabilities (ACC-21 OPEN).
enum ZarManufacturedTaxPreviewMode { none, percent }

/// Explicit base for percentage labour / markup.
///
/// **Supported (B2):** [materialRef], [materialPlusNonMetal], [custom] where
/// [custom] is an **explicit numeric toman base** supplied by the caller.
/// **Deferred:** named formula bases, acquisition-cost bases, multi-component
/// labour stacks, SKU-WAC bases. Do not silently substitute [custom] for a
/// named deferred formula.
enum ZarManufacturedPercentBase {
  materialRef,
  materialPlusNonMetal,
  custom,
}

/// Invoice-level discount allocation (B2). Per-line discount deferred.
enum ZarManufacturedDiscountAllocationPolicy { invoiceLevel }

/// Allocation component kinds for commercial worksheet reconciliation.
enum ZarManufacturedAllocationKind {
  contractualConsideration,
  discount,
  hypotheticalTax,
  roundingResidual,
}

/// Pure deterministic manufactured commercial pricing (UI-independent).
///
/// Exact decimal / integer-scaled arithmetic only. One money round for material:
/// `M_ref = round_half_up_toman(N × F × R_ref / F_ref)`.
abstract final class ZarManufacturedPricingCalculator {
  /// Product exact-integer digit ceiling (aligned with canonical commands).
  static const int maxTomanDigits =
      ZarCanonicalAccountingCommand.maxExactIntDigits;

  /// B2 multi-line allocation requires exact pre-rounding line witnesses.
  /// Unsupported: redistributing arbitrary contractual totals via residual,
  /// per-line discount split, multi-piece invoice engines (B3+).

  /// Half-up to whole toman from a non-negative ExactDecimal — **BigInt only**.
  /// Does not narrow through platform `int`.
  static BigInt roundHalfUpToman(ZarExactDecimal value) {
    if (value.unscaled.isNegative) {
      throw const FormatException('مبلغ تومان نمی‌تواند منفی باشد.');
    }
    if (value.scale == 0) {
      _assertTomanDigitLimit(value.unscaled);
      return value.unscaled;
    }
    final divisor = BigInt.from(10).pow(value.scale);
    return roundHalfUpQuotient(value.unscaled, divisor);
  }

  /// Half-up integer division for non-negative rationals (BigInt quotient/remainder).
  static BigInt roundHalfUpQuotient(BigInt numerator, BigInt denominator) {
    if (denominator <= BigInt.zero) {
      throw const FormatException('مخرج محاسبه نامعتبر است.');
    }
    if (numerator < BigInt.zero) {
      throw const FormatException('صورت محاسبه نمی‌تواند منفی باشد.');
    }
    final q = numerator ~/ denominator;
    final r = numerator.remainder(denominator);
    final out = r * BigInt.two >= denominator ? q + BigInt.one : q;
    _assertTomanDigitLimit(out);
    return out;
  }

  static void _assertTomanDigitLimit(BigInt amount) {
    if (amount < BigInt.zero) {
      throw const FormatException('مبلغ تومان نمی‌تواند منفی باشد.');
    }
    if (amount.toString().length > maxTomanDigits) {
      throw FormatException(
        'مبلغ تومان از سقف ارقام دقیق محصول ($maxTomanDigits) بیشتر است.',
      );
    }
  }

  /// `M_ref = round_half_up_toman(N × F × R_ref / F_ref)` — exact rational then one round.
  /// Monetary path never uses [netRefGrams] (display approximation only).
  static BigInt materialRefToman({
    required String netAlloyGrams,
    required String fineness,
    required String referenceFineness,
    required BigInt referenceRateTomanPerGram,
  }) {
    if (referenceRateTomanPerGram < BigInt.zero) {
      throw const FormatException('نرخ مرجع نمی‌تواند منفی باشد.');
    }
    _assertTomanDigitLimit(referenceRateTomanPerGram);
    final n = ZarExactDecimal.parse(netAlloyGrams.trim());
    final f = ZarExactDecimal.parse(fineness.trim());
    final fRef = ZarExactDecimal.parse(referenceFineness.trim());
    if (n.unscaled <= BigInt.zero || f.unscaled <= BigInt.zero) {
      throw const FormatException('وزن خالص و عیار باید مثبت باشند.');
    }
    if (fRef.unscaled <= BigInt.zero) {
      throw const FormatException('عیار مرجع باید مثبت باشد.');
    }
    final cmp = f.add(ZarExactDecimal.parseSigned('-1000')).unscaled;
    if (cmp > BigInt.zero) {
      throw const FormatException('عیار نمی‌تواند از ۱۰۰۰ بیشتر باشد.');
    }
    final cmpRef = fRef.add(ZarExactDecimal.parseSigned('-1000')).unscaled;
    if (cmpRef > BigInt.zero) {
      throw const FormatException('عیار مرجع نمی‌تواند از ۱۰۰۰ بیشتر باشد.');
    }
    final numerator = n.unscaled *
        f.unscaled *
        referenceRateTomanPerGram *
        BigInt.from(10).pow(fRef.scale);
    final denominator =
        fRef.unscaled * BigInt.from(10).pow(n.scale + f.scale);
    return roundHalfUpQuotient(numerator, denominator);
  }

  /// Display approximation of `N_ref = N × F / F_ref` at fixed decimal scale.
  ///
  /// **Not** a monetary input. [materialRefToman] is the sole money path.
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
    return n
        .multiply(f)
        .divide(fRef, decimalPlaces: 24)
        .toString();
  }

  static bool exactDecimalEqual(String a, String b) {
    final left = ZarExactDecimal.parse(a.trim());
    final right = ZarExactDecimal.parse(b.trim());
    final scale = left.scale > right.scale ? left.scale : right.scale;
    final l = left.unscaled * BigInt.from(10).pow(scale - left.scale);
    final r = right.unscaled * BigInt.from(10).pow(scale - right.scale);
    return l == r;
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
    final labour =
        _labourToman(input: input, material: material, nonMetal: nonMetal);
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
    final allocation = allocateLinesWithResidual(
      authoritativeTotal: previewInclusive,
      exactLineAmounts: input.exactLineAmounts,
      contractualConsiderationToman: preTax,
      discountToman: input.discountToman,
      hypotheticalTaxToman: tax,
      discountAllocationPolicy: input.discountAllocationPolicy,
    );
    return ZarManufacturedPricingResult(
      policyInput: input.canonicalCopy(),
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
      allocation: allocation,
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
        final v = input.labourFixedToman;
        if (v == null) {
          throw const FormatException('اجرت ثابت الزامی است.');
        }
        if (v < BigInt.zero) {
          throw const FormatException('اجرت ثابت نمی‌تواند منفی باشد.');
        }
        _assertTomanDigitLimit(v);
        return v;
      case ZarManufacturedLabourMode.weight:
        final rate = input.labourRateTomanPerGram;
        if (rate == null) {
          throw const FormatException('نرخ اجرت وزنی الزامی است.');
        }
        if (rate < BigInt.zero) {
          throw const FormatException('نرخ اجرت وزنی نامعتبر است.');
        }
        _assertTomanDigitLimit(rate);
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
        final v = input.markupFixedToman;
        if (v == null) {
          throw const FormatException('مارکاپ ثابت الزامی است.');
        }
        if (v < BigInt.zero) {
          throw const FormatException('مارکاپ ثابت نمی‌تواند منفی باشد.');
        }
        _assertTomanDigitLimit(v);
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
        // B2: tax preview basis is pre-tax commercial consideration only.
        return _percentOf(preTax, pct);
    }
  }

  static BigInt _percentOf(BigInt base, ZarExactDecimal pct) {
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
        _assertTomanDigitLimit(custom);
        return custom;
    }
  }

  /// Deterministic multi-line allocation from **exact pre-rounding witnesses**.
  ///
  /// Rounding residual is derived only as:
  /// `round_half_up(sum(exact)) − sum(round_half_up(exact_i))`,
  /// applied to the final stable line. Arbitrary contractual redistribution
  /// via residual is rejected (authoritative total must equal
  /// `round_half_up(sum(exact))`).
  static ZarManufacturedPricingAllocation allocateLinesWithResidual({
    required BigInt authoritativeTotal,
    required List<String>? exactLineAmounts,
    required BigInt contractualConsiderationToman,
    required BigInt discountToman,
    required BigInt hypotheticalTaxToman,
    required ZarManufacturedDiscountAllocationPolicy discountAllocationPolicy,
  }) {
    if (authoritativeTotal < BigInt.zero ||
        contractualConsiderationToman < BigInt.zero ||
        discountToman < BigInt.zero ||
        hypotheticalTaxToman < BigInt.zero) {
      throw const FormatException('مبالغ تخصیص نمی‌توانند منفی باشند.');
    }
    _assertTomanDigitLimit(authoritativeTotal);

    final exact = exactLineAmounts == null
        ? const <String>[]
        : List<String>.unmodifiable(
            List<String>.from(exactLineAmounts, growable: false),
          );

    if (exact.isEmpty) {
      // Supported single-line mode: entire authoritative total on line-0.
      return ZarManufacturedPricingAllocation(
        exactLineAmounts: const [],
        independentlyRoundedLineAmounts: const [],
        lineIds: List<String>.unmodifiable(const ['line-0']),
        allocatedLineAmounts: List<BigInt>.unmodifiable([authoritativeTotal]),
        contractualConsiderationToman: contractualConsiderationToman,
        discountToman: discountToman,
        hypotheticalTaxToman: hypotheticalTaxToman,
        roundingResidualToman: BigInt.zero,
        authoritativeTotalToman: authoritativeTotal,
        discountAllocationPolicy: discountAllocationPolicy,
      );
    }

    final parsed = <ZarExactDecimal>[];
    for (final raw in exact) {
      final v = ZarExactDecimal.parse(raw.trim());
      if (v.unscaled.isNegative) {
        throw const FormatException('مبلغ سطر نمی‌تواند منفی باشد.');
      }
      if (v.unscaled == BigInt.zero) {
        throw const FormatException('سطر با مبلغ صفر در تخصیص مجاز نیست.');
      }
      parsed.add(v);
    }

    final independentlyRounded = <BigInt>[
      for (final v in parsed) roundHalfUpToman(v),
    ];
    if (independentlyRounded.any((l) => l == BigInt.zero)) {
      throw const FormatException(
        'سطر پس از گرد کردن صفر شد؛ تخصیص رد شد.',
      );
    }

    var exactSum = parsed.first;
    for (var i = 1; i < parsed.length; i++) {
      exactSum = exactSum.add(parsed[i]);
    }
    final headerFromExact = roundHalfUpToman(exactSum);
    if (headerFromExact != authoritativeTotal) {
      throw const FormatException(
        'مبلغ مرجع با جمع دقیق سطرها پس از گرد کردن ناسازگار است.',
      );
    }

    final roundedSum =
        independentlyRounded.fold<BigInt>(BigInt.zero, (a, b) => a + b);
    final residual = authoritativeTotal - roundedSum;
    final lineIds = List<String>.unmodifiable([
      for (var i = 0; i < independentlyRounded.length; i++) 'line-$i',
    ]);

    if (independentlyRounded.length == 1) {
      final only = independentlyRounded.first + residual;
      if (only < BigInt.zero) {
        throw const FormatException('مبلغ سطر پس از باقیمانده منفی شد.');
      }
      return ZarManufacturedPricingAllocation(
        exactLineAmounts: exact,
        independentlyRoundedLineAmounts:
            List<BigInt>.unmodifiable(independentlyRounded),
        lineIds: lineIds,
        allocatedLineAmounts: List<BigInt>.unmodifiable([only]),
        contractualConsiderationToman: contractualConsiderationToman,
        discountToman: discountToman,
        hypotheticalTaxToman: hypotheticalTaxToman,
        roundingResidualToman: residual,
        authoritativeTotalToman: authoritativeTotal,
        discountAllocationPolicy: discountAllocationPolicy,
      );
    }

    final head =
        independentlyRounded.sublist(0, independentlyRounded.length - 1);
    final last = independentlyRounded.last + residual;
    if (last < BigInt.zero) {
      throw const FormatException('مبلغ سطر پس از باقیمانده منفی شد.');
    }
    final allocated = List<BigInt>.unmodifiable([...head, last]);
    final check = allocated.fold<BigInt>(BigInt.zero, (a, b) => a + b);
    if (check != authoritativeTotal) {
      throw const FormatException('جمع تخصیص با مبلغ مرجع برابر نیست.');
    }
    return ZarManufacturedPricingAllocation(
      exactLineAmounts: exact,
      independentlyRoundedLineAmounts:
          List<BigInt>.unmodifiable(independentlyRounded),
      lineIds: lineIds,
      allocatedLineAmounts: allocated,
      contractualConsiderationToman: contractualConsiderationToman,
      discountToman: discountToman,
      hypotheticalTaxToman: hypotheticalTaxToman,
      roundingResidualToman: residual,
      authoritativeTotalToman: authoritativeTotal,
      discountAllocationPolicy: discountAllocationPolicy,
    );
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
    this.discountAllocationPolicy =
        ZarManufacturedDiscountAllocationPolicy.invoiceLevel,
    this.taxPreviewMode = ZarManufacturedTaxPreviewMode.none,
    this.taxPreviewPercent,
    this.taxPolicyVersion,
    List<String>? exactLineAmounts,
  })  : nonMetalCommercialToman = nonMetalCommercialToman ?? BigInt.zero,
        discountToman = discountToman ?? BigInt.zero,
        exactLineAmounts = exactLineAmounts == null
            ? null
            : List<String>.unmodifiable(
                List<String>.from(exactLineAmounts, growable: false),
              );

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
  final ZarManufacturedDiscountAllocationPolicy discountAllocationPolicy;
  final ZarManufacturedTaxPreviewMode taxPreviewMode;
  final ZarExactDecimal? taxPreviewPercent;
  final String pricingPolicyVersion;
  final String? taxPolicyVersion;

  /// Exact pre-rounding line witnesses (ExactDecimal strings). Required for
  /// multi-line allocation; omitted ⇒ single-line authoritative total.
  final List<String>? exactLineAmounts;

  ZarManufacturedPricingInput canonicalCopy() => ZarManufacturedPricingInput(
        identity: identity,
        netAlloyGrams: netAlloyGrams,
        fineness: fineness,
        referenceFineness: referenceFineness,
        referenceRateTomanPerGram: referenceRateTomanPerGram,
        pricingPolicyVersion: pricingPolicyVersion,
        referenceWeightUnit: referenceWeightUnit,
        nonMetalCommercialToman: nonMetalCommercialToman,
        labourMode: labourMode,
        labourFixedToman: labourFixedToman,
        labourRateTomanPerGram: labourRateTomanPerGram,
        labourPercent: labourPercent,
        labourPercentBase: labourPercentBase,
        labourCustomBaseToman: labourCustomBaseToman,
        markupMode: markupMode,
        markupFixedToman: markupFixedToman,
        markupPercent: markupPercent,
        markupPercentBase: markupPercentBase,
        markupCustomBaseToman: markupCustomBaseToman,
        discountToman: discountToman,
        discountAllocationPolicy: discountAllocationPolicy,
        taxPreviewMode: taxPreviewMode,
        taxPreviewPercent: taxPreviewPercent,
        taxPolicyVersion: taxPolicyVersion,
        exactLineAmounts: exactLineAmounts == null
            ? null
            : List<String>.from(exactLineAmounts!),
      );

  Map<String, Object?> toCanonicalMap() => {
        'identityKey': identity.key,
        'netAlloyGrams': netAlloyGrams,
        'fineness': fineness,
        'referenceFineness': referenceFineness,
        'referenceWeightUnit': referenceWeightUnit,
        'referenceRateTomanPerGram': referenceRateTomanPerGram.toString(),
        'nonMetalCommercialToman': nonMetalCommercialToman.toString(),
        'labourMode': labourMode.name,
        'labourFixedToman': labourFixedToman?.toString(),
        'labourRateTomanPerGram': labourRateTomanPerGram?.toString(),
        'labourPercent': labourPercent?.toString(),
        'labourPercentBase': labourPercentBase?.name,
        'labourCustomBaseToman': labourCustomBaseToman?.toString(),
        'markupMode': markupMode.name,
        'markupFixedToman': markupFixedToman?.toString(),
        'markupPercent': markupPercent?.toString(),
        'markupPercentBase': markupPercentBase?.name,
        'markupCustomBaseToman': markupCustomBaseToman?.toString(),
        'discountToman': discountToman.toString(),
        'discountAllocationPolicy': discountAllocationPolicy.name,
        'taxPreviewMode': taxPreviewMode.name,
        'taxPreviewPercent': taxPreviewPercent?.toString(),
        'taxPolicyVersion': taxPolicyVersion,
        'pricingPolicyVersion': pricingPolicyVersion,
        'exactLineAmounts': exactLineAmounts == null
            ? null
            : [for (final a in exactLineAmounts!) a],
        'roundingRule': 'round_half_up_toman',
        'supportedPercentBases': [
          for (final b in ZarManufacturedPercentBase.values) b.name,
        ],
        'deferred': [
          'multiLabourComponents',
          'perLineDiscountAllocation',
          'namedFormulaBases',
          'skuWacBases',
          'postedTaxLiability',
          'arbitraryResidualRedistribution',
        ],
      };

  factory ZarManufacturedPricingInput.fromCanonicalMap(
    Map<String, Object?> map,
  ) {
    List<String>? exactLines;
    final rawLines = map['exactLineAmounts'];
    if (rawLines is List) {
      exactLines = [for (final a in rawLines) '$a'];
    }
    return ZarManufacturedPricingInput(
      identity: ZarAssetIdentity.parse(map['identityKey']! as String),
      netAlloyGrams: map['netAlloyGrams']! as String,
      fineness: map['fineness']! as String,
      referenceFineness: map['referenceFineness']! as String,
      referenceWeightUnit: map['referenceWeightUnit']! as String,
      referenceRateTomanPerGram:
          BigInt.parse('${map['referenceRateTomanPerGram']}'),
      nonMetalCommercialToman:
          BigInt.parse('${map['nonMetalCommercialToman']}'),
      labourMode:
          ZarManufacturedLabourMode.values.byName(map['labourMode']! as String),
      labourFixedToman: map['labourFixedToman'] == null
          ? null
          : BigInt.parse('${map['labourFixedToman']}'),
      labourRateTomanPerGram: map['labourRateTomanPerGram'] == null
          ? null
          : BigInt.parse('${map['labourRateTomanPerGram']}'),
      labourPercent: map['labourPercent'] == null
          ? null
          : ZarExactDecimal.parse('${map['labourPercent']}'),
      labourPercentBase: map['labourPercentBase'] == null
          ? null
          : ZarManufacturedPercentBase.values
              .byName(map['labourPercentBase']! as String),
      labourCustomBaseToman: map['labourCustomBaseToman'] == null
          ? null
          : BigInt.parse('${map['labourCustomBaseToman']}'),
      markupMode:
          ZarManufacturedMarkupMode.values.byName(map['markupMode']! as String),
      markupFixedToman: map['markupFixedToman'] == null
          ? null
          : BigInt.parse('${map['markupFixedToman']}'),
      markupPercent: map['markupPercent'] == null
          ? null
          : ZarExactDecimal.parse('${map['markupPercent']}'),
      markupPercentBase: map['markupPercentBase'] == null
          ? null
          : ZarManufacturedPercentBase.values
              .byName(map['markupPercentBase']! as String),
      markupCustomBaseToman: map['markupCustomBaseToman'] == null
          ? null
          : BigInt.parse('${map['markupCustomBaseToman']}'),
      discountToman: BigInt.parse('${map['discountToman']}'),
      discountAllocationPolicy: ZarManufacturedDiscountAllocationPolicy.values
          .byName(map['discountAllocationPolicy']! as String),
      taxPreviewMode: ZarManufacturedTaxPreviewMode.values
          .byName(map['taxPreviewMode']! as String),
      taxPreviewPercent: map['taxPreviewPercent'] == null
          ? null
          : ZarExactDecimal.parse('${map['taxPreviewPercent']}'),
      taxPolicyVersion: map['taxPolicyVersion'] as String?,
      pricingPolicyVersion: map['pricingPolicyVersion']! as String,
      exactLineAmounts: exactLines,
    );
  }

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
    ZarManufacturedPricingCalculator._assertTomanDigitLimit(
      referenceRateTomanPerGram,
    );
    ZarManufacturedPricingCalculator._assertTomanDigitLimit(
      nonMetalCommercialToman,
    );
    ZarManufacturedPricingCalculator._assertTomanDigitLimit(discountToman);

    // Reject conflicting / leftover mode inputs.
    switch (labourMode) {
      case ZarManufacturedLabourMode.none:
        if (labourFixedToman != null ||
            labourRateTomanPerGram != null ||
            labourPercent != null ||
            labourPercentBase != null ||
            labourCustomBaseToman != null) {
          throw const FormatException(
            'در حالت بدون اجرت نباید ورودی اجرت ارسال شود.',
          );
        }
      case ZarManufacturedLabourMode.fixed:
        if (labourFixedToman == null) {
          throw const FormatException('اجرت ثابت الزامی است.');
        }
        if (labourRateTomanPerGram != null ||
            labourPercent != null ||
            labourPercentBase != null ||
            labourCustomBaseToman != null) {
          throw const FormatException('ورودی‌های اجرت با حالت ثابت ناسازگارند.');
        }
      case ZarManufacturedLabourMode.weight:
        if (labourRateTomanPerGram == null) {
          throw const FormatException('نرخ اجرت وزنی الزامی است.');
        }
        if (labourFixedToman != null ||
            labourPercent != null ||
            labourPercentBase != null ||
            labourCustomBaseToman != null) {
          throw const FormatException('ورودی‌های اجرت با حالت وزنی ناسازگارند.');
        }
      case ZarManufacturedLabourMode.percent:
        if (labourPercent == null || labourPercentBase == null) {
          throw const FormatException('درصد و مبنای اجرت الزامی است.');
        }
        if (labourFixedToman != null || labourRateTomanPerGram != null) {
          throw const FormatException(
            'ورودی‌های اجرت با حالت درصدی ناسازگارند.',
          );
        }
        if (labourPercentBase == ZarManufacturedPercentBase.custom &&
            labourCustomBaseToman == null) {
          throw const FormatException('مبنای سفارشی اجرت الزامی است.');
        }
        if (labourPercentBase != ZarManufacturedPercentBase.custom &&
            labourCustomBaseToman != null) {
          throw const FormatException(
            'مبنای سفارشی فقط با base=custom مجاز است.',
          );
        }
    }

    switch (markupMode) {
      case ZarManufacturedMarkupMode.none:
        if (markupFixedToman != null ||
            markupPercent != null ||
            markupPercentBase != null ||
            markupCustomBaseToman != null) {
          throw const FormatException(
            'در حالت بدون مارکاپ نباید ورودی مارکاپ ارسال شود.',
          );
        }
      case ZarManufacturedMarkupMode.fixed:
        if (markupFixedToman == null) {
          throw const FormatException('مارکاپ ثابت الزامی است.');
        }
        if (markupPercent != null ||
            markupPercentBase != null ||
            markupCustomBaseToman != null) {
          throw const FormatException(
            'ورودی‌های مارکاپ با حالت ثابت ناسازگارند.',
          );
        }
      case ZarManufacturedMarkupMode.percent:
        if (markupPercent == null || markupPercentBase == null) {
          throw const FormatException('درصد و مبنای مارکاپ الزامی است.');
        }
        if (markupFixedToman != null) {
          throw const FormatException(
            'ورودی‌های مارکاپ با حالت درصدی ناسازگارند.',
          );
        }
        if (markupPercentBase == ZarManufacturedPercentBase.custom &&
            markupCustomBaseToman == null) {
          throw const FormatException('مبنای سفارشی مارکاپ الزامی است.');
        }
        if (markupPercentBase != ZarManufacturedPercentBase.custom &&
            markupCustomBaseToman != null) {
          throw const FormatException(
            'مبنای سفارشی فقط با base=custom مجاز است.',
          );
        }
    }

    if (taxPreviewMode != ZarManufacturedTaxPreviewMode.none &&
        (taxPolicyVersion == null || taxPolicyVersion!.trim().isEmpty)) {
      throw const FormatException(
        'نسخه سیاست مالیات فرضی برای پیش‌نمایش الزامی است.',
      );
    }
    if (taxPreviewMode == ZarManufacturedTaxPreviewMode.none &&
        taxPreviewPercent != null) {
      throw const FormatException(
        'در حالت بدون مالیات فرضی نباید درصد ارسال شود.',
      );
    }
    if (taxPreviewMode == ZarManufacturedTaxPreviewMode.percent &&
        taxPreviewPercent == null) {
      throw const FormatException('درصد مالیات فرضی الزامی است.');
    }

    ZarManufacturedPieceContract.computePureMetalGrams(
      netAlloyGrams: netAlloyGrams,
      fineness: fineness,
    );
  }
}

/// Separated commercial allocation (consideration / discount / tax / residual).
class ZarManufacturedPricingAllocation {
  ZarManufacturedPricingAllocation({
    required List<String> exactLineAmounts,
    required List<BigInt> independentlyRoundedLineAmounts,
    required List<String> lineIds,
    required List<BigInt> allocatedLineAmounts,
    required this.contractualConsiderationToman,
    required this.discountToman,
    required this.hypotheticalTaxToman,
    required this.roundingResidualToman,
    required this.authoritativeTotalToman,
    required this.discountAllocationPolicy,
  })  : exactLineAmounts = exactLineAmounts is UnmodifiableListView
            ? exactLineAmounts
            : List<String>.unmodifiable(exactLineAmounts),
        independentlyRoundedLineAmounts =
            independentlyRoundedLineAmounts is UnmodifiableListView
                ? independentlyRoundedLineAmounts
                : List<BigInt>.unmodifiable(independentlyRoundedLineAmounts),
        lineIds = lineIds is UnmodifiableListView
            ? lineIds
            : List<String>.unmodifiable(lineIds),
        allocatedLineAmounts = allocatedLineAmounts is UnmodifiableListView
            ? allocatedLineAmounts
            : List<BigInt>.unmodifiable(allocatedLineAmounts);

  /// Exact pre-rounding witnesses (empty ⇒ single-line mode).
  final List<String> exactLineAmounts;

  /// Independently half-up-rounded line amounts (before residual).
  final List<BigInt> independentlyRoundedLineAmounts;

  /// Stable deterministic line identifiers (`line-0` …).
  final List<String> lineIds;
  final List<BigInt> allocatedLineAmounts;
  final BigInt contractualConsiderationToman;
  final BigInt discountToman;
  final BigInt hypotheticalTaxToman;
  final BigInt roundingResidualToman;
  final BigInt authoritativeTotalToman;
  final ZarManufacturedDiscountAllocationPolicy discountAllocationPolicy;

  Map<String, Object?> toCanonicalMap() => {
        'exactLineAmounts': [for (final a in exactLineAmounts) a],
        'independentlyRoundedLineAmounts': [
          for (final a in independentlyRoundedLineAmounts) a.toString(),
        ],
        'lineIds': [for (final id in lineIds) id],
        'allocatedLineAmounts': [
          for (final a in allocatedLineAmounts) a.toString(),
        ],
        'contractualConsiderationToman':
            contractualConsiderationToman.toString(),
        'discountToman': discountToman.toString(),
        'hypotheticalTaxToman': hypotheticalTaxToman.toString(),
        'roundingResidualToman': roundingResidualToman.toString(),
        'authoritativeTotalToman': authoritativeTotalToman.toString(),
        'discountAllocationPolicy': discountAllocationPolicy.name,
        'kinds': {
          ZarManufacturedAllocationKind.contractualConsideration.name:
              contractualConsiderationToman.toString(),
          ZarManufacturedAllocationKind.discount.name: discountToman.toString(),
          ZarManufacturedAllocationKind.hypotheticalTax.name:
              hypotheticalTaxToman.toString(),
          ZarManufacturedAllocationKind.roundingResidual.name:
              roundingResidualToman.toString(),
        },
      };

  factory ZarManufacturedPricingAllocation.fromCanonicalMap(
    Map<String, Object?> map,
  ) {
    return ZarManufacturedPricingAllocation(
      exactLineAmounts: [
        for (final a in map['exactLineAmounts']! as List) '$a',
      ],
      independentlyRoundedLineAmounts: [
        for (final a in map['independentlyRoundedLineAmounts']! as List)
          BigInt.parse('$a'),
      ],
      lineIds: [for (final id in map['lineIds']! as List) '$id'],
      allocatedLineAmounts: [
        for (final a in map['allocatedLineAmounts']! as List)
          BigInt.parse('$a'),
      ],
      contractualConsiderationToman:
          BigInt.parse('${map['contractualConsiderationToman']}'),
      discountToman: BigInt.parse('${map['discountToman']}'),
      hypotheticalTaxToman: BigInt.parse('${map['hypotheticalTaxToman']}'),
      roundingResidualToman: BigInt.parse('${map['roundingResidualToman']}'),
      authoritativeTotalToman:
          BigInt.parse('${map['authoritativeTotalToman']}'),
      discountAllocationPolicy: ZarManufacturedDiscountAllocationPolicy.values
          .byName(map['discountAllocationPolicy']! as String),
    );
  }
}

/// Deterministic pricing output — never an AccountingEvent / tax journal.
class ZarManufacturedPricingResult {
  ZarManufacturedPricingResult({
    required this.policyInput,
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
    required this.allocation,
    required this.labourMode,
    required this.markupMode,
    required this.taxPreviewMode,
    required this.pricingPolicyVersion,
    required this.taxPolicyVersion,
    required this.isHypotheticalTaxPreview,
  });

  /// Complete immutable policy inputs used to produce this result.
  final ZarManufacturedPricingInput policyInput;
  final String identityKey;
  final String netAlloyGrams;
  final String fineness;
  final String pureMetalGrams;
  final String referenceFineness;
  final String referenceWeightUnit;
  final BigInt referenceRateTomanPerGram;

  /// Display approximation only — not a monetary source.
  final String netRefGrams;
  final BigInt materialRefToman;
  final BigInt nonMetalCommercialToman;
  final BigInt labourToman;
  final BigInt markupToman;
  final BigInt discountToman;
  final BigInt preTaxCommercialToman;
  final BigInt hypotheticalTaxToman;
  final BigInt taxInclusivePreviewToman;
  final ZarManufacturedPricingAllocation allocation;
  final ZarManufacturedLabourMode labourMode;
  final ZarManufacturedMarkupMode markupMode;
  final ZarManufacturedTaxPreviewMode taxPreviewMode;
  final String pricingPolicyVersion;
  final String? taxPolicyVersion;
  final bool isHypotheticalTaxPreview;

  /// Back-compat accessor — unmodifiable allocated line amounts.
  List<BigInt> get allocatedLineAmounts => allocation.allocatedLineAmounts;

  Map<String, Object?> toMap() => {
        'policyInput': policyInput.toCanonicalMap(),
        'identityKey': identityKey,
        'netAlloyGrams': netAlloyGrams,
        'fineness': fineness,
        'pureMetalGrams': pureMetalGrams,
        'referenceFineness': referenceFineness,
        'referenceWeightUnit': referenceWeightUnit,
        'referenceRateTomanPerGram': referenceRateTomanPerGram.toString(),
        'netRefGrams': netRefGrams,
        'netRefGramsIsDisplayApproximation': true,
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
        'allocation': allocation.toCanonicalMap(),
        'labourMode': labourMode.name,
        'markupMode': markupMode.name,
        'taxPreviewMode': taxPreviewMode.name,
        'pricingPolicyVersion': pricingPolicyVersion,
        'taxPolicyVersion': taxPolicyVersion,
        'isHypotheticalTaxPreview': isHypotheticalTaxPreview,
        'roundingRule': 'round_half_up_toman',
        'notPostedTaxLiability': true,
        'notFinancialSale': true,
        'acc21Open': true,
        'acc20Open': true,
      };

  static ZarManufacturedPricingResult fromMap(Map<String, Object?> map) {
    final policy = ZarManufacturedPricingInput.fromCanonicalMap(
      Map<String, Object?>.from(map['policyInput']! as Map),
    );
    final recomputed = ZarManufacturedPricingCalculator.compute(policy);
    _assertCompleteCanonicalPricingMatch(recomputed, map);
    return recomputed;
  }

  /// Complete canonical equality — rejects inconsistent allocation metadata,
  /// duplicated monetary fields, policy descriptors and preview flags rather
  /// than silently reconstructing them from recomputation alone.
  static void _assertCompleteCanonicalPricingMatch(
    ZarManufacturedPricingResult expected,
    Map<String, Object?> stored,
  ) {
    final expectedJson =
        ZarCanonicalAccountingCommand.canonicalJson(expected.toMap());
    final storedJson = ZarCanonicalAccountingCommand.canonicalJson(
      Map<String, Object?>.from(stored),
    );
    if (expectedJson != storedJson) {
      throw const FormatException(
        'بازنمایی متعارف قیمت ذخیره‌شده با محاسبه مجدد ناسازگار است.',
      );
    }
  }
}

String zarManufacturedSealedAttributeFingerprint(
  ZarManufacturedPieceRecord piece,
) {
  return [
    piece.identity.key,
    piece.netAlloyGrams,
    piece.fineness,
    piece.pureMetalGrams,
    piece.grossGrams,
    piece.nonMetalGrams,
    '${piece.pieceCount}',
    piece.cashboxId,
    piece.ownership.name,
    piece.skuId ?? '',
  ].join('|');
}

/// Verifies pricing N/F/P and sealed attrs against authoritative catalog piece.
void zarAssertPricingBoundToSealedCatalog({
  required ZarManufacturedPieceRecord catalogPiece,
  required ZarManufacturedPricingInput input,
  ZarManufacturedPricingResult? pricing,
}) {
  if (catalogPiece.workspaceId.trim().isEmpty) {
    throw const FormatException('قطعه کاتالوگ بدون workspace رد شد.');
  }
  if (catalogPiece.identity.key != input.identity.key) {
    throw const FormatException('هویت قطعه کاتالوگ با ورودی قیمت ناسازگار است.');
  }
  if (!ZarManufacturedPricingCalculator.exactDecimalEqual(
        catalogPiece.netAlloyGrams,
        input.netAlloyGrams,
      ) ||
      !ZarManufacturedPricingCalculator.exactDecimalEqual(
        catalogPiece.fineness,
        input.fineness,
      )) {
    throw const FormatException(
      'وزن/عیار قیمت با کاتالوگ مهرشده ناسازگار است.',
    );
  }
  final expectedPure = ZarManufacturedPieceContract.computePureMetalGrams(
    netAlloyGrams: catalogPiece.netAlloyGrams,
    fineness: catalogPiece.fineness,
  );
  if (!ZarManufacturedPricingCalculator.exactDecimalEqual(
        catalogPiece.pureMetalGrams,
        expectedPure,
      )) {
    throw const FormatException('مقدار فلز خالص کاتالوگ ناسازگار است.');
  }
  if (pricing != null) {
    if (pricing.identityKey != catalogPiece.identity.key) {
      throw const FormatException('هویت نتیجه قیمت با کاتالوگ ناسازگار است.');
    }
    if (!ZarManufacturedPricingCalculator.exactDecimalEqual(
          pricing.netAlloyGrams,
          catalogPiece.netAlloyGrams,
        ) ||
        !ZarManufacturedPricingCalculator.exactDecimalEqual(
          pricing.fineness,
          catalogPiece.fineness,
        ) ||
        !ZarManufacturedPricingCalculator.exactDecimalEqual(
          pricing.pureMetalGrams,
          catalogPiece.pureMetalGrams,
        )) {
      throw const FormatException(
        'خروجی قیمت با ویژگی‌های مهرشده کاتالوگ ناسازگار است.',
      );
    }
  }
}

/// Immutable versioned commercial pricing snapshot (B2) — no financial side effects.
class ZarManufacturedPricingSnapshot {
  ZarManufacturedPricingSnapshot._({
    required this.workspaceId,
    required this.snapshotId,
    required this.identityKey,
    required this.pricing,
    required this.sealedAttributeFingerprint,
    required this.capturedAt,
    required this.actorId,
    required this.contentFingerprint,
  });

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

  /// Canonical body used to **derive** fingerprints (excludes contentFingerprint).
  static Map<String, Object?> canonicalContentBody({
    required String workspaceId,
    required String snapshotId,
    required String identityKey,
    required String sealedAttributeFingerprint,
    required DateTime capturedAt,
    required String actorId,
    required ZarManufacturedPricingResult pricing,
  }) {
    return {
      'workspaceId': workspaceId.trim(),
      'snapshotId': snapshotId.trim(),
      'identityKey': identityKey,
      'sealedAttributeFingerprint': sealedAttributeFingerprint,
      'capturedAt': capturedAt.toUtc().toIso8601String(),
      'actorId': actorId.trim(),
      'pricing': pricing.toMap(),
    };
  }

  static String deriveContentFingerprint(Map<String, Object?> body) {
    return ZarCanonicalAccountingCommand.fingerprintEnvelope(body);
  }

  factory ZarManufacturedPricingSnapshot.fromMap(Map<String, Object?> map) {
    final workspaceId = map['workspaceId']! as String;
    final snapshotId = map['snapshotId']! as String;
    final identityKey = map['identityKey']! as String;
    final sealedFp = map['sealedAttributeFingerprint']! as String;
    final actorId = map['actorId']! as String;
    final capturedAt = DateTime.parse(map['capturedAt']! as String).toUtc();
    final storedFp = map['contentFingerprint']! as String;
    final pricingMap = Map<String, Object?>.from(map['pricing']! as Map);
    // Recompute from stored policy — do not trust caller totals.
    final pricing = ZarManufacturedPricingResult.fromMap(pricingMap);
    if (pricing.identityKey != identityKey) {
      throw const FormatException('هویت قیمت با اسنپ‌شات ناسازگار است.');
    }
    final body = canonicalContentBody(
      workspaceId: workspaceId,
      snapshotId: snapshotId,
      identityKey: identityKey,
      sealedAttributeFingerprint: sealedFp,
      capturedAt: capturedAt,
      actorId: actorId,
      pricing: pricing,
    );
    final derived = deriveContentFingerprint(body);
    if (derived != storedFp) {
      throw const FormatException(
        'اثرانگشت محتوا با بدنهٔ اسنپ‌شات ناسازگار است.',
      );
    }
    return ZarManufacturedPricingSnapshot._(
      workspaceId: workspaceId,
      snapshotId: snapshotId,
      identityKey: identityKey,
      pricing: pricing,
      sealedAttributeFingerprint: sealedFp,
      capturedAt: capturedAt,
      actorId: actorId,
      contentFingerprint: derived,
    );
  }
}

/// Builds an immutable snapshot bound to a sealed catalog piece.
///
/// Always recomputes from [policyInput] — no caller-supplied pricing result
/// is accepted (prevents same-money / different-policy substitution).
/// [contentFingerprint] is always derived internally.
ZarManufacturedPricingSnapshot zarBuildManufacturedPricingSnapshot({
  required String workspaceId,
  required String snapshotId,
  required ZarManufacturedPieceRecord sealedPiece,
  required ZarManufacturedPricingInput policyInput,
  required String actorId,
  DateTime? capturedAt,
}) {
  if (workspaceId.trim().isEmpty || snapshotId.trim().isEmpty) {
    throw const FormatException('شناسه فضای کاری/اسنپ‌شات الزامی است.');
  }
  if (sealedPiece.workspaceId.trim() != workspaceId.trim()) {
    throw const FormatException('قطعه متعلق به فضای کاری دیگری است.');
  }
  zarAssertPricingBoundToSealedCatalog(
    catalogPiece: sealedPiece,
    input: policyInput,
  );
  final computed = ZarManufacturedPricingCalculator.compute(policyInput);
  zarAssertPricingBoundToSealedCatalog(
    catalogPiece: sealedPiece,
    input: policyInput,
    pricing: computed,
  );
  final sealedFp = zarManufacturedSealedAttributeFingerprint(sealedPiece);
  final at = (capturedAt ?? DateTime.now()).toUtc();
  final body = ZarManufacturedPricingSnapshot.canonicalContentBody(
    workspaceId: workspaceId,
    snapshotId: snapshotId,
    identityKey: computed.identityKey,
    sealedAttributeFingerprint: sealedFp,
    capturedAt: at,
    actorId: actorId,
    pricing: computed,
  );
  final fp = ZarManufacturedPricingSnapshot.deriveContentFingerprint(body);
  return ZarManufacturedPricingSnapshot._(
    workspaceId: workspaceId.trim(),
    snapshotId: snapshotId.trim(),
    identityKey: computed.identityKey,
    pricing: computed,
    sealedAttributeFingerprint: sealedFp,
    capturedAt: at,
    actorId: actorId.trim(),
    contentFingerprint: fp,
  );
}

/// Shared fail-closed validator for durable SQLite pricing snapshot rows.
///
/// Used by insert verification, authorized read, and duplicate replay.
/// Compares row columns against payload and recomputes pricing + fingerprint.
ZarManufacturedPricingSnapshot zarValidateDurablePricingSnapshotRow({
  required String workspaceId,
  required String snapshotId,
  required String identityKey,
  required String actorId,
  required String capturedAt,
  required String contentFingerprint,
  required Map<String, Object?> payloadMap,
}) {
  final ws = workspaceId.trim();
  final sid = snapshotId.trim();
  final ik = identityKey.trim();
  final actor = actorId.trim();
  final capturedCol = DateTime.parse(capturedAt).toUtc().toIso8601String();
  final fpCol = contentFingerprint.trim();

  if ('${payloadMap['workspaceId']}'.trim() != ws ||
      '${payloadMap['snapshotId']}'.trim() != sid ||
      '${payloadMap['identityKey']}'.trim() != ik ||
      '${payloadMap['actorId']}'.trim() != actor) {
    throw const FormatException(
      'فراداده ردیف اسنپ‌شات با payload ناسازگار است.',
    );
  }
  final payloadCaptured = DateTime.parse(
    payloadMap['capturedAt']! as String,
  ).toUtc().toIso8601String();
  if (payloadCaptured != capturedCol) {
    throw const FormatException(
      'زمان ثبت ردیف با payload ناسازگار است.',
    );
  }
  if ('${payloadMap['contentFingerprint']}'.trim() != fpCol) {
    throw const FormatException(
      'اثرانگشت ستون با payload ناسازگار است.',
    );
  }

  final snap = ZarManufacturedPricingSnapshot.fromMap(
    Map<String, Object?>.from(payloadMap),
  );
  if (snap.workspaceId.trim() != ws ||
      snap.snapshotId != sid ||
      snap.identityKey != ik ||
      snap.actorId.trim() != actor ||
      snap.capturedAt.toUtc().toIso8601String() != capturedCol ||
      snap.contentFingerprint != fpCol) {
    throw const FormatException(
      'هیدریشن اسنپ‌شات قیمت ناسازگار است.',
    );
  }
  return snap;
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
