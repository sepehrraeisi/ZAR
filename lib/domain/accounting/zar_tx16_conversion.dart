import '../zar_amount_parser.dart';
import '../zar_domain_models.dart';
import 'zar_accounting_event.dart';
import 'zar_accounting_feature_flags.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_canonical_command.dart';
import 'zar_journal.dart';
import 'zar_physical_movement.dart';
import 'zar_trade_obligation.dart';

/// E2-TX-16 bounded DEV conversion settlement helpers.
/// One ledger, one writer. Feature gate defaults fail-closed.
/// Historical persisted integrity remains checkable when the posting gate is off.
abstract final class ZarTx16Conversion {
  static const types = {
    ZarSettlementEconomicType.fxArConversionAgreement,
    ZarSettlementEconomicType.fxArConversionReceipt,
    ZarSettlementEconomicType.fxArConversionReceiptReversal,
  };

  static bool isType(ZarSettlementEconomicType type) => types.contains(type);

  static bool isArAllocationType(ZarSettlementEconomicType type) =>
      _isArAllocationType(type);

  static bool workspaceHasConversionLineage(ZarAccountingLedgerStore store) =>
      store.events.values.any((event) => isType(event.economicType));

  static bool isTypeName(String type) =>
      type == ZarSettlementEconomicType.fxArConversionAgreement.name ||
      type == ZarSettlementEconomicType.fxArConversionReceipt.name ||
      type == ZarSettlementEconomicType.fxArConversionReceiptReversal.name;

  static void assertEnabled({required String actionFa}) {
    if (ZarAccountingFeatureFlags.fxArConversionSettlementEnabled) return;
    throw FormatException(
      'تسویه تبدیل ارز در برابر طلب تومانی ($actionFa) تا پذیرش بستهٔ DEV بعدی مجاز نیست.',
    );
  }

  static bool isNativeFxKey(String key) {
    try {
      requireCanonicalFxKey(key);
      return true;
    } on FormatException {
      return false;
    }
  }

  /// E2-D canonical FX identity. Aliases such as `currency:usd` or `currency: USD`
  /// are rejected; stored non-canonical keys fail closed without repair.
  static String requireCanonicalFxKey(String rawKey) {
    if (rawKey != rawKey.trim() || rawKey.isEmpty) {
      throw const FormatException(
        'هویت دارایی برای دریافت تبدیل باید ارز واجد شرایط باشد.',
      );
    }
    if (!rawKey.startsWith('currency:')) {
      throw const FormatException(
        'هویت دارایی برای دریافت تبدیل باید ارز واجد شرایط باشد.',
      );
    }
    final code = rawKey.substring('currency:'.length);
    if (code.isEmpty ||
        code != code.trim() ||
        code != code.toUpperCase() ||
        code.contains(' ') ||
        code == 'TOMAN' ||
        code == 'IRR' ||
        !ZarAmountParser.defaultCurrencyScales.containsKey(code) ||
        rawKey != 'currency:$code') {
      throw const FormatException(
        'هویت دارایی برای دریافت تبدیل باید ارز واجد شرایط باشد.',
      );
    }
    return rawKey;
  }

  static ZarAssetIdentity requireEligibleFx(String rawKey) {
    return ZarAssetIdentity.parse(requireCanonicalFxKey(rawKey));
  }

  static bool looksLikeConversionPayload(Map<String, Object?> payload) {
    return payload.containsKey('agreedRateToman') ||
        payload.containsKey('equivalentToman') ||
        payload.containsKey('agreementEventId') ||
        payload.containsKey('agreedRateAt');
  }

  static bool looksLikeConversionJournal(String documentNumber) {
    final doc = documentNumber.trim();
    return doc.startsWith('TX16-RCV-') ||
        doc.startsWith('TX16-REV-') ||
        doc.startsWith('TX16RCV-') ||
        doc.startsWith('TX16REV-');
  }

  /// Trusted E2-D minor-unit scale. Unsupported codes and over-scale quantity fail closed.
  static String requireCanonicalFxQuantity({
    required String assetIdentityKey,
    required String quantity,
    Object? unit,
  }) {
    final asset = requireEligibleFx(assetIdentityKey);
    final unitText = '${unit ?? ''}'.trim().toLowerCase();
    if (unitText.isNotEmpty &&
        unitText != 'unit' &&
        unitText != 'currency' &&
        unitText != asset.key.substring('currency:'.length).toLowerCase()) {
      throw const FormatException('واحد مقدار ارز با هویت دارایی سازگار نیست.');
    }
    final code = asset.key.substring('currency:'.length);
    ZarAmountParser.currency(quantity, code: code);
    final qty = ZarExactDecimal.parse(quantity);
    if (qty.unscaled <= BigInt.zero) {
      throw const FormatException('مقدار دریافت ارز باید مثبت باشد.');
    }
    return quantity.trim();
  }

  /// Exact integer Toman = quantity × agreed rate. Fractional Toman fail-closed.
  static BigInt exactEquivalentToman({
    required String quantity,
    required String agreedRateToman,
  }) {
    final qty = ZarExactDecimal.parse(quantity);
    if (qty.unscaled <= BigInt.zero) {
      throw const FormatException('مقدار دریافت ارز باید مثبت باشد.');
    }
    final rate = ZarExactDecimal.parse(agreedRateToman);
    if (rate.unscaled <= BigInt.zero) {
      throw const FormatException('نرخ توافقی باید مثبت باشد.');
    }
    final product = qty.multiply(rate);
    if (product.scale != 0) {
      throw const FormatException(
        'معادل تومانی کسری است؛ تبدیل بدون سیاست گرد کردن رد شد.',
      );
    }
    if (product.unscaled <= BigInt.zero) {
      throw const FormatException('معادل تومانی باید مثبت باشد.');
    }
    return product.unscaled;
  }

  static DateTime requireRateTime(Object? raw) {
    final text = '${raw ?? ''}'.trim();
    if (text.isEmpty) {
      throw const FormatException('زمان توافق نرخ الزامی است.');
    }
    try {
      return DateTime.parse(text).toUtc();
    } on FormatException {
      throw const FormatException('زمان توافق نرخ نامعتبر است.');
    }
  }

  static void rejectAutoRate(Map<String, Object?> payload) {
    final source = '${payload['rateSource'] ?? payload['agreedRateSource'] ?? ''}'
        .trim()
        .toLowerCase();
    if (payload['useMarketRate'] == true ||
        source == 'market' ||
        source == 'wac' ||
        source == 'lasttrade' ||
        source == 'last_trade' ||
        source == 'default') {
      throw const FormatException(
        'نرخ بازار، میانگین بهای موزون یا نرخ آخرین معامله جایگزین نرخ توافقی نمی‌شود.',
      );
    }
    final rate = '${payload['agreedRateToman'] ?? ''}'.trim();
    if (rate.isEmpty) {
      throw const FormatException('نرخ توافقی صریح الزامی است.');
    }
  }

  static BigInt requireMatchingEquivalent({
    required String quantity,
    required String agreedRateToman,
    Object? claimedEquivalent,
  }) {
    final computed = exactEquivalentToman(
      quantity: quantity,
      agreedRateToman: agreedRateToman,
    );
    final claimed = '${claimedEquivalent ?? ''}'.trim();
    if (claimed.isNotEmpty && BigInt.parse(claimed) != computed) {
      throw const FormatException('معادل توافقی جعل‌شده رد شد.');
    }
    return computed;
  }

  static BigInt optionalTomanCash(Object? raw) {
    final text = '${raw ?? ''}'.trim();
    if (text.isEmpty || text == '0') return BigInt.zero;
    if (text.contains('.') || text.contains('٫')) {
      throw const FormatException('جزء نقد تومانی کسری رد شد.');
    }
    final amount = BigInt.parse(text);
    if (amount < BigInt.zero) {
      throw const FormatException('جزء نقد تومانی نمی‌تواند منفی باشد.');
    }
    return amount;
  }

