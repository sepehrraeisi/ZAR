import 'zar_account.dart';
import 'zar_accounting_event.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_journal.dart';
import 'zar_manufactured_pricing.dart';
import 'zar_manufactured_tx14_posting.dart';
import 'zar_obligation_scope.dart';
import 'zar_physical_movement.dart';
import 'zar_trade_obligation.dart';

/// Durable TX-14 booking bound to the original event, obligation and snapshot.
abstract final class ZarManufacturedTx14Booking {
  static const version = 'tx14-dev-v1';

  static Map<String, Object?>? captureFromReceipt({
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
    required List<ZarJournalEntry> journals,
    required List<ZarPhysicalAssetMovement> movements,
    required List<ZarTradeObligation> obligationsUpdated,
    required Iterable<ZarAccount> accounts,
    ZarTradeObligation? obligation,
  }) {
    if (event.economicType != ZarSettlementEconomicType.delivery) {
      return null;
    }
    var manufactured = false;
    String? identityKey;
    for (final movement in movements) {
      if (!movement.assetIdentity.isManufacturedPiece) continue;
      manufactured = true;
      identityKey = movement.assetIdentity.key;
    }
    if (!manufactured) return null;
    final tx14Memo = journals.any(
      (j) => ZarManufacturedTx14Posting.isTx14SaleJournalMemo(j.memo),
    );
    if (!tx14Memo && !ZarManufacturedTx14Posting.enabled) return null;
    if (!tx14Memo) return null;
    final obligationId = '${payload['obligationId'] ?? ''}'.trim();
    var resolved = obligation;
    if (resolved == null || resolved.obligationId != obligationId) {
      for (final o in obligationsUpdated) {
        if (o.obligationId == obligationId) resolved = o;
      }
    }
    final snapshotId = (resolved?.pricingSnapshotId ?? '').trim();
    if (obligationId.isEmpty || snapshotId.isEmpty || identityKey == null) {
      throw const FormatException('تبار رزرو TX-14 ناقص است؛ ثبت متوقف شد.');
    }
    final byId = {for (final account in accounts) account.accountId: account};
    var goods = BigInt.zero;
    var wage = BigInt.zero;
    var agreed = BigInt.zero;
    for (final journal in journals) {
      for (final line in journal.lines) {
        final acct = byId[line.accountId];
        if (line.accountId == 'acct-4100' || acct?.code == '4100') {
          goods += line.creditToman;
        }
        if (line.accountId == 'acct-4500' ||
            acct?.code == '4500' ||
            acct?.systemRole == ZarAccountSystemRole.revenueWage) {
          wage += line.creditToman;
        }
        if (acct?.systemRole == ZarAccountSystemRole.arControl) {
          agreed += line.debitToman;
        }
      }
    }
    return {
      'version': version,
      'eventId': event.eventId,
      'obligationId': obligationId,
      'pricingSnapshotId': snapshotId,
      'identityKey': identityKey,
      'goodsNetToman': goods.toString(),
      'labourToman': wage.toString(),
      'agreedConsiderationToman': agreed.toString(),
    };
  }
}

/// Durable TX-14 lineage check. Count equality is not sufficient.
///
/// Authority is the persisted booking bound to the original event, fulfilled
/// obligation and immutable pricing snapshot. Journal memo and a positive wage
/// credit may corroborate, but they are not the recognition source.
abstract final class ZarManufacturedTx14Reconstruct {
  static void validate(ZarAccountingLedgerStore store) {
    for (final journal in store.journals.values) {
      if (journal.workspaceId != store.workspaceId) continue;
      if (journal.status != ZarJournalStatus.posted) continue;
      final event = store.events[journal.eventId];
      if (event == null) continue;
      if (event.economicType == ZarSettlementEconomicType.saleReturn) {
        _validateReturn(store, journal);
        continue;
      }
      if (event.economicType != ZarSettlementEconomicType.delivery) continue;
      if (!_isManufacturedPieceDelivery(store, journal.eventId)) continue;
      final booking = store.eventTx14Bookings[journal.eventId];
      if (booking == null) {
        if (_structuredTx14SaleWithoutBooking(store, journal)) {
          throw const FormatException(
            'تبار مرجع TX-14 مفقود یا مبهم است؛ بازسازی متوقف شد.',
          );
        }
        continue;
      }
      _validateSaleJournal(store, journal, booking);
    }
  }

