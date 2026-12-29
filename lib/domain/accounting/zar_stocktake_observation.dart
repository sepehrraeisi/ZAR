import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../zar_domain_models.dart';
import 'zar_accounting_feature_flags.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_asset_posting_validation.dart';
import 'zar_exact_money_and_metal.dart';

/// Capture-only observational stocktake. Never a financial or physical event.
class ZarStocktakeObservation {
  ZarStocktakeObservation({
    required this.observationId,
    required this.workspaceId,
    required this.cashboxId,
    required this.assetIdentityKey,
    required this.unit,
    required this.ownership,
    required this.cutoffAt,
    required this.bookQuantity,
    required this.observedQuantity,
    required this.difference,
    required this.reason,
    required this.actorId,
    required this.permission,
    required this.recordedAt,
    required this.idempotencyKey,
    required this.payloadFingerprint,
    required this.lineage,
    required this.syncStatus,
    required this.effectScope,
    this.captureBasis = const [],
    this.captureBasisPresent = false,
    this.authoritySeal = '',
  });

  final String observationId;
  final String workspaceId;
  final String cashboxId;
  final String assetIdentityKey;
  final String unit;
  final ZarOwnershipKind ownership;
  final DateTime cutoffAt;
  final String bookQuantity;
  final String observedQuantity;
  final String difference;
  final String reason;
  final String actorId;
  final String permission;
  final DateTime recordedAt;
  final String idempotencyKey;
  final String payloadFingerprint;
  final String lineage;
  final String syncStatus;
  final String effectScope;

  /// Capture-time event idempotency keys that formed the sealed cutoff book.
  final List<String> captureBasis;
  final bool captureBasisPresent;

  /// Authority integrity seal over observation ID, sealed fingerprint, and
  /// authoritative recording time. Empty until server acknowledgement.
  final String authoritySeal;

  Map<String, Object?> toMap() => {
    'observationId': observationId,
    'workspaceId': workspaceId,
    'cashboxId': cashboxId,
    'assetIdentityKey': assetIdentityKey,
    'unit': unit,
    'ownership': ownership.name,
    'cutoffAt': cutoffAt.toUtc().toIso8601String(),
    'bookQuantity': bookQuantity,
    'observedQuantity': observedQuantity,
    'difference': difference,
    'reason': reason,
    'actorId': actorId,
    'permission': permission,
    'recordedAt': recordedAt.toUtc().toIso8601String(),
    'idempotencyKey': idempotencyKey,
    'payloadFingerprint': payloadFingerprint,
    'lineage': lineage,
    'syncStatus': syncStatus,
    'effectScope': effectScope,
    'captureBasis': captureBasis,
    if (authoritySeal.trim().isNotEmpty) 'authoritySeal': authoritySeal,
  };

  factory ZarStocktakeObservation.fromMap(
    Map<String, Object?> map,
  ) => ZarStocktakeObservation(
    observationId: '${map['observationId'] ?? map['observation_id']}',
    workspaceId: '${map['workspaceId'] ?? map['workspace_id']}',
    cashboxId: '${map['cashboxId'] ?? map['cashbox_id']}',
    assetIdentityKey: '${map['assetIdentityKey'] ?? map['asset_identity_key']}',
    unit: '${map['unit'] ?? ''}',
    ownership: ZarOwnershipKind.values.byName('${map['ownership'] ?? 'owned'}'),
    cutoffAt: DateTime.parse('${map['cutoffAt'] ?? map['cutoff_at']}').toUtc(),
    bookQuantity: '${map['bookQuantity'] ?? map['book_quantity']}',
    observedQuantity: '${map['observedQuantity'] ?? map['observed_quantity']}',
    difference: '${map['difference'] ?? ''}',
    reason: '${map['reason'] ?? ''}',
    actorId: '${map['actorId'] ?? map['actor_id']}',
    permission: '${map['permission'] ?? ''}',
    recordedAt: DateTime.parse(
      '${map['recordedAt'] ?? map['recorded_at']}',
    ).toUtc(),
    idempotencyKey: '${map['idempotencyKey'] ?? map['idempotency_key']}',
    payloadFingerprint:
        '${map['payloadFingerprint'] ?? map['payload_fingerprint']}',
    lineage: '${map['lineage'] ?? ''}',
    syncStatus: '${map['syncStatus'] ?? map['sync_status'] ?? 'provisional'}',
    effectScope: '${map['effectScope'] ?? map['effect_scope'] ?? ''}',
    captureBasis: ZarStocktakeCapture.parseCaptureBasis(
      map['captureBasis'] ?? map['capture_basis_json'] ?? map['capture_basis'],
    ),
    captureBasisPresent: () {
      final raw =
          map['captureBasis'] ??
          map['capture_basis_json'] ??
          map['capture_basis'];
      if (raw == null) return false;
      if (raw is String && raw.trim().isEmpty) return false;
      return true;
    }(),
    authoritySeal: '${map['authoritySeal'] ?? map['authority_seal'] ?? ''}',
  );
}