  static void requireAffirmativeReceiptConfirmation(Map<String, Object?> payload) {
    if (payload['confirmed'] != true) {
      throw const FormatException(
        'دریافت تأییدنشده اثر مالی ندارد؛ توافق جداگانه ثبت شود.',
      );
    }
    final state = '${payload['receiptState'] ?? ''}'.trim().toLowerCase();
    if (state.isEmpty) return;
    if (state == 'pending' ||
        state == 'unconfirmed' ||
        state == 'false' ||
        state == 'draft') {
      throw const FormatException(
        'وضعیت دریافت متناقض یا تأییدنشده اثر مالی ندارد.',
      );
    }
    if (state != 'confirmed' && state != 'received') {
      throw const FormatException('تأیید دریافت نامعتبر است.');
    }
  }

  static void requireRateNotAfter(DateTime rateAt, DateTime eventAt) {
    if (rateAt.toUtc().isAfter(eventAt.toUtc())) {
      throw const FormatException(
        'نرخ توافقی آینده نسبت به زمان رویداد مجاز نیست.',
      );
    }
  }

  static ZarTradeObligation requireTomanAr({
    required ZarAccountingLedgerStore store,
    required String workspaceId,
    required String personId,
    required String obligationId,
    required DateTime effectiveAt,
  }) {
    final found = store.obligations[obligationId];
    if (found == null) {
      throw const FormatException('تعهد هدف یافت نشد.');
    }
    if (found.workspaceId != workspaceId) {
      throw const FormatException('تعهد متعلق به فضای کاری دیگری است.');
    }
    if (found.personId != personId) {
      throw const FormatException('تعهد متعلق به شخص دیگری است.');
    }
    if (found.direction != ZarObligationDirection.receive) {
      throw const FormatException('فقط تعهد دریافتنی قابل وصول است.');
    }
    if (found.assetIdentity.key != 'currency:TOMAN') {
      throw const FormatException(
        'هویت دارایی تعهد با وصول تومان سازگار نیست.',
      );
    }
    if (!found.isRecognizedReceivable) {
      throw const FormatException(
        'وصول فقط روی حساب دریافتنی شناسایی‌شده مجاز است.',
      );
    }
    if (!found.isOpen) {
      throw const FormatException('تعهد بسته‌شده قابل وصول نیست.');
    }
    if (effectiveAt.toUtc().isBefore(found.openedAt.toUtc())) {
      throw const FormatException('تاریخ وصول قبل از ایجاد تعهد است.');
    }
    assertCurrentObligationState(store: store, obligationId: obligationId);
    return found;
  }

  static Map<String, Object?> sealedFields(Map<String, Object?> payload) => {
    'personId': '${payload['personId'] ?? ''}'.trim(),
    'obligationId': '${payload['obligationId'] ?? ''}'.trim(),
    'cashboxId': '${payload['cashboxId'] ?? ''}'.trim(),
    'assetIdentityKey': requireCanonicalFxKey(
      '${payload['assetIdentityKey'] ?? ''}',
    ),
    'quantity': '${payload['quantity'] ?? ''}'.trim(),
    'agreedRateToman': '${payload['agreedRateToman'] ?? ''}'.trim(),
    'agreedRateAt': '${payload['agreedRateAt'] ?? ''}'.trim(),
    'equivalentToman': '${payload['equivalentToman'] ?? ''}'.trim(),
    'tomanCashAmount': '${payload['tomanCashAmount'] ?? '0'}'.trim(),
  };

  static void assertSealedAgreementMatch({
    required Map<String, Object?> agreementPayload,
    required Map<String, Object?> receiptPayload,
  }) {
    final left = sealedFields(agreementPayload);
    final right = sealedFields(receiptPayload);
    for (final key in left.keys) {
      if (key == 'equivalentToman' &&
          ('${left[key] ?? ''}'.isEmpty || '${right[key] ?? ''}'.isEmpty)) {
        continue;
      }
      if (left[key] != right[key]) {
        throw const FormatException(
          'توافق مهرشده پسینی تغییر کرده یا lineage جعل شده است.',
        );
      }
    }
  }

  static void requirePersistedIntegrity(
    ZarAccountingLedgerStore store,
    ZarAccountingEvent event,
  ) {
    final payload = store.eventCommandPayloads[event.eventId] ?? const {};
    if (!isType(event.economicType)) {
      final conversionJournal = store.journals.values.any(
        (journal) =>
            journal.eventId == event.eventId &&
            looksLikeConversionJournal(journal.documentNumber),
      );
      if (looksLikeConversionPayload(payload) || conversionJournal) {
        throw const FormatException(
          'طبقه‌بندی ذخیره‌شده تبدیل ارز با محتوای رویداد هم‌خوان نیست.',
        );
      }
      return;
    }
    if (store.eventCommandPayloads[event.eventId] == null) {
      throw const FormatException(
        'محتوای ذخیره‌شده تبدیل ارز برای بازپخش موجود نیست.',
      );
    }
    assertPersistedEvent(
      store: store,
      event: event,
      payload: payload,
    );
  }

  static void assertSnapshotIntegrity(ZarAccountingLedgerStore store) {
    for (final event in store.events.values) {
      requirePersistedIntegrity(store, event);
    }
    final obligationIds = <String>{};
    for (final event in store.events.values) {
      if (!isType(event.economicType)) continue;
      final payload = store.eventCommandPayloads[event.eventId] ?? const {};
      final obligationId = '${payload['obligationId'] ?? ''}'.trim();
      if (obligationId.isNotEmpty) obligationIds.add(obligationId);
      if (event.economicType ==
          ZarSettlementEconomicType.fxArConversionReceiptReversal) {
        final originalId =
            store.eventOriginalEventIds[event.eventId] ??
            '${payload['originalEventId'] ?? ''}';
        final originalPayload = store.eventCommandPayloads[originalId];
        final originalObligation =
            '${originalPayload?['obligationId'] ?? ''}'.trim();
        if (originalObligation.isNotEmpty) {
          obligationIds.add(originalObligation);
        }
      }
    }
    for (final obligationId in obligationIds) {
      assertCurrentObligationState(store: store, obligationId: obligationId);
    }
  }

  static void assertCurrentObligationState({
    required ZarAccountingLedgerStore store,
    required String obligationId,
  }) {
    final obligation = store.obligations[obligationId];
    if (obligation == null) {
      throw const FormatException('تعهد هدف یافت نشد.');
    }
    final reconstructed = reconstructCurrentRemaining(
      store: store,
      obligationId: obligationId,
    );
    if (BigInt.parse(obligation.remainingQuantity) != reconstructed) {
      throw const FormatException(
        'مانده جاری طلب با تاریخچه معتبر هم‌خوان نیست.',
      );
    }
    // PocketBase historically persists remainingQuantity without closedAt.
    // Remaining proven from complete obligation history is the closed-status
    // authority. A persisted closedAt that disagrees with that remaining fails.
    if (obligation.closedAt != null && reconstructed != BigInt.zero) {
      throw const FormatException(
        'وضعیت بسته‌شدن طلب با تاریخچه معتبر هم‌خوان نیست.',
      );
    }
  }

  static bool obligationTouchedByConversion({
    required ZarAccountingLedgerStore store,
    required String obligationId,
  }) {
    for (final event in store.events.values) {
      if (!isType(event.economicType)) continue;
      final payload = store.eventCommandPayloads[event.eventId] ?? const {};
      if ('${payload['obligationId'] ?? ''}'.trim() == obligationId) {
        return true;
      }
      if (event.economicType ==
          ZarSettlementEconomicType.fxArConversionReceiptReversal) {
        final originalId =
            store.eventOriginalEventIds[event.eventId] ??
            '${payload['originalEventId'] ?? ''}';
        final originalPayload = store.eventCommandPayloads[originalId];
        if ('${originalPayload?['obligationId'] ?? ''}'.trim() == obligationId) {
          return true;
        }
      }
    }
    return false;
  }

