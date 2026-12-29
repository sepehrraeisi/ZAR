import 'zar_reminder_plan.dart';

enum ZarAssetType {
  gold,
  silver,
  currency,
  coin,

  /// Manufactured gold identity family (`mgold:piece:` / `mgold:sku:`).
  /// Distinct from melted [gold] (`gold:<fineness>`). Shared GL inventory_gold.
  manufacturedGold,

  /// Unique jewelry piece family (`jewelry:piece:`). Distinct from melted gold,
  /// silver, coin, currency, and manufactured gold.
  jewelry,
}

/// Default silver market fineness for UI (sterling).
const String zarDefaultSilverFineness = '925';

enum ZarDealType { buy, sell }

enum ZarDealStatus { active, completed, cancelled }

enum ZarSettlementDirection { receive, deliver }

enum ZarSettlementStatus { open, completed, cancelled }

enum ZarGoldUnit { gram, mesghal, coin, item }

enum ZarCoinCategory { official, parsian, other }

enum ZarCoinPricingMethod { perPiece, perGram }

const String zarGramsPerMesghal = '4.6083';

/// Opaque device stamp carried on domain creates/updates (ADR Option B).
/// [installationId] is a short hash suitable for backup JSON — never a raw
/// hardware identifier.
class ZarDeviceRef {
  const ZarDeviceRef({required this.installationId, required this.label});

  final String installationId;
  final String label;

  Map<String, Object?> toMap() => {
    'installationId': installationId,
    'label': label,
  };

  factory ZarDeviceRef.fromMap(Map<String, Object?> map) {
    final id = (map['installationId'] as String?)?.trim() ?? '';
    final label = (map['label'] as String?)?.trim() ?? '';
    if (id.isEmpty || label.isEmpty) {
      throw const FormatException('Device ref requires installationId and label.');
    }
    if (id.length > 64 || label.length > 80) {
      throw const FormatException('Device ref fields are too long.');
    }
    return ZarDeviceRef(installationId: id, label: label);
  }

  @override
  bool operator ==(Object other) =>
      other is ZarDeviceRef &&
      other.installationId == installationId &&
      other.label == label;

  @override
  int get hashCode => Object.hash(installationId, label);
}

/// Append-only document activity kinds (attribution slice B).
enum ZarDocumentActivityKind { create, update, complete, cancel }

/// One capped activity row stored on deal/settlement domain JSON.
class ZarDocumentActivityEvent {
  ZarDocumentActivityEvent({
    required this.kind,
    required String actorUserId,
    required this.at,
    required String summary,
    this.deviceRef,
  }) : actorUserId = actorUserId.trim(),
       summary = summary.trim() {
    if (this.actorUserId.isEmpty) {
      throw const FormatException('Activity actorUserId is required.');
    }
    if (this.summary.isEmpty || this.summary.length > 160) {
      throw const FormatException('Activity summary length is invalid.');
    }
  }

  final ZarDocumentActivityKind kind;
  final String actorUserId;
  final DateTime at;
  final String summary;
  final ZarDeviceRef? deviceRef;

  Map<String, Object?> toMap() => {
    'kind': kind.name,
    'actorUserId': actorUserId,
    'at': at.toUtc().toIso8601String(),
    'summary': summary,
    if (deviceRef != null) 'deviceRef': deviceRef!.toMap(),
  };

  factory ZarDocumentActivityEvent.fromMap(Map<String, Object?> map) {
    final kindName = (map['kind'] as String?)?.trim() ?? '';
    final actor = (map['actorUserId'] as String?)?.trim() ?? '';
    final summary = (map['summary'] as String?)?.trim() ?? '';
    final atRaw = (map['at'] as String?)?.trim() ?? '';
    if (kindName.isEmpty || actor.isEmpty || summary.isEmpty || atRaw.isEmpty) {
      throw const FormatException('Activity event fields are incomplete.');
    }
    final kind = ZarDocumentActivityKind.values.byName(kindName);
    final at = DateTime.parse(atRaw).toUtc();
    ZarDeviceRef? device;
    final rawDevice = map['deviceRef'];
    if (rawDevice is Map) {
      device = ZarDeviceRef.fromMap(Map<String, Object?>.from(rawDevice));
    }
    return ZarDocumentActivityEvent(
      kind: kind,
      actorUserId: actor,
      at: at,
      summary: summary,
      deviceRef: device,
    );
  }
}

/// Keep the newest [maxEvents] rows (day-1 volume cap).
List<ZarDocumentActivityEvent> zarAppendDocumentActivity({
  required List<ZarDocumentActivityEvent> previous,
  required ZarDocumentActivityEvent event,
  int maxEvents = 40,
}) {
  final next = [...previous, event];
  if (next.length <= maxEvents) return next;
  return next.sublist(next.length - maxEvents);
}

/// Exact decimal arithmetic used by Iranian gold-market calculations.
/// Values are represented as normalized decimal strings and all operations use
/// integers internally; binary floating point is never involved.
class ZarExactDecimal {
  ZarExactDecimal._(this.unscaled, this.scale);

  factory ZarExactDecimal.parse(String value) {
    final normalized = normalizeDecimal(value);
    final parts = normalized.split('.');
    final scale = parts.length == 2 ? parts[1].length : 0;
    return ZarExactDecimal._(BigInt.parse(parts.join()), scale);
  }

  /// Like [parse], but accepts an optional leading `-` for signed deltas
  /// (physical movements, cashbox quantity aggregation).
  factory ZarExactDecimal.parseSigned(String value) {
    final trimmed = value.trim();
    final negative = trimmed.startsWith('-');
    final mag = ZarExactDecimal.parse(negative ? trimmed.substring(1) : trimmed);
    return negative ? ZarExactDecimal._(-mag.unscaled, mag.scale) : mag;
  }

  final BigInt unscaled;
  final int scale;

  ZarExactDecimal multiply(ZarExactDecimal other) => ZarExactDecimal._(
    unscaled * other.unscaled,
    scale + other.scale,
  )._trimmed();

  ZarExactDecimal add(ZarExactDecimal other) {
    final targetScale = scale > other.scale ? scale : other.scale;
    final left = unscaled * _pow10(targetScale - scale);
    final right = other.unscaled * _pow10(targetScale - other.scale);
    return ZarExactDecimal._(left + right, targetScale)._trimmed();
  }

  ZarExactDecimal divide(ZarExactDecimal other, {int decimalPlaces = 8}) {
    if (other.unscaled == BigInt.zero) {
      throw const FormatException('تقسیم بر صفر مجاز نیست.');
    }
    final numerator = unscaled * _pow10(other.scale + decimalPlaces);
    final denominator = other.unscaled * _pow10(scale);
    final quotient = numerator ~/ denominator;
    final remainder = numerator.remainder(denominator);
    final rounded = remainder.abs() * BigInt.two >= denominator.abs()
        ? quotient + BigInt.one
        : quotient;
    return ZarExactDecimal._(rounded, decimalPlaces)._trimmed();
  }

  int roundToWhole() {
    if (scale == 0) return unscaled.toInt();
    final divisor = _pow10(scale);
    final quotient = unscaled ~/ divisor;
    final remainder = unscaled.remainder(divisor);
    return (remainder * BigInt.two >= divisor
            ? quotient + BigInt.one
            : quotient)
        .toInt();
  }

