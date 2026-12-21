import '../zar_domain_models.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_melted_canonical_fineness.dart';

/// Accepted DEV/LAB policy identity. Not commercial activation.
abstract final class ZarC4NoLossPolicy {
  static const policyId = 'C4-NOLOSS-DEV-GOV';
  static const policyVersion = 'v0.2';
  static const policyKey = '$policyId-$policyVersion';
  static const acceptedAmendmentHead =
      'e4a3ba9a67517baaedab6fce6bf9daeb8d95772b';
  static const acceptedDesignHead = '7dd34ffec12a55cc35df0e3166b552babdb9e700';
  static const independentReview = '6432882886';
  static const ownerImplementationAuthorizationComment = '7895916871';

  static bool isDisposableLabWorkspaceId(String workspaceId) {
    final id = workspaceId.trim();
    return id.startsWith('lab-c4-') && id.length > 'lab-c4-'.length;
  }

  static bool isC4EconomicType(ZarSettlementEconomicType type) =>
      type == ZarSettlementEconomicType.physicalTransformation ||
      type == ZarSettlementEconomicType.physicalTransformationReversal;

  static bool isC4EconomicTypeName(String type) =>
      type == 'physicalTransformation' ||
      type == 'physicalTransformationReversal';

  static void assertLabAuthorized(ZarAccountingLedgerStore store) {
    if (!isDisposableLabWorkspaceId(store.workspaceId)) {
      throw const FormatException(
        'تبدیل عیار C4 فقط در فضای کاری آزمایشگاهی ایزوله مجاز است.',
      );
    }
    if (!store.c4LabAuthorized) {
      throw const FormatException(
        'مجوز آزمایشگاهی C4 در مرز نویسنده موجود نیست.',
      );
    }
    if (!isExactPolicy(
      policyId: store.c4PolicyId,
      policyVersion: store.c4PolicyVersion,
    )) {
      throw const FormatException(
        'نسخه یا شناسه سیاست C4 با قرارداد پذیرفته‌شده هم‌خوان نیست.',
      );
    }
    if (store.c4LabWorkspaceId != store.workspaceId) {
      throw const FormatException(
        'هویت فضای کاری آزمایشگاهی C4 با دفتر جاری هم‌خوان نیست.',
      );
    }
  }

  static bool isExactPolicy({
    required String? policyId,
    required String? policyVersion,
  }) {
    return (policyId ?? '').trim() == ZarC4NoLossPolicy.policyId &&
        (policyVersion ?? '').trim() == ZarC4NoLossPolicy.policyVersion;
  }

  static void assertExactPolicy({
    required String? policyId,
    required String? policyVersion,
  }) {
    if (!isExactPolicy(policyId: policyId, policyVersion: policyVersion)) {
      throw const FormatException(
        'نسخه یا شناسه سیاست C4 با قرارداد پذیرفته‌شده هم‌خوان نیست.',
      );
    }
  }

