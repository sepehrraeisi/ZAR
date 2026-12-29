import '../zar_domain_models.dart';
import 'zar_accounting_event.dart';
import 'zar_accounting_feature_flags.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_journal.dart';
import 'zar_physical_movement.dart';
import 'zar_trade_obligation.dart';

/// E2-TX-16 bounded DEV conversion settlement helpers.
/// One ledger, one writer. Feature gate defaults fail-closed.
abstract final class ZarTx16Conversion {
  static const types = {
    ZarSettlementEconomicType.fxArConversionAgreement,
    ZarSettlementEconomicType.fxArConversionReceipt,
    ZarSettlementEconomicType.fxArConversionReceiptReversal,
  };

  static bool isType(ZarSettlementEconomicType type) => types.contains(type);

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

  static bool isNativeFxKey(String key) =>
      key.startsWith('currency:') &&
      key != 'currency:TOMAN' &&
      key != 'currency:IRR';

  static ZarAssetIdentity requireEligibleFx(String rawKey) {
    final key = rawKey.trim();
    if (!isNativeFxKey(key)) {
      throw const FormatException(
        'هویت دارایی برای دریافت تبدیل باید ارز واجد شرایط باشد.',
      );
    }
    return ZarAssetIdentity.parse(key);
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
    final amount = BigInt.parse(text);
    if (amount < BigInt.zero) {
      throw const FormatException('جزء نقد تومانی نمی‌تواند منفی باشد.');
    }
    return amount;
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
    return found;
  }

