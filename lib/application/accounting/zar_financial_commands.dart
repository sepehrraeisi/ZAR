import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_business_profile.dart';
import '../../domain/industry/zar_security_permissions.dart';

/// Denial / success envelope for gated financial commands.
class ZarFinancialCommandResult<T> {
  const ZarFinancialCommandResult._({
    required this.allowed,
    this.value,
    this.denialCode,
    this.denialFa,
  });

  factory ZarFinancialCommandResult.ok(T value) =>
      ZarFinancialCommandResult._(allowed: true, value: value);

  factory ZarFinancialCommandResult.denied({
    required String denialCode,
    required String denialFa,
  }) =>
      ZarFinancialCommandResult._(
        allowed: false,
        denialCode: denialCode,
        denialFa: denialFa,
      );

  final bool allowed;
  final T? value;
  final String? denialCode;
  final String? denialFa;
}

/// Application write ports — wrap existing live writer / Quick Add bridge.
///
/// Permission bits alone are not proof of full manual journal product
/// functionality; [assertManualJournalAllowed] only gates the command surface.
class ZarFinancialCommands {
  ZarFinancialCommands({
    required this.writer,
    ZarQuickAddCanonicalBridge? quickAdd,
  }) : quickAdd = quickAdd ?? ZarQuickAddCanonicalBridge(writer);

  final ZarCanonicalLiveWriter writer;
  final ZarQuickAddCanonicalBridge quickAdd;

  /// Cross-workspace + role gate shared by sensitive writes.
  static ZarFinancialCommandResult<void> assertWorkspaceAccess({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
  }) {
    if (permissions.workspaceId != null &&
        permissions.workspaceId != workspaceId) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'cross_workspace',
        denialFa: 'دسترسی بین workspace مجاز نیست.',
      );
    }
    if (permissions.role == null) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'not_member',
        denialFa: 'عضویت workspace معتبر نیست.',
      );
    }
    return ZarFinancialCommandResult.ok(null);
  }

  /// Manual journal / adjustment gate (ACC-11 surface).
  ///
  /// Simple/Professional UI mode must never elevate this permission.
  static ZarFinancialCommandResult<void> assertManualJournalAllowed({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    ZarAccountingUiMode? uiMode,
    ZarBusinessProfile? profile,
  }) {
    final access = assertWorkspaceAccess(
      permissions: permissions,
      workspaceId: workspaceId,
    );
    if (!access.allowed) return access;
    // Experience / profile cannot elevate.
    if (uiMode != null || profile != null) {
      // Explicit no-op: presence of mode/profile does not grant rights.
    }
    if (!permissions.canPostManualJournal) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'manual_journal_denied',
        denialFa: 'ثبت سند دستی برای این کاربر مجاز نیست.',
      );
    }
    return ZarFinancialCommandResult.ok(null);
  }

  ZarFinancialCommandResult<ZarPostingReceipt> postManualJournalReversal({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required ZarJournalEntry original,
    required String actorId,
    required DateTime effectiveAt,
    required String idempotencyKey,
    ZarAccountingUiMode? uiMode,
    ZarBusinessProfile? profile,
  }) {
    final gate = assertManualJournalAllowed(
      permissions: permissions,
      workspaceId: workspaceId,
      uiMode: uiMode,
      profile: profile,
    );
    if (!gate.allowed) {
      return ZarFinancialCommandResult.denied(
        denialCode: gate.denialCode!,
        denialFa: gate.denialFa!,
      );
    }
    if (original.workspaceId != workspaceId) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'cross_workspace',
        denialFa: 'سند متعلق به workspace دیگری است.',
      );
    }
    ZarAccountingFeatureFlags.assertWriterConfigurationLegal();
    if (!ZarAccountingFeatureFlags.foundationEnabled) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'foundation_off',
        denialFa: 'Accounting Core برای سند دستی فعال نیست.',
      );
    }
    final receipt = writer.repo.post(
      ZarPostAccountingCommand(
        workspaceId: workspaceId,
        idempotencyKey: idempotencyKey,
        actorId: actorId,
        economicType: ZarSettlementEconomicType.adjustment,
        effectiveAt: effectiveAt,
        payload: {
          'kind': 'journal_reversal',
          'reversesJournalId': original.journalId,
          'documentNumber': 'REV-${original.documentNumber}',
          'memo': 'ابطال سند ${original.documentNumber}',
        },
      ),
    );
    return ZarFinancialCommandResult.ok(receipt);
  }

  ZarPostingReceipt postPurchaseAgreement({
    required String personId,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    required String tradeId,
    String? idempotencyKey,
  }) =>
      writer.postTradeAgreement(
        personId: personId,
        side: 'buy',
        asset: asset,
        quantity: quantity,
        amountToman: amountToman,
        actorId: actorId,
        effectiveAt: effectiveAt,
        tradeId: tradeId,
        idempotencyKey: idempotencyKey,
      );

  ZarPostingReceipt postSaleAgreement({
    required String personId,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    required String tradeId,
    String? idempotencyKey,
  }) =>
      writer.postTradeAgreement(
        personId: personId,
        side: 'sell',
        asset: asset,
        quantity: quantity,
        amountToman: amountToman,
        actorId: actorId,
        effectiveAt: effectiveAt,
        tradeId: tradeId,
        idempotencyKey: idempotencyKey,
      );

  ZarPostingReceipt postDelivery({
    required String obligationId,
    required String quantity,
    required String cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    BigInt? settleAmountToman,
    String? settleCashboxId,
    String? idempotencyKey,
  }) =>
      writer.postDelivery(
        obligationId: obligationId,
        quantity: quantity,
        cashboxId: cashboxId,
        actorId: actorId,
        effectiveAt: effectiveAt,
        settleAmountToman: settleAmountToman,
        settleCashboxId: settleCashboxId,
        idempotencyKey: idempotencyKey,
      );

  ZarPostingReceipt postCollection({
    required String personId,
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? obligationId,
    String? idempotencyKey,
  }) =>
      writer.postCollection(
        personId: personId,
        cashboxId: cashboxId,
        amountToman: amountToman,
        actorId: actorId,
        effectiveAt: effectiveAt,
        obligationId: obligationId,
        idempotencyKey: idempotencyKey,
      );

  ZarPostingReceipt postPayment({
    required String personId,
    required String cashboxId,
    required BigInt amountToman,
    required String actorId,
    required DateTime effectiveAt,
    String? obligationId,
    String? idempotencyKey,
  }) =>
      writer.postPayablePayment(
        personId: personId,
        cashboxId: cashboxId,
        amountToman: amountToman,
        actorId: actorId,
        effectiveAt: effectiveAt,
        obligationId: obligationId,
        idempotencyKey: idempotencyKey,
      );

  ZarQuickAddPostingSummary postQuickAdd({
    required String opsDocumentId,
    required String operation,
    required String assetLabel,
    required String personId,
    required String amount,
    required String? currencyCode,
    required String? goldFineness,
    required BigInt? totalToman,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    String deliveredQuantity = '',
    BigInt? settledToman,
    void Function()? opsWriter,
  }) =>
      quickAdd.postFromQuickAddDraft(
        opsDocumentId: opsDocumentId,
        operation: operation,
        assetLabel: assetLabel,
        personId: personId,
        amount: amount,
        currencyCode: currencyCode,
        goldFineness: goldFineness,
        totalToman: totalToman,
        cashboxId: cashboxId,
        actorId: actorId,
        effectiveAt: effectiveAt,
        deliveredQuantity: deliveredQuantity,
        settledToman: settledToman,
        opsWriter: opsWriter,
      );
}
