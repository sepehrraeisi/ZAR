import 'zar_account.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_default_coa.dart';

/// E2-H bank-ready chart helpers. Default predecessor CoA is unchanged.
abstract final class ZarE2hCoa {
  static const holdMessage =
      'حساب بانک/اسناد این فضای کاری با نگاشت مصوب E2-H سازگار نیست؛ تبدیل خاموش مجاز نیست.';

  static List<ZarAccount> bankReadyChart({
    required String workspaceId,
    required Iterable<String> cashboxIds,
  }) {
    final base = [
      for (final a in zarBootstrapDefaultChartOfAccounts(
        workspaceId: workspaceId,
        cashboxIds: cashboxIds,
      ))
        if (a.code == '1200')
          ZarAccount(
            accountId: a.accountId,
            workspaceId: a.workspaceId,
            code: a.code,
            name: 'کنترل بانک',
            accountType: ZarAccountType.asset,
            normalBalance: ZarNormalBalance.debit,
            parentAccountId: 'acct-1000',
            controlAccount: true,
            systemRole: ZarAccountSystemRole.bankControl,
            postingAllowed: false,
            active: true,
          )
        else if (a.code == '2400')
          ZarAccount(
            accountId: a.accountId,
            workspaceId: a.workspaceId,
            code: a.code,
            name: a.name,
            accountType: a.accountType,
            normalBalance: a.normalBalance,
            parentAccountId: a.parentAccountId,
            controlAccount: a.controlAccount,
            systemRole: ZarAccountSystemRole.notesPayable,
            postingAllowed: true,
            active: a.active,
          )
        else
          a,
    ];
    return [
      ...base,
      ...proposedAccounts(workspaceId),
    ];
  }

  static List<ZarAccount> proposedAccounts(String workspaceId) => [
    ZarAccount(
      accountId: 'acct-1250',
      workspaceId: workspaceId,
      code: '1250',
      name: 'وجوه در راه',
      accountType: ZarAccountType.asset,
      normalBalance: ZarNormalBalance.debit,
      parentAccountId: 'acct-1000',
      systemRole: ZarAccountSystemRole.fundsInTransit,
      postingAllowed: true,
    ),
    ZarAccount(
      accountId: 'acct-1260',
      workspaceId: workspaceId,
      code: '1260',
      name: 'تسویه کارتخوان',
      accountType: ZarAccountType.asset,
      normalBalance: ZarNormalBalance.debit,
      parentAccountId: 'acct-1000',
      systemRole: ZarAccountSystemRole.posClearing,
      postingAllowed: true,
    ),
    ZarAccount(
      accountId: 'acct-1510',
      workspaceId: workspaceId,
      code: '1510',
      name: 'اسناد دریافتنی',
      accountType: ZarAccountType.asset,
      normalBalance: ZarNormalBalance.debit,
      parentAccountId: 'acct-1000',
      systemRole: ZarAccountSystemRole.notesReceivable,
      postingAllowed: true,
    ),
    ZarAccount(
      accountId: 'acct-6110',
      workspaceId: workspaceId,
      code: '6110',
      name: 'کارمزد پذیرنده',
      accountType: ZarAccountType.expense,
      normalBalance: ZarNormalBalance.debit,
      parentAccountId: 'acct-6000',
      systemRole: ZarAccountSystemRole.merchantFeeExpense,
      postingAllowed: true,
    ),
  ];

