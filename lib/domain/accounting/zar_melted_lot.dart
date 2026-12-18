import '../zar_domain_models.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_melted_canonical_fineness.dart';

/// Assay status for append-only melted provenance (E2-C §4.5).
enum ZarMeltedAssayStatus { pending, confirmed, rejected, superseded }

/// Observational melted-gold lot — **not** an economic asset and **not**
/// authoritative inventory (E2-C1).
///
/// [observationalAlloyGrams] is provenance metadata only. It must never feed
/// WAC, COGS, stock remaining APIs, or sale authorization.
class ZarMeltedLotRecord {
  ZarMeltedLotRecord({
    required this.workspaceId,
    required this.lotId,
    required this.economicAssetKey,
    required this.observationalAlloyGrams,
    required this.declaredFineness,
    required this.ownership,
    required this.cashboxId,
    required this.actorId,
    DateTime? createdAt,
    this.originalLotId,
    this.assayMismatchNoted = false,
  }) : createdAt = (createdAt ?? DateTime.now()).toUtc() {
    ZarMeltedLotContract.validateLot(
      workspaceId: workspaceId,
      lotId: lotId,
      economicAssetKey: economicAssetKey,
      observationalAlloyGrams: observationalAlloyGrams,
      declaredFineness: declaredFineness,
      ownership: ownership,
      cashboxId: cashboxId,
      actorId: actorId,
      originalLotId: originalLotId,
    );
  }

  final String workspaceId;
  final String lotId;
  final String economicAssetKey;
  /// Non-authoritative observed alloy grams (exact decimal string).
  final String observationalAlloyGrams;
  final String declaredFineness;
  final ZarOwnershipKind ownership;
  final String cashboxId;
  final String actorId;
  final DateTime createdAt;
  final String? originalLotId;
  /// True when a confirmed assay fineness differs from declared (provenance).
  final bool assayMismatchNoted;

  ZarAssetIdentity get economicIdentity =>
      ZarAssetIdentity.parse(economicAssetKey);

  Map<String, Object?> toMap() => {
        'workspaceId': workspaceId,
        'lotId': lotId,
        'economicAssetKey': economicAssetKey,
        'observationalAlloyGrams': observationalAlloyGrams,
        'declaredFineness': declaredFineness,
        'ownership': ownership.name,
        'cashboxId': cashboxId,
        'actorId': actorId,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'originalLotId': originalLotId,
        'assayMismatchNoted': assayMismatchNoted,
      };

  factory ZarMeltedLotRecord.fromMap(Map<String, Object?> map) {
    final ownershipName = (map['ownership'] as String?)?.trim() ?? '';
    return ZarMeltedLotRecord(
      workspaceId: (map['workspaceId'] as String?) ?? '',
      lotId: (map['lotId'] as String?) ?? '',
      economicAssetKey: (map['economicAssetKey'] as String?) ?? '',
      observationalAlloyGrams:
          (map['observationalAlloyGrams'] as String?) ?? '',
      declaredFineness: (map['declaredFineness'] as String?) ?? '',
      ownership: ZarOwnershipKind.values.byName(ownershipName),
      cashboxId: (map['cashboxId'] as String?) ?? '',
      actorId: (map['actorId'] as String?) ?? '',
      createdAt: DateTime.parse((map['createdAt'] as String?) ?? ''),
      originalLotId: map['originalLotId'] as String?,
      assayMismatchNoted: map['assayMismatchNoted'] == true,
    );
  }

  ZarMeltedLotRecord copyWith({
    bool? assayMismatchNoted,
  }) =>
      ZarMeltedLotRecord(
        workspaceId: workspaceId,
        lotId: lotId,
        economicAssetKey: economicAssetKey,
        observationalAlloyGrams: observationalAlloyGrams,
        declaredFineness: declaredFineness,
        ownership: ownership,
        cashboxId: cashboxId,
        actorId: actorId,
        createdAt: createdAt,
        originalLotId: originalLotId,
        assayMismatchNoted: assayMismatchNoted ?? this.assayMismatchNoted,
      );
}

