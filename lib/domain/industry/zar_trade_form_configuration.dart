import '../accounting/zar_asset_identity.dart';
import 'zar_industry_types.dart';

/// Derived trade-form shape for adaptive Quick Add (no UI widgets in P1).
class ZarTradeFormConfiguration {
  ZarTradeFormConfiguration({
    required Set<ZarTradeFormField> visibleFields,
    required Set<ZarTradeFormField> hiddenFields,
    this.prefilledAsset,
    this.skipAssetPicker = false,
    this.terminologyTag = 'generic',
  }) : visibleFields = Set.unmodifiable(visibleFields),
       hiddenFields = Set.unmodifiable(hiddenFields);

  final Set<ZarTradeFormField> visibleFields;
  final Set<ZarTradeFormField> hiddenFields;
  final ZarAssetIdentity? prefilledAsset;
  final bool skipAssetPicker;
  final String terminologyTag;

  bool shows(ZarTradeFormField field) => visibleFields.contains(field);

  bool hides(ZarTradeFormField field) => hiddenFields.contains(field);
}
