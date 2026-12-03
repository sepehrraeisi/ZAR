import 'package:flutter/material.dart';

import '../../domain/zar_cashbox.dart';

List<ZarCashbox> zarActiveCashboxes(Iterable<ZarCashbox> cashboxes) =>
    cashboxes.where((cashbox) => !cashbox.archived).toList(growable: false);

/// Always show the till field when at least one active till exists so every
/// document stamps an explicit cashbox (owner 2026-12-03).
bool zarShowsCashboxPicker(Iterable<ZarCashbox> cashboxes) =>
    zarActiveCashboxes(cashboxes).isNotEmpty;

/// Every operational document that moves physical value belongs on a till.
bool zarRecordSupportsCashboxAttribution({required String? assetLabel}) => true;

String zarInitialCashboxSelection(
  Iterable<ZarCashbox> cashboxes, {
  String? preferredId,
}) {
  final active = zarActiveCashboxes(cashboxes);
  if (active.isEmpty) return zarDefaultCashboxId;
  final preferred = preferredId?.trim();
  if (preferred != null &&
      preferred.isNotEmpty &&
      active.any((cashbox) => cashbox.id == preferred)) {
    return preferred;
  }
  for (final cashbox in active) {
    if (cashbox.id == zarDefaultCashboxId) return zarDefaultCashboxId;
  }
  return active.first.id;
}

String zarResolveSelectedCashboxId(
  String? selectedId,
  Iterable<ZarCashbox> cashboxes,
) => zarInitialCashboxSelection(cashboxes, preferredId: selectedId);

/// Till selector on document forms. Defaults come from the workspace active
/// till; changing a chip only affects the current document.
class ZarCashboxPickerField extends StatelessWidget {
  const ZarCashboxPickerField({
    super.key,
    required this.cashboxes,
    required this.selectedId,
    required this.onSelected,
    this.enabled = true,
  });

  final List<ZarCashbox> cashboxes;
  final String selectedId;
  final ValueChanged<String> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final active = zarActiveCashboxes(cashboxes);
    if (active.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('صندوق', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        if (active.length == 1)
          Text(
            active.first.name,
            style: Theme.of(context).textTheme.bodyLarge,
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final cashbox in active)
                FilterChip(
                  label: Text(cashbox.name),
                  selected: selectedId == cashbox.id,
                  onSelected: enabled ? (_) => onSelected(cashbox.id) : null,
                ),
            ],
          ),
      ],
    );
  }
}
