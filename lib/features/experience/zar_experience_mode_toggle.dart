import 'package:flutter/material.dart';

import '../../domain/accounting/zar_accounting_types.dart';

/// In-page Simple / Professional control — must not mutate drafts or journals.
class ZarExperienceModeToggle extends StatelessWidget {
  const ZarExperienceModeToggle({
    super.key,
    required this.mode,
    required this.onChanged,
    this.compact = false,
  });

  final ZarAccountingUiMode mode;
  final ValueChanged<ZarAccountingUiMode> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: 'حالت نمایش ساده یا حرفه‌ای',
      child: SegmentedButton<ZarAccountingUiMode>(
        segments: [
          ButtonSegment(
            value: ZarAccountingUiMode.simple,
            label: Text(
              compact ? 'ساده' : 'نمای ساده',
              style: theme.textTheme.labelMedium,
            ),
            icon: const Icon(Icons.view_agenda_outlined, size: 18),
          ),
          ButtonSegment(
            value: ZarAccountingUiMode.professional,
            label: Text(
              compact ? 'حرفه‌ای' : 'نمای حرفه‌ای',
              style: theme.textTheme.labelMedium,
            ),
            icon: const Icon(Icons.account_tree_outlined, size: 18),
          ),
        ],
        selected: {mode},
        onSelectionChanged: (next) {
          if (next.isEmpty) return;
          onChanged(next.first);
        },
      ),
    );
  }
}

/// Progressive disclosure control inside a form / report.
class ZarAdvancedDetailsSwitch extends StatelessWidget {
  const ZarAdvancedDetailsSwitch({
    super.key,
    required this.showAdvanced,
    required this.onChanged,
  });

  final bool showAdvanced;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      title: const Text('نمایش جزئیات پیشرفته'),
      subtitle: const Text(
        'جزئیات حسابداری بیشتر؛ اعداد و پیش‌نویس تغییر نمی‌کنند.',
      ),
      value: showAdvanced,
      onChanged: onChanged,
    );
  }
}
