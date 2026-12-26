import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_financial_commands.dart';
import 'zar_fx_quick_add_consideration.dart';

/// Production FX Quick Add submission shared by the real shell and tests.
///
/// Agreed integer Toman is authoritative. A rounded display rate never rewrites
/// posted consideration. This is not a second writer.
class ZarFxQuickAddSubmission {
  const ZarFxQuickAddSubmission();

  ZarFinancialCommandResult<ZarQuickAddPostingSummary> submit({
    required ZarFinancialCommands cmds,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String opsDocumentId,
    required String operation,
    required String assetLabel,
    required String personId,
    required String amount,
    required String currencyCode,
    required String tomanRate,
    String? agreedTotalToman,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    String deliveredQuantity = '',
    BigInt? settledToman,
    void Function()? opsWriter,
  }) {
    final code = currencyCode.trim().toUpperCase();
    ZarFxQuickAddConsideration.trustedMinorUnitScale(code);
    final total = ZarFxQuickAddConsideration.resolveAgreedToman(
      amount: amount,
      tomanRate: tomanRate,
      totalToman: agreedTotalToman,
    );
    return cmds.postQuickAdd(
      permissions: permissions,
      workspaceId: workspaceId,
      opsDocumentId: opsDocumentId,
      operation: operation,
      assetLabel: assetLabel,
      personId: personId,
      amount: amount,
      currencyCode: code,
      goldFineness: null,
      totalToman: total,
      cashboxId: cashboxId,
      actorId: actorId,
      effectiveAt: effectiveAt,
      deliveredQuantity: deliveredQuantity,
      settledToman: settledToman,
      opsWriter: opsWriter,
    );
  }
}
