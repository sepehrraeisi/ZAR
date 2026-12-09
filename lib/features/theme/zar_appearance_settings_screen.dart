import 'package:flutter/material.dart';

import 'zar_appearance.dart';

/// Appearance settings — theme family, brightness, reduced transparency/motion.
class ZarAppearanceSettingsScreen extends StatelessWidget {
  const ZarAppearanceSettingsScreen({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  final ZarAppearanceSettings settings;
  final ValueChanged<ZarAppearanceSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('ظاهر برنامه')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('تم بصری', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final family in ZarVisualFamily.values)
                ChoiceChip(
                  label: Text(switch (family) {
                    ZarVisualFamily.atelier => 'آتلیه (پیش‌فرض)',
                    ZarVisualFamily.pulse => 'پالس',
                    ZarVisualFamily.luminous => 'درخشان',
                  }),
                  selected: settings.family == family,
                  onSelected: (_) => onChanged(settings.copyWith(family: family)),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text('روشنایی', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<ZarAppearanceBrightnessPreference>(
            segments: const [
              ButtonSegment(
                value: ZarAppearanceBrightnessPreference.light,
                label: Text('روشن'),
              ),
              ButtonSegment(
                value: ZarAppearanceBrightnessPreference.dark,
                label: Text('تیره'),
              ),
              ButtonSegment(
                value: ZarAppearanceBrightnessPreference.system,
                label: Text('سیستم'),
              ),
            ],
            selected: {settings.brightness},
            onSelectionChanged: (next) {
              if (next.isEmpty) return;
              onChanged(settings.copyWith(brightness: next.first));
            },
          ),
          const SizedBox(height: 12),
          SwitchListTile.adaptive(
            title: const Text('کاهش شفافیت'),
            subtitle: const Text('شیشه به سطح مات خوانا تبدیل می‌شود.'),
            value: settings.reduceTransparency,
            onChanged: (v) =>
                onChanged(settings.copyWith(reduceTransparency: v)),
          ),
          SwitchListTile.adaptive(
            title: const Text('کاهش حرکت'),
            subtitle: const Text('انیمیشن‌های غیرضروری کمتر می‌شود.'),
            value: settings.reduceMotion,
            onChanged: (v) => onChanged(settings.copyWith(reduceMotion: v)),
          ),
          const SizedBox(height: 12),
          Text(
            'تغییر ظاهر هیچ عدد مالی، مجوز یا پیش‌نویس معامله‌ای را تغییر نمی‌دهد.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
