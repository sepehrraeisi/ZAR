import 'zar_accounting_types.dart';

class ZarAccount {
  ZarAccount({
    required this.accountId,
    required this.workspaceId,
    required this.code,
    required this.name,
    required this.accountType,
    required this.normalBalance,
    this.parentAccountId,
    this.controlAccount = false,
    this.systemRole,
    this.postingAllowed = true,
    this.active = true,
  }) {
    if (accountId.trim().isEmpty ||
        workspaceId.trim().isEmpty ||
        code.trim().isEmpty ||
        name.trim().isEmpty) {
      throw const FormatException('شناسه، کد و نام حساب الزامی است.');
    }
  }

  final String accountId;
  final String workspaceId;
  final String code;
  final String name;
  final ZarAccountType accountType;
  final ZarNormalBalance normalBalance;
  final String? parentAccountId;
  final bool controlAccount;
  final String? systemRole;
  final bool postingAllowed;
  final bool active;

  Map<String, Object?> toMap() => {
    'accountId': accountId,
    'workspaceId': workspaceId,
    'code': code,
    'name': name,
    'accountType': accountType.name,
    'normalBalance': normalBalance.name,
    'parentAccountId': parentAccountId,
    'controlAccount': controlAccount,
    'systemRole': systemRole,
    'postingAllowed': postingAllowed,
    'active': active,
  };

  factory ZarAccount.fromMap(Map<String, Object?> map) => ZarAccount(
    accountId: map['accountId']! as String,
    workspaceId: map['workspaceId']! as String,
    code: map['code']! as String,
    name: map['name']! as String,
    accountType: ZarAccountType.values.byName(map['accountType']! as String),
    normalBalance: ZarNormalBalance.values.byName(
      map['normalBalance']! as String,
    ),
    parentAccountId: map['parentAccountId'] as String?,
    controlAccount: map['controlAccount'] as bool? ?? false,
    systemRole: map['systemRole'] as String?,
    postingAllowed: map['postingAllowed'] as bool? ?? true,
    active: map['active'] as bool? ?? true,
  );
}
