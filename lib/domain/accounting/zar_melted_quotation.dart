import '../zar_domain_models.dart';
import 'zar_canonical_command.dart';
import 'zar_exact_money_and_metal.dart';
import 'zar_manufactured_pricing.dart';

/// Reduced exact rational `numerator / denominator` with [denominator] > 0.
/// Used only as the unrounded consideration witness — never as money.
class ZarExactConsiderationRational {
  ZarExactConsiderationRational._(this.numerator, this.denominator);

  factory ZarExactConsiderationRational.reduced(
    BigInt numerator,
    BigInt denominator,
  ) {
    if (denominator == BigInt.zero) {
      throw const FormatException('مخرج محاسبه مظنه صفر است.');
    }
    var n = numerator;
    var d = denominator;
    if (d.isNegative) {
      n = -n;
      d = -d;
    }
    final g = n.gcd(d);
    return ZarExactConsiderationRational._(n ~/ g, d ~/ g);
  }

  final BigInt numerator;
  final BigInt denominator;

  /// Terminating decimal string when the reduced denominator is of the form
  /// `2^a * 5^b`; otherwise null (non-terminating).
  String? get terminatingDecimalString {
    var d = denominator;
    var twos = 0;
    var fives = 0;
    while (d.isEven) {
      d = d ~/ BigInt.two;
      twos++;
    }
    while (d.remainder(BigInt.from(5)) == BigInt.zero) {
      d = d ~/ BigInt.from(5);
      fives++;
    }
    if (d != BigInt.one) return null;
    final scale = twos > fives ? twos : fives;
    var unscaled = numerator;
    for (var i = 0; i < scale - twos; i++) {
      unscaled *= BigInt.two;
    }
    for (var i = 0; i < scale - fives; i++) {
      unscaled *= BigInt.from(5);
    }
    if (scale == 0) return unscaled.toString();
    final digits = unscaled.abs().toString().padLeft(scale + 1, '0');
    final split = digits.length - scale;
    final sign = unscaled.isNegative ? '-' : '';
    final frac = digits.substring(split).replaceFirst(RegExp(r'0+$'), '');
    if (frac.isEmpty) return '$sign${digits.substring(0, split)}';
    return '$sign${digits.substring(0, split)}.$frac';
  }

  @override
  String toString() => '$numerator/$denominator';
}

/// E2-C2 melted-gold exact weight / fineness / quotation contract (MLT-02 partial,
/// ACC-14 evidence extension). Domain-only — no accounting events, outbox, or PB sync.
///
/// Reuses [ZarExactDecimal] / BigInt half-up primitives. Does **not** couple to
/// manufactured commercial pricing policy; only shares [ZarManufacturedPricingCalculator]
/// half-up helpers for identical money rounding semantics.
abstract final class ZarMeltedQuotationMath {
  /// Registered physical mithqal → grams (once). Never a commercial quote basis.
  static const String physicalMithqalGrams = zarGramsPerMesghal;

  /// Rounding policy identity sealed into quotation envelopes.
  static const String roundingPolicyVersion = 'e2c2-r1-v1';

  static const String quoteCurrencyToman = 'TOMAN';

  /// Display-only equivalent weight scale (ACC-14 / O3). Never a monetary input.
  static const int equivalentDisplayDecimalPlaces = 12;

  static final RegExp _canonicalPositiveDecimal = RegExp(
    r'^(0|[1-9]\d*)(\.\d*[1-9])?$',
  );
  static final RegExp _canonicalPositiveMoney = RegExp(r'^[1-9]\d{0,37}$');
  /// Derived preview only: half-up of a valid positive rational may be zero.
  static final RegExp _canonicalNonnegativePreviewMoney =
      RegExp(r'^(0|[1-9]\d{0,37})$');

