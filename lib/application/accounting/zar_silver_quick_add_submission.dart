import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/zar_domain_models.dart';
import 'zar_financial_commands.dart';

/// Production silver Quick Add submission shared by the real shell and tests.
///
/// Agreed integer Toman is authoritative. Visible 925 prefill is allowed only
/// when [silverFinenessConfirmed] is true.
class ZarSilverQuickAddSubmission {
  const ZarSilverQuickAddSubmission();

  /// Exact agreed silver Toman. Fractional explicit consideration fail-closes;
  /// it is never discarded in favour of the rounded preview.
  static BigInt postedTradeToman({
    required String? agreedTotalToman,
    required BigInt previewFallback,
  }) {
    final raw = (agreedTotalToman ?? '').trim();
    if (raw.isEmpty) return previewFallback;
    final agreed = normalizeDecimal(raw);
    if (agreed.contains('.') &&
        RegExp(r'[1-9]').hasMatch(agreed.split('.').last)) {
      throw const FormatException(
        'مبلغ توافق‌شده نقره باید تومان صحیح باشد.',
      );
    }
    return BigInt.parse(agreed.split('.').first);
  }

  /// Shared production callback used by the Phase A.2 shell and widget witnesses.
  ZarFinancialCommandResult<ZarQuickAddPostingSummary> submitPostedTrade({
    required ZarFinancialCommands cmds,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String opsDocumentId,
    required String operation,
    required String personId,
    required String quantityGrams,
    required String fineness,
    required bool silverFinenessConfirmed,
    String? silverConfirmedFineness,
    required String? agreedTotalToman,
    required BigInt previewFallback,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    String deliveredQuantity = '',
    BigInt? settledToman,
    void Function()? opsWriter,
  }) {
    final total = postedTradeToman(
      agreedTotalToman: agreedTotalToman,
      previewFallback: previewFallback,
    );
    return submit(
      cmds: cmds,
      permissions: permissions,
      workspaceId: workspaceId,
      opsDocumentId: opsDocumentId,
      operation: operation,
      personId: personId,
      quantityGrams: quantityGrams,
      fineness: fineness,
      silverFinenessConfirmed: silverFinenessConfirmed,
      silverConfirmedFineness: silverConfirmedFineness,
      totalToman: total,
      cashboxId: cashboxId,
      actorId: actorId,
      effectiveAt: effectiveAt,
      deliveredQuantity: deliveredQuantity,
      settledToman: settledToman,
      opsWriter: opsWriter,
    );
  }

  ZarFinancialCommandResult<ZarQuickAddPostingSummary> submit({
    required ZarFinancialCommands cmds,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String opsDocumentId,
    required String operation,
    required String personId,
    required String quantityGrams,
    required String fineness,
    required bool silverFinenessConfirmed,
    String? silverConfirmedFineness,
    required BigInt? totalToman,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    String deliveredQuantity = '',
    BigInt? settledToman,
    void Function()? opsWriter,
  }) {
    try {
      ZarSilverIdentityGate.requireExplicitFinenessInput(fineness);
      final confirmedIdentity = (silverConfirmedFineness ?? fineness).trim();
      ZarSilverIdentityGate.requireConfirmedFineness(
        asset: ZarAssetIdentity.silver(fineness: fineness),
        confirmed:
            silverFinenessConfirmed && confirmedIdentity == fineness.trim(),
      );
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'silver_fineness_unconfirmed',
        denialFa: e.message,
      );
    }
    return cmds.postQuickAdd(
      permissions: permissions,
      workspaceId: workspaceId,
      opsDocumentId: opsDocumentId,
      operation: operation,
      assetLabel: 'نقره',
      personId: personId,
      amount: quantityGrams,
      currencyCode: null,
      goldFineness: fineness,
      totalToman: totalToman,
      cashboxId: cashboxId,
      actorId: actorId,
      effectiveAt: effectiveAt,
      deliveredQuantity: deliveredQuantity,
      settledToman: settledToman,
      silverFinenessConfirmed: silverFinenessConfirmed,
      opsWriter: opsWriter,
    );
  }

  ZarFinancialCommandResult<ZarQuickAddPostingSummary> submitNativeSettlement({
    required ZarFinancialCommands cmds,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String opsDocumentId,
    required String operation,
    required String personId,
    required String quantityGrams,
    required String fineness,
    required bool silverFinenessConfirmed,
    String? silverConfirmedFineness,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    BigInt? settledToman,
    void Function()? opsWriter,
  }) {
    if (operation != 'دریافت' && operation != 'تحویل') {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: 'تسویه بومی نقره فقط دریافت یا تحویل است.',
      );
    }
    return submit(
      cmds: cmds,
      permissions: permissions,
      workspaceId: workspaceId,
      opsDocumentId: opsDocumentId,
      operation: operation,
      personId: personId,
      quantityGrams: quantityGrams,
      fineness: fineness,
      silverFinenessConfirmed: silverFinenessConfirmed,
      silverConfirmedFineness: silverConfirmedFineness,
      totalToman: null,
      cashboxId: cashboxId,
      actorId: actorId,
      effectiveAt: effectiveAt,
      deliveredQuantity: quantityGrams,
      settledToman: settledToman,
      opsWriter: opsWriter,
    );
  }
}