/// Append-only assay observation for a melted lot.
class ZarMeltedAssayRecord {
  ZarMeltedAssayRecord({
    required this.workspaceId,
    required this.assayId,
    required this.lotId,
    required this.declaredFinenessContext,
    required this.status,
    required this.actorId,
    DateTime? recordedAt,
    this.assayedFineness,
    this.assayCode,
    this.assayLab,
    this.assayAt,
    this.supersedesAssayId,
    this.contentFingerprint,
  }) : recordedAt = (recordedAt ?? DateTime.now()).toUtc() {
    ZarMeltedLotContract.validateAssay(
      workspaceId: workspaceId,
      assayId: assayId,
      lotId: lotId,
      declaredFinenessContext: declaredFinenessContext,
      status: status,
      actorId: actorId,
      assayedFineness: assayedFineness,
      assayAt: assayAt,
      supersedesAssayId: supersedesAssayId,
    );
  }

  final String workspaceId;
  final String assayId;
  final String lotId;
  final String declaredFinenessContext;
  final ZarMeltedAssayStatus status;
  final String actorId;
  final DateTime recordedAt;
  final String? assayedFineness;
  final String? assayCode;
  final String? assayLab;
  final DateTime? assayAt;
  final String? supersedesAssayId;
  final String? contentFingerprint;

  Map<String, Object?> toMap() => {
        'workspaceId': workspaceId,
        'assayId': assayId,
        'lotId': lotId,
        'declaredFinenessContext': declaredFinenessContext,
        'status': status.name,
        'actorId': actorId,
        'recordedAt': recordedAt.toUtc().toIso8601String(),
        'assayedFineness': assayedFineness,
        'assayCode': assayCode,
        'assayLab': assayLab,
        'assayAt': assayAt?.toUtc().toIso8601String(),
        'supersedesAssayId': supersedesAssayId,
        'contentFingerprint': contentFingerprint,
      };

  factory ZarMeltedAssayRecord.fromMap(Map<String, Object?> map) {
    final statusName = (map['status'] as String?)?.trim() ?? '';
    final assayAtRaw = map['assayAt'] as String?;
    return ZarMeltedAssayRecord(
      workspaceId: (map['workspaceId'] as String?) ?? '',
      assayId: (map['assayId'] as String?) ?? '',
      lotId: (map['lotId'] as String?) ?? '',
      declaredFinenessContext:
          (map['declaredFinenessContext'] as String?) ?? '',
      status: ZarMeltedAssayStatus.values.byName(statusName),
      actorId: (map['actorId'] as String?) ?? '',
      recordedAt: DateTime.parse((map['recordedAt'] as String?) ?? ''),
      assayedFineness: map['assayedFineness'] as String?,
      assayCode: map['assayCode'] as String?,
      assayLab: map['assayLab'] as String?,
      assayAt: assayAtRaw == null || assayAtRaw.isEmpty
          ? null
          : DateTime.parse(assayAtRaw),
      supersedesAssayId: map['supersedesAssayId'] as String?,
      contentFingerprint: map['contentFingerprint'] as String?,
    );
  }
}