  /// User-input boundary only: UI grouping / Persian digits → canonical decimal.
  /// Wire decode must **not** call this.
  static String canonicalizeUserExactDecimal(String raw) {
    final parsed = ZarExactDecimal.parse(raw);
    if (parsed.unscaled <= BigInt.zero) {
      throw const FormatException('مقدار اعشاری باید مثبت باشد.');
    }
    return parsed.toString();
  }

  /// O1 — convert physical mithqal quantity to canonical grams **once**.
  static String physicalMithqalToGrams(String mithqalQuantity) {
    final grams = ZarExactMoneyAndMetal.weightMithqalToGrams(
      canonicalizeUserExactDecimal(mithqalQuantity),
    );
    final parsed = ZarExactDecimal.parse(grams);
    if (parsed.unscaled <= BigInt.zero) {
      throw const FormatException('وزن مثقال فیزیکی باید مثبت باشد.');
    }
    return grams;
  }

  /// O2 — pure-metal grams = alloy × fineness / 1000 (exact; ACC-14 helper).
  static String pureGoldGrams({
    required String actualAlloyGrams,
    required int fineness,
  }) {
    _requireFineness(fineness, field: 'عیار واقعی');
    final n = canonicalizeUserExactDecimal(actualAlloyGrams);
    return ZarExactMoneyAndMetal.pureGoldGrams(
      weightGrams: n,
      fineness: fineness.toString().padLeft(3, '0'),
    );
  }

  /// O3 — equivalent grams at [referenceFineness] (display-only; scale-12 half-up).
  /// Must never feed monetary consideration.
  static String equivalentGramsDisplay({
    required String actualAlloyGrams,
    required int fineness,
    required int referenceFineness,
  }) {
    _requireFineness(fineness, field: 'عیار واقعی');
    _requireFineness(referenceFineness, field: 'عیار مرجع');
    final n = canonicalizeUserExactDecimal(actualAlloyGrams);
    return ZarExactMoneyAndMetal.equivalentFinenessGrams(
      weightGrams: n,
      sourceFineness: fineness.toString().padLeft(3, '0'),
      targetFineness: referenceFineness.toString().padLeft(3, '0'),
    );
  }

  /// Exact consideration rational before money rounding:
  /// `C_exact = (N × F × Q) / (F_ref × W_ref)`.
  ///
  /// Returns reduced numerator/denominator. Never a rounded approximation.
  /// Prefer [previewConsiderationToman] for monetary results (single half-up).
  static ZarExactConsiderationRational exactConsiderationRational({
    required String actualAlloyGramsN,
    required int finenessF,
    required int referenceFinenessFRef,
    required String referenceWeightGramsWRef,
    required BigInt quotationTomanQ,
  }) {
    final parts = _validatedRationalParts(
      actualAlloyGramsN: canonicalizeUserExactDecimal(actualAlloyGramsN),
      finenessF: finenessF,
      referenceFinenessFRef: referenceFinenessFRef,
      referenceWeightGramsWRef: canonicalizeUserExactDecimal(
        referenceWeightGramsWRef,
      ),
      quotationTomanQ: quotationTomanQ,
    );
    return _rationalFromParts(
      n: parts.n,
      wRef: parts.wRef,
      finenessF: finenessF,
      referenceFinenessFRef: referenceFinenessFRef,
      quotationTomanQ: quotationTomanQ,
    );
  }

  /// Single money round: `C_toman = round_half_up_toman(C_exact)`.
  /// BigInt rational path — never prices from display-rounded equivalent weight.
  static BigInt previewConsiderationToman({
    required String actualAlloyGramsN,
    required int finenessF,
    required int referenceFinenessFRef,
    required String referenceWeightGramsWRef,
    required BigInt quotationTomanQ,
  }) {
    final parts = _validatedRationalParts(
      actualAlloyGramsN: canonicalizeUserExactDecimal(actualAlloyGramsN),
      finenessF: finenessF,
      referenceFinenessFRef: referenceFinenessFRef,
      referenceWeightGramsWRef: canonicalizeUserExactDecimal(
        referenceWeightGramsWRef,
      ),
      quotationTomanQ: quotationTomanQ,
    );
    final n = parts.n;
    final w = parts.wRef;
    final numerator = n.unscaled *
        BigInt.from(finenessF) *
        quotationTomanQ *
        BigInt.from(10).pow(w.scale);
    final denominator = BigInt.from(referenceFinenessFRef) *
        w.unscaled *
        BigInt.from(10).pow(n.scale);
    return ZarManufacturedPricingCalculator.roundHalfUpQuotient(
      numerator,
      denominator,
    );
  }