  ZarExactDecimal _trimmed() {
    var value = unscaled;
    var digits = scale;
    while (digits > 0 && value.remainder(BigInt.from(10)) == BigInt.zero) {
      value ~/= BigInt.from(10);
      digits--;
    }
    return ZarExactDecimal._(value, digits);
  }

  @override
  String toString() {
    if (scale == 0) return unscaled.toString();
    final digits = unscaled.abs().toString().padLeft(scale + 1, '0');
    final split = digits.length - scale;
    final sign = unscaled.isNegative ? '-' : '';
    return '$sign${digits.substring(0, split)}.${digits.substring(split)}';
  }

  static BigInt _pow10(int exponent) => BigInt.from(10).pow(exponent);
}

String zarGoldWeightInGrams(String value, ZarGoldUnit unit) {
  final input = ZarExactDecimal.parse(value);
  return switch (unit) {
    ZarGoldUnit.gram => input.toString(),
    ZarGoldUnit.mesghal =>
      input.multiply(ZarExactDecimal.parse(zarGramsPerMesghal)).toString(),
    _ => throw const FormatException(
      'Gold deals support gram or mesghal only.',
    ),
  };
}

String zarGoldWeightInMesghal(String grams, {int decimalPlaces = 8}) =>
    ZarExactDecimal.parse(grams)
        .divide(
          ZarExactDecimal.parse(zarGramsPerMesghal),
          decimalPlaces: decimalPlaces,
        )
        .toString();

class ZarTomanAmount {
  const ZarTomanAmount._(this.wholeTomans);

  static const maxExactValue = 9007199254740991;

  factory ZarTomanAmount(int wholeTomans) {
    if (wholeTomans <= 0) {
      throw const FormatException('مبلغ تومان باید بیشتر از صفر باشد.');
    }
    if (wholeTomans > maxExactValue) {
      throw const FormatException('مبلغ تومان از محدوده قابل ثبت خارج است.');
    }
    return ZarTomanAmount._(wholeTomans);
  }

  final int wholeTomans;

  Map<String, Object?> toMap() => {'wholeTomans': wholeTomans};

  factory ZarTomanAmount.fromMap(Map<String, Object?> map) =>
      ZarTomanAmount(map['wholeTomans']! as int);
}

sealed class ZarDealPricing {
  const ZarDealPricing();

  ZarTomanAmount get totalToman;
  Map<String, Object?> toMap();

  static ZarDealPricing fromMap(Map<String, Object?> map) {
    switch (map['kind']) {
      case 'gold':
        return ZarGoldDealPricing.fromMap(map);
      case 'silver':
        return ZarSilverDealPricing.fromMap(map);
      case 'currency':
        return ZarCurrencyDealPricing.fromMap(map);
      case 'coin':
        return ZarCoinDealPricing.fromMap(map);
      default:
        throw const FormatException('نوع قیمت‌گذاری معامله پشتیبانی نمی‌شود.');
    }
  }
}

class ZarGoldDealPricing extends ZarDealPricing {
  ZarGoldDealPricing({
    required Object fineness,
    Object? priceReferenceFineness,
    String inputWeight = '1',
    this.inputWeightUnit = ZarGoldUnit.gram,
    this.priceUnit = ZarGoldUnit.gram,
    ZarTomanAmount? pricePerUnitToman,
    ZarTomanAmount? pricePerGramToman,
    required this.totalToman,
  }) : fineness = normalizeGoldFineness(fineness.toString()),
       priceReferenceFineness = normalizeGoldFineness(
         (priceReferenceFineness ?? fineness).toString(),
       ),
       inputWeight = normalizeDecimal(inputWeight),
       pricePerUnitToman =
           pricePerUnitToman ??
           pricePerGramToman ??
           (throw const FormatException('قیمت واحد طلا را وارد کنید.')) {
    if (!const {
          ZarGoldUnit.gram,
          ZarGoldUnit.mesghal,
        }.contains(inputWeightUnit) ||
        !const {ZarGoldUnit.gram, ZarGoldUnit.mesghal}.contains(priceUnit)) {
      throw const FormatException(
        'قیمت‌گذاری طلا فقط گرم یا مثقال است.',
      );
    }
  }

  factory ZarGoldDealPricing.calculate({
    required Object fineness,
    Object? priceReferenceFineness,
    required String inputWeight,
    required ZarGoldUnit inputWeightUnit,
    required ZarGoldUnit priceUnit,
    required ZarTomanAmount pricePerUnitToman,
  }) {
    final input = ZarExactDecimal.parse(inputWeight);
    final price = ZarExactDecimal.parse(
      pricePerUnitToman.wholeTomans.toString(),
    );
    final converted = switch ((inputWeightUnit, priceUnit)) {
      (ZarGoldUnit.gram, ZarGoldUnit.gram) ||
      (ZarGoldUnit.mesghal, ZarGoldUnit.mesghal) => input,
      (ZarGoldUnit.mesghal, ZarGoldUnit.gram) => input.multiply(
        ZarExactDecimal.parse(zarGramsPerMesghal),
      ),
      (ZarGoldUnit.gram, ZarGoldUnit.mesghal) => input.divide(
        ZarExactDecimal.parse(zarGramsPerMesghal),
      ),
      _ => throw const FormatException(
        'Gold pricing supports gram or mesghal only.',
      ),
    };
    final actual = ZarExactDecimal.parse(fineness.toString());
    final reference = ZarExactDecimal.parse(
      (priceReferenceFineness ?? fineness).toString(),
    );
    final equivalent = converted
        .multiply(actual)
        .divide(reference, decimalPlaces: 12);
    final total = equivalent.multiply(price).roundToWhole();
    return ZarGoldDealPricing(
      fineness: fineness,
      priceReferenceFineness: priceReferenceFineness ?? fineness,
      inputWeight: inputWeight,
      inputWeightUnit: inputWeightUnit,
      priceUnit: priceUnit,
      pricePerUnitToman: pricePerUnitToman,
      totalToman: ZarTomanAmount(total),
    );
  }

  final String fineness;
  final String priceReferenceFineness;
  final String inputWeight;
  final ZarGoldUnit inputWeightUnit;
  final ZarGoldUnit priceUnit;
  final ZarTomanAmount pricePerUnitToman;
  String get normalizedWeightGrams =>
      zarGoldWeightInGrams(inputWeight, inputWeightUnit);
  String get equivalentWeightMesghal =>
      zarGoldWeightInMesghal(normalizedWeightGrams);
  String get equivalentQuantityInPriceUnit {
    final input = ZarExactDecimal.parse(inputWeight);
    final converted = switch ((inputWeightUnit, priceUnit)) {
      (ZarGoldUnit.gram, ZarGoldUnit.gram) ||
      (ZarGoldUnit.mesghal, ZarGoldUnit.mesghal) => input,
      (ZarGoldUnit.mesghal, ZarGoldUnit.gram) => input.multiply(
        ZarExactDecimal.parse(zarGramsPerMesghal),
      ),
      (ZarGoldUnit.gram, ZarGoldUnit.mesghal) => input.divide(
        ZarExactDecimal.parse(zarGramsPerMesghal),
      ),
      _ => throw const FormatException('واحد طلا پشتیبانی نمی‌شود.'),
    };
    return converted
        .multiply(ZarExactDecimal.parse(fineness))
        .divide(ZarExactDecimal.parse(priceReferenceFineness), decimalPlaces: 8)
        .toString();
  }