/// Validation + current-state derivation for melted lot / assay provenance.
abstract final class ZarMeltedLotContract {
  static void validateLotId(String lotId) {
    final id = lotId.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه محموله الزامی است.');
    }
    if (id != lotId) {
      throw const FormatException(
        'شناسه محموله نباید فاصلهٔ ابتدا/انتها داشته باشد.',
      );
    }
    if (id.contains(':')) {
      throw const FormatException('شناسه محموله نمی‌تواند شامل : باشد.');
    }
  }

  static void validateLot({
    required String workspaceId,
    required String lotId,
    required String economicAssetKey,
    required String observationalAlloyGrams,
    required String declaredFineness,
    required ZarOwnershipKind ownership,
    required String cashboxId,
    required String actorId,
    String? originalLotId,
  }) {
    if (workspaceId.trim().isEmpty) {
      throw const FormatException('شناسه فضای کاری الزامی است.');
    }
    validateLotId(lotId);
    if (actorId.trim().isEmpty) {
      throw const FormatException('شناسهٔ عامل الزامی است.');
    }
    if (cashboxId.trim().isEmpty) {
      throw const FormatException('شناسه صندوق/مکان الزامی است.');
    }
    // Touch ownership enum (owned | consignment-as-custody).
    ownership.name;
    final identity =
        ZarMeltedCanonicalFineness.parseNewMeltedEconomicKey(economicAssetKey);
    if (!identity.isMeltedGold) {
      throw const FormatException('هویت اقتصادی باید طلای آب‌شده باشد.');
    }
    final declaredCanon =
        ZarMeltedCanonicalFineness.canonicalEconomicKeyFromDeclared(
      declaredFineness,
    );
    if (declaredCanon != identity.key) {
      throw FormatException(
        'عیار اعلامی با کلید اقتصادی هم‌خوان نیست ($declaredFineness vs ${identity.key}).',
      );
    }
    final qty = ZarExactDecimal.parse(observationalAlloyGrams.trim());
    if (qty.unscaled <= BigInt.zero) {
      throw const FormatException('وزن مشاهده‌ای باید مثبت باشد.');
    }
    if (originalLotId != null && originalLotId.trim().isNotEmpty) {
      validateLotId(originalLotId);
    }
  }

  static void validateAssay({
    required String workspaceId,
    required String assayId,
    required String lotId,
    required String declaredFinenessContext,
    required ZarMeltedAssayStatus status,
    required String actorId,
    String? assayedFineness,
    DateTime? assayAt,
    String? supersedesAssayId,
  }) {
    if (workspaceId.trim().isEmpty) {
      throw const FormatException('شناسه فضای کاری الزامی است.');
    }
    validateLotId(lotId);
    final aid = assayId.trim();
    if (aid.isEmpty || aid != assayId || aid.contains(':')) {
      throw const FormatException('شناسه ری‌گیری نامعتبر است.');
    }
    if (actorId.trim().isEmpty) {
      throw const FormatException('شناسهٔ عامل الزامی است.');
    }
    ZarMeltedCanonicalFineness.parseFinenessNumber(declaredFinenessContext);
    switch (status) {
      case ZarMeltedAssayStatus.pending:
        if (assayedFineness != null && assayedFineness.trim().isNotEmpty) {
          // Pending may optionally carry a proposed fineness; not required.
          ZarMeltedCanonicalFineness.parseFinenessNumber(assayedFineness);
        }
      case ZarMeltedAssayStatus.confirmed:
        if (assayedFineness == null || assayedFineness.trim().isEmpty) {
          throw const FormatException('تأیید ری‌گیری بدون عیار اندازه‌گیری رد شد.');
        }
        ZarMeltedCanonicalFineness.parseFinenessNumber(assayedFineness);
        if (assayAt == null) {
          throw const FormatException('تأیید ری‌گیری بدون زمان سنجش رد شد.');
        }
      case ZarMeltedAssayStatus.rejected:
        if (assayAt == null) {
          throw const FormatException('رد ری‌گیری بدون زمان سنجش رد شد.');
        }
      case ZarMeltedAssayStatus.superseded:
        throw const FormatException(
          'وضعیت superseded فقط از طریق گذار صریح روی رکورد قبلی ثبت می‌شود.',
        );
    }
    if (supersedesAssayId != null && supersedesAssayId.trim().isEmpty) {
      throw const FormatException('شناسه ری‌گیری قبلی نامعتبر است.');
    }
  }

  /// Deterministic current assay view from append-only history (newest last).
  ///
  /// A prior assay is treated as superseded when a later row references it via
  /// [ZarMeltedAssayRecord.supersedesAssayId] — prior payloads stay immutable.
  static ZarMeltedAssayRecord? currentAssay(List<ZarMeltedAssayRecord> history) {
    if (history.isEmpty) return null;
    final supersededIds = <String>{
      for (final r in history)
        if (r.supersedesAssayId != null && r.supersedesAssayId!.trim().isNotEmpty)
          r.supersedesAssayId!.trim(),
    };
    for (var i = history.length - 1; i >= 0; i--) {
      final r = history[i];
      if (supersededIds.contains(r.assayId)) continue;
      if (r.status == ZarMeltedAssayStatus.superseded) continue;
      return r;
    }
    return null;
  }

  static bool hasAssayMismatch({
    required String declaredFineness,
    required ZarMeltedAssayRecord? current,
  }) {
    if (current == null || current.status != ZarMeltedAssayStatus.confirmed) {
      return false;
    }
    final a = current.assayedFineness;
    if (a == null || a.trim().isEmpty) return false;
    final d = ZarMeltedCanonicalFineness.parseFinenessNumber(declaredFineness);
    final m = ZarMeltedCanonicalFineness.parseFinenessNumber(a);
    return d != m;
  }
}