  static ZarExactConsiderationRational _rationalFromParts({
    required ZarExactDecimal n,
    required ZarExactDecimal wRef,
    required int finenessF,
    required int referenceFinenessFRef,
    required BigInt quotationTomanQ,
  }) {
    final numerator = n.unscaled *
        BigInt.from(finenessF) *
        quotationTomanQ *
        BigInt.from(10).pow(wRef.scale);
    final denominator = BigInt.from(referenceFinenessFRef) *
        wRef.unscaled *
        BigInt.from(10).pow(n.scale);
    return ZarExactConsiderationRational.reduced(numerator, denominator);
  }

  static void _requireFineness(int fineness, {required String field}) {
    if (fineness < 1 || fineness > 1000) {
      throw FormatException('$field باید عدد صحیح ۱ تا ۱۰۰۰ باشد.');
    }
  }

  static ZarExactDecimal parseCanonicalPositiveDecimal(
    String raw, {
    required String field,
  }) {
    if (!_canonicalPositiveDecimal.hasMatch(raw)) {
      throw FormatException('$field باید رشته اعشاری کانونیکال مثبت باشد.');
    }
    final parts = raw.split('.');
    final unscaled = BigInt.parse(parts.join());
    if (unscaled <= BigInt.zero) {
      throw FormatException('$field باید مثبت باشد.');
    }
    final parsed = ZarExactDecimal.parse(raw);
    if (parsed.toString() != raw) {
      throw FormatException('$field باید رشته اعشاری کانونیکال باشد.');
    }
    return parsed;
  }

  static BigInt parseCanonicalPositiveMoney(Object? raw, {required String field}) {
    if (raw is! String) {
      throw FormatException('$field باید رشته مبلغ کانونیکال باشد.');
    }
    if (!_canonicalPositiveMoney.hasMatch(raw)) {
      throw FormatException('$field باید عدد صحیح تومان کانونیکال باشد.');
    }
    final value = BigInt.parse(raw);
    ZarCanonicalAccountingCommand.assertSafeTomanInteger(value, field: field);
    if (value.toString() != raw) {
      throw FormatException('$field باید عدد صحیح تومان کانونیکال باشد.');
    }
    return value;
  }

  /// Canonical nonnegative integer for a **derived** preview field.
  /// `'0'` is allowed when single half-up rounding of a valid quote yields zero.
  /// Quotation price Q and agreed consideration stay on [parseCanonicalPositiveMoney].
  static BigInt parseCanonicalNonnegativePreviewMoney(
    Object? raw, {
    required String field,
  }) {
    if (raw is! String) {
      throw FormatException('$field باید رشته مبلغ کانونیکال باشد.');
    }
    if (!_canonicalNonnegativePreviewMoney.hasMatch(raw)) {
      throw FormatException('$field باید عدد صحیح تومان کانونیکال باشد.');
    }
    final value = BigInt.parse(raw);
    if (value < BigInt.zero) {
      throw FormatException('$field باید عدد صحیح تومان کانونیکال باشد.');
    }
    final digits = value.toString().length;
    if (digits > ZarCanonicalAccountingCommand.maxExactIntDigits) {
      throw FormatException(
        '$field exceeds product exact integer digit limit (${ZarCanonicalAccountingCommand.maxExactIntDigits}).',
      );
    }
    if (value.toString() != raw) {
      throw FormatException('$field باید عدد صحیح تومان کانونیکال باشد.');
    }
    return value;
  }

