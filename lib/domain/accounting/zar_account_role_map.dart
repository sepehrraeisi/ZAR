import 'zar_accounting_types.dart';

/// Resolves server `accountRole` / Dart `systemRole` to durable account ids.
///
/// Must stay aligned with [zarBootstrapDefaultChartOfAccounts] and
/// `zarAccountingRoleToAccountId` in `server/pb_hooks/zar_accounting.js`.
abstract final class ZarAccountRoleMap {
  static String? accountIdForRole(String? role) {
    final r = (role ?? '').trim();
    if (r.isEmpty) return null;
    if (r.startsWith(ZarAccountSystemRole.cashboxPrefix)) {
      final id = r.substring(ZarAccountSystemRole.cashboxPrefix.length);
      if (id.isEmpty) return null;
      return 'acct-cashbox-$id';
    }
    if (r.startsWith(ZarAccountSystemRole.bankPrefix)) {
      final id = r.substring(ZarAccountSystemRole.bankPrefix.length);
      if (id.isEmpty) return null;
      return 'acct-bank-$id';
    }
    return switch (r) {
      ZarAccountSystemRole.cashControl => 'acct-1100',
      ZarAccountSystemRole.inventoryFx => 'acct-1300',
      ZarAccountSystemRole.inventoryGold => 'acct-1400',
      ZarAccountSystemRole.inventoryCoin => 'acct-1420',
      ZarAccountSystemRole.inventorySilver => 'acct-1410',
      ZarAccountSystemRole.inventoryJewelry => 'acct-1430',
      ZarAccountSystemRole.revenueJewelry => 'acct-4600',
      ZarAccountSystemRole.revenueWage => 'acct-4500',
      ZarAccountSystemRole.arControl => 'acct-1500',
      ZarAccountSystemRole.supplierAdvances => 'acct-1600',
      ZarAccountSystemRole.apControl => 'acct-2100',
      ZarAccountSystemRole.customerAdvances => 'acct-2200',
      ZarAccountSystemRole.customerDeposits => 'acct-2300',
      ZarAccountSystemRole.capital => 'acct-3100',
      ZarAccountSystemRole.drawings => 'acct-3200',
      ZarAccountSystemRole.retainedEarnings => 'acct-3300',
      ZarAccountSystemRole.openingEquity => 'acct-3400',
      ZarAccountSystemRole.revenueSales => 'acct-4100',
      ZarAccountSystemRole.salesReturns => 'acct-4190',
      ZarAccountSystemRole.cogs => 'acct-5000',
      ZarAccountSystemRole.expenseOperating => 'acct-6100',
      ZarAccountSystemRole.bankControl => 'acct-1200',
      ZarAccountSystemRole.fundsInTransit => 'acct-1250',
      ZarAccountSystemRole.posClearing => 'acct-1260',
      ZarAccountSystemRole.notesReceivable => 'acct-1510',
      ZarAccountSystemRole.notesPayable => 'acct-2400',
      ZarAccountSystemRole.merchantFeeExpense => 'acct-6110',
      _ => null,
    };
  }

  static String requireAccountId({
    String? accountId,
    String? accountRole,
  }) {
    final direct = (accountId ?? '').trim();
    if (direct.isNotEmpty) return direct;
    final resolved = accountIdForRole(accountRole);
    if (resolved == null || resolved.isEmpty) {
      throw FormatException(
        'شناسه حساب قابل تطبیق نیست (accountId/accountRole=$accountRole).',
      );
    }
    return resolved;
  }
}