  static bool _isManufacturedPieceDelivery(
    ZarAccountingLedgerStore store,
    String eventId,
  ) {
    for (final m in store.movements.values) {
      if (m.eventId != eventId) continue;
      if (m.assetIdentity.isManufacturedPiece) return true;
    }
    return false;
  }

  static bool _isManufacturedReturn(
    ZarAccountingLedgerStore store,
    String eventId,
  ) {
    for (final m in store.movements.values) {
      if (m.eventId != eventId) continue;
      if (m.assetIdentity.isManufacturedGold) return true;
    }
    return false;
  }

  static bool _structuredTx14SaleWithoutBooking(
    ZarAccountingLedgerStore store,
    ZarJournalEntry journal,
  ) {
    // Classify from durable fulfilled obligation lineage first. Snapshot,
    // authority and session recovery are independent later checks.
    final obligation = _resolveFulfilledDeliverObligation(store, journal);
    if (obligation == null) return false;
    final version = (obligation.tx14Version ?? '').trim();
    if (version.isEmpty) return false;
    if (version != ZarManufacturedTx14Booking.version) {
      throw const FormatException(
        'نسخه تبار TX-14 نامعتبر است؛ بازسازی متوقف شد.',
      );
    }
    return true;
  }

  static ZarTradeObligation? _resolveFulfilledDeliverObligation(
    ZarAccountingLedgerStore store,
    ZarJournalEntry journal,
  ) {
    final keys = <String>{};
    for (final m in store.movements.values) {
      if (m.eventId != journal.eventId) continue;
      if (m.assetIdentity.isManufacturedPiece) {
        keys.add(m.assetIdentity.key);
      }
    }
    if (keys.length != 1) return null;
    final identityKey = keys.single;
    final matched = <ZarTradeObligation>[];
    for (final f in store.obligationFulfilments) {
      if (f.eventId != journal.eventId) continue;
      if (f.workspaceId != store.workspaceId) continue;
      final obl = store.obligations[f.obligationId];
      if (obl == null) continue;
      if (obl.direction != ZarObligationDirection.deliver) continue;
      if (obl.assetIdentity.key != identityKey) continue;
      matched.add(obl);
    }
    if (matched.length != 1) return null;
    return matched.single;
  }

