import '../accounting/zar_asset_identity.dart';
import 'zar_business_profile.dart';
import 'zar_industry_types.dart';
import 'zar_report_configuration.dart';
import 'zar_trade_form_configuration.dart';
import 'zar_workspace_capabilities.dart';

/// Resolves adaptive UI configuration from a [ZarBusinessProfile].
/// Accounting posting is never routed through this class.
abstract final class ZarAdaptiveExperience {
  static ZarTradeFormConfiguration tradeFormForBuy(ZarBusinessProfile profile) {
    return _tradeForm(profile, intent: _TradeIntent.buy);
  }

  static ZarTradeFormConfiguration tradeFormForSell(
    ZarBusinessProfile profile,
  ) {
    return _tradeForm(profile, intent: _TradeIntent.sell);
  }

  static ZarReportConfiguration reports(ZarBusinessProfile profile) =>
      ZarReportConfiguration.resolve(profile.capabilities);

  /// Quick-Add resolver: single active asset → skip picker and prefill.
  static ZarTradeFormConfiguration _tradeForm(
    ZarBusinessProfile profile, {
    required _TradeIntent intent,
  }) {
    final caps = profile.capabilities;
    final assets = caps.tradingAssets;
    final prefKey = intent == _TradeIntent.buy
        ? profile.userPreferences.defaultBuyAssetKey
        : profile.userPreferences.defaultSellAssetKey;

    ZarAssetIdentity? prefilled;
    var skipPicker = false;
    if (assets.isSingle) {
      prefilled = assets.identities.single;
      skipPicker = true;
    } else if (prefKey != null) {
      for (final a in assets.identities) {
        if (a.key == prefKey) {
          prefilled = a;
          break;
        }
      }
    }
    prefilled ??= assets.defaultOrOnly;

    final visible = <ZarTradeFormField>{
      ZarTradeFormField.person,
      ZarTradeFormField.cashbox,
      ZarTradeFormField.cashToman,
      ZarTradeFormField.unitPriceToman,
    };
    final hidden = <ZarTradeFormField>{};

    final focusesCurrency =
        caps.isCurrencyFocused ||
        (prefilled != null && prefilled.key.startsWith('currency:'));
    final focusesGold =
        caps.isMeltedGoldFocused ||
        (prefilled != null && prefilled.key.startsWith('gold:'));

    if (focusesCurrency && !caps.hasActivity(ZarBusinessActivity.meltedGold)) {
      visible.addAll({
        ZarTradeFormField.currencyCode,
        ZarTradeFormField.fxBuyRate,
        ZarTradeFormField.fxSellRate,
      });
      hidden.addAll({
        ZarTradeFormField.goldFineness,
        ZarTradeFormField.goldWeight,
        ZarTradeFormField.goldQuote,
        ZarTradeFormField.pricePerGram,
        ZarTradeFormField.equivalent750,
        ZarTradeFormField.jewelryPieceId,
        ZarTradeFormField.jewelryGrossWeight,
        ZarTradeFormField.jewelryNetMetalWeight,
        ZarTradeFormField.jewelryStone,
        ZarTradeFormField.jewelryWage,
        ZarTradeFormField.silverFineness,
        ZarTradeFormField.silverWeight,
        ZarTradeFormField.coinType,
        ZarTradeFormField.coinCount,
        ZarTradeFormField.coinIdentity,
      });
      return ZarTradeFormConfiguration(
        visibleFields: visible,
        hiddenFields: hidden,
        prefilledAsset: prefilled,
        skipAssetPicker: skipPicker,
        terminologyTag: 'currency_fx',
      );
    }

    if (focusesGold && !caps.hasActivity(ZarBusinessActivity.currencyFx)) {
      visible.addAll({
        ZarTradeFormField.goldFineness,
        ZarTradeFormField.goldWeight,
        ZarTradeFormField.goldQuote,
        ZarTradeFormField.pricePerGram,
        ZarTradeFormField.equivalent750,
      });
      hidden.addAll({
        ZarTradeFormField.currencyCode,
        ZarTradeFormField.fxBuyRate,
        ZarTradeFormField.fxSellRate,
        ZarTradeFormField.jewelryPieceId,
        ZarTradeFormField.jewelryGrossWeight,
        ZarTradeFormField.jewelryNetMetalWeight,
        ZarTradeFormField.jewelryStone,
        ZarTradeFormField.jewelryWage,
        ZarTradeFormField.coinType,
        ZarTradeFormField.coinCount,
        ZarTradeFormField.coinIdentity,
      });
      return ZarTradeFormConfiguration(
        visibleFields: visible,
        hiddenFields: hidden,
        prefilledAsset: prefilled,
        skipAssetPicker: skipPicker,
        terminologyTag: 'melted_gold',
      );
    }

    // Mixed / custom: show union of ready modules only; still hide jewelry roadmap.
    visible.addAll({
      ZarTradeFormField.currencyCode,
      ZarTradeFormField.fxBuyRate,
      ZarTradeFormField.fxSellRate,
      ZarTradeFormField.goldFineness,
      ZarTradeFormField.goldWeight,
      ZarTradeFormField.goldQuote,
      ZarTradeFormField.pricePerGram,
      ZarTradeFormField.equivalent750,
    });
    hidden.addAll({
      ZarTradeFormField.jewelryPieceId,
      ZarTradeFormField.jewelryGrossWeight,
      ZarTradeFormField.jewelryNetMetalWeight,
      ZarTradeFormField.jewelryStone,
      ZarTradeFormField.jewelryWage,
    });
    return ZarTradeFormConfiguration(
      visibleFields: visible,
      hiddenFields: hidden,
      prefilledAsset: prefilled,
      skipAssetPicker: skipPicker,
      terminologyTag: 'mixed',
    );
  }

  /// Assets still visible in financial reports after trading disable.
  static Set<String> financialVisibleAssetKeys(ZarWorkspaceCapabilities caps) =>
      ZarReportConfiguration.resolve(caps).assetKeysVisibleInFinancialReports;
}

enum _TradeIntent { buy, sell }
