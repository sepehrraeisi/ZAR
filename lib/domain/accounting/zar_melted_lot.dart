import '../zar_domain_models.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_canonical_command.dart';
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
    bool allowC4Lineage = false,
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
      allowC4Lineage: allowC4Lineage,
    );
  }

  /// C4 destination child lot. Observational C1 writes still reject lineage.
  factory ZarMeltedLotRecord.c4Child({
    required String workspaceId,
    required String lotId,
    required String economicAssetKey,
    required String observationalAlloyGrams,
    required String declaredFineness,
    required ZarOwnershipKind ownership,
    required String cashboxId,
    required String actorId,
    required String originalLotId,
    DateTime? createdAt,
  }) => ZarMeltedLotRecord(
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
    allowC4Lineage: true,
  );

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
      allowC4Lineage:
          ((map['originalLotId'] as String?) ?? '').trim().isNotEmpty,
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
        allowC4Lineage: (originalLotId ?? '').trim().isNotEmpty,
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

  ZarMeltedAssayRecord withFingerprint(String fingerprint) =>
      ZarMeltedAssayRecord(
        workspaceId: workspaceId,
        assayId: assayId,
        lotId: lotId,
        declaredFinenessContext: declaredFinenessContext,
        status: status,
        actorId: actorId,
        recordedAt: recordedAt,
        assayedFineness: assayedFineness,
        assayCode: assayCode,
        assayLab: assayLab,
        assayAt: assayAt,
        supersedesAssayId: supersedesAssayId,
        contentFingerprint: fingerprint,
      );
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
    bool allowC4Lineage = false,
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
    // C1 observational writes still reject lineage. C4 child lots are the
    // only authorized parent reference, and only on the lab transform path.
    if (originalLotId != null && originalLotId.trim().isNotEmpty) {
      if (!allowC4Lineage) {
        throw const FormatException(
          'ارجاع محمولهٔ والد در C1 مجاز نیست تا بستهٔ جداگانه تأیید شود.',
        );
      }
      ZarMeltedLotContract.validateLotId(originalLotId.trim());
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
    if (supersedesAssayId != null) {
      final sid = supersedesAssayId.trim();
      if (sid.isEmpty || sid == aid) {
        throw const FormatException('شناسه ری‌گیری قبلی نامعتبر است.');
      }
    }
  }

  /// Canonical body for assay fingerprint (excludes contentFingerprint).
  static Map<String, Object?> assayCanonicalBody({
    required String workspaceId,
    required String assayId,
    required String lotId,
    required String declaredFinenessContext,
    required ZarMeltedAssayStatus status,
    required String actorId,
    required DateTime recordedAt,
    String? assayedFineness,
    String? assayCode,
    String? assayLab,
    DateTime? assayAt,
    String? supersedesAssayId,
  }) {
    return {
      'workspaceId': workspaceId.trim(),
      'assayId': assayId.trim(),
      'lotId': lotId.trim(),
      'declaredFinenessContext': declaredFinenessContext.trim(),
      'status': status.name,
      'actorId': actorId.trim(),
      'recordedAt': recordedAt.toUtc().toIso8601String(),
      if (assayedFineness != null && assayedFineness.trim().isNotEmpty)
        'assayedFineness': assayedFineness.trim(),
      if (assayCode != null && assayCode.trim().isNotEmpty)
        'assayCode': assayCode.trim(),
      if (assayLab != null && assayLab.trim().isNotEmpty)
        'assayLab': assayLab.trim(),
      if (assayAt != null) 'assayAt': assayAt.toUtc().toIso8601String(),
      if (supersedesAssayId != null && supersedesAssayId.trim().isNotEmpty)
        'supersedesAssayId': supersedesAssayId.trim(),
    };
  }

  static String deriveAssayFingerprint({
    required String workspaceId,
    required String assayId,
    required String lotId,
    required String declaredFinenessContext,
    required ZarMeltedAssayStatus status,
    required String actorId,
    required DateTime recordedAt,
    String? assayedFineness,
    String? assayCode,
    String? assayLab,
    DateTime? assayAt,
    String? supersedesAssayId,
  }) {
    return ZarCanonicalAccountingCommand.fingerprintEnvelope(
      assayCanonicalBody(
        workspaceId: workspaceId,
        assayId: assayId,
        lotId: lotId,
        declaredFinenessContext: declaredFinenessContext,
        status: status,
        actorId: actorId,
        recordedAt: recordedAt,
        assayedFineness: assayedFineness,
        assayCode: assayCode,
        assayLab: assayLab,
        assayAt: assayAt,
        supersedesAssayId: supersedesAssayId,
      ),
    );
  }

  static String fingerprintOf(ZarMeltedAssayRecord record) =>
      deriveAssayFingerprint(
        workspaceId: record.workspaceId,
        assayId: record.assayId,
        lotId: record.lotId,
        declaredFinenessContext: record.declaredFinenessContext,
        status: record.status,
        actorId: record.actorId,
        recordedAt: record.recordedAt,
        assayedFineness: record.assayedFineness,
        assayCode: record.assayCode,
        assayLab: record.assayLab,
        assayAt: record.assayAt,
        supersedesAssayId: record.supersedesAssayId,
      );

  /// Logical identity fields used for exact-replay comparison (excludes
  /// authoritative [recordedAt] / fingerprint assigned at append time).
  static bool sameAssayLogicalIdentity(
    ZarMeltedAssayRecord a,
    ZarMeltedAssayRecord b,
  ) {
    String? norm(String? s) {
      final t = s?.trim();
      if (t == null || t.isEmpty) return null;
      return t;
    }

    String? iso(DateTime? d) => d?.toUtc().toIso8601String();
    return a.workspaceId.trim() == b.workspaceId.trim() &&
        a.assayId.trim() == b.assayId.trim() &&
        a.lotId.trim() == b.lotId.trim() &&
        a.declaredFinenessContext.trim() == b.declaredFinenessContext.trim() &&
        a.status == b.status &&
        a.actorId.trim() == b.actorId.trim() &&
        norm(a.assayedFineness) == norm(b.assayedFineness) &&
        norm(a.assayCode) == norm(b.assayCode) &&
        norm(a.assayLab) == norm(b.assayLab) &&
        iso(a.assayAt) == iso(b.assayAt) &&
        norm(a.supersedesAssayId) == norm(b.supersedesAssayId);
  }

  /// Deterministic current assay from append-only history.
  ///
  /// Ordering authority is [ZarMeltedAssayRecord.recordedAt] then assayId —
  /// observation [assayAt] never controls current-state derivation.
  static ZarMeltedAssayRecord? currentAssay(List<ZarMeltedAssayRecord> history) {
    if (history.isEmpty) return null;
    final ordered = List<ZarMeltedAssayRecord>.from(history)
      ..sort((a, b) {
        final c = a.recordedAt.compareTo(b.recordedAt);
        if (c != 0) return c;
        return a.assayId.compareTo(b.assayId);
      });
    final supersededIds = <String>{
      for (final r in ordered)
        if (r.supersedesAssayId != null && r.supersedesAssayId!.trim().isNotEmpty)
          r.supersedesAssayId!.trim(),
    };
    for (var i = ordered.length - 1; i >= 0; i--) {
      final r = ordered[i];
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

  /// Shared deterministic assay state-machine validator (live append + restore).
  ///
  /// Replays ordered history and rejects illegal transitions, missing /
  /// branched / cyclic supersession, wrong declared-fineness context, and
  /// fingerprint mismatch. Callers must supply correctly recomputed
  /// fingerprints when testing structural illegality (I3).
  static void assertAssayHistoryIntegrity(
    List<ZarMeltedAssayRecord> history, {
    required String workspaceId,
    required String lotId,
    required String declaredFineness,
  }) {
    final ws = workspaceId.trim();
    final ordered = List<ZarMeltedAssayRecord>.from(history)
      ..sort((a, b) {
        final c = a.recordedAt.compareTo(b.recordedAt);
        if (c != 0) return c;
        return a.assayId.compareTo(b.assayId);
      });

    final byId = <String, ZarMeltedAssayRecord>{};
    final supersedeTargets = <String>{};
    ZarMeltedAssayRecord? liveCurrent;

    for (final r in ordered) {
      if (r.workspaceId.trim() != ws || r.lotId != lotId) {
        throw const FormatException('ری‌گیری خارج از محموله/workspace است.');
      }
      if (r.assayId.trim().isEmpty) {
        throw const FormatException('شناسه ری‌گیری خالی رد شد.');
      }
      if (byId.containsKey(r.assayId)) {
        throw const FormatException('شناسه ری‌گیری در تاریخچه تکراری است.');
      }
      if (r.declaredFinenessContext.trim() != declaredFineness.trim()) {
        throw const FormatException(
          'بافت عیار اعلامی ری‌گیری با محموله ناسازگار است.',
        );
      }
      if (r.status == ZarMeltedAssayStatus.superseded) {
        throw const FormatException(
          'وضعیت superseded قابل درج مستقیم نیست.',
        );
      }
      final derived = fingerprintOf(r);
      if (r.contentFingerprint == null ||
          r.contentFingerprint!.trim().isEmpty ||
          r.contentFingerprint != derived) {
        throw const FormatException(
          'اثرانگشت ری‌گیری با محتوای کانونیکال ناسازگار است.',
        );
      }

      final sidRaw = r.supersedesAssayId?.trim();
      final hasSid = sidRaw != null && sidRaw.isNotEmpty;

      if (hasSid) {
        final sid = sidRaw;
        if (sid == r.assayId) {
          throw const FormatException('ارجاع جایگزینی حلقوی رد شد.');
        }
        final prior = byId[sid];
        if (prior == null) {
          throw const FormatException(
            'هدف جایگزینی در تاریخچه موجود نیست.',
          );
        }
        if (prior.lotId != lotId || prior.workspaceId.trim() != ws) {
          throw const FormatException('جایگزینی بین محموله/workspace رد شد.');
        }
        if (!supersedeTargets.add(sid)) {
          throw const FormatException(
            'جایگزینی شاخه‌ای/تکراری رد شد.',
          );
        }
        if (liveCurrent == null ||
            liveCurrent.assayId != sid ||
            liveCurrent.status != ZarMeltedAssayStatus.confirmed) {
          throw const FormatException(
            'جایگزینی فقط برای ری‌گیری تأییدشدهٔ جاری مجاز است.',
          );
        }
        if (r.status != ZarMeltedAssayStatus.pending &&
            r.status != ZarMeltedAssayStatus.confirmed) {
          throw const FormatException(
            'جایگزینی فقط با مشاهدهٔ pending یا confirmed جدید مجاز است.',
          );
        }
      } else if (r.status == ZarMeltedAssayStatus.confirmed ||
          r.status == ZarMeltedAssayStatus.rejected) {
        if (liveCurrent == null ||
            liveCurrent.status != ZarMeltedAssayStatus.pending) {
          throw const FormatException(
            'گذار ری‌گیری فقط از pending مجاز است.',
          );
        }
      } else if (r.status == ZarMeltedAssayStatus.pending) {
        if (liveCurrent?.status == ZarMeltedAssayStatus.pending) {
          throw const FormatException(
            'شاخهٔ pending موازی رد شد؛ یک مشاهدهٔ باز کافی است.',
          );
        }
        if (liveCurrent?.status == ZarMeltedAssayStatus.confirmed) {
          throw const FormatException(
            'برای جایگزینی ری‌گیری تأییدشده، supersedesAssayId الزامی است.',
          );
        }
      }

      byId[r.assayId] = r;

      // Cycle check on supersession edges seen so far.
      final seen = <String>{};
      var cur = sidRaw;
      while (cur != null && cur.isNotEmpty) {
        if (!seen.add(cur)) {
          throw const FormatException('زنجیره جایگزینی حلقوی رد شد.');
        }
        final next = byId[cur];
        if (next == null) break;
        cur = next.supersedesAssayId?.trim();
      }

      liveCurrent = currentAssay(byId.values.toList());
    }
  }
}