  static ({ZarExactDecimal n, ZarExactDecimal wRef}) _validatedRationalParts({
    required String actualAlloyGramsN,
    required int finenessF,
    required int referenceFinenessFRef,
    required String referenceWeightGramsWRef,
    required BigInt quotationTomanQ,
  }) {
    _requireFineness(finenessF, field: 'عیار واقعی');
    _requireFineness(referenceFinenessFRef, field: 'عیار مرجع مظنه');
    if (quotationTomanQ <= BigInt.zero) {
      throw const FormatException('مبلغ مظنه باید مثبت باشد.');
    }
    ZarCanonicalAccountingCommand.assertSafeTomanInteger(
      quotationTomanQ,
      field: 'quotationTomanQ',
    );
    final n = parseCanonicalPositiveDecimal(
      actualAlloyGramsN,
      field: 'وزن آلیاژ',
    );
    final w = parseCanonicalPositiveDecimal(
      referenceWeightGramsWRef,
      field: 'وزن مرجع مظنه',
    );
    return (n: n, wRef: w);
  }
}

/// Explicit unit / reference basis for the quotation envelope (not a silent default).
enum ZarMeltedQuoteReferenceBasis {
  /// [W_ref] is an explicit gram mass (commercial or physical).
  explicitGrams,

  /// Caller labels a physical-mithqal commercial reference; [W_ref] must be
  /// exactly one physical mithqal (`4.6083` g). Arbitrary gram references use
  /// [explicitGrams]. Multiple mithqal counts are not a C2 wire field.
  physicalMithqalLabeled,
}

/// Immutable melted quotation envelope — preview vs negotiated consideration.
class ZarMeltedQuotationEnvelope {
  ZarMeltedQuotationEnvelope._({
    required this.quoteId,
    required this.actualAlloyGramsN,
    required this.finenessF,
    required this.quotationTomanQ,
    required this.referenceWeightGramsWRef,
    required this.referenceFinenessFRef,
    required this.referenceBasis,
    required this.quoteSource,
    required this.quotedAt,
    required this.roundingPolicyVersion,
    required this.previewConsiderationToman,
    required this.contentFingerprint,
    this.agreedConsiderationToman,
    this.negotiationNote,
    this.acceptedAt,
  });