  static List<ZarObligationFulfilment> _orderedFulfilments({
    required ZarAccountingLedgerStore store,
    required String obligationId,
    required String openedQuantity,
  }) {
    final linked = store.obligationFulfilments
        .where((f) => f.obligationId == obligationId)
        .toList();
    final seen = <String>{};
    for (final fulfilment in linked) {
      if (fulfilment.eventId.trim().isEmpty || !seen.add(fulfilment.eventId)) {
        throw const FormatException('تحقق طلب برای هر رویداد باید یکتا باشد.');
      }
    }
    final chainComplete =
        linked.isNotEmpty &&
        linked.every(
          (f) =>
              (f.before ?? '').trim().isNotEmpty &&
              (f.after ?? '').trim().isNotEmpty,
        );
    if (chainComplete) {
      final unused = [...linked];
      final ordered = <ZarObligationFulfilment>[];
      var current = BigInt.parse(openedQuantity);
      while (unused.isNotEmpty) {
        final matches = unused
            .where((f) => BigInt.parse(f.before!.trim()) == current)
            .toList();
        if (matches.isEmpty) {
          throw const FormatException(
            'ترتیب علّی رویدادهای هم‌زمان قابل اثبات نیست.',
          );
        }
        late final ZarObligationFulfilment chosen;
        if (matches.length == 1) {
          chosen = matches.single;
        } else {
          matches.sort((left, right) {
            final leftEvent = store.events[left.eventId];
            final rightEvent = store.events[right.eventId];
            if (leftEvent == null || rightEvent == null) {
              throw const FormatException(
                'رویداد تحقق طلب برای بازسازی مانده یافت نشد.',
              );
            }
            return leftEvent.createdAt.toUtc().compareTo(
              rightEvent.createdAt.toUtc(),
            );
          });
          if (store.events[matches[0].eventId]!.createdAt.toUtc() ==
              store.events[matches[1].eventId]!.createdAt.toUtc()) {
            throw const FormatException(
              'ترتیب علّی رویدادهای هم‌زمان قابل اثبات نیست.',
            );
          }
          chosen = matches.first;
        }
        unused.remove(chosen);
        final event = store.events[chosen.eventId];
        if (event == null) {
          throw const FormatException(
            'رویداد تحقق طلب برای بازسازی مانده یافت نشد.',
          );
        }
        final qty = BigInt.parse(chosen.quantity);
        final after = BigInt.parse(chosen.after!.trim());
        final expected = _fulfilmentRestores(
              event: event,
              fulfilment: chosen,
            )
            ? current + qty
            : current - qty;
        if (after != expected) {
          throw const FormatException(
            'قبل/بعد تحقق طلب با مقدار وصول هم‌خوان نیست.',
          );
        }
        current = after;
        ordered.add(chosen);
      }
      return ordered;
    }
    final ordered = [...linked];
    ordered.sort((left, right) {
      final leftEvent = store.events[left.eventId];
      final rightEvent = store.events[right.eventId];
      if (leftEvent == null || rightEvent == null) {
        throw const FormatException(
          'رویداد تحقق طلب برای بازسازی مانده یافت نشد.',
        );
      }
      return leftEvent.createdAt.toUtc().compareTo(rightEvent.createdAt.toUtc());
    });
    for (var i = 1; i < ordered.length; i++) {
      final prior = store.events[ordered[i - 1].eventId]!;
      final next = store.events[ordered[i].eventId]!;
      if (prior.createdAt.toUtc() == next.createdAt.toUtc()) {
        throw const FormatException(
          'ترتیب علّی رویدادهای هم‌زمان قابل اثبات نیست.',
        );
      }
    }
    return ordered;
  }

  static void _assertLinkedFulfilmentLineage({
    required ZarAccountingLedgerStore store,
    required ZarTradeObligation obligation,
    required ZarObligationFulfilment fulfilment,
  }) {
    final event = store.events[fulfilment.eventId];
    if (event == null) {
      throw const FormatException(
        'رویداد تحقق طلب برای بازسازی مانده یافت نشد.',
      );
    }
    if (fulfilment.workspaceId != event.workspaceId ||
        fulfilment.obligationId != obligation.obligationId) {
      throw const FormatException('تحقق طلب با طلب هدف هم‌خوان نیست.');
    }
    if (fulfilment.at.toUtc() != event.effectiveAt.toUtc()) {
      throw const FormatException('زمان تحقق طلب با زمان رویداد هم‌خوان نیست.');
    }
    final qty = BigInt.parse(fulfilment.quantity);
    final payload = store.eventCommandPayloads[event.eventId] ?? const {};
    if (event.economicType == ZarSettlementEconomicType.fxArConversionReceipt) {
      final equivalent = requireMatchingEquivalent(
        quantity: '${payload['quantity'] ?? ''}',
        agreedRateToman: '${payload['agreedRateToman'] ?? ''}',
        claimedEquivalent: payload['equivalentToman'],
      );
      final cash = optionalTomanCash(payload['tomanCashAmount']);
      if (qty != equivalent + cash) {
        throw const FormatException(
          'تحقق طلب با معادل توافقی دریافت هم‌خوان نیست.',
        );
      }
      if ('${payload['obligationId'] ?? ''}'.trim() != obligation.obligationId ||
          '${payload['personId'] ?? ''}'.trim() != obligation.personId) {
        throw const FormatException(
          'تحقق طلب دریافت تبدیل با شخص یا طلب هدف هم‌خوان نیست.',
        );
      }
      return;
    }
    if (event.economicType ==
        ZarSettlementEconomicType.fxArConversionReceiptReversal) {
      final originalId =
          store.eventOriginalEventIds[event.eventId] ??
          '${payload['originalEventId'] ?? ''}';
      final originalPayload = store.eventCommandPayloads[originalId];
      if (originalPayload == null) {
        throw const FormatException('محتوای رویداد اصلی تبدیل موجود نیست.');
      }
      final equivalent =
          BigInt.parse('${originalPayload['equivalentToman'] ?? 0}') +
          optionalTomanCash(originalPayload['tomanCashAmount']);
      if (qty != equivalent) {
        throw const FormatException(
          'تحقق بازگشایی طلب برگشت با اصل هم‌خوان نیست.',
        );
      }
      if ('${originalPayload['obligationId'] ?? ''}'.trim() !=
          obligation.obligationId) {
        throw const FormatException(
          'تحقق بازگشایی طلب برگشت با طلب هدف هم‌خوان نیست.',
        );
      }
      return;
    }
    if (event.economicType == ZarSettlementEconomicType.posCapture ||
        event.economicType == ZarSettlementEconomicType.posCancel) {
      _assertPosFulfilmentLineage(
        store: store,
        obligation: obligation,
        fulfilment: fulfilment,
        event: event,
        payload: payload,
        qty: qty,
      );
      return;
    }
    if (event.economicType == ZarSettlementEconomicType.checkReceive ||
        event.economicType == ZarSettlementEconomicType.checkCancel ||
        event.economicType == ZarSettlementEconomicType.checkReturn) {
      _assertCheckFulfilmentLineage(
        store: store,
        obligation: obligation,
        fulfilment: fulfilment,
        event: event,
        payload: payload,
        qty: qty,
      );
      return;
    }
    if (event.economicType != ZarSettlementEconomicType.collection) {
      throw const FormatException(
        'نوع تحقق طلب روی مانده تبدیل قابل اثبات نیست.',
      );
    }
    if (payload.isEmpty) {
      throw const FormatException(
        'محتوای ذخیره‌شده وصول عادی برای بازپخش موجود نیست.',
      );
    }
    final amount = BigInt.parse('${payload['amountToman'] ?? 0}');
    if (qty != amount) {
      throw const FormatException(
        'تحقق طلب وصول عادی با مبلغ رویداد هم‌خوان نیست.',
      );
    }
    if ('${payload['personId'] ?? ''}'.trim() != obligation.personId) {
      throw const FormatException('وصول عادی متعلق به شخص دیگری است.');
    }
    final payloadObligation = '${payload['obligationId'] ?? ''}'.trim();
    final resolvedObligation = payloadObligation.isNotEmpty
        ? payloadObligation
        : _implicitCollectionTargetObligationId(store: store, event: event);
    if (resolvedObligation != obligation.obligationId) {
      throw const FormatException('وصول عادی متعلق به طلب دیگری است.');
    }
    final cashboxId = '${payload['cashboxId'] ?? ''}'.trim();
    if (cashboxId.isEmpty) {
      throw const FormatException('صندوق وصول عادی موجود نیست.');
    }
    final journals = store.journals.values
        .where((j) => j.eventId == event.eventId)
        .toList();
    if (journals.length != 1) {
      throw const FormatException('سند وصول عادی موجود نیست.');
    }
    final journal = journals.single;
    if (journal.effectiveAt.toUtc() != event.effectiveAt.toUtc()) {
      throw const FormatException('تاریخ سند وصول عادی با رویداد هم‌خوان نیست.');
    }
    final cashAccount = store.requireRole(
      ZarAccountSystemRole.cashbox(cashboxId),
    );
    final arAccount = store.requireRole(ZarAccountSystemRole.arControl);
    var cashDebit = BigInt.zero;
    var arCredit = BigInt.zero;
    var other = false;
    if (journal.lines.length != 2) {
      throw const FormatException('تعداد سطرهای سند وصول عادی هم‌خوان نیست.');
    }
    for (final line in journal.lines) {
      if (line.accountId == cashAccount.accountId) {
        if (line.creditToman != BigInt.zero ||
            (line.cashboxId ?? '') != cashboxId) {
          other = true;
        }
        cashDebit += line.debitToman;
      } else if (line.accountId == arAccount.accountId) {
        if (line.debitToman != BigInt.zero) other = true;
        arCredit += line.creditToman;
      } else {
        other = true;
      }
      if ((line.personId ?? '').trim() != obligation.personId) other = true;
    }
    if (other || cashDebit != amount || arCredit != amount) {
      throw const FormatException('سند وصول عادی با مبلغ رویداد هم‌خوان نیست.');
    }
    final moves = store.movements.values
        .where((m) => m.eventId == event.eventId)
        .toList();
    if (moves.length != 1 ||
        moves.single.assetIdentity.key != 'currency:TOMAN' ||
        moves.single.quantityDelta != amount.toString() ||
        moves.single.cashboxId != cashboxId ||
        moves.single.ownership != ZarOwnershipKind.owned ||
        moves.single.effectiveAt.toUtc() != event.effectiveAt.toUtc()) {
      throw const FormatException('گردش نقد وصول عادی با مبلغ رویداد هم‌خوان نیست.');
    }
  }

