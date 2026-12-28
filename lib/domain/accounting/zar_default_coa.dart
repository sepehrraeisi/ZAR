import '../zar_id_generator.dart';
import 'zar_account.dart';
import 'zar_accounting_types.dart';

/// Idempotent Persian default chart for gold/FX shops.
List<ZarAccount> zarBootstrapDefaultChartOfAccounts({
  required String workspaceId,
  required Iterable<String> cashboxIds,
}) {
  final ws = workspaceId.trim();
  ZarAccount acct({
    required String code,
    required String name,
    required ZarAccountType type,
    required ZarNormalBalance normal,
    String? role,
    bool control = false,
    bool posting = true,
    String? parent,
  }) => ZarAccount(
    accountId: 'acct-$code',
    workspaceId: ws,
    code: code,
    name: name,
    accountType: type,
    normalBalance: normal,
    systemRole: role,
    controlAccount: control,
    postingAllowed: posting,
    parentAccountId: parent,
  );

  final accounts = <ZarAccount>[
    acct(
      code: '1000',
      name: 'دارایی‌ها',
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      posting: false,
      control: true,
    ),
    acct(
      code: '1100',
      name: 'صندوق‌های نقدی',
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      role: ZarAccountSystemRole.cashControl,
      control: true,
      posting: false,
      parent: 'acct-1000',
    ),
    acct(
      code: '1200',
      name: 'بانک',
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      parent: 'acct-1000',
    ),
    acct(
      code: '1300',
      name: 'ارز',
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      role: ZarAccountSystemRole.inventoryFx,
      parent: 'acct-1000',
    ),
    acct(
      code: '1400',
      name: 'موجودی طلا',
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      role: ZarAccountSystemRole.inventoryGold,
      parent: 'acct-1000',
    ),
    acct(
      code: '1410',
      name: 'موجودی نقره',
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      role: ZarAccountSystemRole.inventorySilver,
      parent: 'acct-1000',
    ),
    acct(
      code: '1420',
      name: 'موجودی سکه',
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      role: ZarAccountSystemRole.inventoryCoin,
      parent: 'acct-1000',
    ),
    acct(
      code: '1430',
      name: 'موجودی جواهر',
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      role: ZarAccountSystemRole.inventoryJewelry,
      parent: 'acct-1000',
    ),
    acct(
      code: '1500',
      name: 'حساب‌های دریافتنی',
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      role: ZarAccountSystemRole.arControl,
      control: true,
      parent: 'acct-1000',
    ),
    acct(
      code: '1600',
      name: 'پیش‌پرداخت‌ها',
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      role: ZarAccountSystemRole.supplierAdvances,
      parent: 'acct-1000',
    ),
    acct(
      code: '1900',
      name: 'سایر دارایی‌ها',
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      parent: 'acct-1000',
    ),
    acct(
      code: '2000',
      name: 'بدهی‌ها',
      type: ZarAccountType.liability,
      normal: ZarNormalBalance.credit,
      posting: false,
      control: true,
    ),
    acct(
      code: '2100',
      name: 'حساب‌های پرداختنی',
      type: ZarAccountType.liability,
      normal: ZarNormalBalance.credit,
      role: ZarAccountSystemRole.apControl,
      control: true,
      parent: 'acct-2000',
    ),
    acct(
      code: '2200',
      name: 'پیش‌دریافت‌ها',
      type: ZarAccountType.liability,
      normal: ZarNormalBalance.credit,
      role: ZarAccountSystemRole.customerAdvances,
      parent: 'acct-2000',
    ),
    acct(
      code: '2300',
      name: 'ودیعه‌ها',
      type: ZarAccountType.liability,
      normal: ZarNormalBalance.credit,
      role: ZarAccountSystemRole.customerDeposits,
      parent: 'acct-2000',
    ),
    acct(
      code: '2400',
      name: 'اسناد پرداختنی',
      type: ZarAccountType.liability,
      normal: ZarNormalBalance.credit,
      parent: 'acct-2000',
    ),
    acct(
      code: '2900',
      name: 'سایر بدهی‌ها',
      type: ZarAccountType.liability,
      normal: ZarNormalBalance.credit,
      parent: 'acct-2000',
    ),
    acct(
      code: '3000',
      name: 'حقوق مالکانه',
      type: ZarAccountType.equity,
      normal: ZarNormalBalance.credit,
      posting: false,
      control: true,
    ),
    acct(
      code: '3100',
      name: 'سرمایه',
      type: ZarAccountType.equity,
      normal: ZarNormalBalance.credit,
      role: ZarAccountSystemRole.capital,
      parent: 'acct-3000',
    ),
    acct(
      code: '3200',
      name: 'برداشت',
      type: ZarAccountType.equity,
      normal: ZarNormalBalance.debit,
      role: ZarAccountSystemRole.drawings,
      parent: 'acct-3000',
    ),
    acct(
      code: '3300',
      name: 'سود انباشته',
      type: ZarAccountType.equity,
      normal: ZarNormalBalance.credit,
      role: ZarAccountSystemRole.retainedEarnings,
      parent: 'acct-3000',
    ),
    acct(
      code: '3400',
      name: 'نتیجه دوره / افتتاحیه',
      type: ZarAccountType.equity,
      normal: ZarNormalBalance.credit,
      role: ZarAccountSystemRole.openingEquity,
      parent: 'acct-3000',
    ),
    acct(
      code: '4000',
      name: 'درآمدها',
      type: ZarAccountType.revenue,
      normal: ZarNormalBalance.credit,
      posting: false,
      control: true,
    ),
    acct(
      code: '4100',
      name: 'فروش طلا',
      type: ZarAccountType.revenue,
      normal: ZarNormalBalance.credit,
      role: ZarAccountSystemRole.revenueSales,
      parent: 'acct-4000',
    ),
    acct(
      code: '4190',
      name: 'برگشت از فروش',
      type: ZarAccountType.revenue,
      normal: ZarNormalBalance.debit,
      role: ZarAccountSystemRole.salesReturns,
      parent: 'acct-4000',
    ),
    acct(
      code: '4200',
      name: 'فروش نقره',
      type: ZarAccountType.revenue,
      normal: ZarNormalBalance.credit,
      parent: 'acct-4000',
    ),
    acct(
      code: '4300',
      name: 'فروش سکه',
      type: ZarAccountType.revenue,
      normal: ZarNormalBalance.credit,
      parent: 'acct-4000',
    ),
    acct(
      code: '4400',
      name: 'فروش ارز',
      type: ZarAccountType.revenue,
      normal: ZarNormalBalance.credit,
      parent: 'acct-4000',
    ),
    acct(
      code: '4500',
      name: 'درآمد اجرت',
      type: ZarAccountType.revenue,
      normal: ZarNormalBalance.credit,
      parent: 'acct-4000',
    ),
    acct(
      code: '4600',
      name: 'فروش جواهر',
      type: ZarAccountType.revenue,
      normal: ZarNormalBalance.credit,
      role: ZarAccountSystemRole.revenueJewelry,
      parent: 'acct-4000',
    ),
    acct(
      code: '4900',
      name: 'سایر درآمدها',
      type: ZarAccountType.revenue,
      normal: ZarNormalBalance.credit,
      parent: 'acct-4000',
    ),
    acct(
      code: '5000',
      name: 'بهای تمام‌شده',
      type: ZarAccountType.cogs,
      normal: ZarNormalBalance.debit,
      role: ZarAccountSystemRole.cogs,
      parent: null,
    ),
    acct(
      code: '6000',
      name: 'هزینه‌ها',
      type: ZarAccountType.expense,
      normal: ZarNormalBalance.debit,
      posting: false,
      control: true,
    ),
    acct(
      code: '6100',
      name: 'هزینه عملیاتی',
      type: ZarAccountType.expense,
      normal: ZarNormalBalance.debit,
      role: ZarAccountSystemRole.expenseOperating,
      parent: 'acct-6000',
    ),
    acct(
      code: '7000',
      name: 'سایر درآمدها و هزینه‌ها',
      type: ZarAccountType.otherGainLoss,
      normal: ZarNormalBalance.credit,
      posting: false,
      control: true,
    ),
  ];

  for (final cashboxId in cashboxIds) {
    final id = cashboxId.trim();
    if (id.isEmpty) continue;
    final code = '11${id.hashCode.abs() % 1000}'.padLeft(4, '1');
    accounts.add(
      ZarAccount(
        accountId: 'acct-cashbox-$id',
        workspaceId: ws,
        code: code.length > 4 ? '11${accounts.length}' : code,
        name: 'صندوق $id',
        accountType: ZarAccountType.asset,
        normalBalance: ZarNormalBalance.debit,
        parentAccountId: 'acct-1100',
        systemRole: ZarAccountSystemRole.cashbox(id),
        postingAllowed: true,
      ),
    );
  }

  // Ensure deterministic unique codes for cashboxes.
  final used = <String>{};
  for (var i = 0; i < accounts.length; i++) {
    final a = accounts[i];
    var code = a.code;
    while (!used.add(code)) {
      code = '${a.code}-$i';
    }
    if (code != a.code) {
      accounts[i] = ZarAccount(
        accountId: a.accountId,
        workspaceId: a.workspaceId,
        code: code,
        name: a.name,
        accountType: a.accountType,
        normalBalance: a.normalBalance,
        parentAccountId: a.parentAccountId,
        controlAccount: a.controlAccount,
        systemRole: a.systemRole,
        postingAllowed: a.postingAllowed,
        active: a.active,
      );
    }
  }

  return List.unmodifiable(accounts);
}

/// No-op helper to keep id generator referenced for future persisted ids.
String zarAccountingNewId(String prefix) => zarNewId(prefix);
