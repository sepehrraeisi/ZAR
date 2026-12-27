import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_journal.dart';
import 'zar_manufactured_pricing.dart';
import 'zar_manufactured_tx14_posting.dart';
import 'zar_trade_obligation.dart';

/// Durable TX-14 lineage check. Count equality is not sufficient.
///
/// A goods/wage swap that preserves AR, total revenue, journal balance, and
/// piece quantity is still a freeze. Journal memo is corroboration only.
abstract final class ZarManufacturedTx14Reconstruct {
  static void validate(ZarAccountingLedgerStore store) {
    for (final journal in store.journals.values) {
      if (journal.workspaceId != store.workspaceId) continue;
      if (journal.status != ZarJournalStatus.posted) continue;
      final event = store.events[journal.eventId];
      if (event == null) continue;
      if (event.economicType == ZarSettlementEconomicType.saleReturn) {
        _validateReturnIfTx14(store, journal);
        continue;
      }
      if (event.economicType != ZarSettlementEconomicType.delivery) continue;
      if (!_isManufacturedPieceDelivery(store, journal.eventId)) continue;
      if (!_looksLikeTx14Sale(store, journal)) continue;
      _validateSaleJournal(store, journal);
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

  static bool _looksLikeTx14Sale(
    ZarAccountingLedgerStore store,
    ZarJournalEntry journal,
  ) {
    if (ZarManufacturedTx14Posting.isTx14SaleJournalMemo(journal.memo)) {
      return true;
    }
    var wageCredit = BigInt.zero;
    var goodsCredit = BigInt.zero;
    for (final line in journal.lines) {
      final acct = store.accounts[line.accountId];
      if (line.creditToman <= BigInt.zero) continue;
      if (acct?.code == '4500' ||
          acct?.systemRole == ZarAccountSystemRole.revenueWage) {
        wageCredit += line.creditToman;
      }
      if (acct?.code == '4100') goodsCredit += line.creditToman;
    }
    if (wageCredit > BigInt.zero) return true;
    final lineage = _resolveDeliveryLineage(store, journal, freezeIfMissing: false);
    if (lineage == null) return false;
    try {
      final components = ZarManufacturedTx14Posting.componentsFromSnapshot(
        lineage.snapshot,
      );
      // Split journals that match sealed goods/wage stay TX-14 even if the
      // memo marker was stripped. Historical B4 one-amount posting credits
      // the agreed total to 4100 and is left untouched when labour > 0.
      return goodsCredit == components.goodsNetToman &&
          wageCredit == components.labourToman &&
          (components.labourToman > BigInt.zero ||
              components.goodsNetToman == BigInt.zero ||
              ZarManufacturedTx14Posting.isTx14SaleJournalMemo(journal.memo));
    } on FormatException {
      return wageCredit > BigInt.zero ||
          ZarManufacturedTx14Posting.isTx14SaleJournalMemo(journal.memo);
    }
  }

  static void _validateSaleJournal(
    ZarAccountingLedgerStore store,
    ZarJournalEntry journal,
  ) {
    final lineage = _resolveDeliveryLineage(
      store,
      journal,
      freezeIfMissing: true,
    )!;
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

    final goods = store.accounts.values
        .where((a) => a.workspaceId == store.workspaceId && a.code == '4100')
        .toList();
    final wage = store.accounts.values
        .where((a) => a.workspaceId == store.workspaceId && a.code == '4500')
        .toList();
    if (goods.length != 1) {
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
      if (line.accountId == goods.single.accountId) {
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

  static void _validateReturnIfTx14(
    ZarAccountingLedgerStore store,
    ZarJournalEntry journal,
  ) {
    String? originalId;
    final memo = journal.memo ?? '';
    final match = RegExp(r'returnOf=([^;]+)').firstMatch(memo);
    if (match != null) {
      originalId = (match.group(1) ?? '').trim();
    }
    if (originalId == null || originalId.isEmpty) {
      if (ZarManufacturedTx14Posting.isTx14SaleJournalMemo(memo)) {
        throw const FormatException(
          'برگشت TX-14 بدون تبار فروش اصلی است؛ بازسازی متوقف شد.',
        );
      }
      return;
    }
    ZarJournalEntry? original;
    for (final j in store.journals.values) {
      if (j.eventId == originalId && j.status == ZarJournalStatus.posted) {
        original = j;
        break;
      }
    }
    if (original == null) {
      if (_isManufacturedPieceDelivery(store, journal.eventId) &&
          (ZarManufacturedTx14Posting.isTx14SaleJournalMemo(memo) ||
              memo.contains('tx14:1'))) {
        throw const FormatException(
          'فروش اصلی برگشت TX-14 موجود نیست؛ بازسازی متوقف شد.',
        );
      }
      return;
    }
    if (!_looksLikeTx14Sale(store, original) &&
        !ZarManufacturedTx14Posting.isTx14SaleJournalMemo(original.memo) &&
        !ZarManufacturedTx14Posting.isTx14SaleJournalMemo(memo)) {
      return;
    }
    _validateSaleJournal(store, original);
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
    for (final line in journal.lines) {
      final acct = store.accounts[line.accountId];
      if (acct?.code == '4190') contra += line.debitToman;
      if (acct?.accountType == ZarAccountType.cogs) {
        cogsCredit += line.creditToman;
      }
    }
    if (contra != components.agreedConsiderationToman) {
      throw const FormatException(
        'برگشت TX-14 با مبلغ توافقی اصلی هم‌خوان نیست؛ بازسازی متوقف شد.',
      );
    }
    var restored = false;
    for (final m in store.movements.values) {
      if (m.eventId != journal.eventId) continue;
      if (m.assetIdentity.key == lineage.identityKey) restored = true;
    }
    if (!restored) {
      throw const FormatException(
        'برگشت TX-14 قطعه اصلی را بازنگردانده است؛ بازسازی متوقف شد.',
      );
    }
    if (cogsCredit < BigInt.zero) {
      throw const FormatException(
        'بهای تمام‌شده برگشت TX-14 نامعتبر است؛ بازسازی متوقف شد.',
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