class ZarStocktakeCaptureRequest {
  const ZarStocktakeCaptureRequest({
    required this.workspaceId,
    required this.cashboxId,
    required this.assetIdentityKey,
    required this.unit,
    required this.ownership,
    required this.cutoffAt,
    required this.observedQuantity,
    required this.reason,
    required this.actorId,
    required this.idempotencyKey,
    this.claimedBookQuantity,
    this.claimedDifference,
    this.recordedAt,
    this.effectScope = ZarAccountingEffectScope.operational,
    this.permission = 'owner',
  });

  final String workspaceId;
  final String cashboxId;
  final String assetIdentityKey;
  final String unit;
  final ZarOwnershipKind ownership;
  final DateTime? cutoffAt;
  final String observedQuantity;
  final String reason;
  final String actorId;
  final String idempotencyKey;
  final String? claimedBookQuantity;
  final String? claimedDifference;
  final DateTime? recordedAt;
  final ZarAccountingEffectScope effectScope;
  final String permission;
}

/// Validates and seals a capture-only observation against canonical movements.
abstract final class ZarStocktakeCapture {
  static const lineagePrefix = 'tx15-capture-v1';

  static void assertEnabled() {
    if (ZarAccountingFeatureFlags.stocktakeCaptureEnabled) return;
    throw const FormatException(
      'انبارگردانی مشاهده‌ای تا پذیرش بستهٔ DEV بعدی مجاز نیست.',
    );
  }

  static ZarAssetIdentity requireEligibleIdentity(String rawKey) {
    final key = rawKey.trim();
    if (key.isEmpty) {
      throw const FormatException('شناسه دارایی خالی است.');
    }
    late final ZarAssetIdentity identity;
    try {
      identity = ZarAssetIdentity.parse(key);
    } on FormatException {
      throw FormatException('شناسه دارایی نامعتبر است: $key');
    }
    if (identity.assetType == ZarAssetType.currency) {
      throw const FormatException(
        'شمارش ارز در برش اول انبارگردانی مشاهده‌ای پشتیبانی نمی‌شود.',
      );
    }
    if (identity.isManufacturedSku) {
      throw const FormatException(
        'شمارش SKU-WAC طلای ساخته‌شده موکول است؛ قطعه یکتا حفظ می‌شود.',
      );
    }
    if (identity.assetType == ZarAssetType.gold ||
        identity.assetType == ZarAssetType.silver) {
      final prefix = identity.assetType == ZarAssetType.gold
          ? 'gold:'
          : 'silver:';
      final fineness = identity.key.substring(prefix.length);
      if (fineness == 'unknown' || fineness.trim().isEmpty) {
        throw const FormatException('عیار فلز برای شمارش الزامی است.');
      }
      ZarExactMoneyAndMetal.pureGoldGrams(weightGrams: '1', fineness: fineness);
    }
    return identity;
  }

