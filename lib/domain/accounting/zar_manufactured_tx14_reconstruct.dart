import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_journal.dart';
import 'zar_manufactured_tx14_posting.dart';

/// Durable TX-14 lineage check. Count equality is not sufficient.
///
/// A goods/wage swap that preserves AR, total revenue, journal balance, and
/// piece quantity is still a freeze.
abstract final class ZarManufacturedTx14Reconstruct {
  static void validate(ZarAccountingLedgerStore store) {
    for (final journal in store.journals.values) {
      if (journal.workspaceId != store.workspaceId) continue;
      if (journal.status != ZarJournalStatus.posted) continue;
      var wageCredit = false;
      for (final line in journal.lines) {
        final acct = store.accounts[line.accountId];
        if (line.creditToman > BigInt.zero &&
            (acct?.code == '4500' ||
                acct?.systemRole == ZarAccountSystemRole.revenueWage)) {
          wageCredit = true;
          break;
        }
      }
      if (!ZarManufacturedTx14Posting.isTx14SaleJournalMemo(journal.memo) &&
          !wageCredit) {
        continue;
      }
      _validateSaleJournal(store, journal);
    }
  }

  static void _validateSaleJournal(
    ZarAccountingLedgerStore store,
    ZarJournalEntry journal,
  ) {
    final event = store.events[journal.eventId];
    if (event == null ||
        event.economicType != ZarSettlementEconomicType.delivery) {
      throw const FormatException(
        'تبار TX-14 بدون رویداد تحویل معتبر است؛ بازسازی متوقف شد.',
      );
    }
    // Delivery journals are on the delivery event; the obligation event is the
    // original agreement. Resolve via movement identity.
    String? identityKey;
    for (final m in store.movements.values) {
      if (m.eventId != journal.eventId) continue;
      if (m.assetIdentity.isManufacturedPiece) {
        identityKey = m.assetIdentity.key;
        break;
      }
    }
    if (identityKey == null) {
      throw const FormatException(
        'حرکت قطعه برای سند TX-14 موجود نیست؛ بازسازی متوقف شد.',
      );
    }
    String? snapshotId;
    final memo = journal.memo ?? '';
    final snapMatch = RegExp(r'snapshot=([^;]+)').firstMatch(memo);
    if (snapMatch != null) {
      final fromMemo = (snapMatch.group(1) ?? '').trim();
      if (fromMemo.isNotEmpty) snapshotId = fromMemo;
    }
    if (snapshotId == null) {
      for (final o in store.obligations.values) {
        if (o.workspaceId != store.workspaceId) continue;
        if (o.assetIdentity.key != identityKey) continue;
        if (o.direction != ZarObligationDirection.deliver) continue;
        if ((o.pricingSnapshotId ?? '').trim().isEmpty) continue;
        snapshotId = o.pricingSnapshotId!.trim();
        break;
      }
    }
    if (snapshotId == null) {
      throw const FormatException(
        'اسنپ‌شات فروش TX-14 در تعهد موجود نیست؛ بازسازی متوقف شد.',
      );
    }
    final authority = store.manufacturedPurchaseAuthority;
    final session = store.manufacturedAuthSession;
    if (authority == null || session == null) {
      throw const FormatException(
        'مرجع اسنپ‌شات برای بازسازی TX-14 موجود نیست؛ بازسازی متوقف شد.',
      );
    }
    final snapshot = authority
        .resolveAuthoritativeBinding(
          workspaceId: store.workspaceId,
          identityKey: identityKey,
          pricingSnapshotId: snapshotId,
          actorId: session.userId,
          trustedPermissions: session,
        )
        .pricingSnapshot;
    final components = ZarManufacturedTx14Posting.componentsFromSnapshot(
      snapshot,
    );
    final goods = store.accounts.values
        .where((a) => a.workspaceId == store.workspaceId && a.code == '4100')
        .toList();
    final wage = store.accounts.values
        .where((a) => a.workspaceId == store.workspaceId && a.code == '4500')
        .toList();
    if (goods.length != 1 || wage.length != 1) {
      throw const FormatException(
        'حساب کالای ۴۱۰۰ یا اجرت ۴۵۰۰ برای بازسازی TX-14 یکتا نیست.',
      );
    }
    var goodsCredit = BigInt.zero;
    var wageCredit = BigInt.zero;
    var arDebit = BigInt.zero;
    for (final line in journal.lines) {
      if (line.accountId == goods.single.accountId) {
        goodsCredit += line.creditToman;
      }
      if (line.accountId == wage.single.accountId) {
        wageCredit += line.creditToman;
      }
      final acct = store.accounts[line.accountId];
      if (acct?.systemRole == ZarAccountSystemRole.arControl) {
        arDebit += line.debitToman;
      }
    }
    if (goodsCredit != components.goodsNetToman ||
        wageCredit != components.labourToman) {
      throw const FormatException(
        'تبار اجزای مهرشده فروش TX-14 با خطوط دفتر ناسازگار است؛ بازسازی متوقف شد.',
      );
    }
    if (arDebit < components.agreedConsiderationToman) {
      throw const FormatException(
        'طلب فروش TX-14 با مبلغ توافقی مهرشده هم‌خوان نیست.',
      );
    }
  }
}
