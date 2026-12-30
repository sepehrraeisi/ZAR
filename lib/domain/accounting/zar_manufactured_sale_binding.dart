import '../zar_domain_models.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_manufactured_piece.dart';
import 'zar_manufactured_pricing.dart';
import 'zar_manufactured_tx14_posting.dart';

/// E2-B4 sale-line binding: sealed catalog + B2 snapshot + owned SID inventory.
///
/// ACC-21 remains OPEN — hypothetical tax-inclusive preview is never recognized
/// sale consideration.
abstract final class ZarManufacturedSaleBinding {
  static void validateSaleAgreement({
    required String workspaceId,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt saleConsiderationToman,
    required ZarManufacturedPieceRecord catalogPiece,
    required ZarManufacturedPricingSnapshot pricingSnapshot,
    required ZarAccountingLedgerStore store,
  }) {
    final ws = workspaceId.trim();
    if (ws.isEmpty) {
      throw const FormatException('شناسه فضای کاری الزامی است.');
    }
    if (!asset.isManufacturedPiece) {
      throw const FormatException(
        'فروش B4 فقط برای قطعه یکتای mgold:piece مجاز است؛ SKU-WAC موکول است.',
      );
    }
    if (catalogPiece.workspaceId.trim() != ws) {
      throw const FormatException('قطعه متعلق به فضای کاری دیگری است.');
    }
    if (pricingSnapshot.workspaceId.trim() != ws) {
      throw const FormatException('اسنپ‌شات متعلق به فضای کاری دیگری است.');
    }
    if (catalogPiece.identity.key != asset.key ||
        pricingSnapshot.identityKey != asset.key) {
      throw const FormatException(
        'هویت کاتالوگ/اسنپ‌شات با خط فروش هم‌خوان نیست.',
      );
    }
    if (catalogPiece.pieceCount != 1) {
      throw const FormatException(
        'قطعه یکتا تفکیک‌ناپذیر است؛ تعداد باید دقیقاً ۱ باشد.',
      );
    }
    if (catalogPiece.ownership != ZarOwnershipKind.owned) {
      throw const FormatException(
        'فروش فقط از موجودی مالک‌شده؛ custody واجد COGS نیست.',
      );
    }

    final sealedFp = zarManufacturedSealedAttributeFingerprint(catalogPiece);
    if (sealedFp != pricingSnapshot.sealedAttributeFingerprint) {
      throw const FormatException(
        'اثرانگشت ویژگی‌های مهرشده با کاتالوگ ناسازگار است.',
      );
    }
    zarAssertPricingBoundToSealedCatalog(
      catalogPiece: catalogPiece,
      input: pricingSnapshot.pricing.policyInput,
      pricing: pricingSnapshot.pricing,
    );

    final qty = ZarExactDecimal.parse(quantity.trim());
    final sealedN = ZarExactDecimal.parse(catalogPiece.netAlloyGrams);
    if (qty.toString() != sealedN.toString()) {
      throw const FormatException(
        'مقدار توافق فروش باید برابر وزن خالص مهرشده قطعه باشد.',
      );
    }
    if (saleConsiderationToman <= BigInt.zero) {
      throw const FormatException('ملاحظهٔ فروش توافقی باید مثبت باشد.');
    }

    final preview = pricingSnapshot.pricing;
    if (preview.isHypotheticalTaxPreview ||
        preview.taxPreviewMode != ZarManufacturedTaxPreviewMode.none) {
      if (saleConsiderationToman == preview.taxInclusivePreviewToman &&
          preview.hypotheticalTaxToman > BigInt.zero) {
        throw const FormatException(
          'مبلغ پیش‌نمایش مالیات‌شمول به‌عنوان درآمد شناسایی‌شده مجاز نیست (ACC-21 باز است).',
        );
      }
    }
    if (saleConsiderationToman == preview.taxInclusivePreviewToman &&
        preview.taxInclusivePreviewToman != preview.preTaxCommercialToman) {
      throw const FormatException(
        'ملاحظهٔ فروش نمی‌تواند برابر پیش‌نمایش مالیات‌شمول غیرقراردادی باشد.',
      );
    }
    if (ZarManufacturedTx14Posting.enabled) {
      ZarManufacturedTx14Posting.assertWageAccountReady(store);
      ZarManufacturedTx14Posting.assertAgreedEqualsSealed(
        snapshot: pricingSnapshot,
        postedAmountToman: saleConsiderationToman,
        sale: true,
      );
    }

    final cashboxId = catalogPiece.cashboxId.trim();
    if (cashboxId.isEmpty) {
      throw const FormatException('مکان مهرشده قطعه برای فروش الزامی است.');
    }
    var netOwned = ZarExactDecimal.parse('0');
    for (final m in store.movements.values) {
      if (m.workspaceId != ws) continue;
      if (m.assetIdentity.key != asset.key) continue;
      if (m.ownership != ZarOwnershipKind.owned) continue;
      if (m.cashboxId.trim() != cashboxId) continue;
      netOwned = netOwned.add(ZarExactDecimal.parseSigned(m.quantityDelta));
    }
    if (netOwned.toString() != sealedN.toString() ||
        netOwned.unscaled <= BigInt.zero) {
      throw const FormatException(
        'موجودی مالک‌شده قطعه در مکان مهرشده برای فروش کافی یا هم‌خوان نیست.',
      );
    }

    final layer = store.costLayerForAsset(asset.key);
    if (layer == null ||
        layer.method != 'specific_identification' ||
        layer.carryingCostToman <= BigInt.zero) {
      throw const FormatException(
        'لایه بهای SID قابل اتکا برای فروش قطعه یافت نشد.',
      );
    }
    if (ZarExactDecimal.parse(layer.remainingQuantity).toString() !=
        sealedN.toString()) {
      throw const FormatException(
        'مقدار لایه بهای SID با قطعه مهرشده هم‌خوان نیست.',
      );
    }

    for (final o in store.obligations.values) {
      if (o.workspaceId != ws || !o.isOpen) continue;
      if (o.assetIdentity.key != asset.key) continue;
      if (o.economicKind == ZarObligationEconomicKind.executoryTrade &&
          o.direction == ZarObligationDirection.deliver) {
        throw const FormatException(
          'توافق فروش فعال برای این قطعه یکتا از قبل وجود دارد.',
        );
      }
    }
  }
}
