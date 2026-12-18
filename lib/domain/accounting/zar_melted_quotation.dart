import '../zar_domain_models.dart';
import 'zar_canonical_command.dart';
import 'zar_exact_money_and_metal.dart';
import 'zar_manufactured_pricing.dart';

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

  /// O1 — convert physical mithqal quantity to canonical grams **once**.
  static String physicalMithqalToGrams(String mithqalQuantity) {
    final raw = mithqalQuantity.trim();
    if (raw.isEmpty) {
      throw const FormatException('مقدار مثقال فیزیکی خالی است.');
    }
    final grams = ZarExactMoneyAndMetal.weightMithqalToGrams(raw);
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
    final n = _requirePositiveExactDecimal(actualAlloyGrams, field: 'وزن آلیاژ');
    return ZarExactMoneyAndMetal.pureGoldGrams(
      weightGrams: n.toString(),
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
    final n = _requirePositiveExactDecimal(actualAlloyGrams, field: 'وزن آلیاژ');
    return ZarExactMoneyAndMetal.equivalentFinenessGrams(
      weightGrams: n.toString(),
      sourceFineness: fineness.toString().padLeft(3, '0'),
      targetFineness: referenceFineness.toString().padLeft(3, '0'),
    );
  }

  /// Exact consideration rational before money rounding:
  /// `C_exact = (N × F × Q) / (F_ref × W_ref)`.
  ///
  /// Prefer [previewConsiderationToman] for monetary results (single half-up).
  static ZarExactDecimal exactConsiderationRational({
    required String actualAlloyGramsN,
    required int finenessF,
    required int referenceFinenessFRef,
    required String referenceWeightGramsWRef,
    required BigInt quotationTomanQ,
  }) {
    final parts = _validatedRationalParts(
      actualAlloyGramsN: actualAlloyGramsN,
      finenessF: finenessF,
      referenceFinenessFRef: referenceFinenessFRef,
      referenceWeightGramsWRef: referenceWeightGramsWRef,
      quotationTomanQ: quotationTomanQ,
    );
    final n = parts.n;
    final w = parts.wRef;
    var num = n.unscaled *
        BigInt.from(finenessF) *
        quotationTomanQ *
        BigInt.from(10).pow(w.scale);
    var den = BigInt.from(referenceFinenessFRef) *
        w.unscaled *
        BigInt.from(10).pow(n.scale);
    if (den == BigInt.zero) {
      throw const FormatException('مخرج محاسبه مظنه صفر است.');
    }
    final g = num.gcd(den);
    num = num ~/ g;
    den = den ~/ g;

    var twos = 0;
    var fives = 0;
    var d = den;
    while (d.isEven) {
      d = d ~/ BigInt.two;
      twos++;
    }
    while (d.remainder(BigInt.from(5)) == BigInt.zero) {
      d = d ~/ BigInt.from(5);
      fives++;
    }
    if (d != BigInt.one) {
      // Non-terminating rational — high-scale witness only (not a money path).
      return ZarExactDecimal.parse(num.toString()).divide(
        ZarExactDecimal.parse(den.toString()),
        decimalPlaces: 24,
      );
    }
    final scale = twos > fives ? twos : fives;
    var unscaled = num;
    for (var i = 0; i < scale - twos; i++) {
      unscaled *= BigInt.two;
    }
    for (var i = 0; i < scale - fives; i++) {
      unscaled *= BigInt.from(5);
    }
    if (scale == 0) {
      return ZarExactDecimal.parse(unscaled.toString());
    }
    final digits = unscaled.abs().toString().padLeft(scale + 1, '0');
    final split = digits.length - scale;
    final sign = unscaled.isNegative ? '-' : '';
    return ZarExactDecimal.parse(
      '$sign${digits.substring(0, split)}.${digits.substring(split)}',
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
      actualAlloyGramsN: actualAlloyGramsN,
      finenessF: finenessF,
      referenceFinenessFRef: referenceFinenessFRef,
      referenceWeightGramsWRef: referenceWeightGramsWRef,
      quotationTomanQ: quotationTomanQ,
    );
    final n = parts.n;
    final w = parts.wRef;
    // (N_unscaled * F * Q * 10^w.scale) / (F_ref * W_unscaled * 10^n.scale)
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

  /// Forbidden Q3-neg path: round display equivalent then × Q as money.
  /// Exposed only so tests prove it must **not** be used for consideration.
  static BigInt forbiddenPrematureDisplayRoundMoney({
    required String actualAlloyGramsN,
    required int finenessF,
    required int referenceFinenessFRef,
    required BigInt quotationTomanQ,
  }) {
    final display = equivalentGramsDisplay(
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

  static void _requireFineness(int fineness, {required String field}) {
    if (fineness < 1 || fineness > 1000) {
      throw FormatException('$field باید عدد صحیح ۱ تا ۱۰۰۰ باشد.');
    }
  }

  static ZarExactDecimal _requirePositiveExactDecimal(
    String raw, {
    required String field,
  }) {
    final t = raw.trim();
    if (t.isEmpty) {
      throw FormatException('$field خالی است.');
    }
    final d = ZarExactDecimal.parse(t);
    if (d.unscaled <= BigInt.zero) {
      throw FormatException('$field باید مثبت باشد.');
    }
    return d;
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
    final n = _requirePositiveExactDecimal(
      actualAlloyGramsN,
      field: 'وزن آلیاژ',
    );
    final w = _requirePositiveExactDecimal(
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

  /// Caller labels a physical-mithqal commercial reference; [W_ref] must still
  /// be the explicit gram mass of that reference (never silently 1.000 g).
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
    if (roundingPolicyVersion.trim().isEmpty) {
      throw const FormatException('نسخه سیاست گرد کردن خالی است.');
    }
    _rejectContradictoryBasis(
      referenceBasis: referenceBasis,
      referenceWeightGramsWRef: referenceWeightGramsWRef,
    );
    final preview = ZarMeltedQuotationMath.previewConsiderationToman(
      actualAlloyGramsN: actualAlloyGramsN,
      finenessF: finenessF,
      referenceFinenessFRef: referenceFinenessFRef,
      referenceWeightGramsWRef: referenceWeightGramsWRef,
      quotationTomanQ: quotationTomanQ,
    );
    final n = ZarExactDecimal.parse(actualAlloyGramsN.trim()).toString();
    final w = ZarExactDecimal.parse(referenceWeightGramsWRef.trim()).toString();
    final envelope = ZarMeltedQuotationEnvelope._(
      quoteId: id,
      actualAlloyGramsN: n,
      finenessF: finenessF,
      quotationTomanQ: quotationTomanQ,
      referenceWeightGramsWRef: w,
      referenceFinenessFRef: referenceFinenessFRef,
      referenceBasis: referenceBasis,
      quoteSource: source,
      quotedAt: quotedAt.toUtc(),
      roundingPolicyVersion: roundingPolicyVersion.trim(),
      previewConsiderationToman: preview,
      contentFingerprint: '', // filled below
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
      negotiationNote: note,
      acceptedAt: (acceptedAt ?? DateTime.now()).toUtc(),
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
    final currency = '${map['quoteCurrency'] ?? ''}'.trim();
    if (currency != ZarMeltedQuotationMath.quoteCurrencyToman) {
      throw const FormatException('ارز مظنه فقط تومان مجاز است.');
    }
    final basisName = '${map['referenceBasis'] ?? ''}'.trim();
    final basis = ZarMeltedQuoteReferenceBasis.values.asNameMap()[basisName];
    if (basis == null) {
      throw const FormatException('مرجع واحد مظنه نامعتبر است.');
    }
    final qRaw = '${map['quotationTomanQ'] ?? ''}'.trim();
    final previewRaw = '${map['previewConsiderationToman'] ?? ''}'.trim();
    final fpRaw = '${map['contentFingerprint'] ?? ''}'.trim();
    final quotedAtRaw = '${map['quotedAt'] ?? ''}'.trim();
    if (qRaw.isEmpty || previewRaw.isEmpty || fpRaw.isEmpty || quotedAtRaw.isEmpty) {
      throw const FormatException('فیلدهای اجباری مظنه ناقص است.');
    }
    final q = BigInt.parse(qRaw);
    final preview = BigInt.parse(previewRaw);
    final f = _intField(map['finenessF'], 'عیار واقعی');
    final fRef = _intField(map['referenceFinenessFRef'], 'عیار مرجع');
    final n = '${map['actualAlloyGramsN'] ?? ''}'.trim();
    final w = '${map['referenceWeightGramsWRef'] ?? ''}'.trim();
    final source = '${map['quoteSource'] ?? ''}'.trim();
    final policy = '${map['roundingPolicyVersion'] ?? ''}'.trim();
    final id = '${map['quoteId'] ?? ''}'.trim();
    if (id.isEmpty || source.isEmpty || policy.isEmpty) {
      throw const FormatException('فیلدهای اجباری مظنه ناقص است.');
    }
    _rejectContradictoryBasis(referenceBasis: basis, referenceWeightGramsWRef: w);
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
    BigInt? agreed;
    final agreedRaw = map['agreedConsiderationToman'];
    if (agreedRaw != null) {
      final s = '$agreedRaw'.trim();
      if (s.isEmpty) {
        throw const FormatException('مبلغ توافقی مظنه نامعتبر است.');
      }
      agreed = BigInt.parse(s);
      ZarCanonicalAccountingCommand.assertSafeTomanInteger(
        agreed,
        field: 'agreedConsiderationToman',
      );
    }
    DateTime? acceptedAt;
    final acceptedRaw = map['acceptedAt'];
    if (acceptedRaw != null) {
      final s = '$acceptedRaw'.trim();
      if (s.isEmpty) {
        throw const FormatException('زمان پذیرش مظنه نامعتبر است.');
      }
      acceptedAt = DateTime.parse(s).toUtc();
    }
    if (agreed != null && acceptedAt == null) {
      throw const FormatException('پذیرش مظنه بدون زمان پذیرش رد شد.');
    }
    if (agreed == null && acceptedAt != null) {
      throw const FormatException('زمان پذیرش بدون مبلغ توافقی رد شد.');
    }
    final noteRaw = map['negotiationNote'];
    final note = noteRaw == null ? null : '$noteRaw'.trim();
    if (agreed != null &&
        agreed != preview &&
        (note == null || note.isEmpty)) {
      throw const FormatException(
        'تفاوت مبلغ توافقی با پیش‌نمایش مظنه نیازمند توضیح است.',
      );
    }
    final envelope = ZarMeltedQuotationEnvelope._(
      quoteId: id,
      actualAlloyGramsN: ZarExactDecimal.parse(n).toString(),
      finenessF: f,
      quotationTomanQ: q,
      referenceWeightGramsWRef: ZarExactDecimal.parse(w).toString(),
      referenceFinenessFRef: fRef,
      referenceBasis: basis,
      quoteSource: source,
      quotedAt: DateTime.parse(quotedAtRaw).toUtc(),
      roundingPolicyVersion: policy,
      previewConsiderationToman: preview,
      contentFingerprint: fpRaw,
      agreedConsiderationToman: agreed,
      negotiationNote: (note == null || note.isEmpty) ? null : note,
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
    final w = ZarExactDecimal.parse(referenceWeightGramsWRef.trim());
    if (w.unscaled <= BigInt.zero) {
      throw const FormatException('وزن مرجع مظنه باید مثبت باشد.');
    }
    // Q6: mithqal label with contradictory 1-gram basis.
    if (referenceBasis == ZarMeltedQuoteReferenceBasis.physicalMithqalLabeled) {
      final oneGram = ZarExactDecimal.parse('1');
      final mithqal = ZarExactDecimal.parse(
        ZarMeltedQuotationMath.physicalMithqalGrams,
      );
      final sameAsOne = ZarManufacturedPricingCalculator.exactDecimalEqual(
        w.toString(),
        oneGram.toString(),
      );
      if (sameAsOne) {
        throw const FormatException(
          'برچسب مثقال فیزیکی با وزن مرجع ۱ گرم ناسازگار است.',
        );
      }
      // Allow any positive explicit gram W_ref that is not the contradictory
      // silent 1 g shortcut; typical physical-mithqal ref uses 4.6083 g.
      final sameAsMithqal = ZarManufacturedPricingCalculator.exactDecimalEqual(
        w.toString(),
        mithqal.toString(),
      );
      if (!sameAsMithqal) {
        // Still valid if caller documents a multi-mithqal gram mass explicitly
        // (exact positive grams). Only the 1 g contradiction is hard-rejected.
      }
    }
  }

  static int _intField(Object? raw, String field) {
    if (raw is int) {
      if (raw < 1 || raw > 1000) {
        throw FormatException('$field باید عدد صحیح ۱ تا ۱۰۰۰ باشد.');
      }
      return raw;
    }
    final s = '$raw'.trim();
    if (!RegExp(r'^\d{1,4}$').hasMatch(s)) {
      throw FormatException('$field نامعتبر است.');
    }
    final v = int.parse(s);
    if (v < 1 || v > 1000) {
      throw FormatException('$field باید عدد صحیح ۱ تا ۱۰۰۰ باشد.');
    }
    return v;
  }
}