  /// Backwards-compatible Phase 1 accessor for records priced per gram.
  ZarTomanAmount get pricePerGramToman {
    if (priceUnit != ZarGoldUnit.gram) {
      throw StateError('This gold deal is priced per mesghal.');
    }
    return pricePerUnitToman;
  }

  String get equivalentPricePerGramToman => priceUnit == ZarGoldUnit.gram
      ? pricePerUnitToman.wholeTomans.toString()
      : ZarExactDecimal.parse(
          pricePerUnitToman.wholeTomans.toString(),
        ).divide(ZarExactDecimal.parse(zarGramsPerMesghal)).toString();
  String get equivalentPricePerMesghalToman => priceUnit == ZarGoldUnit.mesghal
      ? pricePerUnitToman.wholeTomans.toString()
      : ZarExactDecimal.parse(
          pricePerUnitToman.wholeTomans.toString(),
        ).multiply(ZarExactDecimal.parse(zarGramsPerMesghal)).toString();
  @override
  final ZarTomanAmount totalToman;

  @override
  Map<String, Object?> toMap() => {
    'kind': 'gold',
    'fineness': fineness,
    'priceReferenceFineness': priceReferenceFineness,
    'inputWeight': inputWeight,
    'inputWeightUnit': inputWeightUnit.name,
    'priceUnit': priceUnit.name,
    'pricePerUnitToman': pricePerUnitToman.toMap(),
    'totalToman': totalToman.toMap(),
  };

  factory ZarGoldDealPricing.fromMap(Map<String, Object?> map) =>
      ZarGoldDealPricing(
        fineness: map['fineness']!,
        priceReferenceFineness:
            map['priceReferenceFineness'] ?? map['fineness']!,
        inputWeight: map['inputWeight']! as String,
        inputWeightUnit: ZarGoldUnit.values.byName(
          map['inputWeightUnit']! as String,
        ),
        priceUnit: ZarGoldUnit.values.byName(map['priceUnit']! as String),
        pricePerUnitToman: ZarTomanAmount.fromMap(
          Map<String, Object?>.from(map['pricePerUnitToman']! as Map),
        ),
        totalToman: ZarTomanAmount.fromMap(
          Map<String, Object?>.from(map['totalToman']! as Map),
        ),
      );
}

/// Weight × fineness × rate pricing for silver (parallel to gold; separate bucket).
class ZarSilverDealPricing extends ZarDealPricing {
  ZarSilverDealPricing({
    required Object fineness,
    Object? priceReferenceFineness,
    String inputWeight = '1',
    this.inputWeightUnit = ZarGoldUnit.gram,
    this.priceUnit = ZarGoldUnit.gram,
    ZarTomanAmount? pricePerUnitToman,
    required this.totalToman,
  }) : fineness = normalizeGoldFineness(fineness.toString()),
       priceReferenceFineness = normalizeGoldFineness(
         (priceReferenceFineness ?? fineness).toString(),
       ),
       inputWeight = normalizeDecimal(inputWeight),
       pricePerUnitToman =
           pricePerUnitToman ??
           (throw const FormatException('قیمت واحد نقره را وارد کنید.')) {
    if (!const {
          ZarGoldUnit.gram,
          ZarGoldUnit.mesghal,
        }.contains(inputWeightUnit) ||
        !const {ZarGoldUnit.gram, ZarGoldUnit.mesghal}.contains(priceUnit)) {
      throw const FormatException(
        'Silver pricing supports gram or mesghal only.',
      );
    }
  }

  factory ZarSilverDealPricing.calculate({
    required Object fineness,
    Object? priceReferenceFineness,
    required String inputWeight,
    required ZarGoldUnit inputWeightUnit,
    required ZarGoldUnit priceUnit,
    required ZarTomanAmount pricePerUnitToman,
  }) {
    final input = ZarExactDecimal.parse(inputWeight);
    final price = ZarExactDecimal.parse(
      pricePerUnitToman.wholeTomans.toString(),
    );
    final converted = switch ((inputWeightUnit, priceUnit)) {
      (ZarGoldUnit.gram, ZarGoldUnit.gram) ||
      (ZarGoldUnit.mesghal, ZarGoldUnit.mesghal) => input,
      (ZarGoldUnit.mesghal, ZarGoldUnit.gram) => input.multiply(
        ZarExactDecimal.parse(zarGramsPerMesghal),
      ),
      (ZarGoldUnit.gram, ZarGoldUnit.mesghal) => input.divide(
        ZarExactDecimal.parse(zarGramsPerMesghal),
      ),
      _ => throw const FormatException(
        'Silver pricing supports gram or mesghal only.',
      ),
    };
    final actual = ZarExactDecimal.parse(fineness.toString());
    final reference = ZarExactDecimal.parse(
      (priceReferenceFineness ?? fineness).toString(),
    );
    final equivalent = converted
        .multiply(actual)
        .divide(reference, decimalPlaces: 12);
    final total = equivalent.multiply(price).roundToWhole();
    return ZarSilverDealPricing(
      fineness: fineness,
      priceReferenceFineness: priceReferenceFineness ?? fineness,
      inputWeight: inputWeight,
      inputWeightUnit: inputWeightUnit,
      priceUnit: priceUnit,
      pricePerUnitToman: pricePerUnitToman,
      totalToman: ZarTomanAmount(total),
    );
  }

  final String fineness;
  final String priceReferenceFineness;
  final String inputWeight;
  final ZarGoldUnit inputWeightUnit;
  final ZarGoldUnit priceUnit;
  final ZarTomanAmount pricePerUnitToman;

  String get normalizedWeightGrams =>
      zarGoldWeightInGrams(inputWeight, inputWeightUnit);

  String get equivalentQuantityInPriceUnit {
    final input = ZarExactDecimal.parse(inputWeight);
    final converted = switch ((inputWeightUnit, priceUnit)) {
      (ZarGoldUnit.gram, ZarGoldUnit.gram) ||
      (ZarGoldUnit.mesghal, ZarGoldUnit.mesghal) => input,
      (ZarGoldUnit.mesghal, ZarGoldUnit.gram) => input.multiply(
        ZarExactDecimal.parse(zarGramsPerMesghal),
      ),
      (ZarGoldUnit.gram, ZarGoldUnit.mesghal) => input.divide(
        ZarExactDecimal.parse(zarGramsPerMesghal),
      ),
      _ => throw const FormatException('واحد نقره پشتیبانی نمی‌شود.'),
    };
    return converted
        .multiply(ZarExactDecimal.parse(fineness))
        .divide(ZarExactDecimal.parse(priceReferenceFineness), decimalPlaces: 8)
        .toString();
  }

  @override
  final ZarTomanAmount totalToman;

