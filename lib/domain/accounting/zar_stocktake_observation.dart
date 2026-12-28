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
  };

  factory ZarStocktakeObservation.fromMap(Map<String, Object?> map) =>
      ZarStocktakeObservation(
        observationId: '${map['observationId'] ?? map['observation_id']}',
        workspaceId: '${map['workspaceId'] ?? map['workspace_id']}',
        cashboxId: '${map['cashboxId'] ?? map['cashbox_id']}',
        assetIdentityKey:
            '${map['assetIdentityKey'] ?? map['asset_identity_key']}',
        unit: '${map['unit'] ?? ''}',
        ownership: ZarOwnershipKind.values.byName(
          '${map['ownership'] ?? 'owned'}',
        ),
        cutoffAt: DateTime.parse(
          '${map['cutoffAt'] ?? map['cutoff_at']}',
        ).toUtc(),
        bookQuantity: '${map['bookQuantity'] ?? map['book_quantity']}',
        observedQuantity:
            '${map['observedQuantity'] ?? map['observed_quantity']}',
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
        effectScope: '${map['effectScope'] ?? map['effect_scope'] ?? 'operational'}',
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
      ZarExactMoneyAndMetal.pureGoldGrams(
        weightGrams: '1',
        fineness: fineness,
      );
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

  static String fingerprint(Map<String, Object?> payload) {
    final keys = payload.keys.toList()..sort();
    final canonical = <String, Object?>{
      for (final k in keys)
        if (payload[k] != null) k: payload[k],
    };
    return sha256.convert(utf8.encode(jsonEncode(canonical))).toString();
  }

  static Map<String, Object?> clientFingerprintPayload(
    ZarStocktakeCaptureRequest request,
  ) => {
    'workspaceId': request.workspaceId.trim(),
    'cashboxId': request.cashboxId.trim(),
    'assetIdentityKey': request.assetIdentityKey.trim(),
    'unit': request.unit.trim(),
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
  };

  static String bookQuantityAtCutoff({
    required ZarAccountingLedgerStore store,
    required String cashboxId,
    required ZarAssetIdentity identity,
    required ZarOwnershipKind ownership,
    required DateTime cutoffAt,
    required ZarAccountingEffectScope scope,
  }) {
    return store.cashboxQuantity(
      cashboxId: cashboxId,
      identity: identity,
      ownershipFilter: ownership,
      asOf: cutoffAt.toUtc(),
      scope: scope,
    );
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
    final book = bookQuantityAtCutoff(
      store: store,
      cashboxId: request.cashboxId.trim(),
      identity: identity,
      ownership: request.ownership,
      cutoffAt: request.cutoffAt!,
      scope: request.effectScope,
    );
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
      throw const FormatException('اختلاف ارسالی با شمارش مشاهده‌ای هم‌خوان نیست.');
    }
    final recordedAt = (request.recordedAt ?? DateTime.now()).toUtc();
    final id = (observationId ?? '').trim().isEmpty
        ? 'stk-${request.idempotencyKey.trim()}'
        : observationId!.trim();
    final fingerprintValue = fingerprint(clientFingerprintPayload(request));
    return ZarStocktakeObservation(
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
      payloadFingerprint: fingerprintValue,
      lineage:
          '$lineagePrefix:${request.workspaceId.trim()}:${request.cashboxId.trim()}:${identity.key}:${request.cutoffAt!.toUtc().toIso8601String()}',
      syncStatus: 'provisional',
      effectScope: request.effectScope.name,
    );
  }

  static void assertInternallyConsistent(ZarStocktakeObservation row) {
    if (row.lineage.trim().isEmpty ||
        row.idempotencyKey.trim().isEmpty ||
        row.payloadFingerprint.trim().isEmpty ||
        row.reason.trim().isEmpty) {
      throw const FormatException('سابقه انبارگردانی مشاهده‌ای ناقص است.');
    }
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
