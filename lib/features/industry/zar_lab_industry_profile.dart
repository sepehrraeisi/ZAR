import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/accounting/zar_accounting_feature_flags.dart';
import '../../domain/industry/zar_industry_types.dart';

/// Lab-only industry profile override for P6-I1 Home walkthroughs.
///
/// Does **not** change accounting policy, permissions, or product readiness.
/// Persisted per workspace; ignored when foundation lab is off.
class ZarLabIndustryProfilePrefs {
  static const _prefix = 'zar_lab_industry_profile_v1_';

  String _key(String workspaceId) => '$_prefix${workspaceId.trim()}';

  Future<ZarBusinessActivity?> read(String workspaceId) async {
    if (!ZarAccountingFeatureFlags.foundationEnabled) return null;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(workspaceId));
    if (raw == null || raw.isEmpty) return null;
    for (final value in ZarBusinessActivity.values) {
      if (value.name == raw) return value;
    }
    return null;
  }

  Future<void> write(String workspaceId, ZarBusinessActivity activity) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(workspaceId), activity.name);
  }

  Future<void> clear(String workspaceId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(workspaceId));
  }
}

/// Persian labels for lab profile picker (market terminology, UI-only).
String zarLabIndustryTitleFa(ZarBusinessActivity activity) => switch (activity) {
      ZarBusinessActivity.manufacturedGold => 'مصنوعات طلا',
      ZarBusinessActivity.meltedGold => 'طلای آب‌شده',
      ZarBusinessActivity.currencyFx => 'ارز',
      ZarBusinessActivity.coinsBars => 'سکه',
      ZarBusinessActivity.silver => 'نقره',
      ZarBusinessActivity.jewelry => 'جواهر',
      ZarBusinessActivity.mixed => 'ترکیبی (mixed)',
      ZarBusinessActivity.custom => 'سفارشی',
    };

/// Six core industries + mixed for lab Home verification.
const zarLabWalkActivities = <ZarBusinessActivity>[
  ZarBusinessActivity.manufacturedGold,
  ZarBusinessActivity.meltedGold,
  ZarBusinessActivity.currencyFx,
  ZarBusinessActivity.coinsBars,
  ZarBusinessActivity.silver,
  ZarBusinessActivity.jewelry,
  ZarBusinessActivity.mixed,
];

class ZarLabIndustryProfileScreen extends StatelessWidget {
  const ZarLabIndustryProfileScreen({
    super.key,
    required this.workspaceId,
    required this.selected,
    required this.onSelected,
  });

  final String workspaceId;
  final ZarBusinessActivity selected;
  final ValueChanged<ZarBusinessActivity> onSelected;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('پروفایل صنف (آزمایشی)')),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Text(
              'فقط برای آزمایش داشبورد P6-I1. مجوز، دفتر و موتور حسابداری تغییر نمی‌کند. '
              'صنف‌های undeveloped/roadmap محصول نهایی نیستند.',
            ),
          ),
          for (final activity in zarLabWalkActivities)
            ListTile(
              title: Text(zarLabIndustryTitleFa(activity)),
              subtitle: Text(activity.name),
              trailing: activity == selected
                  ? Icon(
                      Icons.check_circle,
                      color: Theme.of(context).colorScheme.primary,
                    )
                  : const Icon(Icons.circle_outlined),
              onTap: () => onSelected(activity),
            ),
        ],
      ),
    );
  }
}