  /// Parse a physical native gram quantity and require canonical round-trip.
  static ZarExactDecimal parsePhysicalGrams(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('مقدار فیزیکی الزامی است.');
    }
    final parsed = ZarExactDecimal.parse(trimmed);
    final canonical = parsed.toString();
    final reparsed = ZarExactDecimal.parse(canonical);
    if (reparsed.unscaled != parsed.unscaled ||
        reparsed.scale != parsed.scale) {
      throw const FormatException(
        'مقدار فیزیکی پس از رفت‌وبرگشت کانونی پایدار نیست.',
      );
    }
    if (parsed.toString() != canonical ||
        ZarExactDecimal.parse(canonical).toString() != canonical) {
      throw const FormatException(
        'مقدار فیزیکی پس از رفت‌وبرگشت کانونی پایدار نیست.',
      );
    }
    if (parsed.unscaled <= BigInt.zero) {
      throw const FormatException('مقدار فیزیکی باید مثبت باشد.');
    }
    return parsed;
  }

  static int parseFineness(String raw) =>
      ZarMeltedCanonicalFineness.parseFinenessNumber(raw);

  static String canonicalGoldKey(int fineness) =>
      ZarMeltedCanonicalFineness.canonicalEconomicKeyFromFineness(fineness);

  /// Exact no-loss identity: Ad * Fd == As * Fs after aligning decimal scales.
  static bool exactNoLossMatch({
    required ZarExactDecimal sourceAlloy,
    required int sourceFineness,
    required ZarExactDecimal destAlloy,
    required int destFineness,
  }) {
    final sigma = sourceAlloy.scale > destAlloy.scale
        ? sourceAlloy.scale
        : destAlloy.scale;
    final left =
        destAlloy.unscaled *
        _pow10(sigma - destAlloy.scale) *
        BigInt.from(destFineness);
    final right =
        sourceAlloy.unscaled *
        _pow10(sigma - sourceAlloy.scale) *
        BigInt.from(sourceFineness);
    return left == right;
  }

  /// True iff As * Fs / Fd has a reduced denominator of 2^a * 5^b only.
  static bool destRatioIsFiniteDecimal({
    required ZarExactDecimal sourceAlloy,
    required int sourceFineness,
    required int destFineness,
  }) {
    if (destFineness <= 0 || sourceFineness <= 0) return false;
    final numerator = sourceAlloy.unscaled * BigInt.from(sourceFineness);
    var denominator = BigInt.from(destFineness);
    final gcd = numerator.gcd(denominator);
    if (gcd == BigInt.zero) return false;
    denominator = denominator ~/ gcd;
    while (denominator.isEven) {
      denominator = denominator ~/ BigInt.two;
    }
    while (denominator.remainder(BigInt.from(5)) == BigInt.zero) {
      denominator = denominator ~/ BigInt.from(5);
    }
    return denominator == BigInt.one;
  }

  /// True iff As * Fs / Fd is a finite native decimal in the accepted domain.
  ///
  /// Finiteness is decided by reduced denominator factors of 2 and 5 only —
  /// no named physical scale cap (GOV-R3 / §4.5).
  static bool destAlloyIsRepresentable({
    required ZarExactDecimal sourceAlloy,
    required int sourceFineness,
    required int destFineness,
  }) {
    if (!destRatioIsFiniteDecimal(
      sourceAlloy: sourceAlloy,
      sourceFineness: sourceFineness,
      destFineness: destFineness,
    )) {
      return false;
    }
    try {
      final dest = computeExactDestAlloy(
        sourceAlloy: sourceAlloy,
        sourceFineness: sourceFineness,
        destFineness: destFineness,
      );
      parsePhysicalGrams(dest.toString());
      return exactNoLossMatch(
        sourceAlloy: sourceAlloy,
        sourceFineness: sourceFineness,
        destAlloy: dest,
        destFineness: destFineness,
      );
    } on FormatException {
      return false;
    }
  }

  /// Exact dest alloy Ad = As * Fs / Fd when representable; otherwise throws.
  static ZarExactDecimal computeExactDestAlloy({
    required ZarExactDecimal sourceAlloy,
    required int sourceFineness,
    required int destFineness,
  }) {
    if (destFineness <= 0) {
      throw const FormatException('عیار مقصد نامعتبر است.');
    }
    // C4-R5 boundary: reject non-finite ratios before the multiply loop.
    if (!destRatioIsFiniteDecimal(
      sourceAlloy: sourceAlloy,
      sourceFineness: sourceFineness,
      destFineness: destFineness,
    )) {
      throw const FormatException(
        'مقدار مقصد با بقای دقیق طلای خالص هم‌خوان نیست.',
      );
    }
    final numerator = sourceAlloy.unscaled * BigInt.from(sourceFineness);
    final denominator = BigInt.from(destFineness);
    var scale = sourceAlloy.scale;
    var num = numerator;
    while (num.remainder(denominator) != BigInt.zero) {
      num *= BigInt.from(10);
      scale += 1;
    }
    return _decimalFromUnscaled(num ~/ denominator, scale);
  }

  static ZarExactDecimal _decimalFromUnscaled(BigInt unscaled, int scale) {
    if (scale == 0) {
      return ZarExactDecimal.parse(unscaled.toString());
    }
    final digits = unscaled.abs().toString().padLeft(scale + 1, '0');
    final split = digits.length - scale;
    return ZarExactDecimal.parse(
      '${digits.substring(0, split)}.${digits.substring(split)}',
    );
  }

  static BigInt _pow10(int e) {
    if (e < 0) {
      throw FormatException('مقیاس اعشاری نامعتبر: $e');
    }
    return BigInt.from(10).pow(e);
  }
}

