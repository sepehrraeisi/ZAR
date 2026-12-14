import '../accounting/zar_asset_identity.dart';
import 'zar_business_profile.dart';
import 'zar_feature_registry.dart';
import 'zar_industry_trading_eligibility.dart';
import 'zar_industry_types.dart';
import 'zar_report_configuration.dart';
import 'zar_trade_form_configuration.dart';
import 'zar_workspace_capabilities.dart';

/// Resolves adaptive UI configuration from a [ZarBusinessProfile].
/// Accounting posting is never routed through this class.
abstract final class ZarAdaptiveExperience {
  static ZarTradeFormConfiguration tradeFormForBuy(
    ZarBusinessProfile profile, {
    List<ZarAssetIdentity>? eligibleAssets,
    Set<ZarBusinessActivity>? operationalActivities,
  }) {
    return _tradeForm(
      profile,
      intent: _TradeIntent.buy,
      eligibleAssets: eligibleAssets,
      operationalActivities: operationalActivities,
    );
  }

  static ZarTradeFormConfiguration tradeFormForSell(
    ZarBusinessProfile profile, {
    List<ZarAssetIdentity>? eligibleAssets,
    Set<ZarBusinessActivity>? operationalActivities,
  }) {
    return _tradeForm(
      profile,
      intent: _TradeIntent.sell,
      eligibleAssets: eligibleAssets,
      operationalActivities: operationalActivities,
    );
  }

  static ZarReportConfiguration reports(ZarBusinessProfile profile) =>
      ZarReportConfiguration.resolve(profile.capabilities);

  static ZarTradeFormConfiguration _tradeForm(
    ZarBusinessProfile profile, {
    required _TradeIntent intent,
    List<ZarAssetIdentity>? eligibleAssets,
    Set<ZarBusinessActivity>? operationalActivities,
  }) {
    final caps = profile.capabilities;
    final operational =
        operationalActivities ?? caps.operationalActivities;
    final candidates =
        eligibleAssets ??
        ZarIndustryTradingEligibility.eligibleNewTradingAssets(
          capabilities: caps,
          operationalActivities: operational,
        );

    final prefKey = intent == _TradeIntent.buy
        ? profile.userPreferences.defaultBuyAssetKey
        : profile.userPreferences.defaultSellAssetKey;

    ZarAssetIdentity? prefilled;
    var skipPicker = false;
    if (candidates.isEmpty) {
      return ZarTradeFormConfiguration(
        visibleFields: const {
          ZarTradeFormField.person,
          ZarTradeFormField.cashbox,
        },
        hiddenFields: Set.of(ZarTradeFormField.values).difference({
          ZarTradeFormField.person,
          ZarTradeFormField.cashbox,
        }),
        prefilledAsset: null,
        skipAssetPicker: true,
        terminologyTag: 'unavailable',
      );
    }
    if (candidates.length == 1) {
      prefilled = candidates.single;
      skipPicker = true;
    } else if (prefKey != null) {
      for (final a in candidates) {
        if (a.key == prefKey) {
          prefilled = a;
          break;
        }
      }
    }
    if (prefilled == null) {
      final def = caps.tradingAssets.defaultTradingAssetKey;
      if (def != null) {
        for (final a in candidates) {
          if (a.key == def) {
            prefilled = a;
            break;
          }
        }
      }
    }
    if (prefilled != null && !candidates.any((a) => a.key == prefilled!.key)) {
      prefilled = null;
    }

    final visible = <ZarTradeFormField>{
      ZarTradeFormField.person,
      ZarTradeFormField.cashbox,
      ZarTradeFormField.cashToman,
      ZarTradeFormField.unitPriceToman,
    };
    final hidden = <ZarTradeFormField>{};

    final opCore = operational.intersection(ZarBusinessActivityCore.tradingSix);
    final onlyFx =
        opCore.length == 1 && opCore.single == ZarBusinessActivity.currencyFx;
    final onlyMelted =
        opCore.length == 1 && opCore.single == ZarBusinessActivity.meltedGold;
    final focusesCurrency =
        onlyFx ||
        (prefilled != null && prefilled.key.startsWith('currency:'));
    final focusesGold =
        onlyMelted ||
        (prefilled != null && prefilled.key.startsWith('gold:'));

    // Configured-but-unimplemented industries must not show generic gold/FX as ready.
    final hasReadyFx = ZarFeatureRegistry.isActivityReady(
      ZarBusinessActivity.currencyFx,
    ) &&
        operational.contains(ZarBusinessActivity.currencyFx);
    final hasReadyMelted = ZarFeatureRegistry.isActivityReady(
      ZarBusinessActivity.meltedGold,
    ) &&
        operational.contains(ZarBusinessActivity.meltedGold);

    if (focusesCurrency && hasReadyFx && !hasReadyMelted) {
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

    if (focusesGold && hasReadyMelted && !hasReadyFx) {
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

    if (hasReadyFx || hasReadyMelted) {
      if (hasReadyFx) {
        visible.addAll({
          ZarTradeFormField.currencyCode,
          ZarTradeFormField.fxBuyRate,
          ZarTradeFormField.fxSellRate,
        });
      }
      if (hasReadyMelted) {
        visible.addAll({
          ZarTradeFormField.goldFineness,
          ZarTradeFormField.goldWeight,
          ZarTradeFormField.goldQuote,
          ZarTradeFormField.pricePerGram,
          ZarTradeFormField.equivalent750,
        });
      }
      hidden.addAll({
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
        terminologyTag: 'mixed',
      );
    }

    return ZarTradeFormConfiguration(
      visibleFields: const {
        ZarTradeFormField.person,
        ZarTradeFormField.cashbox,
      },
      hiddenFields: Set.of(ZarTradeFormField.values).difference({
        ZarTradeFormField.person,
        ZarTradeFormField.cashbox,
      }),
      prefilledAsset: null,
      skipAssetPicker: true,
      terminologyTag: 'unavailable',
    );
  }

  /// Assets still visible in financial reports after trading disable.
  static Set<String> financialVisibleAssetKeys(
    ZarWorkspaceCapabilities caps, {
    Set<String>? ledgerAssetKeys,
  }) =>
      ZarReportConfiguration.resolve(
        caps,
        ledgerAssetKeys: ledgerAssetKeys,
      ).assetKeysVisibleInFinancialReports;
}

enum _TradeIntent { buy, sell }