  /// Build a validated preview envelope (not yet accepted).
  /// Construction is the user-input boundary: decimals may be UI-normalized.
  factory ZarMeltedQuotationEnvelope.preview({
    required String quoteId,
    required String actualAlloyGramsN,
    required int finenessF,
    required BigInt quotationTomanQ,
    required String referenceWeightGramsWRef,
    required int referenceFinenessFRef,
    required ZarMeltedQuoteReferenceBasis referenceBasis,
    required String quoteSource,
    required DateTime quotedAt,
    String roundingPolicyVersion =
        ZarMeltedQuotationMath.roundingPolicyVersion,
  }) {
    final id = quoteId.trim();
    final source = quoteSource.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه مظنه خالی است.');
    }
    if (source.isEmpty) {
      throw const FormatException('منبع مظنه خالی است.');
    }
    if (roundingPolicyVersion !=
        ZarMeltedQuotationMath.roundingPolicyVersion) {
      throw const FormatException('نسخه سیاست گرد کردن پشتیبانی نمی‌شود.');
    }
    final n = ZarMeltedQuotationMath.canonicalizeUserExactDecimal(
      actualAlloyGramsN,
    );
    final w = ZarMeltedQuotationMath.canonicalizeUserExactDecimal(
      referenceWeightGramsWRef,
    );
    _rejectContradictoryBasis(
      referenceBasis: referenceBasis,
      referenceWeightGramsWRef: w,
    );
    final preview = ZarMeltedQuotationMath.previewConsiderationToman(
      actualAlloyGramsN: n,
      finenessF: finenessF,
      referenceFinenessFRef: referenceFinenessFRef,
      referenceWeightGramsWRef: w,
      quotationTomanQ: quotationTomanQ,
    );
    final quotedUtc = quotedAt.toUtc();
    final envelope = ZarMeltedQuotationEnvelope._(
      quoteId: id,
      actualAlloyGramsN: n,
      finenessF: finenessF,
      quotationTomanQ: quotationTomanQ,
      referenceWeightGramsWRef: w,
      referenceFinenessFRef: referenceFinenessFRef,
      referenceBasis: referenceBasis,
      quoteSource: source,
      quotedAt: quotedUtc,
      roundingPolicyVersion: roundingPolicyVersion,
      previewConsiderationToman: preview,
      contentFingerprint: '',
    );
    final fp = deriveContentFingerprint(envelope);
    return envelope._copyWithFingerprint(fp);
  }

  final String quoteId;
  final String actualAlloyGramsN;
  final int finenessF;
  final BigInt quotationTomanQ;
  final String referenceWeightGramsWRef;
  final int referenceFinenessFRef;
  final ZarMeltedQuoteReferenceBasis referenceBasis;
  final String quoteSource;
  final DateTime quotedAt;
  final String roundingPolicyVersion;
  final BigInt previewConsiderationToman;
  final String contentFingerprint;

  /// Null until [accept]. Authoritative after acceptance.
  final BigInt? agreedConsiderationToman;
  final String? negotiationNote;
  final DateTime? acceptedAt;

  bool get isAccepted => agreedConsiderationToman != null;

  String get quoteCurrency => ZarMeltedQuotationMath.quoteCurrencyToman;

  /// Accept with optional negotiated override. Preview never silently wins.
  ZarMeltedQuotationEnvelope accept({
    required BigInt agreedConsiderationToman,
    String? negotiationNote,
    DateTime? acceptedAt,
  }) {
    if (isAccepted) {
      throw const FormatException('مظنه قبلاً پذیرفته شده و تغییرپذیر نیست.');
    }
    ZarCanonicalAccountingCommand.assertSafeTomanInteger(
      agreedConsiderationToman,
      field: 'agreedConsiderationToman',
    );
    final note = negotiationNote?.trim();
    if (agreedConsiderationToman != previewConsiderationToman) {
      if (note == null || note.isEmpty) {
        throw const FormatException(
          'تفاوت مبلغ توافقی با پیش‌نمایش مظنه نیازمند توضیح است.',
        );
      }
    }
    final at = (acceptedAt ?? DateTime.now()).toUtc();
    if (at.isBefore(quotedAt)) {
      throw const FormatException('زمان پذیرش نمی‌تواند قبل از زمان مظنه باشد.');
    }
    final next = ZarMeltedQuotationEnvelope._(
      quoteId: quoteId,
      actualAlloyGramsN: actualAlloyGramsN,
      finenessF: finenessF,
      quotationTomanQ: quotationTomanQ,
      referenceWeightGramsWRef: referenceWeightGramsWRef,
      referenceFinenessFRef: referenceFinenessFRef,
      referenceBasis: referenceBasis,
      quoteSource: quoteSource,
      quotedAt: quotedAt,
      roundingPolicyVersion: roundingPolicyVersion,
      previewConsiderationToman: previewConsiderationToman,
      contentFingerprint: contentFingerprint,
      agreedConsiderationToman: agreedConsiderationToman,
      negotiationNote: (note == null || note.isEmpty) ? null : note,
      acceptedAt: at,
    );
    final fp = deriveContentFingerprint(next);
    return next._copyWithFingerprint(fp);
  }

  /// Identity-bearing mutation after accept is rejected (new quote required).
  ZarMeltedQuotationEnvelope withIdentityFields({
    String? actualAlloyGramsN,
    int? finenessF,
    BigInt? quotationTomanQ,
    String? referenceWeightGramsWRef,
    int? referenceFinenessFRef,
  }) {
    if (isAccepted) {
      throw const FormatException(
        'پس از پذیرش، فیلدهای هویتی مظنه قابل تغییر نیست؛ مظنه جدید بسازید.',
      );
    }
    return ZarMeltedQuotationEnvelope.preview(
      quoteId: quoteId,
      actualAlloyGramsN: actualAlloyGramsN ?? this.actualAlloyGramsN,
      finenessF: finenessF ?? this.finenessF,
      quotationTomanQ: quotationTomanQ ?? this.quotationTomanQ,
      referenceWeightGramsWRef:
          referenceWeightGramsWRef ?? this.referenceWeightGramsWRef,
      referenceFinenessFRef: referenceFinenessFRef ?? this.referenceFinenessFRef,
      referenceBasis: referenceBasis,
      quoteSource: quoteSource,
      quotedAt: quotedAt,
      roundingPolicyVersion: roundingPolicyVersion,
    );
  }

  Map<String, Object?> toMap() => {
        'quoteId': quoteId,
        'actualAlloyGramsN': actualAlloyGramsN,
        'finenessF': finenessF,
        'quotationTomanQ': quotationTomanQ.toString(),
        'referenceWeightGramsWRef': referenceWeightGramsWRef,
        'referenceFinenessFRef': referenceFinenessFRef,
        'referenceBasis': referenceBasis.name,
        'quoteCurrency': quoteCurrency,
        'quoteSource': quoteSource,
        'quotedAt': quotedAt.toUtc().toIso8601String(),
        'roundingPolicyVersion': roundingPolicyVersion,
        'previewConsiderationToman': previewConsiderationToman.toString(),
        'contentFingerprint': contentFingerprint,
        if (agreedConsiderationToman != null)
          'agreedConsiderationToman': agreedConsiderationToman!.toString(),
        if (negotiationNote != null && negotiationNote!.isNotEmpty)
          'negotiationNote': negotiationNote,
        if (acceptedAt != null)
          'acceptedAt': acceptedAt!.toUtc().toIso8601String(),
      };

  factory ZarMeltedQuotationEnvelope.fromMap(Map<String, Object?> map) {
    final currency = _requireExactString(map['quoteCurrency'], 'quoteCurrency');
    if (currency != ZarMeltedQuotationMath.quoteCurrencyToman) {
      throw const FormatException('ارز مظنه فقط تومان مجاز است.');
    }
    final basisName = _requireExactString(map['referenceBasis'], 'referenceBasis');
    final basis = ZarMeltedQuoteReferenceBasis.values.asNameMap()[basisName];
    if (basis == null) {
      throw const FormatException('مرجع واحد مظنه نامعتبر است.');
    }
    final q = ZarMeltedQuotationMath.parseCanonicalPositiveMoney(
      map['quotationTomanQ'],
      field: 'quotationTomanQ',
    );
    final preview = ZarMeltedQuotationMath.parseCanonicalNonnegativePreviewMoney(
      map['previewConsiderationToman'],
      field: 'previewConsiderationToman',
    );
    final fpRaw = _requireExactString(
      map['contentFingerprint'],
      'contentFingerprint',
    );
    final quotedAt = _requireCanonicalUtc(map['quotedAt'], 'quotedAt');
    final f = _requireCanonicalFineness(map['finenessF'], 'عیار واقعی');
    final fRef = _requireCanonicalFineness(
      map['referenceFinenessFRef'],
      'عیار مرجع',
    );
    final n = _requireCanonicalDecimalString(
      map['actualAlloyGramsN'],
      'وزن آلیاژ',
    );
    final w = _requireCanonicalDecimalString(
      map['referenceWeightGramsWRef'],
      'وزن مرجع مظنه',
    );
    final source = _requireExactString(map['quoteSource'], 'quoteSource');
    final policy = _requireExactString(
      map['roundingPolicyVersion'],
      'roundingPolicyVersion',
    );
    final id = _requireExactString(map['quoteId'], 'quoteId');
    if (policy != ZarMeltedQuotationMath.roundingPolicyVersion) {
      throw const FormatException('نسخه سیاست گرد کردن پشتیبانی نمی‌شود.');
    }
    _rejectContradictoryBasis(referenceBasis: basis, referenceWeightGramsWRef: w);

    BigInt? agreed;
    DateTime? acceptedAt;
    String? note;
    final agreedPresent = map.containsKey('agreedConsiderationToman') &&
        map['agreedConsiderationToman'] != null;
    final acceptedPresent =
        map.containsKey('acceptedAt') && map['acceptedAt'] != null;
    final notePresent =
        map.containsKey('negotiationNote') && map['negotiationNote'] != null;
    if (agreedPresent != acceptedPresent) {
      throw const FormatException('پذیرش مظنه ناقص یا ناسازگار است.');
    }
    if (agreedPresent) {
      agreed = ZarMeltedQuotationMath.parseCanonicalPositiveMoney(
        map['agreedConsiderationToman'],
        field: 'agreedConsiderationToman',
      );
      acceptedAt = _requireCanonicalUtc(map['acceptedAt'], 'acceptedAt');
      if (acceptedAt.isBefore(quotedAt)) {
        throw const FormatException(
          'زمان پذیرش نمی‌تواند قبل از زمان مظنه باشد.',
        );
      }
      if (notePresent) {
        note = _requireExactString(map['negotiationNote'], 'negotiationNote');
      }
      if (agreed != preview && (note == null || note.isEmpty)) {
        throw const FormatException(
          'تفاوت مبلغ توافقی با پیش‌نمایش مظنه نیازمند توضیح است.',
        );
      }
    } else if (notePresent) {
      throw const FormatException('یادداشت مذاکره بدون پذیرش رد شد.');
    }

    final recomputed = ZarMeltedQuotationMath.previewConsiderationToman(
      actualAlloyGramsN: n,
      finenessF: f,
      referenceFinenessFRef: fRef,
      referenceWeightGramsWRef: w,
      quotationTomanQ: q,
    );
    if (recomputed != preview) {
      throw const FormatException('پیش‌نمایش مظنه با ورودی‌ها ناسازگار است.');
    }

    final envelope = ZarMeltedQuotationEnvelope._(
      quoteId: id,
      actualAlloyGramsN: n,
      finenessF: f,
      quotationTomanQ: q,
      referenceWeightGramsWRef: w,
      referenceFinenessFRef: fRef,
      referenceBasis: basis,
      quoteSource: source,
      quotedAt: quotedAt,
      roundingPolicyVersion: policy,
      previewConsiderationToman: preview,
      contentFingerprint: fpRaw,
      agreedConsiderationToman: agreed,
      negotiationNote: note,
      acceptedAt: acceptedAt,
    );
    final derived = deriveContentFingerprint(envelope);
    if (derived != fpRaw) {
      throw const FormatException('اثرانگشت مظنه ناسازگار است.');
    }
    return envelope;
  }

  static Map<String, Object?> canonicalBody(ZarMeltedQuotationEnvelope e) => {
        'quoteId': e.quoteId,
        'actualAlloyGramsN': e.actualAlloyGramsN,
        'finenessF': e.finenessF,
        'quotationTomanQ': e.quotationTomanQ.toString(),
        'referenceWeightGramsWRef': e.referenceWeightGramsWRef,
        'referenceFinenessFRef': e.referenceFinenessFRef,
        'referenceBasis': e.referenceBasis.name,
        'quoteCurrency': ZarMeltedQuotationMath.quoteCurrencyToman,
        'quoteSource': e.quoteSource,
        'quotedAt': e.quotedAt.toUtc().toIso8601String(),
        'roundingPolicyVersion': e.roundingPolicyVersion,
        'previewConsiderationToman': e.previewConsiderationToman.toString(),
        if (e.agreedConsiderationToman != null)
          'agreedConsiderationToman': e.agreedConsiderationToman!.toString(),
        if (e.negotiationNote != null && e.negotiationNote!.isNotEmpty)
          'negotiationNote': e.negotiationNote,
        if (e.acceptedAt != null)
          'acceptedAt': e.acceptedAt!.toUtc().toIso8601String(),
      };

  static String deriveContentFingerprint(ZarMeltedQuotationEnvelope e) =>
      ZarCanonicalAccountingCommand.fingerprintEnvelope(canonicalBody(e));

  ZarMeltedQuotationEnvelope _copyWithFingerprint(String fp) =>
      ZarMeltedQuotationEnvelope._(
        quoteId: quoteId,
        actualAlloyGramsN: actualAlloyGramsN,
        finenessF: finenessF,
        quotationTomanQ: quotationTomanQ,
        referenceWeightGramsWRef: referenceWeightGramsWRef,
        referenceFinenessFRef: referenceFinenessFRef,
        referenceBasis: referenceBasis,
        quoteSource: quoteSource,
        quotedAt: quotedAt,
        roundingPolicyVersion: roundingPolicyVersion,
        previewConsiderationToman: previewConsiderationToman,
        contentFingerprint: fp,
        agreedConsiderationToman: agreedConsiderationToman,
        negotiationNote: negotiationNote,
        acceptedAt: acceptedAt,
      );

  static void _rejectContradictoryBasis({
    required ZarMeltedQuoteReferenceBasis referenceBasis,
    required String referenceWeightGramsWRef,
  }) {
    final w = ZarMeltedQuotationMath.parseCanonicalPositiveDecimal(
      referenceWeightGramsWRef,
      field: 'وزن مرجع مظنه',
    );
    if (referenceBasis == ZarMeltedQuoteReferenceBasis.physicalMithqalLabeled) {
      final mithqal = ZarExactDecimal.parse(
        ZarMeltedQuotationMath.physicalMithqalGrams,
      );
      final sameAsMithqal = ZarManufacturedPricingCalculator.exactDecimalEqual(
        w.toString(),
        mithqal.toString(),
      );
      if (!sameAsMithqal) {
        throw const FormatException(
          'برچسب مثقال فیزیکی نیازمند وزن مرجع دقیقاً ۴٫۶۰۸۳ گرم است.',
        );
      }
    }
  }

  static String _requireExactString(Object? raw, String field) {
    if (raw is! String) {
      throw FormatException('$field باید رشته باشد.');
    }
    if (raw.isEmpty || raw != raw.trim()) {
      throw FormatException('$field نامعتبر است.');
    }
    return raw;
  }

  static String _requireCanonicalDecimalString(Object? raw, String field) {
    if (raw is! String) {
      throw FormatException('$field باید رشته اعشاری کانونیکال باشد.');
    }
    ZarMeltedQuotationMath.parseCanonicalPositiveDecimal(raw, field: field);
    return raw;
  }

  static int _requireCanonicalFineness(Object? raw, String field) {
    if (raw is! int) {
      throw FormatException('$field باید عدد صحیح کانونیکال باشد.');
    }
    ZarMeltedQuotationMath._requireFineness(raw, field: field);
    return raw;
  }

  static DateTime _requireCanonicalUtc(Object? raw, String field) {
    if (raw is! String) {
      throw FormatException('$field باید مهرزمان کانونیکال UTC باشد.');
    }
    late final DateTime parsed;
    try {
      parsed = DateTime.parse(raw);
    } on FormatException {
      throw FormatException('$field نامعتبر است.');
    }
    final utc = parsed.toUtc();
    if (utc.toIso8601String() != raw) {
      throw FormatException('$field باید مهرزمان کانونیکال UTC باشد.');
    }
    return utc;
  }
}
