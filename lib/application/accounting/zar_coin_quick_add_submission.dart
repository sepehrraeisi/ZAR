import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/zar_domain_models.dart';
import 'zar_financial_commands.dart';

/// Production coin Quick Add submission shared by the real shell and tests.
///
/// Agreed integer Toman is authoritative. Catalog weight/fineness stay metadata.
class ZarCoinQuickAddSubmission {
  const ZarCoinQuickAddSubmission();

  ZarFinancialCommandResult<ZarQuickAddPostingSummary> submit({
    required ZarFinancialCommands cmds,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String opsDocumentId,
    required String operation,
    required String personId,
    required List<ZarCoinLine> coinLines,
    required BigInt totalToman,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    String deliveredQuantity = '',
    BigInt? settledToman,
    void Function()? opsWriter,
  }) {
    if (coinLines.isEmpty) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: 'سطر سکه را کامل کنید.',
      );
    }
    final typeIds = {for (final line in coinLines) line.coinTypeId};
    if (typeIds.length != 1) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: 'هر ثبت مالی سکه باید یک هویت کاتالوگ داشته باشد.',
      );
    }
    var qty = 0;
    for (final line in coinLines) {
      if (line.quantity <= 0) {
        return ZarFinancialCommandResult.denied(
          denialCode: 'domain_rejected',
          denialFa: 'تعداد سکه باید عدد صحیح مثبت باشد.',
        );
      }
      qty += line.quantity;
    }
    return cmds.postQuickAdd(
      permissions: permissions,
      workspaceId: workspaceId,
      opsDocumentId: opsDocumentId,
      operation: operation,
      assetLabel: 'سکه',
      personId: personId,
      amount: '$qty',
      currencyCode: null,
      goldFineness: coinLines.first.coinTypeId,
      totalToman: totalToman,
      cashboxId: cashboxId,
      actorId: actorId,
      effectiveAt: effectiveAt,
      deliveredQuantity: deliveredQuantity,
      settledToman: settledToman,
      opsWriter: opsWriter,
    );
  }
}