  static bool _isRestoreType(ZarSettlementEconomicType type) =>
      type == ZarSettlementEconomicType.fxArConversionReceiptReversal ||
      type == ZarSettlementEconomicType.posCancel ||
      type == ZarSettlementEconomicType.checkCancel ||
      type == ZarSettlementEconomicType.checkReturn;

  static bool _isArAllocationType(ZarSettlementEconomicType type) =>
      type == ZarSettlementEconomicType.collection ||
      type == ZarSettlementEconomicType.fxArConversionReceipt ||
      type == ZarSettlementEconomicType.posCapture ||
      type == ZarSettlementEconomicType.checkReceive ||
      _isRestoreType(type);

  static bool _fulfilmentRestores({
    required ZarAccountingEvent event,
    required ZarObligationFulfilment fulfilment,
  }) {
    if (!_isArAllocationType(event.economicType)) {
      throw const FormatException(
        'نوع تحقق طلب روی مانده تبدیل قابل اثبات نیست.',
      );
    }
    final restores = _isRestoreType(event.economicType);
    final beforeText = (fulfilment.before ?? '').trim();
    final afterText = (fulfilment.after ?? '').trim();
    if (beforeText.isNotEmpty && afterText.isNotEmpty) {
      final before = BigInt.parse(beforeText);
      final after = BigInt.parse(afterText);
      if (after == before) {
        throw const FormatException(
          'قبل/بعد تحقق طلب با مقدار وصول هم‌خوان نیست.',
        );
      }
      if ((after > before) != restores) {
        throw const FormatException(
          'جهت تحقق طلب با رویداد اصلی هم‌خوان نیست.',
        );
      }
    }
    return restores;
  }

  /// Reconstruct remaining from fulfilment history only. Completeness is not
  /// re-entered here, so implicit collection targeting cannot recurse.
  static BigInt _reconstructRemainingBeforeUnchecked({
    required ZarAccountingLedgerStore store,
    required String obligationId,
    required ZarAccountingEvent event,
  }) {
    final obligation = store.obligations[obligationId];
    if (obligation == null) {
      throw const FormatException('تعهد هدف یافت نشد.');
    }
    return _applyObligationHistory(
      store: store,
      obligation: obligation,
      obligationId: obligationId,
      before: event,
      proveLineage: false,
    );
  }

  /// Prove the unique eligible Toman AR at this collection's causal point.
  /// Current remaining and person/amount matching alone are not authority.
  static String _implicitCollectionTargetObligationId({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
  }) {
    final payload = store.eventCommandPayloads[event.eventId] ?? const {};
    final personId = '${payload['personId'] ?? ''}'.trim();
    final amountText = '${payload['amountToman'] ?? ''}'.trim();
    if (personId.isEmpty || amountText.isEmpty) {
      throw const FormatException('تبار وصول عادی ضمنی ناقص است.');
    }
    final amount = BigInt.parse(amountText);
    if (amount <= BigInt.zero) {
      throw const FormatException('تبار وصول عادی ضمنی ناقص است.');
    }
    final eligible = <String>[];
    BigInt? uniqueRemaining;
    for (final obligation in store.obligations.values) {
      if (obligation.workspaceId != event.workspaceId) continue;
      if (obligation.personId != personId) continue;
      if (obligation.direction != ZarObligationDirection.receive) continue;
      if (obligation.assetIdentity.key != 'currency:TOMAN') continue;
      if (!obligation.isRecognizedReceivable) continue;
      if (event.effectiveAt.toUtc().isBefore(obligation.openedAt.toUtc())) {
        continue;
      }
      final openingEvent = store.events[obligation.eventId];
      if (openingEvent == null) {
        throw const FormatException('تبار وصول عادی ضمنی ناقص است.');
      }
      final openingCreated = openingEvent.createdAt.toUtc();
      final collectionCreated = event.createdAt.toUtc();
      if (openingCreated == collectionCreated) {
        throw const FormatException(
          'ترتیب علّی رویدادهای هم‌زمان قابل اثبات نیست.',
        );
      }
      if (openingCreated.isAfter(collectionCreated)) {
        continue;
      }
      final remaining = _reconstructRemainingBeforeUnchecked(
        store: store,
        obligationId: obligation.obligationId,
        event: event,
      );
      if (remaining <= BigInt.zero) continue;
      eligible.add(obligation.obligationId);
      uniqueRemaining = remaining;
    }
    if (eligible.isEmpty) {
      throw const FormatException('تبار هدف وصول عادی ضمنی یافت نشد.');
    }
    if (eligible.length != 1) {
      throw const FormatException('تبار هدف وصول عادی ضمنی مبهم است.');
    }
    if (amount > uniqueRemaining!) {
      throw const FormatException('تبار هدف وصول عادی ضمنی یافت نشد.');
    }
    return eligible.single;
  }

  static String _eventTargetObligationId({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
  }) {
    final payload = store.eventCommandPayloads[event.eventId] ?? const {};
    if (event.economicType == ZarSettlementEconomicType.collection) {
      final explicit = '${payload['obligationId'] ?? ''}'.trim();
      if (explicit.isNotEmpty) return explicit;
      return _implicitCollectionTargetObligationId(store: store, event: event);
    }
    if (event.economicType == ZarSettlementEconomicType.fxArConversionReceipt ||
        event.economicType == ZarSettlementEconomicType.posCapture ||
        event.economicType == ZarSettlementEconomicType.checkReceive) {
      return '${payload['obligationId'] ?? ''}'.trim();
    }
    if (_isRestoreType(event.economicType)) {
      final originalId =
          store.eventOriginalEventIds[event.eventId] ??
          '${payload['originalEventId'] ?? ''}';
      final originalPayload = store.eventCommandPayloads[originalId];
      if (originalPayload == null) {
        throw const FormatException('رویداد اصلی تخصیص طلب یافت نشد.');
      }
      return '${originalPayload['obligationId'] ?? ''}'.trim();
    }
    return '';
  }

