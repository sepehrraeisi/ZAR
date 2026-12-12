import '../../domain/industry/zar_business_profile.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/accounting/zar_accounting_types.dart';
import 'zar_financial_commands.dart';

/// Trusted permission envelope for application command/query boundaries.
///
/// Simple/Professional and industry profiles never elevate privileges.
/// Supported active roles: `owner`, `member` (membership-derived).
abstract final class ZarFinancialPermissionGate {
  static const supportedRoles = {'owner', 'member'};

  /// Require bound workspace, supported active role, non-empty actor match,
  /// and optional repository/writer workspace binding.
  static ZarFinancialCommandResult<void> requireAccess({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? repositoryWorkspaceId,
    bool requireSensitiveView = false,
    bool requireManualJournal = false,
    ZarAccountingUiMode? uiMode,
    ZarBusinessProfile? profile,
  }) {
    // Presence of mode/profile must never grant rights.
    if (uiMode != null || profile != null) {
      // Explicit no-op documentation point.
    }

    if (actorId.trim().isEmpty) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'missing_actor',
        denialFa: 'شناسهٔ عامل الزامی است.',
      );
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
    if (repositoryWorkspaceId != null &&
        repositoryWorkspaceId.trim().isNotEmpty &&
        repositoryWorkspaceId != workspaceId) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'repo_workspace_mismatch',
        denialFa: 'workspace مخزن با درخواست هم‌خوان نیست.',
      );
    }

    final role = permissions.role?.trim();
    if (role == null || role.isEmpty) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'not_member',
        denialFa: 'عضویت workspace معتبر نیست.',
      );
    }
    if (!supportedRoles.contains(role)) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'invalid_role',
        denialFa: 'نقش عضویت پشتیبانی نمی‌شود.',
      );
    }

    if (permissions.userId != actorId) {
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