  @override
  Map<String, Object?> toMap() => {
    'kind': 'silver',
    'fineness': fineness,
    'priceReferenceFineness': priceReferenceFineness,
    'inputWeight': inputWeight,
    'inputWeightUnit': inputWeightUnit.name,
    'priceUnit': priceUnit.name,
    'pricePerUnitToman': pricePerUnitToman.toMap(),
    'totalToman': totalToman.toMap(),
  };

  factory ZarSilverDealPricing.fromMap(Map<String, Object?> map) =>
      ZarSilverDealPricing(
        fineness: map['fineness']!,
        priceReferenceFineness:
            map['priceReferenceFineness'] ?? map['fineness']!,
        inputWeight: map['inputWeight']! as String,
        inputWeightUnit: ZarGoldUnit.values.byName(
          map['inputWeightUnit']! as String,
        ),
        priceUnit: ZarGoldUnit.values.byName(map['priceUnit']! as String),
        pricePerUnitToman: ZarTomanAmount.fromMap(
          Map<String, Object?>.from(map['pricePerUnitToman']! as Map),
        ),
        totalToman: ZarTomanAmount.fromMap(
          Map<String, Object?>.from(map['totalToman']! as Map),
        ),
      );
}

class ZarCurrencyDealPricing extends ZarDealPricing {
  ZarCurrencyDealPricing({
    required String tomanPerUnit,
    required this.totalToman,
  }) : tomanPerUnit = normalizeDecimal(tomanPerUnit);

  final String tomanPerUnit;
  @override
  final ZarTomanAmount totalToman;

  factory ZarCurrencyDealPricing.calculate({
    required String amount,
    required String tomanPerUnit,
  }) {
    final normalizedRate = normalizeDecimal(tomanPerUnit);
    final total = ZarExactDecimal.parse(
      amount,
    ).multiply(ZarExactDecimal.parse(normalizedRate)).roundToWhole();
    return ZarCurrencyDealPricing(
      tomanPerUnit: normalizedRate,
      totalToman: ZarTomanAmount(total),
    );
  }

  @override
  Map<String, Object?> toMap() => {
    'kind': 'currency',
    'tomanPerUnit': tomanPerUnit,
    'totalToman': totalToman.toMap(),
  };

  factory ZarCurrencyDealPricing.fromMap(Map<String, Object?> map) =>
      ZarCurrencyDealPricing(
        tomanPerUnit: map['tomanPerUnit']! as String,
        totalToman: ZarTomanAmount.fromMap(
          Map<String, Object?>.from(map['totalToman']! as Map),
        ),
      );
}

class ZarCoinType {
  ZarCoinType({
    required this.id,
    required String name,
    required this.category,
    String? defaultWeightGrams,
    String? defaultFineness,
    required this.defaultPricingMethod,
    this.archived = false,
    required this.createdAt,
    required this.updatedAt,
  }) : name = name.trim(),
       defaultWeightGrams = defaultWeightGrams == null
           ? null
           : normalizeDecimal(defaultWeightGrams),
       defaultFineness = defaultFineness == null
           ? null
           : normalizeGoldFineness(defaultFineness) {
    if (id.trim().isEmpty || this.name.isEmpty) {
      throw const FormatException('شناسه و نام نوع سکه الزامی است.');
    }
  }

  final String id;
  final String name;
  final ZarCoinCategory category;
  final String? defaultWeightGrams;
  final String? defaultFineness;
  final ZarCoinPricingMethod defaultPricingMethod;
  final bool archived;
  final DateTime createdAt;
  final DateTime updatedAt;

  ZarCoinType copyWith({
    String? name,
    ZarCoinCategory? category,
    String? defaultWeightGrams,
    bool clearDefaultWeight = false,
    String? defaultFineness,
    bool clearDefaultFineness = false,
    ZarCoinPricingMethod? defaultPricingMethod,
    bool? archived,
    DateTime? updatedAt,
  }) => ZarCoinType(
    id: id,
    name: name ?? this.name,
    category: category ?? this.category,
    defaultWeightGrams: clearDefaultWeight
        ? null
        : defaultWeightGrams ?? this.defaultWeightGrams,
    defaultFineness: clearDefaultFineness
        ? null
        : defaultFineness ?? this.defaultFineness,
    defaultPricingMethod: defaultPricingMethod ?? this.defaultPricingMethod,
    archived: archived ?? this.archived,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'category': category.name,
    'defaultWeightGrams': defaultWeightGrams,
    'defaultFineness': defaultFineness,
    'defaultPricingMethod': defaultPricingMethod.name,
    'archived': archived,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory ZarCoinType.fromMap(Map<String, Object?> map) => ZarCoinType(
    id: map['id']! as String,
    name: map['name']! as String,
    category: ZarCoinCategory.values.byName(map['category']! as String),
    defaultWeightGrams: map['defaultWeightGrams'] as String?,
    defaultFineness: map['defaultFineness'] as String?,
    defaultPricingMethod: ZarCoinPricingMethod.values.byName(
      map['defaultPricingMethod']! as String,
    ),
    archived: map['archived'] as bool? ?? false,
    createdAt: DateTime.parse(map['createdAt']! as String),
    updatedAt: DateTime.parse(map['updatedAt']! as String),
  );
}

/// User-managed currency master data. The ISO-like code is the stable
/// identity used by historical records and therefore remains immutable after
/// creation; archiving hides it only from new-entry selectors.
class ZarCurrencyType {
  ZarCurrencyType({
    required this.id,
    required String name,
    required String code,
    this.archived = false,
    required this.createdAt,
    required this.updatedAt,
  }) : name = name.trim(),
       code = code.trim().toUpperCase() {
    if (id.trim().isEmpty || this.name.isEmpty || this.code.isEmpty) {
      throw const FormatException('شناسه، نام و کد ارز الزامی است.');
    }
  }

  final String id;
  final String name;
  final String code;
  final bool archived;
  final DateTime createdAt;
  final DateTime updatedAt;

