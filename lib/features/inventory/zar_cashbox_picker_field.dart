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

TextStyle? _cashboxFont(BuildContext context, TextStyle? base) =>
    base?.copyWith(fontFamily: 'Vazirmatn');

/// Till selector on document forms. Uses the same InputDecoration rhythm as
/// other form fields so Vazirmatn and spacing match the rest of the sheet.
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
    final theme = Theme.of(context);
    final active = zarActiveCashboxes(cashboxes);
    if (active.isEmpty) return const SizedBox.shrink();

    final resolvedId = zarResolveSelectedCashboxId(selectedId, active);
    if (active.length == 1) {
      return InputDecorator(
        decoration: InputDecoration(
          labelText: 'صندوق',
          labelStyle: _cashboxFont(context, theme.textTheme.bodyLarge),
        ),
        child: Text(
          active.first.name,
          style: _cashboxFont(context, theme.textTheme.bodyLarge),
        ),
      );
    }

    final current =
        active.any((c) => c.id == resolvedId) ? resolvedId : active.first.id;
    return DropdownButtonFormField<String>(
      // Controlled by parent selectedId; keep value so rebuilds stay in sync.
      // ignore: deprecated_member_use
      value: current,
      decoration: InputDecoration(
        labelText: 'صندوق',
        labelStyle: _cashboxFont(context, theme.textTheme.bodyLarge),
      ),
      style: _cashboxFont(context, theme.textTheme.bodyLarge)?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
      isExpanded: true,
      items: [
        for (final cashbox in active)
          DropdownMenuItem(
            value: cashbox.id,
            child: Text(
              cashbox.name,
              style: _cashboxFont(context, theme.textTheme.bodyLarge),
            ),
          ),
      ],
      onChanged: enabled
          ? (value) {
              if (value != null) onSelected(value);
            }
          : null,
    );
  }
}