  static void _assertCompleteAllocationLineage({
    required ZarAccountingLedgerStore store,
    required ZarTradeObligation obligation,
  }) {
    final byEvent = <String, int>{};
    for (final fulfilment in store.obligationFulfilments) {
      if (fulfilment.obligationId != obligation.obligationId) continue;
      byEvent[fulfilment.eventId] = (byEvent[fulfilment.eventId] ?? 0) + 1;
    }
    for (final event in store.events.values) {
      if (!_isArAllocationType(event.economicType)) continue;
      final target = _eventTargetObligationId(store: store, event: event);
      if (target != obligation.obligationId) continue;
      if (byEvent[event.eventId] != 1) {
        throw const FormatException(
          'تحقق طلب برای رویداد تخصیص معتبر موجود نیست.',
        );
      }
    }
  }

  static void _assertExactRoleJournal({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required List<
      ({String accountId, BigInt debit, BigInt credit, String personId})
    >
    expected,
    required String message,
  }) {
    final journals = store.journals.values
        .where((j) => j.eventId == event.eventId)
        .toList();
    if (journals.isEmpty) {
      throw FormatException(message);
    }
    var matched = false;
    for (final journal in journals) {
      if (journal.effectiveAt.toUtc() != event.effectiveAt.toUtc()) continue;
      if (journal.lines.length != expected.length) continue;
      final unused = [...journal.lines];
      var ok = true;
      for (final want in expected) {
        final index = unused.indexWhere(
          (line) =>
              line.accountId == want.accountId &&
              line.debitToman == want.debit &&
              line.creditToman == want.credit &&
              (line.personId ?? '').trim() == want.personId,
        );
        if (index < 0) {
          ok = false;
          break;
        }
        unused.removeAt(index);
      }
      if (ok && unused.isEmpty) {
        matched = true;
        break;
      }
    }
    if (!matched) {
      throw FormatException(message);
    }
  }

  static void _assertPosFulfilmentLineage({
    required ZarAccountingLedgerStore store,
    required ZarTradeObligation obligation,
    required ZarObligationFulfilment fulfilment,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
    required BigInt qty,
  }) {
    final captureId = '${payload['captureId'] ?? ''}'.trim();
    if (captureId.isEmpty ||
        fulfilment.workspaceId != event.workspaceId ||
        fulfilment.obligationId != obligation.obligationId) {
      throw const FormatException('هویت دریافت کارتخوان موجود نیست.');
    }
    var originEvent = event;
    var originPayload = payload;
    if (event.economicType == ZarSettlementEconomicType.posCancel) {
      final originalId =
          store.eventOriginalEventIds[event.eventId] ??
          '${payload['originalEventId'] ?? ''}';
      originEvent = store.events[originalId] ?? event;
      originPayload = store.eventCommandPayloads[originalId] ?? const {};
      if (originEvent.economicType != ZarSettlementEconomicType.posCapture) {
        throw const FormatException('رویداد اصلی کارتخوان یافت نشد.');
      }
      if ('${originPayload['captureId'] ?? ''}'.trim() != captureId) {
        throw const FormatException('لغو کارتخوان با دریافت اصلی هم‌خوان نیست.');
      }
    }
    final gross = BigInt.parse(
      '${originPayload['grossToman'] ?? originPayload['amountToman'] ?? 0}',
    );
    if (qty != gross) {
      throw const FormatException(
        'تحقق طلب کارتخوان با مبلغ رویداد هم‌خوان نیست.',
      );
    }
    if ('${originPayload['obligationId'] ?? ''}'.trim() !=
            obligation.obligationId ||
        '${originPayload['personId'] ?? ''}'.trim() != obligation.personId) {
      throw const FormatException(
        'تحقق طلب کارتخوان با شخص یا طلب هدف هم‌خوان نیست.',
      );
    }
    final clearing = store.requireRole(ZarAccountSystemRole.posClearing);
    final ar = store.requireRole(ZarAccountSystemRole.arControl);
    final restore = event.economicType == ZarSettlementEconomicType.posCancel;
    _assertExactRoleJournal(
      store: store,
      event: event,
      expected: restore
          ? [
              (
                accountId: ar.accountId,
                debit: gross,
                credit: BigInt.zero,
                personId: obligation.personId,
              ),
              (
                accountId: clearing.accountId,
                debit: BigInt.zero,
                credit: gross,
                personId: obligation.personId,
              ),
            ]
          : [
              (
                accountId: clearing.accountId,
                debit: gross,
                credit: BigInt.zero,
                personId: obligation.personId,
              ),
              (
                accountId: ar.accountId,
                debit: BigInt.zero,
                credit: gross,
                personId: obligation.personId,
              ),
            ],
      message: 'سند کارتخوان با تخصیص طلب هم‌خوان نیست.',
    );
    final journals = store.journals.values
        .where((j) => j.eventId == event.eventId)
        .toList();
    if (journals.length != 1) {
      throw const FormatException('سند کارتخوان با تخصیص طلب هم‌خوان نیست.');
    }
    if (store.movements.values.any((m) => m.eventId == event.eventId)) {
      throw const FormatException('گردش نقد اضافه برای کارتخوان مجاز نیست.');
    }
  }

  static void _assertCheckFulfilmentLineage({
    required ZarAccountingLedgerStore store,
    required ZarTradeObligation obligation,
    required ZarObligationFulfilment fulfilment,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
    required BigInt qty,
  }) {
    if (fulfilment.workspaceId != event.workspaceId ||
        fulfilment.obligationId != obligation.obligationId) {
      throw const FormatException('تحقق طلب چک با طلب هدف هم‌خوان نیست.');
    }
    var originPayload = payload;
    if (event.economicType != ZarSettlementEconomicType.checkReceive) {
      final originalId =
          store.eventOriginalEventIds[event.eventId] ??
          '${payload['originalEventId'] ?? ''}';
      final original = store.events[originalId];
      originPayload = store.eventCommandPayloads[originalId] ?? const {};
      if (original == null ||
          original.economicType != ZarSettlementEconomicType.checkReceive) {
        throw const FormatException('رویداد اصلی چک یافت نشد.');
      }
      final payloadCheck = '${payload['checkId'] ?? ''}'.trim();
      if (payloadCheck.isNotEmpty &&
          payloadCheck != '${originPayload['checkId'] ?? ''}'.trim()) {
        throw const FormatException('لغو یا برگشت چک با اصل هم‌خوان نیست.');
      }
    }
    final amount = BigInt.parse('${originPayload['amountToman'] ?? 0}');
    if (qty != amount) {
      throw const FormatException('تحقق طلب چک با مبلغ رویداد هم‌خوان نیست.');
    }
    if ('${originPayload['obligationId'] ?? ''}'.trim() !=
            obligation.obligationId ||
        '${originPayload['personId'] ?? ''}'.trim() != obligation.personId) {
      throw const FormatException(
        'تحقق طلب چک با شخص یا طلب هدف هم‌خوان نیست.',
      );
    }
    final notes = store.requireRole(ZarAccountSystemRole.notesReceivable);
    final ar = store.requireRole(ZarAccountSystemRole.arControl);
    final restore =
        event.economicType != ZarSettlementEconomicType.checkReceive;
    _assertExactRoleJournal(
      store: store,
      event: event,
      expected: restore
          ? [
              (
                accountId: ar.accountId,
                debit: amount,
                credit: BigInt.zero,
                personId: obligation.personId,
              ),
              (
                accountId: notes.accountId,
                debit: BigInt.zero,
                credit: amount,
                personId: obligation.personId,
              ),
            ]
          : [
              (
                accountId: notes.accountId,
                debit: amount,
                credit: BigInt.zero,
                personId: obligation.personId,
              ),
              (
                accountId: ar.accountId,
                debit: BigInt.zero,
                credit: amount,
                personId: obligation.personId,
              ),
            ],
      message: 'سند چک با تخصیص طلب هم‌خوان نیست.',
    );
    final journals = store.journals.values
        .where((j) => j.eventId == event.eventId)
        .length;
    if (!restore && journals != 1) {
      throw const FormatException('سند چک با تخصیص طلب هم‌خوان نیست.');
    }
    if (restore && journals != 1 && journals != 2) {
      throw const FormatException('سند چک با تخصیص طلب هم‌خوان نیست.');
    }
    if (store.movements.values.any((m) => m.eventId == event.eventId)) {
      throw const FormatException('گردش نقد اضافه برای چک مجاز نیست.');
    }
  }

