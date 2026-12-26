import '../../data/local/zar_persistent_accounting_repository.dart';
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
    final prepared = _prepareLines(coinLines);
    if (prepared.denial != null) return prepared.denial!;
    return cmds.postQuickAdd(
      permissions: permissions,
      workspaceId: workspaceId,
      opsDocumentId: opsDocumentId,
      operation: operation,
      assetLabel: 'سکه',
      personId: personId,
      amount: '${prepared.quantity}',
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

  /// Native coin receipt/delivery against an existing obligation.
  ZarFinancialCommandResult<ZarQuickAddPostingSummary> submitNativeSettlement({
    required ZarFinancialCommands cmds,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String opsDocumentId,
    required String operation,
    required String personId,
    required List<ZarCoinLine> coinLines,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    BigInt? settledToman,
    void Function()? opsWriter,
  }) {
    if (operation != 'دریافت' && operation != 'تحویل') {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: 'تسویه بومی سکه فقط دریافت یا تحویل است.',
      );
    }
    final prepared = _prepareLines(coinLines);
    if (prepared.denial != null) return prepared.denial!;
    return cmds.postQuickAdd(
      permissions: permissions,
      workspaceId: workspaceId,
      opsDocumentId: opsDocumentId,
      operation: operation,
      assetLabel: 'سکه',
      personId: personId,
      amount: '${prepared.quantity}',
      currencyCode: null,
      goldFineness: coinLines.first.coinTypeId,
      totalToman: null,
      cashboxId: cashboxId,
      actorId: actorId,
      effectiveAt: effectiveAt,
      deliveredQuantity: '${prepared.quantity}',
      settledToman: settledToman,
      opsWriter: opsWriter,
    );
  }

  ({int quantity, ZarFinancialCommandResult<ZarQuickAddPostingSummary>? denial})
  _prepareLines(List<ZarCoinLine> coinLines) {
    if (coinLines.isEmpty) {
      return (
        quantity: 0,
        denial: ZarFinancialCommandResult.denied(
          denialCode: 'domain_rejected',
          denialFa: 'سطر سکه را کامل کنید.',
        ),
      );
    }
    final typeIds = {for (final line in coinLines) line.coinTypeId};
    if (typeIds.length != 1) {
      return (
        quantity: 0,
        denial: ZarFinancialCommandResult.denied(
          denialCode: 'domain_rejected',
          denialFa: 'هر ثبت مالی سکه باید یک هویت کاتالوگ داشته باشد.',
        ),
      );
    }
    var qty = 0;
    for (final line in coinLines) {
      if (line.quantity <= 0) {
        return (
          quantity: 0,
          denial: ZarFinancialCommandResult.denied(
            denialCode: 'domain_rejected',
            denialFa: 'تعداد سکه باید عدد صحیح مثبت باشد.',
          ),
        );
      }
      qty += line.quantity;
    }
    return (quantity: qty, denial: null);
  }
}

/// Shared production operational child-line writer used by the shell and tests.
/// Posts no journals.
abstract final class ZarCoinProductionOpsPersistence {
  static void writeDeal({
    required ZarPersistentAccountingRepository repo,
    required String id,
    required String businessId,
    required String type,
    required String personId,
    required DateTime eventAt,
    required String actorId,
    required int nowMicros,
    required int totalToman,
    required List<ZarCoinLine> lines,
    String? cashboxId,
    String? note,
    List<({String method, int unitPriceToman, int rowTotalToman})>? priced,
  }) {
    repo.insertOpsDealRaw(
      id: id,
      businessId: businessId,
      type: type,
      personId: personId,
      assetType: 'coin',
      dealAtMicros: eventAt.microsecondsSinceEpoch,
      status: 'active',
      createdBy: actorId,
      createdAtMicros: nowMicros,
      updatedAtMicros: nowMicros,
      pricingKind: 'coin',
      totalToman: totalToman,
      note: note,
      cashboxId: cashboxId,
    );
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final row = priced != null && priced.length > i ? priced[i] : null;
      repo.insertOpsDealCoinLineRaw(
        dealId: id,
        lineId: line.id,
        position: i,
        coinTypeId: line.coinTypeId,
        coinTypeNameSnapshot: line.coinTypeNameSnapshot,
        quantity: line.quantity,
        pricingMethod: row?.method ?? ZarCoinPricingMethod.perPiece.name,
        unitPriceToman: row?.unitPriceToman ?? 0,
        rowTotalToman: row?.rowTotalToman ?? 0,
        weightPerPieceGrams: line.weightPerPieceGrams,
        fineness: line.fineness,
      );
    }
  }

  static void writeSettlement({
    required ZarPersistentAccountingRepository repo,
    required String id,
    required String businessId,
    required String personId,
    required String direction,
    required DateTime eventAt,
    required String actorId,
    required int nowMicros,
    required List<ZarCoinLine> lines,
    String? cashboxId,
    String? note,
  }) {
    repo.insertOpsSettlementRaw(
      id: id,
      businessId: businessId,
      personId: personId,
      direction: direction,
      assetType: 'coin',
      scheduledAtMicros: eventAt.microsecondsSinceEpoch,
      hasTime: true,
      status: 'open',
      note: note,
      createdBy: actorId,
      createdAtMicros: nowMicros,
      updatedAtMicros: nowMicros,
      cashboxId: cashboxId,
    );
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      repo.insertOpsSettlementCoinLineRaw(
        settlementId: id,
        lineId: line.id,
        position: i,
        coinTypeId: line.coinTypeId,
        coinTypeNameSnapshot: line.coinTypeNameSnapshot,
        quantity: line.quantity,
        weightPerPieceGrams: line.weightPerPieceGrams,
        fineness: line.fineness,
      );
    }
  }
}