  static void _validateSaleJournal(
    ZarAccountingLedgerStore store,
    ZarJournalEntry journal,
    Map<String, Object?> booking,
  ) {
    if ('${booking['version'] ?? ''}' != ZarManufacturedTx14Booking.version) {
      throw const FormatException(
        'نسخه تبار TX-14 نامعتبر است؛ بازسازی متوقف شد.',
      );
    }
    if ('${booking['eventId'] ?? ''}' != journal.eventId) {
      throw const FormatException(
        'تبار TX-14 به رویداد دیگری بسته شده است؛ بازسازی متوقف شد.',
      );
    }
    final lineage = _resolveDeliveryLineage(
      store,
      journal,
      freezeIfMissing: true,
    )!;
    if ('${booking['obligationId'] ?? ''}' != lineage.obligation.obligationId ||
        '${booking['pricingSnapshotId'] ?? ''}' !=
            lineage.snapshot.snapshotId ||
        '${booking['identityKey'] ?? ''}' != lineage.identityKey) {
      throw const FormatException(
        'تبار اسنپ‌شات TX-14 با تعهد اصلی ناسازگار است؛ بازسازی متوقف شد.',
      );
    }
    final components = ZarManufacturedTx14Posting.componentsFromSnapshot(
      lineage.snapshot,
    );
    final memo = journal.memo ?? '';
    final snapMatch = RegExp(r'snapshot=([^;]+)').firstMatch(memo);
    if (snapMatch != null) {
      final fromMemo = (snapMatch.group(1) ?? '').trim();
      if (fromMemo.isNotEmpty && fromMemo != lineage.snapshot.snapshotId) {
        throw const FormatException(
          'تبار اسنپ‌شات TX-14 با تعهد اصلی ناسازگار است؛ بازسازی متوقف شد.',
        );
      }
    }
    if (components.workspaceId != store.workspaceId ||
        components.identityKey != lineage.identityKey) {
      throw const FormatException(
        'پیوند فضای کاری/قطعه اسنپ‌شات TX-14 نامعتبر است؛ بازسازی متوقف شد.',
      );
    }
    if (lineage.obligation.personId.trim().isEmpty) {
      throw const FormatException(
        'شخص معامله TX-14 موجود نیست؛ بازسازی متوقف شد.',
      );
    }
    final agreedObl = BigInt.parse(
      lineage.obligation.totalConsiderationToman ??
          (throw const FormatException(
            'مبلغ توافقی تعهد TX-14 موجود نیست؛ بازسازی متوقف شد.',
          )),
    );
    if (agreedObl != components.agreedConsiderationToman) {
      throw const FormatException(
        'مبلغ توافقی تعهد TX-14 با اسنپ‌شات مهرشده هم‌خوان نیست.',
      );
    }
    if ('${booking['goodsNetToman'] ?? ''}' !=
            components.goodsNetToman.toString() ||
        '${booking['labourToman'] ?? ''}' !=
            components.labourToman.toString() ||
        '${booking['agreedConsiderationToman'] ?? ''}' !=
            components.agreedConsiderationToman.toString()) {
      throw const FormatException(
        'تبار اجزای مهرشده فروش TX-14 با رزرو پایدار ناسازگار است؛ بازسازی متوقف شد.',
      );
    }

    final goods = store.accounts.values
        .where((a) => a.workspaceId == store.workspaceId && a.code == '4100')
        .toList();
    final wage = store.accounts.values
        .where((a) => a.workspaceId == store.workspaceId && a.code == '4500')
        .toList();
    if (components.goodsNetToman > BigInt.zero && goods.length != 1) {
      throw const FormatException(
        'حساب کالای ۴۱۰۰ برای بازسازی TX-14 یکتا نیست.',
      );
    }
    if (components.labourToman > BigInt.zero && wage.length != 1) {
      throw const FormatException(
        'حساب اجرت ۴۵۰۰ برای بازسازی TX-14 یکتا نیست.',
      );
    }
    var goodsCredit = BigInt.zero;
    var wageCredit = BigInt.zero;
    var arDebit = BigInt.zero;
    String? arPerson;
    for (final line in journal.lines) {
      if (goods.isNotEmpty && line.accountId == goods.single.accountId) {
        goodsCredit += line.creditToman;
      }
      if (wage.isNotEmpty && line.accountId == wage.single.accountId) {
        wageCredit += line.creditToman;
      }
      final acct = store.accounts[line.accountId];
      if (acct?.systemRole == ZarAccountSystemRole.arControl) {
        arDebit += line.debitToman;
        arPerson ??= line.personId;
      }
    }
    if (goodsCredit != components.goodsNetToman ||
        wageCredit != components.labourToman) {
      throw const FormatException(
        'تبار اجزای مهرشده فروش TX-14 با خطوط دفتر ناسازگار است؛ بازسازی متوقف شد.',
      );
    }
    if (arDebit != components.agreedConsiderationToman) {
      throw const FormatException(
        'طلب فروش TX-14 با مبلغ توافقی مهرشده هم‌خوان نیست.',
      );
    }
    if (arPerson != null && arPerson != lineage.obligation.personId) {
      throw const FormatException(
        'شخص طلب TX-14 با تعهد اصلی هم‌خوان نیست؛ بازسازی متوقف شد.',
      );
    }
    var pieceMoved = false;
    for (final m in store.movements.values) {
      if (m.eventId != journal.eventId) continue;
      if (m.assetIdentity.key == lineage.identityKey) pieceMoved = true;
    }
    if (!pieceMoved) {
      throw const FormatException(
        'حرکت قطعه برای سند TX-14 موجود نیست؛ بازسازی متوقف شد.',
      );
    }
  }