  static void assertPersistedEvent({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
  }) {
    if (event.workspaceId != store.workspaceId) {
      throw const FormatException('رویداد تبدیل متعلق به فضای کاری دیگری است.');
    }
    _assertStoredFingerprint(event: event, payload: payload);
    if (event.economicType ==
        ZarSettlementEconomicType.fxArConversionAgreement) {
      _assertAgreementLineage(store: store, event: event, payload: payload);
      return;
    }
    if (event.economicType == ZarSettlementEconomicType.fxArConversionReceipt) {
      _assertReceiptLineage(store: store, event: event, payload: payload);
      return;
    }
    if (event.economicType ==
        ZarSettlementEconomicType.fxArConversionReceiptReversal) {
      _assertReversalLineage(store: store, event: event, payload: payload);
    }
  }

  static void _assertStoredFingerprint({
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
  }) {
    final recomputed = ZarCanonicalAccountingCommand.fingerprint(
      workspaceId: event.workspaceId,
      economicType: event.economicType,
      effectiveAt: event.effectiveAt,
      payload: payload,
    );
    if (recomputed != event.payloadFingerprint) {
      throw const FormatException(
        'اثرانگشت ذخیره‌شده با محتوای واقعی رویداد هم‌خوان نیست.',
      );
    }
  }

  static void _assertAgreementLineage({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
  }) {
    final journals = store.journals.values.where(
      (j) => j.eventId == event.eventId,
    );
    final movements = store.movements.values.where(
      (m) => m.eventId == event.eventId,
    );
    final fulfilments = store.obligationFulfilments.where(
      (f) => f.eventId == event.eventId,
    );
    if (journals.isNotEmpty || movements.isNotEmpty || fulfilments.isNotEmpty) {
      throw const FormatException(
        'توافق تبدیل نباید سند، گردش یا تحقق طلب داشته باشد.',
      );
    }
    rejectAutoRate(payload);
    final rateAt = requireRateTime(payload['agreedRateAt']);
    requireRateNotAfter(rateAt, event.effectiveAt);
    requireCanonicalFxQuantity(
      assetIdentityKey: '${payload['assetIdentityKey'] ?? ''}',
      quantity: '${payload['quantity'] ?? ''}',
      unit: payload['unit'] ?? payload['quantityUnit'],
    );
    requireMatchingEquivalent(
      quantity: '${payload['quantity'] ?? ''}',
      agreedRateToman: '${payload['agreedRateToman'] ?? ''}',
      claimedEquivalent: payload['equivalentToman'],
    );
    optionalTomanCash(payload['tomanCashAmount']);
    _requirePersistedTomanAr(
      store: store,
      workspaceId: event.workspaceId,
      personId: '${payload['personId'] ?? ''}'.trim(),
      obligationId: '${payload['obligationId'] ?? ''}'.trim(),
      effectiveAt: event.effectiveAt,
    );
  }

  static ZarTradeObligation _requirePersistedTomanAr({
    required ZarAccountingLedgerStore store,
    required String workspaceId,
    required String personId,
    required String obligationId,
    required DateTime effectiveAt,
  }) {
    final found = store.obligations[obligationId];
    if (found == null) {
      throw const FormatException('تعهد هدف یافت نشد.');
    }
    if (found.workspaceId != workspaceId) {
      throw const FormatException('تعهد متعلق به فضای کاری دیگری است.');
    }
    if (found.personId != personId) {
      throw const FormatException('تعهد متعلق به شخص دیگری است.');
    }
    if (found.direction != ZarObligationDirection.receive) {
      throw const FormatException('فقط تعهد دریافتنی قابل وصول است.');
    }
    if (found.assetIdentity.key != 'currency:TOMAN') {
      throw const FormatException(
        'هویت دارایی تعهد با وصول تومان سازگار نیست.',
      );
    }
    if (!found.isRecognizedReceivable) {
      throw const FormatException(
        'وصول فقط روی حساب دریافتنی شناسایی‌شده مجاز است.',
      );
    }
    if (effectiveAt.toUtc().isBefore(found.openedAt.toUtc())) {
      throw const FormatException('تاریخ وصول قبل از ایجاد تعهد است.');
    }
    assertCurrentObligationState(store: store, obligationId: obligationId);
    return found;
  }

  static void _assertReceiptLineage({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
  }) {
    rejectAutoRate(payload);
    requireAffirmativeReceiptConfirmation(payload);
    final rateAt = requireRateTime(payload['agreedRateAt']);
    requireRateNotAfter(rateAt, event.effectiveAt);
    final qty = requireCanonicalFxQuantity(
      assetIdentityKey: '${payload['assetIdentityKey'] ?? ''}',
      quantity: '${payload['quantity'] ?? ''}',
      unit: payload['unit'] ?? payload['quantityUnit'],
    );
    final asset = requireEligibleFx('${payload['assetIdentityKey'] ?? ''}');
    final equivalent = requireMatchingEquivalent(
      quantity: qty,
      agreedRateToman: '${payload['agreedRateToman'] ?? ''}',
      claimedEquivalent: payload['equivalentToman'],
    );
    final cash = optionalTomanCash(payload['tomanCashAmount']);
    final personId = '${payload['personId'] ?? ''}'.trim();
    final cashboxId = '${payload['cashboxId'] ?? ''}'.trim();
    final obligationId = '${payload['obligationId'] ?? ''}'.trim();
    if (personId.isEmpty || cashboxId.isEmpty || obligationId.isEmpty) {
      throw const FormatException(
        'شخص، صندوق و طلب تومانی برای تبدیل الزامی است.',
      );
    }
    _requirePersistedTomanAr(
      store: store,
      workspaceId: event.workspaceId,
      personId: personId,
      obligationId: obligationId,
      effectiveAt: event.effectiveAt,
    );
    final agreementId = '${payload['agreementEventId'] ?? ''}'.trim();
    if (agreementId.isNotEmpty) {
      final agreement = store.events[agreementId];
      if (agreement == null ||
          agreement.workspaceId != event.workspaceId ||
          agreement.economicType !=
              ZarSettlementEconomicType.fxArConversionAgreement) {
        throw const FormatException('توافق اصلی تبدیل یافت نشد.');
      }
      if (event.effectiveAt.toUtc().isBefore(agreement.effectiveAt.toUtc())) {
        throw const FormatException('دریافت پیوندی قبل از توافق مجاز نیست.');
      }
      final sealed = store.eventCommandPayloads[agreementId];
      if (sealed == null) {
        throw const FormatException('محتوای توافق مهرشده موجود نیست.');
      }
      assertSealedAgreementMatch(
        agreementPayload: sealed,
        receiptPayload: {
          ...payload,
          'equivalentToman': equivalent.toString(),
        },
      );
    }

    final journals = store.journals.values
        .where((j) => j.eventId == event.eventId)
        .toList();
    if (journals.length != 1) {
      throw const FormatException('سند دریافت تبدیل موجود نیست.');
    }
    final journal = journals.single;
    if (journal.workspaceId != event.workspaceId) {
      throw const FormatException('سند دریافت تبدیل متعلق به فضای کاری دیگری است.');
    }
    if (journal.effectiveAt.toUtc() != event.effectiveAt.toUtc()) {
      throw const FormatException('تاریخ سند دریافت تبدیل با رویداد هم‌خوان نیست.');
    }
    if (journal.totalDebit != journal.totalCredit) {
      throw const FormatException('سند دریافت تبدیل نامتوازن است.');
    }
    final fxAccount = store.requireRole(ZarAccountSystemRole.inventoryFx);
    final arAccount = store.requireRole(ZarAccountSystemRole.arControl);
    final cashAccount = store.requireRole(
      ZarAccountSystemRole.cashbox(cashboxId),
    );
    _assertExactReceiptJournal(
      journal: journal,
      fxAccountId: fxAccount.accountId,
      arAccountId: arAccount.accountId,
      cashAccountId: cashAccount.accountId,
      cashboxId: cashboxId,
      personId: personId,
      equivalent: equivalent,
      cash: cash,
    );

    final eventMoves = store.movements.values
        .where((m) => m.eventId == event.eventId)
        .toList();
    final fxMoves = eventMoves.where((m) => m.assetIdentity.key == asset.key);
    if (fxMoves.length != 1) {
      throw const FormatException('گردش ارز دریافت تبدیل موجود نیست.');
    }
    final fxMove = fxMoves.single;
    if (fxMove.quantityDelta != qty ||
        fxMove.cashboxId != cashboxId ||
        fxMove.ownership != ZarOwnershipKind.owned ||
        fxMove.workspaceId != event.workspaceId ||
        fxMove.effectiveAt.toUtc() != event.effectiveAt.toUtc() ||
        fxMove.assetIdentity.key != requireCanonicalFxKey(asset.key)) {
      throw const FormatException('گردش ارز دریافت تبدیل با اصل هم‌خوان نیست.');
    }
    final tomanMoves = eventMoves.where(
      (m) => m.assetIdentity.key == 'currency:TOMAN',
    );
    if (cash > BigInt.zero) {
      if (tomanMoves.length != 1 ||
          tomanMoves.single.quantityDelta != cash.toString() ||
          tomanMoves.single.cashboxId != cashboxId ||
          tomanMoves.single.ownership != ZarOwnershipKind.owned ||
          tomanMoves.single.effectiveAt.toUtc() != event.effectiveAt.toUtc()) {
        throw const FormatException('گردش نقد ترکیبی با اصل هم‌خوان نیست.');
      }
    } else if (tomanMoves.isNotEmpty) {
      throw const FormatException('گردش نقد بدون جزء نقد ترکیبی مجاز نیست.');
    }
    if (eventMoves.length != (cash > BigInt.zero ? 2 : 1)) {
      throw const FormatException('گردش‌های اضافه دریافت تبدیل مجاز نیست.');
    }

    final fulfilments = store.obligationFulfilments
        .where((f) => f.eventId == event.eventId)
        .toList();
    if (fulfilments.length != 1) {
      throw const FormatException('تحقق طلب دریافت تبدیل باید یکتا باشد.');
    }
    final fulfilment = fulfilments.single;
    if (fulfilment.obligationId != obligationId ||
        fulfilment.workspaceId != event.workspaceId) {
      throw const FormatException('تحقق طلب دریافت تبدیل با طلب هدف هم‌خوان نیست.');
    }
    if (fulfilment.at.toUtc() != event.effectiveAt.toUtc()) {
      throw const FormatException('زمان تحقق طلب با زمان دریافت هم‌خوان نیست.');
    }
    if (fulfilment.quantity.contains('.')) {
      throw const FormatException('تحقق طلب تومانی باید صحیح باشد.');
    }
    if (BigInt.parse(fulfilment.quantity) != equivalent + cash) {
      throw const FormatException(
        'تحقق طلب با معادل توافقی دریافت هم‌خوان نیست.',
      );
    }
    _assertFulfilmentBeforeAfter(
      store: store,
      event: event,
      fulfilment: fulfilment,
      restore: false,
    );
  }

