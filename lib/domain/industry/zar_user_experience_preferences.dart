import '../accounting/zar_accounting_types.dart';

/// Axis A + per-user display preferences.
/// Never grants security permissions and never mutates AccountingPolicy.
class ZarUserExperiencePreferences {
  ZarUserExperiencePreferences({
    this.experienceMode = ZarAccountingUiMode.simple,
    this.onboardingCompleted = false,
    this.defaultBuyAssetKey,
    this.defaultSellAssetKey,
    List<String>? quickAddAssetOrder,
  }) : quickAddAssetOrder = List.unmodifiable(quickAddAssetOrder ?? const []);

  final ZarAccountingUiMode experienceMode;
  final bool onboardingCompleted;
  final String? defaultBuyAssetKey;
  final String? defaultSellAssetKey;
  final List<String> quickAddAssetOrder;

  ZarUserExperiencePreferences copyWith({
    ZarAccountingUiMode? experienceMode,
    bool? onboardingCompleted,
    String? defaultBuyAssetKey,
    String? defaultSellAssetKey,
    bool clearBuyDefault = false,
    bool clearSellDefault = false,
    List<String>? quickAddAssetOrder,
  }) => ZarUserExperiencePreferences(
    experienceMode: experienceMode ?? this.experienceMode,
    onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    defaultBuyAssetKey: clearBuyDefault
        ? null
        : (defaultBuyAssetKey ?? this.defaultBuyAssetKey),
    defaultSellAssetKey: clearSellDefault
        ? null
        : (defaultSellAssetKey ?? this.defaultSellAssetKey),
    quickAddAssetOrder: quickAddAssetOrder ?? this.quickAddAssetOrder,
  );

  Map<String, Object?> toMap() => {
    'experienceMode': experienceMode.name,
    'onboardingCompleted': onboardingCompleted,
    'defaultBuyAssetKey': defaultBuyAssetKey,
    'defaultSellAssetKey': defaultSellAssetKey,
    'quickAddAssetOrder': quickAddAssetOrder,
  };

  factory ZarUserExperiencePreferences.fromMap(Map<String, Object?> map) {
    final modeRaw = map['experienceMode'] as String?;
    final mode = ZarAccountingUiMode.values.firstWhere(
      (m) => m.name == modeRaw,
      orElse: () => ZarAccountingUiMode.simple,
    );
    return ZarUserExperiencePreferences(
      experienceMode: mode,
      onboardingCompleted: map['onboardingCompleted'] as bool? ?? false,
      defaultBuyAssetKey: map['defaultBuyAssetKey'] as String?,
      defaultSellAssetKey: map['defaultSellAssetKey'] as String?,
      quickAddAssetOrder: (map['quickAddAssetOrder'] as List? ?? const [])
          .map((e) => e as String)
          .toList(),
    );
  }

  /// New users always start in Simple unless explicitly changed later.
  static ZarUserExperiencePreferences newUserDefaults() =>
      ZarUserExperiencePreferences();
}
