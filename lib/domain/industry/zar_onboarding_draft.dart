import '../accounting/zar_accounting_types.dart';
import '../accounting/zar_asset_identity.dart';
import 'zar_business_profile.dart';
import 'zar_enabled_trading_assets.dart';
import 'zar_feature_registry.dart';
import 'zar_industry_types.dart';
import 'zar_user_experience_preferences.dart';
import 'zar_workspace_capabilities.dart';

/// First-run onboarding steps (Persian product copy lives in UI layer later).
enum ZarOnboardingStep {
  /// «در چه زمینه‌ای فعالیت می‌کنید؟»
  selectActivities,

  /// «با چه دارایی‌هایی کار می‌کنید؟»
  selectTradingAssets,

  /// «ساده و سریع» / «حسابداری حرفه‌ای»
  selectExperienceMode,
}

/// Mutable draft for the three-step onboarding; builds a [ZarBusinessProfile].
class ZarOnboardingDraft {
  ZarOnboardingDraft({required this.workspaceId});

  final String workspaceId;
  ZarOnboardingStep step = ZarOnboardingStep.selectActivities;

  final Set<ZarBusinessActivity> selectedActivities = {};
  final List<ZarAssetIdentity> selectedAssets = [];
  ZarAccountingUiMode experienceMode = ZarAccountingUiMode.simple;

  /// Activities shown as *operationally ready* in first-run onboarding.
  List<ZarBusinessActivity> selectableActivities() =>
      ZarFeatureRegistry.onboardingSelectableActivities();

  /// All six core activities may be configured (readiness shown separately).
  List<ZarBusinessActivity> configurableActivities() =>
      ZarBusinessActivityCore.tradingSix.toList(growable: false);

  void toggleActivity(ZarBusinessActivity activity) {
    if (!ZarBusinessActivityCore.tradingSix.contains(activity) &&
        activity != ZarBusinessActivity.mixed) {
      throw FormatException('فعالیت ${activity.name} برای پیکربندی مجاز نیست.');
    }
    if (activity == ZarBusinessActivity.mixed) {
      throw const FormatException(
        'mixed ترکیب مشتق‌شده است و به‌تنهایی انتخاب نمی‌شود.',
      );
    }
    if (selectedActivities.contains(activity)) {
      selectedActivities.remove(activity);
    } else {
      selectedActivities.add(activity);
    }
  }

  void goToAssetsStep() {
    if (selectedActivities.isEmpty) {
      throw const FormatException('حداقل یک زمینه فعالیت را انتخاب کنید.');
    }
    step = ZarOnboardingStep.selectTradingAssets;
  }

  void setAssets(Iterable<ZarAssetIdentity> assets) {
    selectedAssets
      ..clear()
      ..addAll(assets);
  }

  void goToExperienceStep() {
    if (selectedAssets.isEmpty) {
      throw const FormatException('حداقل یک دارایی معاملاتی را انتخاب کنید.');
    }
    step = ZarOnboardingStep.selectExperienceMode;
  }

  void setExperienceMode(ZarAccountingUiMode mode) {
    experienceMode = mode;
  }

  ZarBusinessProfile complete() {
    if (selectedActivities.isEmpty || selectedAssets.isEmpty) {
      throw const FormatException('آنبوردینگ ناقص است.');
    }
    final defaultKey = selectedAssets.first.key;
    final caps = ZarWorkspaceCapabilities(
      enabledActivities: Set.of(selectedActivities),
      tradingAssets: ZarEnabledTradingAssets(
        identities: List.of(selectedAssets),
        defaultTradingAssetKey: defaultKey,
        displayOrderKeys: selectedAssets.map((a) => a.key).toList(),
      ),
    );
    return ZarBusinessProfile(
      workspaceId: workspaceId,
      capabilities: caps,
      userPreferences: ZarUserExperiencePreferences(
        experienceMode: experienceMode,
        onboardingCompleted: true,
        defaultBuyAssetKey: defaultKey,
        defaultSellAssetKey: defaultKey,
        quickAddAssetOrder: selectedAssets.map((a) => a.key).toList(),
      ),
    );
  }
}
