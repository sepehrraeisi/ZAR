import 'zar_accounting_feature_flags.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_manufactured_pricing.dart';
import 'zar_trade_obligation.dart';

/// E2-TX-14 manufactured unique-piece wage/discount posting contract.
///
/// Reuses the accepted B2 sealed snapshot. Does not redesign the calculator.
/// TX-14 split posting is DEV-gated; accepted B3/B4 one-amount posting remains
/// when the flag is off.
class ZarManufacturedTx14Components {
  const ZarManufacturedTx14Components({
    required this.materialToman,
    required this.nonMetalToman,
    required this.labourToman,
    required this.markupToman,
    required this.discountToman,
    required this.goodsGrossToman,
    required this.goodsNetToman,
    required this.preDiscountToman,
    required this.preTaxCommercialToman,
    required this.agreedConsiderationToman,
    required this.pricingSnapshotId,
    required this.policyVersion,
    required this.identityKey,
    required this.workspaceId,
  });

  final BigInt materialToman;
  final BigInt nonMetalToman;
  final BigInt labourToman;
  final BigInt markupToman;
  final BigInt discountToman;
  final BigInt goodsGrossToman;
  final BigInt goodsNetToman;
  final BigInt preDiscountToman;
  final BigInt preTaxCommercialToman;
  final BigInt agreedConsiderationToman;
  final String pricingSnapshotId;
  final String policyVersion;
  final String identityKey;
  final String workspaceId;

  String lineageMemo({String? originalEventId}) {
    final parts = <String>[
      'tx14:1',
      'material=$materialToman',
      'nonMetal=$nonMetalToman',
      'labour=$labourToman',
      'markup=$markupToman',
      'discount=$discountToman',
      'goodsGross=$goodsGrossToman',
      'goodsNet=$goodsNetToman',
      'preTax=$preTaxCommercialToman',
      'agreed=$agreedConsiderationToman',
      'snapshot=$pricingSnapshotId',
      'policy=$policyVersion',
      'piece=$identityKey',
    ];
    if (originalEventId != null && originalEventId.trim().isNotEmpty) {
      parts.add('original=${originalEventId.trim()}');
    }
    return parts.join(';');
  }

  List<String> persianConfirmationLines() => [
        'مبلغ کالا: $goodsGrossToman تومان',
        'اجرت: $labourToman تومان',
        'سود افزوده: $markupToman تومان',
        'تخفیف: $discountToman تومان',
        'مبلغ توافقی نهایی: $agreedConsiderationToman تومان',
      ];
}

abstract final class ZarManufacturedTx14Posting {
  static bool get enabled =>
      ZarAccountingFeatureFlags.manufacturedWageDiscountPostingEnabled;

  static const activatePolicyVersion = 'tx14-dev-v1';

  static void rejectDeferredPostAcquisitionCost(Map<String, Object?> payload) {
    const keys = [
      'postAcquisitionCostToman',
      'workshopCostToman',
      'capitalizeLandedCost',
      'landedCostToman',
    ];
    for (final key in keys) {
      if (payload.containsKey(key) && payload[key] != null) {
        throw const FormatException(
          'سرمایه‌ای‌کردن هزینه پس از تحصیل بدون سیاست مصوب مردود است.',
        );
      }
    }
  }

  static ZarManufacturedTx14Components componentsFromSnapshot(
    ZarManufacturedPricingSnapshot snapshot,
  ) {
    final pricing = snapshot.pricing;
    final material = pricing.materialRefToman;
    final nonMetal = pricing.nonMetalCommercialToman;
    final labour = pricing.labourToman;
    final markup = pricing.markupToman;
    final discount = pricing.discountToman;
    final goodsGross = material + nonMetal + markup;
    final preDiscount = goodsGross + labour;
    final goodsNet = goodsGross - discount;
    final agreed = goodsNet + labour;
    if (material < BigInt.zero ||
        nonMetal < BigInt.zero ||
        labour < BigInt.zero ||
        markup < BigInt.zero ||
        discount < BigInt.zero) {
      throw const FormatException('اجزای قیمت مهرشده نامعتبر است.');
    }
    if (discount > goodsGross) {
      throw const FormatException(
        'تخفیف فروش فقط به مجموع اجزای کالا تخصیص می‌شود و نباید از کالا بیشتر باشد.',
      );
    }
    if (goodsNet < BigInt.zero) {
      throw const FormatException('درآمد کالای منفی مجاز نیست.');
    }
    if (agreed <= BigInt.zero) {
      throw const FormatException('مبلغ توافقی صفر یا منفی مردود است.');
    }
    if (pricing.preTaxCommercialToman != agreed ||
        pricing.preTaxCommercialToman != preDiscount - discount) {
      throw const FormatException(
        'مبلغ پیش‌مالیات مهرشده با اجزای کالا و اجرت هم‌خوان نیست.',
      );
    }
    return ZarManufacturedTx14Components(
      materialToman: material,
      nonMetalToman: nonMetal,
      labourToman: labour,
      markupToman: markup,
      discountToman: discount,
      goodsGrossToman: goodsGross,
      goodsNetToman: goodsNet,
      preDiscountToman: preDiscount,
      preTaxCommercialToman: pricing.preTaxCommercialToman,
      agreedConsiderationToman: agreed,
      pricingSnapshotId: snapshot.snapshotId,
      policyVersion: pricing.pricingPolicyVersion,
      identityKey: snapshot.identityKey,
      workspaceId: snapshot.workspaceId,
    );
  }