/// Process-only C4 atomic posting capability. Public booleans cannot forge it.
abstract final class ZarC4AtomicPostingGate {
  static final Expando<int> _depth = Expando<int>('c4AtomicPostingGate');

  static void enter(ZarAccountingLedgerStore store) {
    _depth[store] = (_depth[store] ?? 0) + 1;
  }

  static void leave(ZarAccountingLedgerStore store) {
    final next = (_depth[store] ?? 1) - 1;
    _depth[store] = next < 0 ? 0 : next;
  }

  static bool isActive(ZarAccountingLedgerStore store) =>
      (_depth[store] ?? 0) > 0;
}

/// Durable lab-authorization row. Ordinary industry config cannot write this.
class ZarC4LabAuthorizationRecord {
  ZarC4LabAuthorizationRecord({
    required this.workspaceId,
    required this.labWorkspaceId,
    required this.policyId,
    required this.policyVersion,
    required this.authorizedAt,
    this.disposable = true,
  });

  final String workspaceId;
  final String labWorkspaceId;
  final String policyId;
  final String policyVersion;
  final DateTime authorizedAt;
  final bool disposable;

  Map<String, Object?> toSqlRow() => {
    'workspace_id': workspaceId,
    'lab_workspace_id': labWorkspaceId,
    'policy_id': policyId,
    'policy_version': policyVersion,
    'authorized_at': authorizedAt.toUtc().toIso8601String(),
    'disposable': disposable ? 1 : 0,
  };

  factory ZarC4LabAuthorizationRecord.fromSqlRow(Map<String, Object?> row) =>
      ZarC4LabAuthorizationRecord(
        workspaceId: (row['workspace_id'] as String?) ?? '',
        labWorkspaceId: (row['lab_workspace_id'] as String?) ?? '',
        policyId: (row['policy_id'] as String?) ?? '',
        policyVersion: (row['policy_version'] as String?) ?? '',
        authorizedAt: DateTime.parse(
          (row['authorized_at'] as String?) ?? '',
        ).toUtc(),
        disposable: (row['disposable'] as int? ?? 0) == 1,
      );
}

/// Immutable C4 policy provenance bound to one accounting event.
class ZarC4PolicyProvenanceRecord {
  ZarC4PolicyProvenanceRecord({
    required this.workspaceId,
    required this.eventId,
    required this.policyId,
    required this.policyVersion,
    required this.kind,
    required this.sourceLotId,
    required this.destLotId,
    required this.sourceAssetKey,
    required this.destAssetKey,
    required this.sourceAlloyGrams,
    required this.destAlloyGrams,
    required this.allocatedCarryingToman,
    required this.sourceQtyAfter,
    required this.sourceCarryingAfter,
    required this.destQtyAfter,
    required this.destCarryingAfter,
    required this.actorId,
    required this.recordedAt,
    this.originalEventId,
    this.reversedByEventId,
  });