  static void _assertFulfilmentBeforeAfter({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required ZarObligationFulfilment fulfilment,
    required bool restore,
  }) {
    final beforeText = (fulfilment.before ?? '').trim();
    final afterText = (fulfilment.after ?? '').trim();
    if (beforeText.isEmpty && afterText.isEmpty) return;
    if (beforeText.isEmpty || afterText.isEmpty) {
      throw const FormatException('تبار قبل/بعد تحقق طلب ناقص است.');
    }
    final before = BigInt.parse(beforeText);
    final after = BigInt.parse(afterText);
    final qty = BigInt.parse(fulfilment.quantity);
    if (restore) {
      if (after != before + qty) {
        throw const FormatException('قبل/بعد تحقق بازگشایی طلب هم‌خوان نیست.');
      }
    } else if (after != before - qty) {
      throw const FormatException('قبل/بعد تحقق طلب با مقدار وصول هم‌خوان نیست.');
    }
    final reconstructed = _reconstructRemainingBefore(
      store: store,
      obligationId: fulfilment.obligationId,
      event: event,
    );
    if (reconstructed != before) {
      throw const FormatException(
        'مانده قبل از تحقق طلب با تبار ثبت‌شده هم‌خوان نیست.',
      );
    }
  }

  static BigInt _reconstructRemainingBefore({
    required ZarAccountingLedgerStore store,
    required String obligationId,
    required ZarAccountingEvent event,
  }) {
    final obligation = store.obligations[obligationId];
    if (obligation == null) {
      throw const FormatException('تعهد هدف یافت نشد.');
    }
    return _applyObligationHistory(
      store: store,
      obligation: obligation,
      obligationId: obligationId,
      before: event,
    );
  }

  static BigInt reconstructCurrentRemaining({
    required ZarAccountingLedgerStore store,
    required String obligationId,
  }) {
    final obligation = store.obligations[obligationId];
    if (obligation == null) {
      throw const FormatException('تعهد هدف یافت نشد.');
    }
    return _applyObligationHistory(
      store: store,
      obligation: obligation,
      obligationId: obligationId,
    );
  }

  static BigInt _applyObligationHistory({
    required ZarAccountingLedgerStore store,
    required ZarTradeObligation obligation,
    required String obligationId,
    ZarAccountingEvent? before,
    bool proveLineage = true,
  }) {
    var remaining = BigInt.parse(obligation.originalQuantity);
    final touched = obligationTouchedByConversion(
      store: store,
      obligationId: obligationId,
    );
    if (touched && proveLineage) {
      _assertCompleteAllocationLineage(
        store: store,
        obligation: obligation,
      );
      for (final fulfilment in store.obligationFulfilments) {
        if (fulfilment.obligationId != obligationId) continue;
        _assertLinkedFulfilmentLineage(
          store: store,
          obligation: obligation,
          fulfilment: fulfilment,
        );
      }
    }
    final ordered = _orderedFulfilments(
      store: store,
      obligationId: obligationId,
      openedQuantity: obligation.originalQuantity,
    );
    for (final prior in ordered) {
      if (before != null && prior.eventId == before.eventId) break;
      final priorEvent = store.events[prior.eventId];
      if (priorEvent == null) {
        throw const FormatException(
          'رویداد تحقق طلب برای بازسازی مانده یافت نشد.',
        );
      }
      if (before != null &&
          ordered.every((item) => item.eventId != before.eventId) &&
          priorEvent.createdAt.toUtc().isAfter(before.createdAt.toUtc())) {
        continue;
      }
      if (_fulfilmentRestores(event: priorEvent, fulfilment: prior)) {
        remaining += BigInt.parse(prior.quantity);
      } else {
        remaining -= BigInt.parse(prior.quantity);
      }
    }
    for (final reverse in store.events.values) {
      if (reverse.economicType !=
          ZarSettlementEconomicType.fxArConversionReceiptReversal) {
        continue;
      }
      if (before != null && reverse.eventId == before.eventId) continue;
      final hasRestore = store.obligationFulfilments.any(
        (f) => f.eventId == reverse.eventId && f.obligationId == obligationId,
      );
      if (hasRestore) continue;
      if (before != null) {
        final reverseCreated = reverse.createdAt.toUtc();
        final targetCreated = before.createdAt.toUtc();
        if (reverseCreated.isAfter(targetCreated)) continue;
        if (reverseCreated == targetCreated) {
          throw const FormatException(
            'ترتیب علّی رویدادهای هم‌زمان قابل اثبات نیست.',
          );
        }
      }
      final originalId =
          store.eventOriginalEventIds[reverse.eventId] ??
          '${store.eventCommandPayloads[reverse.eventId]?['originalEventId'] ?? ''}';
      final originalPayload = store.eventCommandPayloads[originalId];
      if (originalPayload == null) continue;
      if ('${originalPayload['obligationId'] ?? ''}' != obligationId) continue;
      remaining +=
          BigInt.parse('${originalPayload['equivalentToman'] ?? 0}') +
          optionalTomanCash(originalPayload['tomanCashAmount']);
    }
    return remaining;
  }

