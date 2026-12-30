import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/zar_domain_models.dart';
import 'zar_financial_commands.dart';

/// Production jewelry Quick Add submission shared by the real shell and tests.
class ZarJewelryQuickAddSubmission {
  const ZarJewelryQuickAddSubmission();

  static BigInt postedTradeToman({
    required String? agreedTotalToman,
    required BigInt previewFallback,
  }) {
    final raw = (agreedTotalToman ?? '').trim();
    if (raw.isEmpty) {
      throw const FormatException(
        'مبلغ توافق‌شده جواهر برای ثبت معامله الزامی است.',
      );
    }
    final agreed = normalizeDecimal(raw);
    if (agreed.contains('.') &&
        RegExp(r'[1-9]').hasMatch(agreed.split('.').last)) {
      throw const FormatException(
        'مبلغ توافق‌شده جواهر باید تومان صحیح باشد.',
      );
    }
    return BigInt.parse(agreed.split('.').first);
  }

  ZarFinancialCommandResult<ZarQuickAddPostingSummary> submitPostedTrade({
    required ZarFinancialCommands cmds,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String opsDocumentId,
    required String operation,
    required String personId,
    required String pieceId,
    required String metalNetGrams,
    required String stoneCarats,
    required String metalFineness,
    required String? agreedTotalToman,
    required BigInt previewFallback,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    String? serial,
    String? certificate,
    String? sku,
    String deliveredQuantity = '',
    BigInt? settledToman,
    bool custody = false,
    void Function()? opsWriter,
  }) {
    late final BigInt total;
    try {
      total = postedTradeToman(
        agreedTotalToman: agreedTotalToman,
        previewFallback: previewFallback,
      );
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: e.message,
      );
    }
    return submit(
      cmds: cmds,
      permissions: permissions,
      workspaceId: workspaceId,
      opsDocumentId: opsDocumentId,
      operation: operation,
      personId: personId,
      pieceId: pieceId,
      metalNetGrams: metalNetGrams,
      stoneCarats: stoneCarats,
      metalFineness: metalFineness,
      totalToman: total,
      cashboxId: cashboxId,
      actorId: actorId,
      effectiveAt: effectiveAt,
      serial: serial,
      certificate: certificate,
      sku: sku,
      deliveredQuantity: deliveredQuantity,
      settledToman: settledToman,
      custody: custody,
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
    required String pieceId,
    required String metalNetGrams,
    required String stoneCarats,
    required String metalFineness,
    required BigInt? totalToman,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    String? serial,
    String? certificate,
    String? sku,
    String deliveredQuantity = '',
    BigInt? settledToman,
    bool custody = false,
    void Function()? opsWriter,
  }) {
    try {
      ZarAssetIdentity.jewelryPiece(pieceId);
      if (deliveredQuantity.trim().isNotEmpty &&
          normalizeDecimal(deliveredQuantity) != '1') {
        throw const FormatException(
          'قطعه یکتای جواهر باید تعداد دقیقاً ۱ باشد.',
        );
      }
    } on FormatException catch (e) {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: e.message,
      );
    }
    return cmds.postQuickAdd(
      permissions: permissions,
      workspaceId: workspaceId,
      opsDocumentId: opsDocumentId,
      operation: operation,
      assetLabel: 'جواهر',
      personId: personId,
      amount: '1',
      currencyCode: null,
      goldFineness: pieceId,
      totalToman: totalToman,
      cashboxId: cashboxId,
      actorId: actorId,
      effectiveAt: effectiveAt,
      deliveredQuantity: deliveredQuantity,
      settledToman: settledToman,
      jewelryMetalNetGrams: metalNetGrams,
      jewelryStoneCarats: stoneCarats,
      jewelryMetalFineness: metalFineness,
      jewelrySerial: serial,
      jewelryCertificate: certificate,
      jewelrySku: sku,
      jewelryCustody: custody,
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
    required String pieceId,
    required String metalNetGrams,
    required String stoneCarats,
    required String metalFineness,
    required String? cashboxId,
    required String actorId,
    required DateTime effectiveAt,
    BigInt? settledToman,
    bool custody = false,
    String? serial,
    String? certificate,
    String? sku,
    void Function()? opsWriter,
  }) {
    if (operation != 'دریافت' && operation != 'تحویل') {
      return ZarFinancialCommandResult.denied(
        denialCode: 'domain_rejected',
        denialFa: 'تسویه بومی جواهر فقط دریافت یا تحویل است.',
      );
    }
    return submit(
      cmds: cmds,
      permissions: permissions,
      workspaceId: workspaceId,
      opsDocumentId: opsDocumentId,
      operation: operation,
      personId: personId,
      pieceId: pieceId,
      metalNetGrams: metalNetGrams,
      stoneCarats: stoneCarats,
      metalFineness: metalFineness,
      totalToman: null,
      cashboxId: cashboxId,
      actorId: actorId,
      effectiveAt: effectiveAt,
      serial: serial,
      certificate: certificate,
      sku: sku,
      deliveredQuantity: '1',
      settledToman: settledToman,
      custody: custody,
      opsWriter: opsWriter,
    );
  }
}