  final String workspaceId;
  final String eventId;
  final String policyId;
  final String policyVersion;
  final String kind;
  final String sourceLotId;
  final String destLotId;
  final String sourceAssetKey;
  final String destAssetKey;
  final String sourceAlloyGrams;
  final String destAlloyGrams;
  final String allocatedCarryingToman;
  final String sourceQtyAfter;
  final String sourceCarryingAfter;
  final String destQtyAfter;
  final String destCarryingAfter;
  final String actorId;
  final DateTime recordedAt;
  final String? originalEventId;
  final String? reversedByEventId;

  Map<String, Object?> toSqlRow() => {
    'workspace_id': workspaceId,
    'event_id': eventId,
    'policy_id': policyId,
    'policy_version': policyVersion,
    'kind': kind,
    'source_lot_id': sourceLotId,
    'dest_lot_id': destLotId,
    'source_asset_key': sourceAssetKey,
    'dest_asset_key': destAssetKey,
    'source_alloy_grams': sourceAlloyGrams,
    'dest_alloy_grams': destAlloyGrams,
    'allocated_carrying_toman': allocatedCarryingToman,
    'source_qty_after': sourceQtyAfter,
    'source_carrying_after': sourceCarryingAfter,
    'dest_qty_after': destQtyAfter,
    'dest_carrying_after': destCarryingAfter,
    'actor_id': actorId,
    'recorded_at': recordedAt.toUtc().toIso8601String(),
    'original_event_id': originalEventId,
    'reversed_by_event_id': reversedByEventId,
  };

  factory ZarC4PolicyProvenanceRecord.fromSqlRow(
    Map<String, Object?> row,
  ) => ZarC4PolicyProvenanceRecord(
    workspaceId: (row['workspace_id'] as String?) ?? '',
    eventId: (row['event_id'] as String?) ?? '',
    policyId: (row['policy_id'] as String?) ?? '',
    policyVersion: (row['policy_version'] as String?) ?? '',
    kind: (row['kind'] as String?) ?? '',
    sourceLotId: (row['source_lot_id'] as String?) ?? '',
    destLotId: (row['dest_lot_id'] as String?) ?? '',
    sourceAssetKey: (row['source_asset_key'] as String?) ?? '',
    destAssetKey: (row['dest_asset_key'] as String?) ?? '',
    sourceAlloyGrams: (row['source_alloy_grams'] as String?) ?? '',
    destAlloyGrams: (row['dest_alloy_grams'] as String?) ?? '',
    allocatedCarryingToman: (row['allocated_carrying_toman'] as String?) ?? '',
    sourceQtyAfter: (row['source_qty_after'] as String?) ?? '',
    sourceCarryingAfter: (row['source_carrying_after'] as String?) ?? '',
    destQtyAfter: (row['dest_qty_after'] as String?) ?? '',
    destCarryingAfter: (row['dest_carrying_after'] as String?) ?? '',
    actorId: (row['actor_id'] as String?) ?? '',
    recordedAt: DateTime.parse((row['recorded_at'] as String?) ?? '').toUtc(),
    originalEventId: row['original_event_id'] as String?,
    reversedByEventId: row['reversed_by_event_id'] as String?,
  );

  ZarC4PolicyProvenanceRecord copyWith({String? reversedByEventId}) =>
      ZarC4PolicyProvenanceRecord(
        workspaceId: workspaceId,
        eventId: eventId,
        policyId: policyId,
        policyVersion: policyVersion,
        kind: kind,
        sourceLotId: sourceLotId,
        destLotId: destLotId,
        sourceAssetKey: sourceAssetKey,
        destAssetKey: destAssetKey,
        sourceAlloyGrams: sourceAlloyGrams,
        destAlloyGrams: destAlloyGrams,
        allocatedCarryingToman: allocatedCarryingToman,
        sourceQtyAfter: sourceQtyAfter,
        sourceCarryingAfter: sourceCarryingAfter,
        destQtyAfter: destQtyAfter,
        destCarryingAfter: destCarryingAfter,
        actorId: actorId,
        recordedAt: recordedAt,
        originalEventId: originalEventId,
        reversedByEventId: reversedByEventId ?? this.reversedByEventId,
      );
}
