import '../../domain/industry/zar_business_profile.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/accounting/zar_accounting_types.dart';
import 'zar_financial_commands.dart';

/// Trusted permission envelope for application command/query boundaries.
///
/// Simple/Professional and industry profiles never elevate privileges.
abstract final class ZarFinancialPermissionGate {
  /// Require a bound workspace, active role, and matching actor when supplied.
  static ZarFinancialCommandResult<void> requireAccess({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    String? actorId,
    bool requireSensitiveView = false,
    bool requireManualJournal = false,
    ZarAccountingUiMode? uiMode,
    ZarBusinessProfile? profile,
  }) {
    // Presence of mode/profile must never grant rights.
    if (uiMode != null || profile != null) {
      // Explicit no-op documentation point.
    }

    final bound = permissions.workspaceId;
    if (bound == null || bound.trim().isEmpty) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'missing_workspace',
        denialFa: 'مجوز بدون workspace معتبر رد شد.',
      );
    }
    if (bound != workspaceId) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'cross_workspace',
        denialFa: 'دسترسی بین workspace مجاز نیست.',
      );
    }
    if (permissions.role == null || permissions.role!.trim().isEmpty) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'not_member',
        denialFa: 'عضویت workspace معتبر نیست.',
      );
    }
    if (actorId != null &&
        actorId.trim().isNotEmpty &&
        permissions.userId != actorId) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'actor_mismatch',
        denialFa: 'شناسهٔ عامل با مجوز هم‌خوان نیست.',
      );
    }
    if (requireSensitiveView && !permissions.canViewSensitiveFinancial) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'sensitive_denied',
        denialFa: 'مشاهدهٔ اطلاعات مالی حساس مجاز نیست.',
      );
    }
    if (requireManualJournal && !permissions.canPostManualJournal) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'manual_journal_denied',
        denialFa: 'ثبت سند دستی برای این کاربر مجاز نیست.',
      );
    }
    return ZarFinancialCommandResult.ok(null);
  }
}