  static String nativeUnitFor(ZarAssetIdentity identity) {
    switch (identity.assetType) {
      case ZarAssetType.gold:
      case ZarAssetType.silver:
        return 'gram';
      case ZarAssetType.coin:
      case ZarAssetType.jewelry:
        return 'piece';
      case ZarAssetType.manufacturedGold:
        return 'piece';
      case ZarAssetType.currency:
        throw const FormatException(
          'شمارش ارز در برش اول انبارگردانی مشاهده‌ای پشتیبانی نمی‌شود.',
        );
    }
  }

  static String requireObservedQuantity({
    required ZarAssetIdentity identity,
    required String observedQuantity,
    required String unit,
  }) {
    final raw = observedQuantity.trim();
    if (raw.isEmpty) {
      throw const FormatException('مقدار شمارش‌شده الزامی است.');
    }
    if (raw.startsWith('-')) {
      throw const FormatException('مقدار شمارش‌شده نمی‌تواند منفی باشد.');
    }
    final parsed = ZarExactDecimal.parse(raw);
    final expectedUnit = nativeUnitFor(identity);
    final normalizedUnit = unit.trim().toLowerCase();
    if (normalizedUnit != expectedUnit &&
        !(expectedUnit == 'gram' &&
            (normalizedUnit == 'g' ||
                normalizedUnit == 'grams' ||
                normalizedUnit == 'گرم')) &&
        !(expectedUnit == 'piece' &&
            (normalizedUnit == 'pieces' ||
                normalizedUnit == 'count' ||
                normalizedUnit == 'عدد' ||
                normalizedUnit == 'قطعه'))) {
      throw FormatException(
        'واحد شمارش با هویت دارایی سازگار نیست: $unit / $expectedUnit',
      );
    }
    if (identity.assetType == ZarAssetType.coin ||
        identity.isJewelryPiece ||
        identity.isManufacturedPiece) {
      if (parsed.scale != 0) {
        throw const FormatException(
          'شمارش قطعه باید عدد صحیح باشد؛ مقدار کسری مجاز نیست.',
        );
      }
      if (identity.isJewelryPiece || identity.isManufacturedPiece) {
        if (parsed.toString() != '0' && parsed.toString() != '1') {
          throw const FormatException(
            'قطعه یکتا تفکیک‌ناپذیر است؛ شمارش باید ۰ یا ۱ باشد.',
          );
        }
      }
    } else if (parsed.unscaled == BigInt.zero) {
      return '0';
    } else {
      ZarAssetPostingValidation.requireValidPostingQuantity(
        asset: identity,
        quantity: parsed.toString(),
        unitLabel: 'gram',
      );
    }
    return parsed.toString();
  }

  static String signedDifference({
    required String observedQuantity,
    required String bookQuantity,
  }) {
    final observed = ZarExactDecimal.parse(observedQuantity);
    final book = ZarExactDecimal.parse(bookQuantity);
    final negatedBook = ZarExactDecimal.parseSigned(
      book.unscaled == BigInt.zero ? '0' : '-${book.toString()}',
    );
    return observed.add(negatedBook).toString();
  }