  ZarCurrencyType copyWith({
    String? name,
    bool? archived,
    DateTime? updatedAt,
  }) => ZarCurrencyType(
    id: id,
    name: name ?? this.name,
    code: code,
    archived: archived ?? this.archived,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'code': code,
    'archived': archived,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory ZarCurrencyType.fromMap(Map<String, Object?> map) => ZarCurrencyType(
    id: map['id']! as String,
    name: map['name']! as String,
    code: map['code']! as String,
    archived: map['archived'] as bool? ?? false,
    createdAt: DateTime.parse(map['createdAt']! as String),
    updatedAt: DateTime.parse(map['updatedAt']! as String),
  );
}

List<ZarCurrencyType> zarInitialCurrencyTypes({DateTime? now}) {
  final timestamp = (now ?? DateTime.now()).toUtc();
  return [
    ZarCurrencyType(
      id: 'currency-toman',
      name: 'تومان',
      code: 'TOMAN',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCurrencyType(
      id: 'currency-usd',
      name: 'دلار آمریکا',
      code: 'USD',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCurrencyType(
      id: 'currency-eur',
      name: 'یورو',
      code: 'EUR',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCurrencyType(
      id: 'currency-aed',
      name: 'درهم امارات',
      code: 'AED',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCurrencyType(
      id: 'currency-try',
      name: 'لیر ترکیه',
      code: 'TRY',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCurrencyType(
      id: 'currency-gbp',
      name: 'پوند انگلیس',
      code: 'GBP',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCurrencyType(
      id: 'currency-cad',
      name: 'دلار کانادا',
      code: 'CAD',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCurrencyType(
      id: 'currency-other',
      name: 'سایر',
      code: 'OTHER',
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
  ];
}

List<ZarCoinType> zarInitialCoinTypes({DateTime? now}) {
  final timestamp = (now ?? DateTime.now()).toUtc();
  return [
    ZarCoinType(
      id: 'coin-emami',
      name: 'سکه امامی',
      category: ZarCoinCategory.official,
      defaultWeightGrams: '8.133',
      defaultFineness: '900',
      defaultPricingMethod: ZarCoinPricingMethod.perPiece,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCoinType(
      id: 'coin-bahar-old',
      name: 'سکه تمام طرح قدیم',
      category: ZarCoinCategory.official,
      defaultWeightGrams: '8.133',
      defaultFineness: '900',
      defaultPricingMethod: ZarCoinPricingMethod.perPiece,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCoinType(
      id: 'coin-half',
      name: 'نیم‌سکه',
      category: ZarCoinCategory.official,
      defaultWeightGrams: '4.067',
      defaultFineness: '900',
      defaultPricingMethod: ZarCoinPricingMethod.perPiece,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCoinType(
      id: 'coin-quarter',
      name: 'ربع‌سکه',
      category: ZarCoinCategory.official,
      defaultWeightGrams: '2.034',
      defaultFineness: '900',
      defaultPricingMethod: ZarCoinPricingMethod.perPiece,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCoinType(
      id: 'coin-one-gram',
      name: 'سکه یک‌گرمی',
      category: ZarCoinCategory.official,
      defaultWeightGrams: '1',
      defaultFineness: '999',
      defaultPricingMethod: ZarCoinPricingMethod.perPiece,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCoinType(
      id: 'coin-parsian',
      name: 'سکه پارسیان',
      category: ZarCoinCategory.parsian,
      defaultFineness: '750',
      defaultPricingMethod: ZarCoinPricingMethod.perGram,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
    ZarCoinType(
      id: 'coin-other',
      name: 'سایر سکه‌ها',
      category: ZarCoinCategory.other,
      defaultPricingMethod: ZarCoinPricingMethod.perPiece,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
  ];
}

class ZarCoinLine {
  ZarCoinLine({
    required this.id,
    required this.coinTypeId,
    required String coinTypeNameSnapshot,
    required this.quantity,
    String? weightPerPieceGrams,
    String? fineness,
  }) : coinTypeNameSnapshot = coinTypeNameSnapshot.trim(),
       weightPerPieceGrams = weightPerPieceGrams == null
           ? null
           : normalizeDecimal(weightPerPieceGrams),
       fineness = fineness == null ? null : normalizeGoldFineness(fineness) {
    if (id.trim().isEmpty ||
        coinTypeId.trim().isEmpty ||
        this.coinTypeNameSnapshot.isEmpty ||
        quantity <= 0) {
      throw const FormatException('ردیف سکه نامعتبر است.');
    }
  }
  final String id;
  final String coinTypeId;
  final String coinTypeNameSnapshot;
  final int quantity;
  final String? weightPerPieceGrams;
  final String? fineness;
  Map<String, Object?> toMap() => {
    'id': id,
    'coinTypeId': coinTypeId,
    'coinTypeNameSnapshot': coinTypeNameSnapshot,
    'quantity': quantity,
    'weightPerPieceGrams': weightPerPieceGrams,
    'fineness': fineness,
  };
  factory ZarCoinLine.fromMap(Map<String, Object?> map) => ZarCoinLine(
    id: map['id']! as String,
    coinTypeId: map['coinTypeId']! as String,
    coinTypeNameSnapshot: map['coinTypeNameSnapshot']! as String,
    quantity: map['quantity']! as int,
    weightPerPieceGrams: map['weightPerPieceGrams'] as String?,
    fineness: map['fineness'] as String?,
  );
}

class ZarCoinLinePricing {
  ZarCoinLinePricing({
    required this.lineId,
    required this.method,
    required this.unitPriceToman,
    String? priceReferenceFineness,
    required this.rowTotalToman,
  }) : priceReferenceFineness = priceReferenceFineness == null
           ? null
           : normalizeGoldFineness(priceReferenceFineness);
  factory ZarCoinLinePricing.calculate({
    required ZarCoinLine line,
    required ZarCoinPricingMethod method,
    required ZarTomanAmount unitPriceToman,
    String priceReferenceFineness = '750',
  }) {
    final quantity = ZarExactDecimal.parse(line.quantity.toString());
    var total = quantity.multiply(
      ZarExactDecimal.parse(unitPriceToman.wholeTomans.toString()),
    );
    String? reference;
    if (method == ZarCoinPricingMethod.perGram) {
      if (line.weightPerPieceGrams == null || line.fineness == null) {
        throw const FormatException(
          'برای قیمت هر گرم، وزن و عیار لازم است.',
        );
      }
      reference = normalizeGoldFineness(priceReferenceFineness);
      total = quantity
          .multiply(ZarExactDecimal.parse(line.weightPerPieceGrams!))
          .multiply(ZarExactDecimal.parse(line.fineness!))
          .divide(ZarExactDecimal.parse(reference), decimalPlaces: 12)
          .multiply(
            ZarExactDecimal.parse(unitPriceToman.wholeTomans.toString()),
          );
    }
    return ZarCoinLinePricing(
      lineId: line.id,
      method: method,
      unitPriceToman: unitPriceToman,
      priceReferenceFineness: reference,
      rowTotalToman: ZarTomanAmount(total.roundToWhole()),
    );
  }
  final String lineId;
  final ZarCoinPricingMethod method;
  final ZarTomanAmount unitPriceToman;
  final String? priceReferenceFineness;
  final ZarTomanAmount rowTotalToman;
  Map<String, Object?> toMap() => {
    'lineId': lineId,
    'method': method.name,
    'unitPriceToman': unitPriceToman.toMap(),
    'priceReferenceFineness': priceReferenceFineness,
    'rowTotalToman': rowTotalToman.toMap(),
  };
  factory ZarCoinLinePricing.fromMap(Map<String, Object?> map) =>
      ZarCoinLinePricing(
        lineId: map['lineId']! as String,
        method: ZarCoinPricingMethod.values.byName(map['method']! as String),
        unitPriceToman: ZarTomanAmount.fromMap(
          Map<String, Object?>.from(map['unitPriceToman']! as Map),
        ),
        priceReferenceFineness: map['priceReferenceFineness'] as String?,
        rowTotalToman: ZarTomanAmount.fromMap(
          Map<String, Object?>.from(map['rowTotalToman']! as Map),
        ),
      );
}

class ZarCoinDealPricing extends ZarDealPricing {
  ZarCoinDealPricing({required List<ZarCoinLinePricing> lines})
    : lines = List.unmodifiable(lines),
      totalToman = ZarTomanAmount(
        lines.fold<int>(0, (sum, line) => sum + line.rowTotalToman.wholeTomans),
      ) {
    if (lines.isEmpty) {
      throw const FormatException(
        'قیمت‌گذاری سکه حداقل یک ردیف می‌خواهد.',
      );
    }
  }
  final List<ZarCoinLinePricing> lines;
  @override
  final ZarTomanAmount totalToman;
  @override
  Map<String, Object?> toMap() => {
    'kind': 'coin',
    'lines': lines.map((e) => e.toMap()).toList(),
    'totalToman': totalToman.toMap(),
  };
  factory ZarCoinDealPricing.fromMap(Map<String, Object?> map) =>
      ZarCoinDealPricing(
        lines: (map['lines']! as List)
            .map(
              (e) => ZarCoinLinePricing.fromMap(
                Map<String, Object?>.from(e as Map),
              ),
            )
            .toList(),
      );
}

class ZarCoinSettlementValuation {
  ZarCoinSettlementValuation({required List<ZarCoinLinePricing> lines})
    : lines = List.unmodifiable(lines),
      totalToman = ZarTomanAmount(
        lines.fold<int>(0, (sum, line) => sum + line.rowTotalToman.wholeTomans),
      ) {
    if (lines.isEmpty) {
      throw const FormatException('ارزش‌گذاری سکه حداقل یک ردیف می‌خواهد.');
    }
  }
  final List<ZarCoinLinePricing> lines;
  final ZarTomanAmount totalToman;
  Map<String, Object?> toMap() => {
    'lines': lines.map((e) => e.toMap()).toList(),
    'totalToman': totalToman.toMap(),
  };
  factory ZarCoinSettlementValuation.fromMap(Map<String, Object?> map) =>
      ZarCoinSettlementValuation(
        lines: (map['lines']! as List)
            .map(
              (e) => ZarCoinLinePricing.fromMap(
                Map<String, Object?>.from(e as Map),
              ),
            )
            .toList(),
      );
}

/// Decimal-safe gold quantity. The canonical value is kept as a normalized
/// decimal string so business math never depends on binary floating point.
class ZarGoldQuantity {
  ZarGoldQuantity._(this.decimal, this.unit, this.purity);

  factory ZarGoldQuantity({
    required String decimal,
    ZarGoldUnit unit = ZarGoldUnit.gram,
    String? purity,
  }) {
    final normalized = normalizeDecimal(decimal);
    if (normalized == '0') {
      throw const FormatException('مقدار طلا باید بیشتر از صفر باشد.');
    }
    return ZarGoldQuantity._(
      normalized,
      unit,
      purity == null ? null : normalizeGoldQuantityPurity(purity),
    );
  }

  final String decimal;
  final ZarGoldUnit unit;
  final String? purity;

  Map<String, Object?> toMap() => {
    'decimal': decimal,
    'unit': unit.name,
    'purity': purity,
  };

  factory ZarGoldQuantity.fromMap(Map<String, Object?> map) => ZarGoldQuantity(
    decimal: map['decimal']! as String,
    unit: ZarGoldUnit.values.byName(map['unit']! as String),
    purity: map['purity'] as String?,
  );
}

/// Currency quantity stored in integer minor units. This keeps arithmetic exact
/// for standard fiat currencies and avoids storing display-formatted strings.
class ZarCurrencyAmount {
  const ZarCurrencyAmount._({
    required this.code,
    required this.minorUnits,
    required this.minorUnitScale,
  });

  factory ZarCurrencyAmount({
    required String code,
    required int minorUnits,
    int minorUnitScale = 2,
  }) {
    final normalizedCode = code.trim().toUpperCase();
    if (normalizedCode.isEmpty) {
      throw const FormatException('کد ارز را وارد کنید.');
    }
    if (minorUnits <= 0) {
      throw const FormatException('مقدار ارز باید بیشتر از صفر باشد.');
    }
    if (minorUnitScale < 0 || minorUnitScale > 6) {
      throw const FormatException('تعداد رقم اعشار ارز پشتیبانی نمی‌شود.');
    }
    return ZarCurrencyAmount._(
      code: normalizedCode,
      minorUnits: minorUnits,
      minorUnitScale: minorUnitScale,
    );
  }

  final String code;
  final int minorUnits;
  final int minorUnitScale;

  Map<String, Object?> toMap() => {
    'code': code,
    'minorUnits': minorUnits,
    'minorUnitScale': minorUnitScale,
  };

  factory ZarCurrencyAmount.fromMap(Map<String, Object?> map) =>
      ZarCurrencyAmount(
        code: map['code']! as String,
        minorUnits: map['minorUnits']! as int,
        minorUnitScale: map['minorUnitScale'] as int? ?? 2,
      );
}

sealed class ZarAssetAmount {
  const ZarAssetAmount();

  ZarAssetType get assetType;

  Map<String, Object?> toMap();

  static ZarAssetAmount fromMap(Map<String, Object?> map) {
    final type = ZarAssetType.values.byName(map['assetType']! as String);
    switch (type) {
      case ZarAssetType.gold:
        return ZarGoldAssetAmount(
          ZarGoldQuantity.fromMap(
            Map<String, Object?>.from(map['gold']! as Map),
          ),
        );
      case ZarAssetType.manufacturedGold:
        throw const FormatException(
          'مقدار طلای ساخته‌شده در شکل دامنهٔ قدیمی پشتیبانی نشده؛ از هویت mgold استفاده کنید.',
        );
      case ZarAssetType.jewelry:
        return ZarJewelryAssetAmount(
          ZarJewelryQuantity.fromMap(
            Map<String, Object?>.from(map['jewelry']! as Map),
          ),
        );
      case ZarAssetType.silver:
        return ZarSilverAssetAmount(
          ZarSilverQuantity.fromMap(
            Map<String, Object?>.from(map['silver']! as Map),
          ),
        );
      case ZarAssetType.currency:
        return ZarCurrencyAssetAmount(
          ZarCurrencyAmount.fromMap(
            Map<String, Object?>.from(map['currency']! as Map),
          ),
        );
      case ZarAssetType.coin:
        return ZarCoinBundleAmount(
          (map['coinLines']! as List)
              .map(
                (item) =>
                    ZarCoinLine.fromMap(Map<String, Object?>.from(item as Map)),
              )
              .toList(),
        );
    }
  }
}

class ZarCoinBundleAmount extends ZarAssetAmount {
  ZarCoinBundleAmount(List<ZarCoinLine> lines)
    : lines = List.unmodifiable(lines) {
    if (lines.isEmpty ||
        lines.map((e) => e.id).toSet().length != lines.length) {
      throw const FormatException(
        'سطرهای سکه باید کامل و بدون تکرار باشند.',
      );
    }
  }
  final List<ZarCoinLine> lines;
  @override
  ZarAssetType get assetType => ZarAssetType.coin;
  @override
  Map<String, Object?> toMap() => {
    'assetType': assetType.name,
    'coinLines': lines.map((e) => e.toMap()).toList(),
  };
}

class ZarGoldAssetAmount extends ZarAssetAmount {
  const ZarGoldAssetAmount(this.value);

  final ZarGoldQuantity value;

  @override
  ZarAssetType get assetType => ZarAssetType.gold;

  @override
  Map<String, Object?> toMap() => {
    'assetType': assetType.name,
    'gold': value.toMap(),
  };
}

class ZarSilverQuantity {
  const ZarSilverQuantity._(this.decimal, this.unit, this.purity);

  factory ZarSilverQuantity({
    required String decimal,
    ZarGoldUnit unit = ZarGoldUnit.gram,
    String? purity,
  }) {
    final normalized = normalizeDecimal(decimal);
    if (normalized == '0') {
      throw const FormatException('مقدار نقره باید بیشتر از صفر باشد.');
    }
    return ZarSilverQuantity._(
      normalized,
      unit,
      purity == null
          ? zarDefaultSilverFineness
          : normalizeGoldQuantityPurity(purity),
    );
  }

  final String decimal;
  final ZarGoldUnit unit;
  final String? purity;

  Map<String, Object?> toMap() => {
    'decimal': decimal,
    'unit': unit.name,
    'purity': purity,
  };

  factory ZarSilverQuantity.fromMap(Map<String, Object?> map) =>
      ZarSilverQuantity(
        decimal: map['decimal']! as String,
        unit: ZarGoldUnit.values.byName(map['unit']! as String),
        purity: map['purity'] as String? ?? zarDefaultSilverFineness,
      );
}

class ZarSilverAssetAmount extends ZarAssetAmount {
  const ZarSilverAssetAmount(this.value);

  final ZarSilverQuantity value;

  @override
  ZarAssetType get assetType => ZarAssetType.silver;

  @override
  Map<String, Object?> toMap() => {
    'assetType': assetType.name,
    'silver': value.toMap(),
  };
}

class ZarJewelryQuantity {
  const ZarJewelryQuantity._(
    this.pieceId,
    this.pieceCount,
    this.metalNetGrams,
    this.stoneCarats,
    this.metalFineness,
  );

  factory ZarJewelryQuantity({
    required String pieceId,
    String pieceCount = '1',
    required String metalNetGrams,
    required String stoneCarats,
    required String metalFineness,
  }) {
    final id = pieceId.trim();
    if (id.isEmpty || id.contains(':')) {
      throw const FormatException('شناسه قطعه جواهر نامعتبر است.');
    }
    final count = normalizeDecimal(pieceCount);
    if (count != '1') {
      throw const FormatException('قطعه یکتای جواهر باید تعداد دقیقاً ۱ باشد.');
    }
    final metal = normalizeDecimal(metalNetGrams);
    if (metal == '0') {
      throw const FormatException('وزن خالص فلز جواهر باید بیشتر از صفر باشد.');
    }
    final stone = normalizeDecimal(stoneCarats);
    if (stone.startsWith('-')) {
      throw const FormatException('قیراط سنگ جواهر نمی‌تواند منفی باشد.');
    }
    final fineness = normalizeGoldQuantityPurity(metalFineness);
    return ZarJewelryQuantity._(id, count, metal, stone, fineness);
  }

  final String pieceId;
  final String pieceCount;
  final String metalNetGrams;
  final String stoneCarats;
  final String metalFineness;

  Map<String, Object?> toMap() => {
    'pieceId': pieceId,
    'pieceCount': pieceCount,
    'metalNetGrams': metalNetGrams,
    'stoneCarats': stoneCarats,
    'metalFineness': metalFineness,
  };

  factory ZarJewelryQuantity.fromMap(Map<String, Object?> map) =>
      ZarJewelryQuantity(
        pieceId: map['pieceId']! as String,
        pieceCount: map['pieceCount'] as String? ?? '1',
        metalNetGrams: map['metalNetGrams']! as String,
        stoneCarats: map['stoneCarats']! as String,
        metalFineness: map['metalFineness']! as String,
      );
}

class ZarJewelryAssetAmount extends ZarAssetAmount {
  const ZarJewelryAssetAmount(this.value);

  final ZarJewelryQuantity value;

  @override
  ZarAssetType get assetType => ZarAssetType.jewelry;

  @override
  Map<String, Object?> toMap() => {
    'assetType': assetType.name,
    'jewelry': value.toMap(),
  };
}

class ZarCurrencyAssetAmount extends ZarAssetAmount {
  const ZarCurrencyAssetAmount(this.value);

  final ZarCurrencyAmount value;

  @override
  ZarAssetType get assetType => ZarAssetType.currency;

  @override
  Map<String, Object?> toMap() => {
    'assetType': assetType.name,
    'currency': value.toMap(),
  };
}

class ZarPerson {
  ZarPerson({
    required this.id,
    required this.displayName,
    String? phone,
    String? note,
    this.archived = false,
    required this.createdAt,
    required this.updatedAt,
    required this.createdBy,
    String? updatedBy,
    this.createdFromDevice,
    this.updatedFromDevice,
  }) : phone = _trimOrNull(phone),
       note = _trimOrNull(note),
       updatedBy = _trimOrNull(updatedBy) {
    if (displayName.trim().isEmpty) {
      throw const FormatException('نام طرف حساب الزامی است.');
    }
  }

  final String id;
  final String displayName;
  final String? phone;
  final String? note;
  final bool archived;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final String? updatedBy;
  final ZarDeviceRef? createdFromDevice;
  final ZarDeviceRef? updatedFromDevice;
}

class ZarDeal {
  ZarDeal({
    required this.id,
    required this.businessId,
    required this.type,
    required this.personId,
    required this.amount,
    this.pricing,
    required this.dealAt,
    this.status = ZarDealStatus.active,
    String? note,
    required this.createdBy,
    String? updatedBy,
    required this.createdAt,
    required this.updatedAt,
    this.createdFromDevice,
    this.updatedFromDevice,
    String? cashboxId,
    String? reversesId,
    this.activityLog = const [],
  }) : note = _trimOrNull(note),
       updatedBy = _trimOrNull(updatedBy),
       cashboxId = _trimOrNull(cashboxId),
       reversesId = _trimOrNull(reversesId) {
    if (activityLog.length > 40) {
      throw const FormatException('Deal activityLog exceeds 40 events.');
    }
    _validateTimestamp(dealAt, 'dealAt');
    final dealPricing = pricing;
    final dealAmount = amount;
    if (dealPricing is ZarGoldDealPricing &&
        dealAmount is! ZarGoldAssetAmount) {
      throw const FormatException('قیمت‌گذاری طلا به مقدار طلا نیاز دارد.');
    }
    if (dealPricing is ZarGoldDealPricing &&
        dealAmount is ZarGoldAssetAmount &&
        dealAmount.value.purity != dealPricing.fineness.toString()) {
      throw const FormatException(
        'Gold amount purity must match deal pricing fineness.',
      );
    }
    if (dealPricing is ZarCurrencyDealPricing &&
        dealAmount is! ZarCurrencyAssetAmount) {
      throw const FormatException(
        'Currency pricing requires a currency deal amount.',
      );
    }
    if (dealAmount is ZarCoinBundleAmount) {
      if (dealPricing is! ZarCoinDealPricing) {
        throw const FormatException('معامله سکه به قیمت‌گذاری سکه نیاز دارد.');
      }
      final amountIds = dealAmount.lines.map((e) => e.id).toSet();
      final pricingIds = dealPricing.lines.map((e) => e.lineId).toSet();
      if (amountIds.length != pricingIds.length ||
          !amountIds.containsAll(pricingIds)) {
        throw const FormatException(
          'قیمت هر ردیف سکه را کامل کنید.',
        );
      }
    } else if (dealPricing is ZarCoinDealPricing) {
      throw const FormatException('قیمت‌گذاری سکه به بسته سکه نیاز دارد.');
    }
  }

  final String id;
  final String businessId;
  final ZarDealType type;
  final String personId;
  final ZarAssetAmount amount;
  final ZarDealPricing? pricing;
  final DateTime dealAt;
  final ZarDealStatus status;
  final String? note;
  final String createdBy;
  final String? updatedBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final ZarDeviceRef? createdFromDevice;
  final ZarDeviceRef? updatedFromDevice;
  final String? cashboxId;
  /// When set, this deal voids [reversesId] (period-lock posted void).
  final String? reversesId;
  final List<ZarDocumentActivityEvent> activityLog;
}

class ZarSettlement {
  ZarSettlement({
    required this.id,
    required this.businessId,
    String? dealId,
    required this.personId,
    required this.direction,
    required this.amount,
    required this.scheduledAt,
    required this.hasTime,
    this.status = ZarSettlementStatus.open,
    this.reminderPlan = const ZarReminderPlan(),
    this.coinValuation,
    this.completedAt,
    String? completedBy,
    String? note,
    required this.createdBy,
    String? updatedBy,
    required this.createdAt,
    required this.updatedAt,
    this.createdFromDevice,
    this.updatedFromDevice,
    String? cashboxId,
    String? reversesId,
    this.activityLog = const [],
  }) : dealId = _trimOrNull(dealId),
       completedBy = _trimOrNull(completedBy),
       note = _trimOrNull(note),
       updatedBy = _trimOrNull(updatedBy),
       cashboxId = _trimOrNull(cashboxId),
       reversesId = _trimOrNull(reversesId) {
    if (activityLog.length > 40) {
      throw const FormatException('Settlement activityLog exceeds 40 events.');
    }
    _validateTimestamp(scheduledAt, 'scheduledAt');
    if (status == ZarSettlementStatus.completed && completedAt == null) {
      throw const FormatException('Completed settlement requires completedAt.');
    }
    if (status != ZarSettlementStatus.completed && completedAt != null) {
      throw const FormatException(
        'Only completed settlements may have completedAt.',
      );
    }
    if (coinValuation != null) {
      if (amount is! ZarCoinBundleAmount) {
        throw const FormatException(
          'Coin valuation requires a coin settlement.',
        );
      }
      final amountIds = (amount as ZarCoinBundleAmount).lines
          .map((e) => e.id)
          .toSet();
      final pricingIds = coinValuation!.lines.map((e) => e.lineId).toSet();
      if (!amountIds.containsAll(pricingIds) ||
          pricingIds.length != coinValuation!.lines.length) {
        throw const FormatException(
          'Coin settlement valuation references an unknown line.',
        );
      }
    }
  }

  final String id;
  final String businessId;
  final String? dealId;
  final String personId;
  final ZarSettlementDirection direction;
  final ZarAssetAmount amount;
  final DateTime scheduledAt;
  final bool hasTime;
  final ZarSettlementStatus status;
  final ZarReminderPlan reminderPlan;
  final ZarCoinSettlementValuation? coinValuation;
  final DateTime? completedAt;
  final String? completedBy;
  final String? note;
  final String createdBy;
  final String? updatedBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final ZarDeviceRef? createdFromDevice;
  final ZarDeviceRef? updatedFromDevice;
  final String? cashboxId;
  /// When set, this settlement voids [reversesId] (period-lock posted void).
  final String? reversesId;
  final List<ZarDocumentActivityEvent> activityLog;

  bool get isOpen => status == ZarSettlementStatus.open;
}

/// Ids to skip in net operational projections: each reversal row and the
/// original it voids (period-lock posted void). Mirrors cash `reversesId`
/// exclusion so inventory/balances/reports do not double-count pairs.
Set<String> zarDealReversalNetOutIds(Iterable<ZarDeal> deals) {
  final ids = <String>{};
  for (final deal in deals) {
    final target = deal.reversesId;
    if (target == null) continue;
    ids.add(deal.id);
    ids.add(target);
  }
  return ids;
}

/// True when a deal still contributes commercial TOMAN to live person balance
/// / allocation targets (active or completed, priced, not reversal-netted).
bool zarDealPostsCommercialToman(
  ZarDeal deal,
  Set<String> dealNetOut,
) =>
    deal.status != ZarDealStatus.cancelled &&
    !dealNetOut.contains(deal.id) &&
    deal.pricing != null;

Set<String> zarSettlementReversalNetOutIds(
  Iterable<ZarSettlement> settlements,
) {
  final ids = <String>{};
  for (final settlement in settlements) {
    final target = settlement.reversesId;
    if (target == null) continue;
    ids.add(settlement.id);
    ids.add(target);
  }
  return ids;
}

String normalizeDecimal(String input) {
  final value = _latinDigits(input.trim())
      .replaceAll(',', '')
      .replaceAll('٬', '')
      .replaceAll(' ', '')
      .replaceAll('٫', '.');

  if (value.isEmpty) {
    throw const FormatException('مقدار / مبلغ را وارد کنید.');
  }
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(value)) {
    throw const FormatException('مقدار واردشده معتبر نیست.');
  }

  final parts = value.split('.');
  final integer = parts[0].replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (parts.length == 1) return integer;
  final fraction = parts[1].replaceFirst(RegExp(r'0+$'), '');
  return fraction.isEmpty ? integer : '$integer.$fraction';
}

String normalizeGoldFineness(String input) {
  final normalized = normalizeDecimal(input);
  final value = ZarExactDecimal.parse(normalized);
  if (value.unscaled == BigInt.zero ||
      value.unscaled > BigInt.from(1000) * BigInt.from(10).pow(value.scale)) {
    throw const FormatException('عیار باید بین ۱ تا ۱۰۰۰ باشد.');
  }
  return normalized;
}

/// Normalizes numeric Iranian-market fineness while retaining legacy textual
/// purity labels already present in older backups (for example `18K`). New
/// entry flows validate with [normalizeGoldFineness] and therefore only create
/// exact values in the 1..1000 range.
String normalizeGoldQuantityPurity(String input) {
  final value = input.trim();
  if (value.isEmpty) {
    throw const FormatException('عیار را وارد کنید.');
  }
  try {
    return normalizeGoldFineness(value);
  } on FormatException {
    return value;
  }
}

String _latinDigits(String input) {
  const source = '۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩';
  const target = '01234567890123456789';
  var result = input;
  for (var i = 0; i < source.length; i++) {
    result = result.replaceAll(source[i], target[i]);
  }
  return result;
}

String? _trimOrNull(String? input) {
  final value = input?.trim();
  return value == null || value.isEmpty ? null : value;
}

void _validateTimestamp(DateTime value, String field) {
  if (value.year < 2000 || value.year > 2200) {
    throw FormatException('$field is outside the supported range.');
  }
}
