import '../zar_domain_models.dart';
import 'zar_asset_identity.dart';
import 'zar_manufactured_piece.dart';
import 'zar_manufactured_pricing.dart';
import 'zar_manufactured_tx14_posting.dart';

/// E2-B3 purchase-line binding: sealed catalog + immutable B2 snapshot +
/// explicit acquisition consideration (not automatic commercial preview).
///
/// ACC-21 remains OPEN — hypothetical tax-inclusive preview amounts are never
/// accepted as recognized tax-bearing purchase consideration.
abstract final class ZarManufacturedPurchaseBinding {
  /// Validates an authorized manufactured buy agreement line before posting.
  static void validatePurchaseAgreement({
    required String workspaceId,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt acquisitionConsiderationToman,
    required ZarManufacturedPieceRecord catalogPiece,
    required ZarManufacturedPricingSnapshot pricingSnapshot,
  }) {
    final ws = workspaceId.trim();
    if (ws.isEmpty) {
      throw const FormatException('شناسه فضای کاری الزامی است.');
    }
    if (!asset.isManufacturedPiece) {
      throw const FormatException(
        'تحصیل B3 فقط برای قطعه یکتای mgold:piece مجاز است؛ SKU-WAC موکول است.',
      );
    }
    if (catalogPiece.workspaceId.trim() != ws) {
      throw const FormatException('قطعه متعلق به فضای کاری دیگری است.');
    }
    if (pricingSnapshot.workspaceId.trim() != ws) {
      throw const FormatException('اسنپ‌شات متعلق به فضای کاری دیگری است.');
    }
    if (catalogPiece.identity.key != asset.key) {
      throw const FormatException(
        'هویت قطعه کاتالوگ با خط خرید هم‌خوان نیست.',
      );
    }
    if (pricingSnapshot.identityKey != asset.key) {
      throw const FormatException(
        'اسنپ‌شات قیمت به قطعهٔ دیگری پیوند خورده است.',
      );
    }
    if (catalogPiece.pieceCount != 1) {
      throw const FormatException(
        'قطعه یکتا تفکیک‌ناپذیر است؛ تعداد باید دقیقاً ۱ باشد.',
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
        'مقدار توافق خرید باید برابر وزن خالص مهرشده قطعه باشد.',
      );
    }
    if (qty.unscaled <= BigInt.zero) {
      throw const FormatException('مقدار دارایی باید مثبت باشد.');
    }

    if (acquisitionConsiderationToman <= BigInt.zero) {
      throw const FormatException('ملاحظهٔ تحصیل توافقی باید مثبت باشد.');
    }

    final preview = pricingSnapshot.pricing;
    // ACC-21 OPEN: never recognize tax-inclusive preview as purchase consideration.
    if (preview.isHypotheticalTaxPreview ||
        preview.taxPreviewMode != ZarManufacturedTaxPreviewMode.none) {
      if (acquisitionConsiderationToman == preview.taxInclusivePreviewToman &&
          preview.hypotheticalTaxToman > BigInt.zero) {
        throw const FormatException(
          'مبلغ پیش‌نمایش مالیات‌شمول به‌عنوان ملاحظهٔ تحصیل شناسایی‌شده مجاز نیست (ACC-21 باز است).',
        );
      }
    }

    // Commercial preview is advisory only — explicit acquisition may differ
    // from preTaxCommercial / contractualConsideration, but must not silently
    // equal a substituted tax-inclusive total when tax is present.
    if (acquisitionConsiderationToman == preview.taxInclusivePreviewToman &&
        preview.taxInclusivePreviewToman != preview.preTaxCommercialToman) {
      throw const FormatException(
        'ملاحظهٔ تحصیل نمی‌تواند برابر پیش‌نمایش مالیات‌شمول غیرقراردادی باشد.',
      );
    }
    if (ZarManufacturedTx14Posting.enabled) {
      ZarManufacturedTx14Posting.assertAgreedEqualsSealed(
        snapshot: pricingSnapshot,
        postedAmountToman: acquisitionConsiderationToman,
        sale: false,
      );
    }
  }

  /// Unique-piece delivery must be complete (no fractional fulfilment).
  static void assertCompleteUniquePieceReceipt({
    required ZarAssetIdentity asset,
    required String deliveryQuantity,
    required String remainingQuantity,
  }) {
    if (!asset.isManufacturedPiece) return;
    final take = ZarExactDecimal.parse(deliveryQuantity);
    final rem = ZarExactDecimal.parse(remainingQuantity);
    if (take.toString() != rem.toString()) {
      throw const FormatException(
        'تحویل جزئی قطعه یکتا مجاز نیست؛ باید کامل باشد.',
      );
    }
  }
}