  static Map<String, Object?> sealedFields(Map<String, Object?> payload) => {
    'personId': '${payload['personId'] ?? ''}'.trim(),
    'obligationId': '${payload['obligationId'] ?? ''}'.trim(),
    'cashboxId': '${payload['cashboxId'] ?? ''}'.trim(),
    'assetIdentityKey': '${payload['assetIdentityKey'] ?? ''}'.trim(),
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
    if (!isType(event.economicType)) return;
    final payload = store.eventCommandPayloads[event.eventId];
    if (payload == null) {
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

  static void assertPersistedEvent({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
  }) {
    if (event.economicType ==
        ZarSettlementEconomicType.fxArConversionAgreement) {
      final journals = store.journals.values.where(
        (j) => j.eventId == event.eventId,
      );
      final movements = store.movements.values.where(
        (m) => m.eventId == event.eventId,
      );
      if (journals.isNotEmpty || movements.isNotEmpty) {
        throw const FormatException(
          'توافق تبدیل نباید سند یا گردش مالی داشته باشد.',
        );
      }
      rejectAutoRate(payload);
      requireRateTime(payload['agreedRateAt']);
      requireEligibleFx('${payload['assetIdentityKey'] ?? ''}');
      requireMatchingEquivalent(
        quantity: '${payload['quantity'] ?? ''}',
        agreedRateToman: '${payload['agreedRateToman'] ?? ''}',
        claimedEquivalent: payload['equivalentToman'],
      );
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

  static void _assertReceiptLineage({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
  }) {
    rejectAutoRate(payload);
    requireRateTime(payload['agreedRateAt']);
    final asset = requireEligibleFx('${payload['assetIdentityKey'] ?? ''}');
    final qty = '${payload['quantity'] ?? ''}'.trim();
    final equivalent = requireMatchingEquivalent(
      quantity: qty,
      agreedRateToman: '${payload['agreedRateToman'] ?? ''}',
      claimedEquivalent: payload['equivalentToman'],
    );
    final cash = optionalTomanCash(payload['tomanCashAmount']);
    final journals = store.journals.values
        .where((j) => j.eventId == event.eventId)
        .toList();
    if (journals.length != 1) {
      throw const FormatException('سند دریافت تبدیل موجود نیست.');
    }
    final journal = journals.single;
    if (journal.totalDebit != journal.totalCredit) {
      throw const FormatException('سند دریافت تبدیل نامتوازن است.');
    }
    final fxDebit = _sumRoleDebit(
      store,
      journal,
      ZarAccountSystemRole.inventoryFx,
    );
    final arCredit = _sumRoleCredit(
      store,
      journal,
      ZarAccountSystemRole.arControl,
    );
    if (fxDebit != equivalent) {
      throw const FormatException(
        'بهای توافقی دریافت ارز با سند ذخیره‌شده هم‌خوان نیست.',
      );
    }
    if (arCredit != equivalent + cash) {
      throw const FormatException(
        'کاهش طلب با مبلغ توافقی دریافت هم‌خوان نیست.',
      );
    }
    if (cash > BigInt.zero) {
      final cashDebit = journal.lines
          .where((l) => l.cashboxId == payload['cashboxId'] && l.debitToman > BigInt.zero)
          .fold<BigInt>(BigInt.zero, (s, l) => s + l.debitToman);
      if (cashDebit != cash) {
        throw const FormatException('جزء نقد ترکیبی با سند هم‌خوان نیست.');
      }
    }
    final fxMoves = store.movements.values.where(
      (m) =>
          m.eventId == event.eventId && m.assetIdentity.key == asset.key,
    );
    if (fxMoves.length != 1 || fxMoves.single.quantityDelta != qty) {
      throw const FormatException('گردش ارز دریافت تبدیل موجود نیست.');
    }
    final fulfilments = store.obligationFulfilments.where(
      (f) => f.eventId == event.eventId,
    );
    if (fulfilments.isEmpty) {
      throw const FormatException('تحقق طلب دریافت تبدیل موجود نیست.');
    }
    final settled = fulfilments.fold<BigInt>(
      BigInt.zero,
      (s, f) => s + BigInt.parse(f.quantity.split('.').first),
    );
    if (settled != equivalent + cash) {
      throw const FormatException(
        'تحقق طلب با معادل توافقی دریافت هم‌خوان نیست.',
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
        original.economicType !=
            ZarSettlementEconomicType.fxArConversionReceipt) {
      throw const FormatException('رویداد اصلی دریافت تبدیل برای برگشت یافت نشد.');
    }
    final originalPayload = store.eventCommandPayloads[originalId];
    if (originalPayload == null) {
      throw const FormatException('محتوای رویداد اصلی تبدیل موجود نیست.');
    }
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
    final journals = store.journals.values
        .where((j) => j.eventId == event.eventId)
        .toList();
    if (journals.length != 1) {
      throw const FormatException('سند برگشت تبدیل موجود نیست.');
    }
    final arDebit = _sumRoleDebit(
      store,
      journals.single,
      ZarAccountSystemRole.arControl,
    );
    final fxCredit = _sumRoleCredit(
      store,
      journals.single,
      ZarAccountSystemRole.inventoryFx,
    );
    if (arDebit != equivalent || fxCredit != equivalent) {
      throw const FormatException(
        'برگشت باید بهای توافقی اصلی را حفظ کند.',
      );
    }
    final assetKey = '${originalPayload['assetIdentityKey'] ?? ''}';
    final moves = store.movements.values.where(
      (m) => m.eventId == event.eventId && m.assetIdentity.key == assetKey,
    );
    if (moves.length != 1 || moves.single.quantityDelta != '-$qty') {
      throw const FormatException('گردش برگشت تبدیل با مقدار اصلی هم‌خوان نیست.');
    }
  }

  static BigInt _sumRoleDebit(
    ZarAccountingLedgerStore store,
    ZarJournalEntry journal,
    String role,
  ) {
    var sum = BigInt.zero;
    for (final line in journal.lines) {
      final account = store.accounts[line.accountId];
      if (account?.systemRole == role) sum += line.debitToman;
    }
    return sum;
  }

  static BigInt _sumRoleCredit(
    ZarAccountingLedgerStore store,
    ZarJournalEntry journal,
    String role,
  ) {
    var sum = BigInt.zero;
    for (final line in journal.lines) {
      final account = store.accounts[line.accountId];
      if (account?.systemRole == role) sum += line.creditToman;
    }
    return sum;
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