  static void assertAgreedEqualsSealed({
    required ZarManufacturedPricingSnapshot snapshot,
    required BigInt postedAmountToman,
    required bool sale,
  }) {
    final components = componentsFromSnapshot(snapshot);
    final preview = snapshot.pricing;
    if (preview.isHypotheticalTaxPreview ||
        preview.taxPreviewMode != ZarManufacturedTaxPreviewMode.none) {
      if (postedAmountToman == preview.taxInclusivePreviewToman &&
          preview.hypotheticalTaxToman > BigInt.zero) {
        throw const FormatException(
          'ثبت مبلغ شامل مالیات پیش‌نمایش ممنوع است؛ بدهی مالیاتی ایجاد نمی‌شود.',
        );
      }
    }
    if (postedAmountToman == preview.taxInclusivePreviewToman &&
        preview.taxInclusivePreviewToman != preview.preTaxCommercialToman) {
      throw const FormatException(
        'ثبت مبلغ شامل مالیات پیش‌نمایش ممنوع است.',
      );
    }
    if (postedAmountToman != components.agreedConsiderationToman) {
      throw FormatException(
        sale
            ? 'مبلغ توافقی فروش باید دقیقاً برابر مبلغ پیش‌مالیات مهرشده باشد.'
            : 'مبلغ توافقی خرید باید دقیقاً برابر بهای تحصیل خالص مهرشده باشد.',
      );
    }
  }

  static ZarManufacturedPricingSnapshot requireAuthoritativeSnapshot({
    required ZarAccountingLedgerStore store,
    required String workspaceId,
    required String identityKey,
    required String pricingSnapshotId,
    required String actorId,
  }) {
    final authority = store.manufacturedPurchaseAuthority;
    final session = store.manufacturedAuthSession;
    if (authority == null || session == null) {
      throw const FormatException(
        'مرجع معتبر اسنپ‌شات برای ثبت TX-14 پیکربندی نشده است.',
      );
    }
    final resolved = authority.resolveAuthoritativeBinding(
      workspaceId: workspaceId,
      identityKey: identityKey,
      pricingSnapshotId: pricingSnapshotId,
      actorId: actorId,
      trustedPermissions: session,
    );
    return resolved.pricingSnapshot;
  }

  static ZarManufacturedTx14Components requireSaleDeliveryComponents({
    required ZarAccountingLedgerStore store,
    required ZarTradeObligation assetObl,
    required String actorId,
  }) {
    final snapshotId = (assetObl.pricingSnapshotId ?? '').trim();
    if (snapshotId.isEmpty) {
      throw const FormatException(
        'تبار اسنپ‌شات فروش مصنوعات برای ثبت اجرت/تخفیف موجود نیست.',
      );
    }
    store.ensureManufacturedWageRevenueAccount();
    final snapshot = requireAuthoritativeSnapshot(
      store: store,
      workspaceId: assetObl.workspaceId,
      identityKey: assetObl.assetIdentity.key,
      pricingSnapshotId: snapshotId,
      actorId: actorId,
    );
    final components = componentsFromSnapshot(snapshot);
    final agreed = BigInt.parse(
      assetObl.totalConsiderationToman ??
          (throw const FormatException(
            'مبلغ فروش برای شناسایی درآمد موجود نیست.',
          )),
    );
    assertAgreedEqualsSealed(
      snapshot: snapshot,
      postedAmountToman: agreed,
      sale: true,
    );
    return components;
  }

  static void assertWageAccountReady(ZarAccountingLedgerStore store) {
    final wage = store.requireManufacturedWageRevenueAccount();
    if (wage.workspaceId != store.workspaceId ||
        wage.code != '4500' ||
        wage.accountId != 'acct-4500' ||
        wage.accountType != ZarAccountType.revenue ||
        wage.normalBalance != ZarNormalBalance.credit ||
        !wage.postingAllowed ||
        !wage.active) {
      throw const FormatException(
        'حساب درآمد اجرت ۴۵۰۰ ناسازگار است؛ ثبت مسدود شد.',
      );
    }
  }

  static bool isTx14SaleJournalMemo(String? memo) {
    return (memo ?? '').contains('tx14:1');
  }
}

/// Exact commercial evidence confirmed by the user before manufactured posting.
class ZarManufacturedQuickAddConfirmation {
  const ZarManufacturedQuickAddConfirmation({
    required this.workspaceId,
    required this.identityKey,
    required this.pricingSnapshotId,
    required this.contentFingerprint,
    required this.agreedConsiderationToman,
    required this.components,
  });

  final String workspaceId;
  final String identityKey;
  final String pricingSnapshotId;
  final String contentFingerprint;
  final BigInt agreedConsiderationToman;
  final ZarManufacturedTx14Components components;

  List<String> persianConfirmationLines() =>
      components.persianConfirmationLines();
}