  static String? originalEventIdForReturn(
    ZarAccountingLedgerStore store,
    String returnEventId,
  ) {
    final structured = (store.eventOriginalEventIds[returnEventId] ?? '')
        .trim();
    String? memoId;
    for (final journal in store.journals.values) {
      if (journal.eventId != returnEventId) continue;
      final match = RegExp(r'returnOf=([^;]+)').firstMatch(journal.memo ?? '');
      if (match == null) continue;
      final id = (match.group(1) ?? '').trim();
      if (id.isNotEmpty) memoId = id;
    }
    if (structured.isNotEmpty &&
        memoId != null &&
        memoId.isNotEmpty &&
        structured != memoId) {
      throw const FormatException(
        'تبار برگشت با یادداشت دفتر ناسازگار است؛ بازسازی متوقف شد.',
      );
    }
    if (structured.isNotEmpty) return structured;
    return null;
  }

  static void _validateReturn(
    ZarAccountingLedgerStore store,
    ZarJournalEntry journal,
  ) {
    if (!_isManufacturedReturn(store, journal.eventId)) return;
    final originalId = originalEventIdForReturn(store, journal.eventId);
    if (originalId == null || originalId.isEmpty) {
      throw const FormatException(
        'برگشت ساخته‌شده بدون تبار فروش اصلی است؛ بازسازی متوقف شد.',
      );
    }
    ZarJournalEntry? original;
    for (final j in store.journals.values) {
      if (j.eventId == originalId && j.status == ZarJournalStatus.posted) {
        original = j;
        break;
      }
    }
    if (original == null) {
      throw const FormatException(
        'فروش اصلی برگشت موجود نیست؛ بازسازی متوقف شد.',
      );
    }
    final booking = store.eventTx14Bookings[originalId];
    if (booking == null) {
      if (_structuredTx14SaleWithoutBooking(store, original)) {
        throw const FormatException(
          'تبار مرجع TX-14 برای برگشت مفقود است؛ بازسازی متوقف شد.',
        );
      }
      return;
    }
    _validateSaleJournal(store, original, booking);
    final lineage = _resolveDeliveryLineage(
      store,
      original,
      freezeIfMissing: true,
    )!;
    final components = ZarManufacturedTx14Posting.componentsFromSnapshot(
      lineage.snapshot,
    );
    var contra = BigInt.zero;
    var cogsCredit = BigInt.zero;
    var arCredit = BigInt.zero;
    var refundCredit = BigInt.zero;
    String? settlementPerson;
    for (final line in journal.lines) {
      final acct = store.accounts[line.accountId];
      if (acct?.code == '4190') contra += line.debitToman;
      if (acct?.accountType == ZarAccountType.cogs) {
        cogsCredit += line.creditToman;
      }
      if (acct?.systemRole == ZarAccountSystemRole.arControl) {
        arCredit += line.creditToman;
        settlementPerson ??= line.personId;
      }
      if (acct?.systemRole == ZarAccountSystemRole.apControl) {
        refundCredit += line.creditToman;
        settlementPerson ??= line.personId;
      }
    }
    if (contra != components.agreedConsiderationToman) {
      throw const FormatException(
        'برگشت TX-14 با مبلغ توافقی اصلی هم‌خوان نیست؛ بازسازی متوقف شد.',
      );
    }
    var originalCogs = BigInt.zero;
    for (final line in original.lines) {
      final acct = store.accounts[line.accountId];
      if (acct?.accountType == ZarAccountType.cogs) {
        originalCogs += line.debitToman;
      }
    }
    if (cogsCredit != originalCogs) {
      throw const FormatException(
        'بهای تمام‌شده برگشت TX-14 با فروش اصلی هم‌خوان نیست؛ بازسازی متوقف شد.',
      );
    }
    if (arCredit + refundCredit != components.agreedConsiderationToman) {
      throw const FormatException(
        'تسویه برگشت TX-14 با طلب یا بدهی استرداد اصلی هم‌خوان نیست؛ بازسازی متوقف شد.',
      );
    }
    if (settlementPerson != null &&
        settlementPerson != lineage.obligation.personId) {
      throw const FormatException(
        'شخص برگشت TX-14 با فروش اصلی هم‌خوان نیست؛ بازسازی متوقف شد.',
      );
    }
    String? originalQty;
    String? returnQty;
    var restored = false;
    for (final m in store.movements.values) {
      if (m.assetIdentity.key != lineage.identityKey) continue;
      if (m.eventId == originalId) {
        originalQty = m.quantityDelta.replaceFirst('-', '');
      }
      if (m.eventId == journal.eventId) {
        restored = true;
        returnQty = m.quantityDelta.replaceFirst('-', '');
      }
    }
    if (!restored) {
      throw const FormatException(
        'برگشت TX-14 قطعه اصلی را بازنگردانده است؛ بازسازی متوقف شد.',
      );
    }
    if (originalQty != null &&
        returnQty != null &&
        !ZarObligationScope.quantitiesEqual(originalQty, returnQty)) {
      throw const FormatException(
        'مقدار برگشت TX-14 با فروش اصلی هم‌خوان نیست؛ بازسازی متوقف شد.',
      );
    }
  }