  static List<String> parseCaptureBasis(Object? raw) {
    if (raw == null) return const [];
    Object? decoded = raw;
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return const [];
      decoded = jsonDecode(trimmed);
    }
    if (decoded is! List) {
      throw const FormatException('مبنای ثبت مشاهده‌ای نامعتبر است.');
    }
    final keys = <String>[];
    for (final item in decoded) {
      final key = '$item'.trim();
      if (key.isEmpty) {
        throw const FormatException('مبنای ثبت مشاهده‌ای ناقص است.');
      }
      keys.add(key);
    }
    keys.sort();
    return List<String>.unmodifiable(keys);
  }

  static String authoritySealFor({
    required String observationId,
    required String payloadFingerprint,
    required DateTime recordedAt,
  }) {
    return fingerprint({
      'observationId': observationId,
      'payloadFingerprint': payloadFingerprint,
      'recordedAtMs': recordedAt.toUtc().millisecondsSinceEpoch,
    });
  }

  static String fingerprint(Map<String, Object?> payload) {
    final keys = payload.keys.toList()..sort();
    final canonical = <String, Object?>{
      for (final k in keys)
        if (payload[k] != null) k: payload[k],
    };
    return sha256.convert(utf8.encode(jsonEncode(canonical))).toString();
  }

  static String observationIdFor({
    required String workspaceId,
    required String idempotencyKey,
  }) {
    final digest = sha256
        .convert(utf8.encode('${workspaceId.trim()}|${idempotencyKey.trim()}'))
        .toString();
    return 'stk${digest.substring(0, 28)}';
  }

  static String outboxIdFor({
    required String workspaceId,
    required String idempotencyKey,
  }) => 'stocktake:${workspaceId.trim()}:${idempotencyKey.trim()}';

  static Map<String, Object?> clientFingerprintPayload(
    ZarStocktakeCaptureRequest request,
  ) => {
    'workspaceId': request.workspaceId.trim(),
    'cashboxId': request.cashboxId.trim(),
    'assetIdentityKey': request.assetIdentityKey.trim(),
    'unit': nativeUnitFor(requireEligibleIdentity(request.assetIdentityKey)),
    'ownership': request.ownership.name,
    'cutoffAt': request.cutoffAt?.toUtc().toIso8601String(),
    'observedQuantity': ZarExactDecimal.parse(
      request.observedQuantity.trim().isEmpty
          ? '0'
          : request.observedQuantity.trim(),
    ).toString(),
    'reason': request.reason.trim(),
    'actorId': request.actorId.trim(),
    'idempotencyKey': request.idempotencyKey.trim(),
    'effectScope': request.effectScope.name,
  };

  static Map<String, Object?> sealedFingerprintPayload(
    ZarStocktakeObservation row,
  ) => {
    'workspaceId': row.workspaceId,
    'cashboxId': row.cashboxId,
    'assetIdentityKey': row.assetIdentityKey,
    'unit': row.unit,
    'ownership': row.ownership.name,
    'cutoffAt': row.cutoffAt.toUtc().toIso8601String(),
    'bookQuantity': row.bookQuantity,
    'observedQuantity': row.observedQuantity,
    'difference': row.difference,
    'reason': row.reason,
    'actorId': row.actorId,
    'permission': row.permission,
    'idempotencyKey': row.idempotencyKey,
    'effectScope': row.effectScope,
    'lineage': row.lineage,
    'captureBasis': row.captureBasis,
  };

  static bool clientReplayMatches({
    required ZarStocktakeObservation existing,
    required ZarStocktakeCaptureRequest request,
  }) {
    final observed = ZarExactDecimal.parse(
      request.observedQuantity.trim().isEmpty
          ? '0'
          : request.observedQuantity.trim(),
    ).toString();
    if (existing.workspaceId != request.workspaceId.trim() ||
        existing.cashboxId != request.cashboxId.trim() ||
        existing.assetIdentityKey != request.assetIdentityKey.trim() ||
        existing.unit !=
            nativeUnitFor(requireEligibleIdentity(request.assetIdentityKey)) ||
        existing.ownership != request.ownership ||
        request.unit.trim().isEmpty ||
        existing.cutoffAt.toUtc().toIso8601String() !=
            request.cutoffAt?.toUtc().toIso8601String() ||
        ZarExactDecimal.parse(existing.observedQuantity).toString() !=
            observed ||
        existing.reason != request.reason.trim() ||
        existing.actorId != request.actorId.trim() ||
        existing.idempotencyKey != request.idempotencyKey.trim() ||
        existing.effectScope != request.effectScope.name) {
      return false;
    }
    requireObservedQuantity(
      identity: requireEligibleIdentity(request.assetIdentityKey),
      observedQuantity: request.observedQuantity,
      unit: request.unit,
    );
    if (request.claimedBookQuantity != null &&
        request.claimedBookQuantity!.trim().isNotEmpty &&
        ZarExactDecimal.parse(request.claimedBookQuantity!.trim()).toString() !=
            ZarExactDecimal.parse(existing.bookQuantity).toString()) {
      return false;
    }
    if (request.claimedDifference != null &&
        request.claimedDifference!.trim().isNotEmpty &&
        ZarExactDecimal.parseSigned(
              request.claimedDifference!.trim(),
            ).toString() !=
            ZarExactDecimal.parseSigned(existing.difference).toString()) {
      return false;
    }
    return true;
  }

  static String expectedLineage(ZarStocktakeObservation row) =>
      '$lineagePrefix:${row.workspaceId}:${row.cashboxId}:${row.assetIdentityKey}:${row.cutoffAt.toUtc().toIso8601String()}';

  static String requireExplicitQuantityDelta(String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) {
      throw const FormatException(
        'مقدار گردش فیزیکی بدون quantityDelta صریح قابل تفسیر صفر نیست.',
      );
    }
    return ZarExactDecimal.parseSigned(value).toString();
  }

  static String requireCanonicalEventStatus(
    ZarAccountingLedgerStore store,
    String eventId,
  ) {
    final status = (store.eventSyncStatus[eventId] ?? '').trim();
    if (status != ZarAccountingLedgerStore.syncAcknowledged &&
        status != ZarAccountingLedgerStore.syncProvisional &&
        status != ZarAccountingLedgerStore.syncRejected &&
        status != ZarAccountingLedgerStore.syncConflict) {
      throw const FormatException(
        'وضعیت رویداد مبنای حرکت cutoff ناقص یا نامعتبر است.',
      );
    }
    return status;
  }

  static ({String book, List<String> captureBasis}) cutoffBasis({
    required ZarAccountingLedgerStore store,
    required String cashboxId,
    required ZarAssetIdentity identity,
    required ZarOwnershipKind ownership,
    required DateTime cutoffAt,
    required ZarAccountingEffectScope scope,
    List<String>? sealedCaptureBasis,
  }) {
    var sum = ZarExactDecimal.parse('0');
    final basis = <String>{};
    final sealed = sealedCaptureBasis == null
        ? null
        : parseCaptureBasis(sealedCaptureBasis);
    for (final movement in store.movements.values) {
      if (movement.workspaceId.trim().isEmpty) {
        throw const FormatException('هویت فضای کاری گردش فیزیکی ناقص است.');
      }
      if (movement.workspaceId != store.workspaceId) continue;
      if (movement.movementId.trim().isEmpty) {
        throw const FormatException('هویت گردش فیزیکی cutoff ناقص است.');
      }
      if (movement.cashboxId != cashboxId) continue;
      if (movement.assetIdentity.key != identity.key) continue;
      if (movement.ownership != ownership) continue;
      if (movement.effectiveAt.toUtc().isAfter(cutoffAt.toUtc())) continue;
      final eventId = movement.eventId.trim();
      if (eventId.isEmpty || !store.events.containsKey(eventId)) {
        throw const FormatException(
          'مبنای حرکت cutoff ناقص است؛ سابقه رویداد تأییدشده موجود نیست.',
        );
      }
      final event = store.events[eventId]!;
      if (event.workspaceId != store.workspaceId) {
        throw const FormatException(
          'رویداد مبنای حرکت متعلق به فضای کاری دیگری است.',
        );
      }
      requireCanonicalEventStatus(store, eventId);
      final eventKey = event.idempotencyKey.trim();
      if (eventKey.isEmpty) {
        throw const FormatException('کلید رویداد مبنای حرکت cutoff ناقص است.');
      }
      if (sealed != null) {
        if (!sealed.contains(eventKey)) continue;
      } else if (!store.includesEvent(eventId, scope)) {
        continue;
      }
      sum = sum.add(
        ZarExactDecimal.parseSigned(
          requireExplicitQuantityDelta(movement.quantityDelta),
        ),
      );
      basis.add(eventKey);
    }
    if (sealed != null) {
      for (final key in sealed) {
        if (!basis.contains(key)) {
          throw const FormatException(
            'مبنای ثبت مشاهده با تاریخچه حرکت cutoff هم‌خوان نیست.',
          );
        }
      }
    }
    if (sum.unscaled.isNegative) {
      throw const FormatException('موجودی دفتری cutoff ناسازگار است.');
    }
    final book = (identity.isJewelryPiece || identity.isManufacturedPiece)
        ? (sum.unscaled > BigInt.zero ? '1' : '0')
        : sum.toString();
    final keys = basis.toList()..sort();
    return (book: book, captureBasis: List<String>.unmodifiable(keys));
  }

  static String bookQuantityAtCutoff({
    required ZarAccountingLedgerStore store,
    required String cashboxId,
    required ZarAssetIdentity identity,
    required ZarOwnershipKind ownership,
    required DateTime cutoffAt,
    required ZarAccountingEffectScope scope,
  }) {
    return cutoffBasis(
      store: store,
      cashboxId: cashboxId,
      identity: identity,
      ownership: ownership,
      cutoffAt: cutoffAt,
      scope: scope,
    ).book;
  }

  static List<ZarAssetIdentity> eligibleIdentitiesAtLocation({
    required ZarAccountingLedgerStore store,
    required String cashboxId,
  }) {
    final keys = <String>{};
    for (final movement in store.movements.values) {
      if (movement.workspaceId != store.workspaceId) continue;
      if (movement.cashboxId != cashboxId) continue;
      try {
        keys.add(requireEligibleIdentity(movement.assetIdentity.key).key);
      } on FormatException {
        continue;
      }
    }
    final identities = [for (final key in keys) ZarAssetIdentity.parse(key)]
      ..sort((a, b) => a.key.compareTo(b.key));
    return identities;
  }

  static ZarStocktakeObservation seal({
    required ZarAccountingLedgerStore store,
    required ZarStocktakeCaptureRequest request,
    required Set<String> knownCashboxIds,
    String? observationId,
  }) {
    assertEnabled();
    store.assertWorkspace(request.workspaceId);
    store.assertFinancialPoster(request.actorId);
    if (request.cutoffAt == null) {
      throw const FormatException('زمان cutoff شمارش الزامی است.');
    }
    if (request.reason.trim().isEmpty) {
      throw const FormatException('دلیل شمارش الزامی است.');
    }
    if (request.idempotencyKey.trim().isEmpty) {
      throw const FormatException('کلید تکرار شمارش الزامی است.');
    }
    if (request.cashboxId.trim().isEmpty) {
      throw const FormatException('محل/صندوق شمارش الزامی است.');
    }
    final cashboxId = request.cashboxId.trim();
    final known = knownCashboxIds.contains(cashboxId);
    final booked = store.findRole('cashbox:$cashboxId') != null;
    if (!known && !booked) {
      throw const FormatException('محل شمارش متعلق به این فضای کاری نیست.');
    }
    if (knownCashboxIds.isNotEmpty && !known && !booked) {
      throw const FormatException('محل شمارش متعلق به این فضای کاری نیست.');
    }
    final identity = requireEligibleIdentity(request.assetIdentityKey);
    final observed = requireObservedQuantity(
      identity: identity,
      observedQuantity: request.observedQuantity,
      unit: request.unit,
    );
    final basis = cutoffBasis(
      store: store,
      cashboxId: request.cashboxId.trim(),
      identity: identity,
      ownership: request.ownership,
      cutoffAt: request.cutoffAt!,
      scope: request.effectScope,
    );
    final book = basis.book;
    if (request.claimedBookQuantity != null &&
        request.claimedBookQuantity!.trim().isNotEmpty &&
        ZarExactDecimal.parse(request.claimedBookQuantity!.trim()).toString() !=
            ZarExactDecimal.parse(book).toString()) {
      throw const FormatException(
        'مقدار دفتری ارسالی با مبنای حرکت در cutoff هم‌خوان نیست.',
      );
    }
    final difference = signedDifference(
      observedQuantity: observed,
      bookQuantity: book,
    );
    if (request.claimedDifference != null &&
        request.claimedDifference!.trim().isNotEmpty &&
        ZarExactDecimal.parseSigned(
              request.claimedDifference!.trim(),
            ).toString() !=
            ZarExactDecimal.parseSigned(difference).toString()) {
      throw const FormatException(
        'اختلاف ارسالی با شمارش مشاهده‌ای هم‌خوان نیست.',
      );
    }
    final recordedAt = (request.recordedAt ?? DateTime.now()).toUtc();
    final canonicalId = observationIdFor(
      workspaceId: request.workspaceId,
      idempotencyKey: request.idempotencyKey,
    );
    if ((observationId ?? '').trim().isNotEmpty &&
        observationId!.trim() != canonicalId) {
      throw const FormatException(
        'شناسه مشاهده باید از فضای کاری و کلید تکرار مشتق شود.',
      );
    }
    final id = canonicalId;
    final sealed = ZarStocktakeObservation(
      observationId: id,
      workspaceId: request.workspaceId.trim(),
      cashboxId: request.cashboxId.trim(),
      assetIdentityKey: identity.key,
      unit: nativeUnitFor(identity),
      ownership: request.ownership,
      cutoffAt: request.cutoffAt!.toUtc(),
      bookQuantity: ZarExactDecimal.parse(book).toString(),
      observedQuantity: observed,
      difference: difference,
      reason: request.reason.trim(),
      actorId: request.actorId.trim(),
      permission: request.permission.trim().isEmpty
          ? 'owner'
          : request.permission.trim(),
      recordedAt: recordedAt,
      idempotencyKey: request.idempotencyKey.trim(),
      payloadFingerprint: '',
      lineage:
          '$lineagePrefix:${request.workspaceId.trim()}:${request.cashboxId.trim()}:${identity.key}:${request.cutoffAt!.toUtc().toIso8601String()}',
      syncStatus: 'provisional',
      effectScope: request.effectScope.name,
      captureBasis: basis.captureBasis,
      captureBasisPresent: true,
    );
    return ZarStocktakeObservation(
      observationId: sealed.observationId,
      workspaceId: sealed.workspaceId,
      cashboxId: sealed.cashboxId,
      assetIdentityKey: sealed.assetIdentityKey,
      unit: sealed.unit,
      ownership: sealed.ownership,
      cutoffAt: sealed.cutoffAt,
      bookQuantity: sealed.bookQuantity,
      observedQuantity: sealed.observedQuantity,
      difference: sealed.difference,
      reason: sealed.reason,
      actorId: sealed.actorId,
      permission: sealed.permission,
      recordedAt: sealed.recordedAt,
      idempotencyKey: sealed.idempotencyKey,
      payloadFingerprint: fingerprint(sealedFingerprintPayload(sealed)),
      lineage: sealed.lineage,
      syncStatus: sealed.syncStatus,
      effectScope: sealed.effectScope,
      captureBasis: sealed.captureBasis,
      captureBasisPresent: true,
      authoritySeal:
          sealed.syncStatus == ZarAccountingLedgerStore.syncAcknowledged
          ? authoritySealFor(
              observationId: sealed.observationId,
              payloadFingerprint: fingerprint(sealedFingerprintPayload(sealed)),
              recordedAt: sealed.recordedAt,
            )
          : '',
    );
  }

  static void assertInternallyConsistent(ZarStocktakeObservation row) {
    if (row.lineage.trim().isEmpty ||
        row.idempotencyKey.trim().isEmpty ||
        row.payloadFingerprint.trim().isEmpty ||
        row.reason.trim().isEmpty ||
        row.actorId.trim().isEmpty ||
        row.permission.trim().isEmpty ||
        row.workspaceId.trim().isEmpty ||
        row.cashboxId.trim().isEmpty ||
        row.observationId.trim().isEmpty) {
      throw const FormatException('سابقه انبارگردانی مشاهده‌ای ناقص است.');
    }
    if (row.observationId !=
        observationIdFor(
          workspaceId: row.workspaceId,
          idempotencyKey: row.idempotencyKey,
        )) {
      throw const FormatException(
        'شناسه مشاهده با فضای کاری و کلید تکرار هم‌خوان نیست.',
      );
    }
    if (row.recordedAt.toUtc().millisecondsSinceEpoch <= 0) {
      throw const FormatException('زمان ثبت مشاهده نامعتبر است.');
    }
    final identity = requireEligibleIdentity(row.assetIdentityKey);
    if (row.unit != nativeUnitFor(identity)) {
      throw const FormatException(
        'واحد انبارگردانی با هویت دارایی سازگار نیست.',
      );
    }
    if (row.ownership != ZarOwnershipKind.owned &&
        row.ownership != ZarOwnershipKind.consignment) {
      throw const FormatException('طبقه‌بندی مالکیت/امانت نامعتبر است.');
    }
    if (row.effectScope != ZarAccountingEffectScope.confirmed.name &&
        row.effectScope != ZarAccountingEffectScope.operational.name) {
      throw const FormatException('محدوده اثر مشاهده نامعتبر است.');
    }
    requireObservedQuantity(
      identity: identity,
      observedQuantity: row.observedQuantity,
      unit: row.unit,
    );
    final expected = signedDifference(
      observedQuantity: row.observedQuantity,
      bookQuantity: row.bookQuantity,
    );
    if (ZarExactDecimal.parseSigned(row.difference).toString() !=
        ZarExactDecimal.parseSigned(expected).toString()) {
      throw const FormatException(
        'اختلاف انبارگردانی با مقدار دفتری/شمارش‌شده هم‌خوان نیست.',
      );
    }
    if (row.observedQuantity.trim().startsWith('-')) {
      throw const FormatException('مقدار شمارش‌شده نمی‌تواند منفی باشد.');
    }
    if (row.lineage != expectedLineage(row)) {
      throw const FormatException(
        'نسب انبارگردانی مشاهده‌ای با هویت ثبت‌شده هم‌خوان نیست.',
      );
    }
    if (row.payloadFingerprint != fingerprint(sealedFingerprintPayload(row))) {
      throw const FormatException(
        'اثرانگشت انبارگردانی با محتوای مهرشده هم‌خوان نیست.',
      );
    }
    if (row.syncStatus == ZarAccountingLedgerStore.syncAcknowledged) {
      final expectedSeal = authoritySealFor(
        observationId: row.observationId,
        payloadFingerprint: row.payloadFingerprint,
        recordedAt: row.recordedAt,
      );
      if (row.authoritySeal.trim().isEmpty ||
          row.authoritySeal != expectedSeal) {
        throw const FormatException(
          'مهر مرجع زمان ثبت مشاهده تأییدشده با محتوای ذخیره‌شده هم‌خوان نیست.',
        );
      }
    }
  }

  static void assertBookProvenance({
    required ZarStocktakeObservation row,
    required ZarAccountingLedgerStore store,
  }) {
    assertInternallyConsistent(row);
    store.assertWorkspace(row.workspaceId);
    final identity = requireEligibleIdentity(row.assetIdentityKey);
    final expectedBook = cutoffBasis(
      store: store,
      cashboxId: row.cashboxId,
      identity: identity,
      ownership: row.ownership,
      cutoffAt: row.cutoffAt,
      scope: row.effectScope == ZarAccountingEffectScope.confirmed.name
          ? ZarAccountingEffectScope.confirmed
          : ZarAccountingEffectScope.operational,
      sealedCaptureBasis: row.captureBasisPresent ? row.captureBasis : null,
    ).book;
    if (ZarExactDecimal.parse(row.bookQuantity).toString() !=
        ZarExactDecimal.parse(expectedBook).toString()) {
      throw const FormatException(
        'مبنای دفتری مشاهده با حرکت‌های cutoff هم‌خوان نیست.',
      );
    }
  }

  static Never rejectShortageOrSurplusPosting() {
    throw const FormatException(
      'ثبت کسری/مازاد تا تصمیم C4-D7 مجاز نیست؛ شمارش فقط مشاهده‌ای است.',
    );
  }

  static Never rejectDirectBalanceOverwrite() {
    throw const FormatException(
      'ویرایش مستقیم مانده موجودی مجاز نیست؛ مانده از حرکت مشتق می‌شود.',
    );
  }

  static Never rejectProcessLossPosting() {
    throw const FormatException(
      'ثبت زیان فرایند/ذوب تا تصمیم C4-D6 مجاز نیست.',
    );
  }
}