  static ZarAccount bankChild({
    required String workspaceId,
    required String bankAccountId,
    required String displayName,
    required Set<String> usedCodes,
  }) {
    final id = bankAccountId.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه حساب بانکی الزامی است.');
    }
    final code = '12B$id';
    if (usedCodes.contains(code) || code == '1200') {
      throw FormatException('برخورد کد حساب بانکی: $code');
    }
    return ZarAccount(
      accountId: 'acct-bank-$id',
      workspaceId: workspaceId,
      code: code,
      name: displayName.trim().isEmpty ? 'بانک $id' : displayName.trim(),
      accountType: ZarAccountType.asset,
      normalBalance: ZarNormalBalance.debit,
      parentAccountId: 'acct-1200',
      systemRole: ZarAccountSystemRole.bank(id),
      postingAllowed: true,
    );
  }

  static bool isBankReady(ZarAccountingLedgerStore store) {
    try {
      assertCompatible(store);
      return true;
    } on FormatException {
      return false;
    }
  }

  static void assertCompatible(ZarAccountingLedgerStore store) {
    ZarAccount? byCode(String code) {
      final match = store.accounts.values.where((a) => a.code == code);
      if (match.length > 1) {
        throw const FormatException(holdMessage);
      }
      return match.isEmpty ? null : match.first;
    }

    ZarAccount? byId(String id) => store.accounts[id];
    ZarAccount? byRole(String role) {
      final match = store.accounts.values.where((a) => a.systemRole == role);
      if (match.length > 1) {
        throw const FormatException(holdMessage);
      }
      return match.isEmpty ? null : match.first;
    }

    void requireSpec({
      required String code,
      required String id,
      required String role,
      required ZarAccountType type,
      required ZarNormalBalance normal,
      required String parent,
      required bool posting,
      required bool control,
    }) {
      final account = byId(id) ?? byCode(code) ?? byRole(role);
      if (account == null) {
        throw const FormatException(holdMessage);
      }
      if (account.accountId != id ||
          account.code != code ||
          account.systemRole != role ||
          account.accountType != type ||
          account.normalBalance != normal ||
          account.parentAccountId != parent ||
          account.postingAllowed != posting ||
          account.controlAccount != control ||
          !account.active) {
        throw const FormatException(holdMessage);
      }
      if (posting && account.controlAccount) {
        throw const FormatException(holdMessage);
      }
      if (byCode(code)?.accountId != id || byRole(role)?.accountId != id) {
        throw const FormatException(holdMessage);
      }
    }

    final legacy1200 = byId('acct-1200') ?? byCode('1200');
    if (legacy1200 != null &&
        legacy1200.postingAllowed &&
        (legacy1200.systemRole ?? '').trim().isEmpty) {
      throw const FormatException(holdMessage);
    }

    requireSpec(
      code: '1200',
      id: 'acct-1200',
      role: ZarAccountSystemRole.bankControl,
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      parent: 'acct-1000',
      posting: false,
      control: true,
    );
    requireSpec(
      code: '1250',
      id: 'acct-1250',
      role: ZarAccountSystemRole.fundsInTransit,
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      parent: 'acct-1000',
      posting: true,
      control: false,
    );
    requireSpec(
      code: '1260',
      id: 'acct-1260',
      role: ZarAccountSystemRole.posClearing,
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      parent: 'acct-1000',
      posting: true,
      control: false,
    );
    requireSpec(
      code: '1510',
      id: 'acct-1510',
      role: ZarAccountSystemRole.notesReceivable,
      type: ZarAccountType.asset,
      normal: ZarNormalBalance.debit,
      parent: 'acct-1000',
      posting: true,
      control: false,
    );
    requireSpec(
      code: '2400',
      id: 'acct-2400',
      role: ZarAccountSystemRole.notesPayable,
      type: ZarAccountType.liability,
      normal: ZarNormalBalance.credit,
      parent: 'acct-2000',
      posting: true,
      control: false,
    );
    requireSpec(
      code: '6110',
      id: 'acct-6110',
      role: ZarAccountSystemRole.merchantFeeExpense,
      type: ZarAccountType.expense,
      normal: ZarNormalBalance.debit,
      parent: 'acct-6000',
      posting: true,
      control: false,
    );

    if (store.requireRole(ZarAccountSystemRole.arControl).accountId !=
        'acct-1500') {
      throw const FormatException(holdMessage);
    }
    for (final bank in store.e2hCatalog.banks.values) {
      assertBankChild(store, bank.bankAccountId);
    }
    for (final account in store.accounts.values) {
      final role = (account.systemRole ?? '').trim();
      if (!role.startsWith(ZarAccountSystemRole.bankPrefix)) continue;
      final bankId = role.substring(ZarAccountSystemRole.bankPrefix.length);
      assertBankChild(store, bankId);
    }
  }

  static void assertBankChild(
    ZarAccountingLedgerStore store,
    String bankAccountId,
  ) {
    final id = bankAccountId.trim();
    final account = store.accounts['acct-bank-$id'];
    if (account == null ||
        account.workspaceId != store.workspaceId ||
        account.code != '12B$id' ||
        account.systemRole != ZarAccountSystemRole.bank(id) ||
        account.accountType != ZarAccountType.asset ||
        account.normalBalance != ZarNormalBalance.debit ||
        account.parentAccountId != 'acct-1200' ||
        !account.postingAllowed ||
        account.controlAccount ||
        !account.active) {
      throw const FormatException(holdMessage);
    }
    final sameRole = store.accounts.values
        .where((a) => a.systemRole == ZarAccountSystemRole.bank(id))
        .length;
    final sameCode =
        store.accounts.values.where((a) => a.code == '12B$id').length;
    if (sameRole != 1 || sameCode != 1) {
      throw const FormatException(holdMessage);
    }
  }

  /// Compatible repeated initialization. Never rewrites a HOLD chart.
  static bool ensureOnStore(ZarAccountingLedgerStore store) {
    if (isBankReady(store)) return false;
    final existing1200 =
        store.accounts['acct-1200'] ??
        store.accounts.values.cast<ZarAccount?>().firstWhere(
          (a) => a?.code == '1200',
          orElse: () => null,
        );
    if (existing1200 != null &&
        existing1200.postingAllowed &&
        (existing1200.systemRole ?? '').isEmpty) {
      throw const FormatException(holdMessage);
    }
    throw const FormatException(holdMessage);
  }

  static void assertNoHistoricalPostingOnLegacy1200(
    ZarAccountingLedgerStore store,
  ) {
    final account =
        store.accounts['acct-1200'] ??
        store.accounts.values.cast<ZarAccount?>().firstWhere(
          (a) => a?.code == '1200',
          orElse: () => null,
        );
    if (account == null) return;
    if (store.journals.values.any((j) => j.workspaceId != store.workspaceId)) {
      throw const FormatException(holdMessage);
    }
    final posted = store.journals.values.any(
      (j) => j.lines.any((l) => l.accountId == account.accountId),
    );
    if (posted) {
      throw const FormatException(holdMessage);
    }
  }
}