  static void _assertExactReceiptJournal({
    required ZarJournalEntry journal,
    required String fxAccountId,
    required String arAccountId,
    required String cashAccountId,
    required String cashboxId,
    required String personId,
    required BigInt equivalent,
    required BigInt cash,
  }) {
    final expectedLines = cash > BigInt.zero ? 3 : 2;
    if (journal.lines.length != expectedLines) {
      throw const FormatException(
        'تعداد سطرهای سند دریافت تبدیل با مجموعه مجاز هم‌خوان نیست.',
      );
    }
    var fxDebit = BigInt.zero;
    var arCredit = BigInt.zero;
    var cashDebit = BigInt.zero;
    var other = false;
    for (final line in journal.lines) {
      if (line.accountId == fxAccountId) {
        if (line.creditToman != BigInt.zero) other = true;
        fxDebit += line.debitToman;
      } else if (line.accountId == arAccountId) {
        if (line.debitToman != BigInt.zero) other = true;
        arCredit += line.creditToman;
      } else if (cash > BigInt.zero && line.accountId == cashAccountId) {
        if (line.creditToman != BigInt.zero) other = true;
        if ((line.cashboxId ?? '') != cashboxId) other = true;
        cashDebit += line.debitToman;
      } else {
        other = true;
      }
      final linePerson = (line.personId ?? '').trim();
      if (linePerson != personId) other = true;
    }
    if (other ||
        fxDebit != equivalent ||
        arCredit != equivalent + cash ||
        cashDebit != cash) {
      throw const FormatException(
        'سطرهای سند دریافت تبدیل با نقش‌ها و مبالغ مجاز هم‌خوان نیست.',
      );
    }
  }

  static void _assertReversalLineage({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
  }) {
    final originalId = '${payload['originalEventId'] ?? ''}'.trim();
    final original = store.events[originalId];
    if (original == null ||
        original.workspaceId != event.workspaceId ||
        original.economicType !=
            ZarSettlementEconomicType.fxArConversionReceipt) {
      throw const FormatException('رویداد اصلی دریافت تبدیل برای برگشت یافت نشد.');
    }
    if (event.effectiveAt.toUtc().isBefore(original.effectiveAt.toUtc())) {
      throw const FormatException('برگشت قبل از دریافت اصلی مجاز نیست.');
    }
    final originalPayload = store.eventCommandPayloads[originalId];
    if (originalPayload == null) {
      throw const FormatException('محتوای رویداد اصلی تبدیل موجود نیست.');
    }
    requirePersistedIntegrity(store, original);
    if (optionalTomanCash(originalPayload['tomanCashAmount']) > BigInt.zero) {
      throw const FormatException(
        'برگشت دریافت ترکیبی بدون قرارداد دامنه مسدود است.',
      );
    }
    final qty = '${originalPayload['quantity'] ?? ''}'.trim();
    final equivalent = requireMatchingEquivalent(
      quantity: qty,
      agreedRateToman: '${originalPayload['agreedRateToman'] ?? ''}',
      claimedEquivalent: originalPayload['equivalentToman'],
    );
    final cashboxId = '${originalPayload['cashboxId'] ?? ''}'.trim();
    final personId = '${originalPayload['personId'] ?? ''}'.trim();
    final obligationId = '${originalPayload['obligationId'] ?? ''}'.trim();
    final journals = store.journals.values
        .where((j) => j.eventId == event.eventId)
        .toList();
    if (journals.length != 1) {
      throw const FormatException('سند برگشت تبدیل موجود نیست.');
    }
    final journal = journals.single;
    if (journal.effectiveAt.toUtc() != event.effectiveAt.toUtc()) {
      throw const FormatException('تاریخ سند برگشت تبدیل با رویداد هم‌خوان نیست.');
    }
    if (journal.totalDebit != journal.totalCredit) {
      throw const FormatException('سند برگشت تبدیل نامتوازن است.');
    }
    final fxAccount = store.requireRole(ZarAccountSystemRole.inventoryFx);
    final arAccount = store.requireRole(ZarAccountSystemRole.arControl);
    if (journal.lines.length != 2) {
      throw const FormatException(
        'تعداد سطرهای سند برگشت تبدیل با مجموعه مجاز هم‌خوان نیست.',
      );
    }
    var arDebit = BigInt.zero;
    var fxCredit = BigInt.zero;
    var other = false;
    for (final line in journal.lines) {
      if (line.accountId == arAccount.accountId) {
        if (line.creditToman != BigInt.zero) other = true;
        arDebit += line.debitToman;
      } else if (line.accountId == fxAccount.accountId) {
        if (line.debitToman != BigInt.zero) other = true;
        fxCredit += line.creditToman;
      } else {
        other = true;
      }
      final linePerson = (line.personId ?? '').trim();
      if (linePerson != personId) other = true;
    }
    if (other || arDebit != equivalent || fxCredit != equivalent) {
      throw const FormatException(
        'برگشت باید بهای توافقی اصلی را حفظ کند.',
      );
    }
    final assetKey = requireCanonicalFxKey(
      '${originalPayload['assetIdentityKey'] ?? ''}',
    );
    final moves = store.movements.values
        .where((m) => m.eventId == event.eventId)
        .toList();
    if (moves.length != 1 ||
        moves.single.assetIdentity.key != assetKey ||
        moves.single.quantityDelta != '-$qty' ||
        moves.single.cashboxId != cashboxId ||
        moves.single.ownership != ZarOwnershipKind.owned ||
        moves.single.effectiveAt.toUtc() != event.effectiveAt.toUtc()) {
      throw const FormatException('گردش برگشت تبدیل با مقدار اصلی هم‌خوان نیست.');
    }
    final originalFulfilments = store.obligationFulfilments
        .where((f) => f.eventId == originalId)
        .toList();
    if (originalFulfilments.length != 1 ||
        originalFulfilments.single.obligationId != obligationId) {
      throw const FormatException(
        'تحقق طلب اصلی برای برگشت قابل اثبات نیست.',
      );
    }
    final reversalFulfilments = store.obligationFulfilments
        .where((f) => f.eventId == event.eventId)
        .toList();
    // Local Dart reverse reopens AR without a fulfilment row. PocketBase
    // always persists one immutable restore fulfilment. A PB reverse journal
    // prefix must not inherit the Dart omission.
    final pbReverse = journal.documentNumber.startsWith('TX16REV-');
    if (pbReverse && reversalFulfilments.length != 1) {
      throw const FormatException(
        'برگشت سرور باید تحقق بازگشایی طلب یکتا داشته باشد.',
      );
    }
    if (reversalFulfilments.length > 1) {
      throw const FormatException('برگشت نباید تحقق طلب تکراری بسازد.');
    }
    if (reversalFulfilments.length == 1) {
      final restore = reversalFulfilments.single;
      if (restore.obligationId != obligationId ||
          restore.workspaceId != event.workspaceId ||
          restore.at.toUtc() != event.effectiveAt.toUtc() ||
          BigInt.parse(restore.quantity) != equivalent) {
        throw const FormatException(
          'تحقق بازگشایی طلب برگشت با اصل هم‌خوان نیست.',
        );
      }
      _assertFulfilmentBeforeAfter(
        store: store,
        event: event,
        fulfilment: restore,
        restore: true,
      );
    }
  }

  static bool hasLaterFxDisposition({
    required ZarAccountingLedgerStore store,
    required String assetIdentityKey,
    required String originalEventId,
    required DateTime originalEffectiveAt,
  }) {
    for (final movement in store.movements.values) {
      if (movement.eventId == originalEventId) continue;
      if (movement.assetIdentity.key != assetIdentityKey) continue;
      final delta = ZarExactDecimal.parseSigned(movement.quantityDelta);
      if (delta.unscaled >= BigInt.zero) continue;
      if (movement.effectiveAt.toUtc().isBefore(originalEffectiveAt.toUtc())) {
        continue;
      }
      final laterEvent = store.events[movement.eventId];
      if (laterEvent == null) return true;
      if (laterEvent.economicType ==
          ZarSettlementEconomicType.fxArConversionReceiptReversal) {
        final original = store.eventOriginalEventIds[laterEvent.eventId];
        if (original == originalEventId) continue;
      }
      return true;
    }
    return false;
  }

  static ZarPhysicalAssetMovement? fxMovementForEvent(
    ZarAccountingLedgerStore store,
    String eventId,
    String assetIdentityKey,
  ) {
    for (final movement in store.movements.values) {
      if (movement.eventId == eventId &&
          movement.assetIdentity.key == assetIdentityKey) {
        return movement;
      }
    }
    return null;
  }
}