  static ({
    String identityKey,
    ZarTradeObligation obligation,
    ZarManufacturedPricingSnapshot snapshot,
  })?
  _resolveDeliveryLineage(
    ZarAccountingLedgerStore store,
    ZarJournalEntry journal, {
    required bool freezeIfMissing,
  }) {
    final keys = <String>{};
    for (final m in store.movements.values) {
      if (m.eventId != journal.eventId) continue;
      if (m.assetIdentity.isManufacturedPiece) {
        keys.add(m.assetIdentity.key);
      }
    }
    if (keys.length != 1) {
      if (freezeIfMissing) {
        throw const FormatException(
          'حرکت قطعه برای سند TX-14 یکتا نیست؛ بازسازی متوقف شد.',
        );
      }
      return null;
    }
    final identityKey = keys.single;
    final matched = <ZarTradeObligation>[];
    for (final f in store.obligationFulfilments) {
      if (f.eventId != journal.eventId) continue;
      if (f.workspaceId != store.workspaceId) continue;
      final obl = store.obligations[f.obligationId];
      if (obl == null) continue;
      if (obl.direction != ZarObligationDirection.deliver) continue;
      if (obl.assetIdentity.key != identityKey) continue;
      matched.add(obl);
    }
    if (matched.length != 1) {
      if (freezeIfMissing) {
        throw const FormatException(
          'تعهد تحویل TX-14 مبهم یا مفقود است؛ بازسازی متوقف شد.',
        );
      }
      return null;
    }
    final obligation = matched.single;
    final snapshotId = (obligation.pricingSnapshotId ?? '').trim();
    if (snapshotId.isEmpty) {
      if (freezeIfMissing) {
        throw const FormatException(
          'اسنپ‌شات فروش TX-14 در تعهد موجود نیست؛ بازسازی متوقف شد.',
        );
      }
      return null;
    }
    final authority = store.manufacturedPurchaseAuthority;
    final session = store.manufacturedAuthSession;
    if (authority == null || session == null) {
      if (freezeIfMissing) {
        throw const FormatException(
          'مرجع اسنپ‌شات برای بازسازی TX-14 موجود نیست؛ بازسازی متوقف شد.',
        );
      }
      return null;
    }
    try {
      final snapshot = authority
          .resolveAuthoritativeBinding(
            workspaceId: store.workspaceId,
            identityKey: identityKey,
            pricingSnapshotId: snapshotId,
            actorId: session.userId,
            trustedPermissions: session,
          )
          .pricingSnapshot;
      return (
        identityKey: identityKey,
        obligation: obligation,
        snapshot: snapshot,
      );
    } on Object {
      if (freezeIfMissing) {
        throw const FormatException(
          'اسنپ‌شات مهرشده TX-14 قابل بازیابی نیست؛ بازسازی متوقف شد.',
        );
      }
      return null;
    }
  }
}
