import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:shamsi_date/shamsi_date.dart';

import '../../app_core.dart';
import '../../domain/zar_amount_formatter.dart';
import '../../domain/zar_cashbox.dart';
import '../../widgets/zar_amount_display.dart';
import '../theme/zar_theme.dart';

enum HistoryStatusFilter {
  all,
  recorded,
  pending,
  completed,
  overdue,
  cancelled,
}

enum HistoryAssetFilter { all, gold, silver, coin, currency, cash }

class HistoryAdvancedFilters {
  const HistoryAdvancedFilters({
    this.status = HistoryStatusFilter.all,
    this.asset = HistoryAssetFilter.all,
    this.personId,
    this.from,
    this.to,
    this.cashboxId,
  });

  final HistoryStatusFilter status;
  final HistoryAssetFilter asset;
  final String? personId;
  final Jalali? from;
  final Jalali? to;
  final String? cashboxId;

  int get activeCount => [
    status != HistoryStatusFilter.all,
    asset != HistoryAssetFilter.all,
    personId != null,
    from != null,
    to != null,
    cashboxId != null,
  ].where((active) => active).length;

  HistoryAdvancedFilters copyWith({
    HistoryStatusFilter? status,
    HistoryAssetFilter? asset,
    Object? personId = _unset,
    Object? from = _unset,
    Object? to = _unset,
    Object? cashboxId = _unset,
  }) {
    return HistoryAdvancedFilters(
      status: status ?? this.status,
      asset: asset ?? this.asset,
      personId: identical(personId, _unset)
          ? this.personId
          : personId as String?,
      from: identical(from, _unset) ? this.from : from as Jalali?,
      to: identical(to, _unset) ? this.to : to as Jalali?,
      cashboxId: identical(cashboxId, _unset)
          ? this.cashboxId
          : cashboxId as String?,
    );
  }
}

const _unset = Object();

({Jalali from, Jalali to})? _historyRangeForPreset(String preset) {
  final today = Jalali.fromDateTime(DateTime.now());
  final gregorianToday = today.toDateTime();
  switch (preset) {
    case 'امروز':
      return (from: today, to: today);
    case 'دیروز':
      final yesterday = today.addDays(-1);
      return (from: yesterday, to: yesterday);
    case 'این هفته':
      final offset = ((gregorianToday.weekday + 1) % 7);
      return (from: today.addDays(-offset), to: today);
    case 'این ماه':
      final monthStart = Jalali(today.year, today.month, 1);
      final monthEnd = monthStart.addMonths(1).addDays(-1);
      return (from: monthStart, to: monthEnd);
    default:
      return null;
  }
}

class OperationalHistoryScreen extends StatefulWidget {
  const OperationalHistoryScreen({
    super.key,
    required this.records,
    required this.personName,
    this.people = const [],
    this.cashboxes = const [],
    this.onTapRecord,
  });

  final List<AppRecord> records;
  final String Function(String personId) personName;
  final List<AppPerson> people;
  final List<ZarCashbox> cashboxes;
  final ValueChanged<AppRecord>? onTapRecord;

  @override
  State<OperationalHistoryScreen> createState() =>
      _OperationalHistoryScreenState();
}

class _OperationalHistoryScreenState extends State<OperationalHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  HistoryFilter _operation = HistoryFilter.all;
  HistoryAdvancedFilters _advanced = const HistoryAdvancedFilters();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredRecords();
    final theme = Theme.of(context);
    final hasFilters =
        _operation != HistoryFilter.all || _advanced.activeCount > 0;
    final advancedCount = _advanced.activeCount;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'تاریخچه',
          style: theme.textTheme.titleLarge?.copyWith(
            fontFamily: 'Vazirmatn',
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Center(
              child: Text(
                '${toPersianDigits(items.length.toString())} مورد',
                key: const ValueKey('history-result-count'),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'Vazirmatn',
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: TextField(
                      key: const ValueKey('history-search'),
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontFamily: 'Vazirmatn',
                      ),
                      decoration: InputDecoration(
                        prefixIcon:
                            const Icon(CupertinoIcons.search, size: 20),
                        hintText: 'جستجو در سوابق',
                        suffixIcon: _query.trim().isEmpty
                            ? null
                            : IconButton(
                                key: const ValueKey('history-search-clear'),
                                tooltip: 'پاک کردن جستجو',
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                                icon: const Icon(
                                  CupertinoIcons.xmark_circle_fill,
                                  size: 18,
                                ),
                              ),
                      ),
                      onChanged: (value) => setState(() => _query = value),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 48,
                  height: 48,
                  child: Badge(
                    isLabelVisible: advancedCount > 0,
                    label: Text(toPersianDigits(advancedCount.toString())),
                    child: IconButton(
                      key: const ValueKey('history-advanced-filter'),
                      tooltip: advancedCount == 0
                          ? 'فیلترها'
                          : 'فیلترها (${toPersianDigits(advancedCount.toString())})',
                      onPressed: _openAdvancedFilters,
                      icon: const Icon(CupertinoIcons.slider_horizontal_3),
                    ),
                  ),
                ),
              ],
            ),
            if (hasFilters)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  key: const ValueKey('history-clear-filters'),
                  onPressed: _clearFilters,
                  child: const Text('پاک کردن فیلترها'),
                ),
              ),
            const SizedBox(height: 4),
            SizedBox(
              key: const ValueKey('history-operation-filters'),
              height: 48,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    _operationChip(context, 'همه', HistoryFilter.all),
                    const SizedBox(width: 6),
                    _operationChip(context, 'خرید', HistoryFilter.buy),
                    const SizedBox(width: 6),
                    _operationChip(context, 'فروش', HistoryFilter.sell),
                    const SizedBox(width: 6),
                    _operationChip(context, 'دریافت', HistoryFilter.receive),
                    const SizedBox(width: 6),
                    _operationChip(context, 'پرداخت', HistoryFilter.deliver),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: items.isEmpty
                  ? _HistoryEmptyState(
                      hasQuery: _query.trim().isNotEmpty,
                      hasFilters: hasFilters,
                      onClear: hasFilters || _query.trim().isNotEmpty
                          ? _clearAll
                          : null,
                    )
                  : _HistoryGroupedList(
                      key: const ValueKey('history-list'),
                      records: items,
                      personName: widget.personName,
                      cashboxes: widget.cashboxes,
                      onTapRecord: widget.onTapRecord,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _operationChip(
    BuildContext context,
    String label,
    HistoryFilter value,
  ) {
    final selected = _operation == value;
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge?.copyWith(
      fontFamily: 'Vazirmatn',
      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
    );
    return ChoiceChip(
      key: ValueKey('history-operation-${value.name}'),
      label: Text(label, style: labelStyle),
      selected: selected,
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      labelPadding: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      labelStyle: labelStyle,
      selectedColor: theme.colorScheme.primary.withValues(alpha: 0.12),
      side: BorderSide(
        color: selected
            ? theme.colorScheme.primary.withValues(alpha: 0.35)
            : theme.dividerColor,
      ),
      onSelected: (_) => setState(() => _operation = value),
    );
  }

  List<AppRecord> _filteredRecords() {
    return filterOperationalHistoryRecords(
      records: widget.records,
      personName: widget.personName,
      people: widget.people,
      query: _query,
      operation: _operation,
      advanced: _advanced,
      now: DateTime.now(),
    );
  }

  Future<void> _openAdvancedFilters() async {
    final result = await showModalBottomSheet<HistoryAdvancedFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _HistoryAdvancedFilterSheet(
        initial: _advanced,
        people: widget.people,
        cashboxes: widget.cashboxes,
      ),
    );
    if (!mounted || result == null) return;
    setState(() => _advanced = result);
  }

  void _clearFilters() => setState(() {
    _operation = HistoryFilter.all;
    _advanced = const HistoryAdvancedFilters();
  });

  void _clearAll() {
    _searchController.clear();
    setState(() {
      _query = '';
      _operation = HistoryFilter.all;
      _advanced = const HistoryAdvancedFilters();
    });
  }
}

/// Pure, deterministic projection used by the History screen and tests.
///
/// It filters the already-loaded operational records; it never queries or
/// mutates persistence and keeps Deal/Settlement semantics separate.
List<AppRecord> filterOperationalHistoryRecords({
  required Iterable<AppRecord> records,
  required String Function(String personId) personName,
  List<AppPerson> people = const [],
  String query = '',
  HistoryFilter operation = HistoryFilter.all,
  HistoryAdvancedFilters advanced = const HistoryAdvancedFilters(),
  DateTime? now,
}) {
  final normalized = _normalizeHistoryQuery(query);
  final current = now ?? DateTime.now();
  final items = records
      .where((record) {
        if (!_historyMatchesOperation(record, operation) ||
            !_historyMatchesAdvanced(record, advanced, current)) {
          return false;
        }
        if (normalized.isEmpty) return true;
        final person = people
            .where((item) => item.id == record.personId)
            .firstOrNull;
        final searchable = <String>[
          personName(record.personId),
          person?.phone ?? '',
          record.operationDisplayLabel,
          record.operationLabel,
          record.assetLabel,
          recordAssetSummary(record),
          record.amountDisplay,
          record.currencyCode ?? '',
          record.goldFineness ?? '',
          record.note ?? '',
          ...record.coinLines.map((line) => line.name),
          if (record.type == RecordType.settlement) record.statusLabel(),
        ].map(_normalizeHistoryQuery).join(' ');
        return searchable.contains(normalized);
      })
      .toList(growable: false);
  return items..sort(_compareHistoryNewestFirst);
}

bool _historyMatchesOperation(
  AppRecord record,
  HistoryFilter operation,
) => switch (operation) {
  HistoryFilter.all => true,
  HistoryFilter.buy =>
    record.type == RecordType.deal && record.operationLabel == 'خرید',
  HistoryFilter.sell =>
    record.type == RecordType.deal && record.operationLabel == 'فروش',
  HistoryFilter.receive =>
    record.type == RecordType.settlement && record.operationLabel == 'دریافت',
  HistoryFilter.deliver =>
    record.type == RecordType.settlement &&
        (record.operationLabel == 'تحویل' || record.operationLabel == 'پرداخت'),
  HistoryFilter.completed || HistoryFilter.cancelled => true,
};

bool _historyMatchesAdvanced(
  AppRecord record,
  HistoryAdvancedFilters advanced,
  DateTime now,
) {
  if (advanced.personId != null && record.personId != advanced.personId) {
    return false;
  }
  if (!_historyMatchesAsset(record, advanced.asset)) return false;
  switch (advanced.status) {
    case HistoryStatusFilter.all:
      break;
    case HistoryStatusFilter.recorded:
      if (record.type != RecordType.deal) return false;
      break;
    case HistoryStatusFilter.pending:
      if (record.type != RecordType.settlement ||
          record.status != SettlementStatus.open ||
          _historyIsOverdue(record, now)) {
        return false;
      }
      break;
    case HistoryStatusFilter.completed:
      if (record.type != RecordType.settlement ||
          record.status != SettlementStatus.completed) {
        return false;
      }
      break;
    case HistoryStatusFilter.overdue:
      if (record.type != RecordType.settlement ||
          record.status != SettlementStatus.open ||
          !_historyIsOverdue(record, now)) {
        return false;
      }
      break;
    case HistoryStatusFilter.cancelled:
      if (record.status != SettlementStatus.cancelled) {
        return false;
      }
      break;
  }
  final operationalDay = _historyJalaliDate(record);
  if (advanced.from != null && operationalDay.compareTo(advanced.from!) < 0) {
    return false;
  }
  if (advanced.to != null && operationalDay.compareTo(advanced.to!) > 0) {
    return false;
  }
  if (!historyRecordMatchesCashboxFilter(record, advanced.cashboxId)) {
    return false;
  }
  return true;
}

bool historyRecordMatchesCashboxFilter(
  AppRecord record,
  String? filterCashboxId,
) {
  if (filterCashboxId == null) return true;
  final effective = record.cashboxId?.trim().isNotEmpty == true
      ? record.cashboxId!.trim()
      : zarDefaultCashboxId;
  return effective == filterCashboxId;
}

bool _historyMatchesAsset(AppRecord record, HistoryAssetFilter filter) =>
    switch (filter) {
      HistoryAssetFilter.all => true,
      HistoryAssetFilter.gold =>
        record.coinLines.isEmpty &&
            !record.assetLabel.contains('نقره') &&
            (record.assetLabel.contains('طلا') ||
                record.goldFineness != null),
      HistoryAssetFilter.silver =>
        record.coinLines.isEmpty && record.assetLabel.contains('نقره'),
      HistoryAssetFilter.coin =>
        record.coinLines.isNotEmpty || record.assetLabel == 'سکه',
      HistoryAssetFilter.currency =>
        record.currencyCode != null && record.currencyCode != 'TOMAN',
      HistoryAssetFilter.cash =>
        record.assetLabel == 'وجه نقد' || record.currencyCode == 'TOMAN',
    };

bool _historyIsOverdue(AppRecord record, DateTime now) =>
    record.isOpenOverdue(now);

int _compareHistoryNewestFirst(AppRecord a, AppRecord b) {
  final result = _historyTimestamp(b).compareTo(_historyTimestamp(a));
  if (result != 0) return result;
  return b.id.compareTo(a.id);
}

DateTime _historyTimestamp(AppRecord record) {
  if (record.calendarAt != null) return record.calendarAt!.toLocal();
  final gregorian = record.date.toGregorian();
  return DateTime(
    gregorian.year,
    gregorian.month,
    gregorian.day,
    record.time?.hour ?? 0,
    record.time?.minute ?? 0,
  );
}

/// Day used for history filter + sticky groups — same instant as sort order
/// (completedAt via calendarAt when present, else scheduled date).
Jalali _historyJalaliDate(AppRecord record) =>
    Jalali.fromDateTime(_historyTimestamp(record));

String _normalizeHistoryQuery(String value) =>
    value.trim().toLowerCase().replaceAll('ي', 'ی').replaceAll('ك', 'ک');

class _HistoryAdvancedFilterSheet extends StatefulWidget {
  const _HistoryAdvancedFilterSheet({
    required this.initial,
    required this.people,
    this.cashboxes = const [],
  });

  final HistoryAdvancedFilters initial;
  final List<AppPerson> people;
  final List<ZarCashbox> cashboxes;

  @override
  State<_HistoryAdvancedFilterSheet> createState() =>
      _HistoryAdvancedFilterSheetState();
}

class _HistoryAdvancedFilterSheetState
    extends State<_HistoryAdvancedFilterSheet> {
  late HistoryAdvancedFilters _draft = widget.initial;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'فیلترها',
              style: theme.textTheme.titleLarge?.copyWith(
                fontFamily: 'Vazirmatn',
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in const [
                  'امروز',
                  'دیروز',
                  'این هفته',
                  'این ماه',
                ])
                  ActionChip(
                    label: Text(
                      preset,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontFamily: 'Vazirmatn',
                      ),
                    ),
                    onPressed: () {
                      final range = _historyRangeForPreset(preset);
                      setState(() {
                        _draft = _draft.copyWith(
                          from: range?.from,
                          to: range?.to,
                        );
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<HistoryStatusFilter>(
              key: const ValueKey('history-status-filter'),
              initialValue: _draft.status,
              decoration: const InputDecoration(labelText: 'وضعیت'),
              items: const [
                DropdownMenuItem(
                  value: HistoryStatusFilter.all,
                  child: Text('همه وضعیت‌ها'),
                ),
                DropdownMenuItem(
                  value: HistoryStatusFilter.recorded,
                  child: Text('ثبت شده'),
                ),
                DropdownMenuItem(
                  value: HistoryStatusFilter.pending,
                  child: Text('در انتظار'),
                ),
                DropdownMenuItem(
                  value: HistoryStatusFilter.completed,
                  child: Text('انجام شد'),
                ),
                DropdownMenuItem(
                  value: HistoryStatusFilter.overdue,
                  child: Text('عقب‌افتاده'),
                ),
                DropdownMenuItem(
                  value: HistoryStatusFilter.cancelled,
                  child: Text('لغو شده'),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _draft = _draft.copyWith(status: value));
                }
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<HistoryAssetFilter>(
              key: const ValueKey('history-asset-filter'),
              initialValue: _draft.asset,
              decoration: const InputDecoration(labelText: 'نوع دارایی'),
              items: const [
                DropdownMenuItem(
                  value: HistoryAssetFilter.all,
                  child: Text('همه دارایی‌ها'),
                ),
                DropdownMenuItem(
                  value: HistoryAssetFilter.gold,
                  child: Text('طلا'),
                ),
                DropdownMenuItem(
                  value: HistoryAssetFilter.silver,
                  child: Text('نقره'),
                ),
                DropdownMenuItem(
                  value: HistoryAssetFilter.coin,
                  child: Text('سکه'),
                ),
                DropdownMenuItem(
                  value: HistoryAssetFilter.currency,
                  child: Text('ارز'),
                ),
                DropdownMenuItem(
                  value: HistoryAssetFilter.cash,
                  child: Text('وجه نقد'),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _draft = _draft.copyWith(asset: value));
                }
              },
            ),
            if (widget.people.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                key: const ValueKey('history-person-filter'),
                initialValue: _draft.personId,
                decoration: const InputDecoration(labelText: 'شخص'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('همه اشخاص'),
                  ),
                  ...widget.people.map(
                    (person) => DropdownMenuItem<String?>(
                      value: person.id,
                      child: Text(person.name),
                    ),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _draft = _draft.copyWith(personId: value)),
              ),
            ],
            if (widget.cashboxes.length > 1) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                key: const ValueKey('history-cashbox-filter'),
                initialValue: _draft.cashboxId,
                decoration: const InputDecoration(labelText: 'صندوق'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('همه صندوق‌ها'),
                  ),
                  ...widget.cashboxes.map(
                    (cashbox) => DropdownMenuItem<String?>(
                      value: cashbox.id,
                      child: Text(cashbox.name),
                    ),
                  ),
                ],
                onChanged: (value) => setState(
                  () => _draft = _draft.copyWith(cashboxId: value),
                ),
              ),
            ],
            const SizedBox(height: 14),
            _dateButton(
              context,
              key: const ValueKey('history-from-date'),
              label: 'از تاریخ',
              value: _draft.from,
              onClear: _draft.from == null
                  ? null
                  : () => setState(() => _draft = _draft.copyWith(from: null)),
              onPick: () async {
                final value = await pickJalaliDate(
                  context,
                  _draft.from ?? Jalali.now(),
                );
                if (value != null) {
                  setState(() => _draft = _draft.copyWith(from: value));
                }
              },
            ),
            const SizedBox(height: 8),
            _dateButton(
              context,
              key: const ValueKey('history-to-date'),
              label: 'تا تاریخ',
              value: _draft.to,
              onClear: _draft.to == null
                  ? null
                  : () => setState(() => _draft = _draft.copyWith(to: null)),
              onPick: () async {
                final value = await pickJalaliDate(
                  context,
                  _draft.to ?? Jalali.now(),
                );
                if (value != null) {
                  setState(() => _draft = _draft.copyWith(to: value));
                }
              },
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        setState(() => _draft = const HistoryAdvancedFilters()),
                    child: const Text('پاک کردن'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('history-apply-filters'),
                    onPressed: () {
                      if (_draft.from != null &&
                          _draft.to != null &&
                          _draft.from!.compareTo(_draft.to!) > 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('بازه تاریخ معتبر نیست.'),
                          ),
                        );
                        return;
                      }
                      Navigator.pop(context, _draft);
                    },
                    child: const Text('اعمال فیلتر'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateButton(
    BuildContext context, {
    required Key key,
    required String label,
    required Jalali? value,
    required VoidCallback? onClear,
    required VoidCallback onPick,
  }) {
    return OutlinedButton(
      key: key,
      onPressed: onPick,
      style: OutlinedButton.styleFrom(
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              value == null ? label : '$label: ${formatJalaliDate(value)}',
            ),
          ),
          if (onClear != null)
            IconButton(
              onPressed: onClear,
              icon: const Icon(CupertinoIcons.xmark_circle, size: 18),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            ),
          const Icon(CupertinoIcons.calendar, size: 18),
        ],
      ),
    );
  }
}

class _HistoryGroupedList extends StatelessWidget {
  const _HistoryGroupedList({
    super.key,
    required this.records,
    required this.personName,
    required this.cashboxes,
    this.onTapRecord,
  });

  final List<AppRecord> records;
  final String Function(String personId) personName;
  final List<ZarCashbox> cashboxes;
  final ValueChanged<AppRecord>? onTapRecord;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = Jalali.fromDateTime(DateTime.now());
    final yesterday = today.addDays(-1);
    final sections = <String, List<AppRecord>>{};
    for (final record in records) {
      final day = _historyJalaliDate(record);
      final key = '${day.year}-${day.month}-${day.day}';
      (sections[key] ??= []).add(record);
    }

    final slivers = <Widget>[];
    for (final group in sections.entries) {
      final first = _historyJalaliDate(group.value.first);
      final header = isSameJalali(first, today)
          ? 'امروز، ${formatJalaliDate(first)}'
          : isSameJalali(first, yesterday)
          ? 'دیروز، ${formatJalaliDate(first)}'
          : formatJalaliDate(first);
      // One pinned header per day-group so the previous day scrolls away
      // instead of stacking under the next sticky title.
      slivers.add(
        SliverMainAxisGroup(
          slivers: [
            SliverPersistentHeader(
              pinned: true,
              delegate: _HistoryDayHeaderDelegate(
                label: header,
                background: theme.scaffoldBackgroundColor,
                foreground: theme.colorScheme.onSurface,
              ),
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final record = group.value[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _HistoryCard(
                      key: ValueKey('history-record-${record.id}'),
                      record: record,
                      personName: personName(record.personId),
                      cashboxAttribution: zarCashboxAttributionForId(
                        record.cashboxId,
                        cashboxes,
                      ),
                      onTap: onTapRecord == null
                          ? null
                          : () => onTapRecord!(record),
                    ),
                  );
                },
                childCount: group.value.length,
              ),
            ),
          ],
        ),
      );
    }
    slivers.add(const SliverToBoxAdapter(child: SizedBox(height: 28)));

    return CustomScrollView(slivers: slivers);
  }
}

class _HistoryDayHeaderDelegate extends SliverPersistentHeaderDelegate {
  _HistoryDayHeaderDelegate({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  double get minExtent => 36;

  @override
  double get maxExtent => 36;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(
      color: background,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          label,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _HistoryDayHeaderDelegate oldDelegate) =>
      oldDelegate.label != label ||
      oldDelegate.background != background ||
      oldDelegate.foreground != foreground;
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    super.key,
    required this.record,
    required this.personName,
    this.cashboxAttribution,
    required this.onTap,
  });

  final AppRecord record;
  final String personName;
  final String? cashboxAttribution;
  final VoidCallback? onTap;

  static const _metaColor = Color(0xFF4A453E);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          child: Row(
            textDirection: TextDirection.ltr,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                key: ValueKey('history-chevron-${record.id}'),
                width: 24,
                height: 48,
                child: const Center(
                  child: Icon(CupertinoIcons.chevron_left, size: 14),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                key: ValueKey('history-main-${record.id}'),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        textDirection: TextDirection.rtl,
                        children: [
                          Expanded(child: _assetSummary(context)),
                          const SizedBox(width: 8),
                          _OperationPill(record: record),
                        ],
                      ),
                      if (record.totalToman != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${toPersianNumberText(NumberFormat.decimalPattern('en_US').format(record.totalToman))} تومان',
                          textAlign: TextAlign.right,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: _metaColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        personName,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: _metaColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (cashboxAttribution != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          cashboxAttribution!,
                          textAlign: TextAlign.right,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: _metaColor,
                          ),
                        ),
                      ],
                      if ((record.note ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          record.note!.trim(),
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: _metaColor,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Wrap(
                        textDirection: TextDirection.rtl,
                        spacing: 8,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            record.timeLabel(),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: _metaColor,
                            ),
                          ),
                          if (_showsExceptionStatus(record))
                            _SettlementStatusLabel(record: record),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _showsExceptionStatus(AppRecord record) {
    if (record.type != RecordType.settlement) return false;
    return record.status != SettlementStatus.completed;
  }

  Widget _assetSummary(BuildContext context) {
    final theme = Theme.of(context);
    final amountStyle = theme.textTheme.titleMedium?.copyWith(
      fontFamily: 'Vazirmatn',
      fontWeight: FontWeight.w800,
    );
    if (record.currencyCode != null) {
      final numeric =
          RegExp(
            r'[-+]?[0-9۰-۹٬,٫.]+',
          ).firstMatch(record.amountDisplay)?.group(0) ??
          record.amountDisplay;
      final amount = toPersianNumberText(numeric);
      final negative = amount.startsWith('-');
      return ZarAmountDisplay(
        amount: negative ? amount.substring(1) : amount,
        unit: zarCurrencyCodeLabel(record.currencyCode),
        negative: negative,
        contentAlignment: Alignment.centerRight,
        amountStyle: amountStyle,
        unitStyle: amountStyle,
      );
    }
    return Text(
      recordAssetSummary(record),
      textAlign: TextAlign.right,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: amountStyle,
    );
  }
}

class _OperationPill extends StatelessWidget {
  const _OperationPill({required this.record});
  final AppRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.zarSemantic;
    if (record.status == SettlementStatus.cancelled) {
      return _pill(
        theme: theme,
        color: theme.colorScheme.error,
        icon: CupertinoIcons.xmark_circle,
        label: 'لغو شده',
      );
    }
    final tone = _operationTone(record, semantic);
    return _pill(
      theme: theme,
      color: tone.color,
      icon: tone.icon,
      label: record.operationDisplayLabel,
    );
  }

  static ({Color color, IconData icon}) _operationTone(
    AppRecord record,
    ZarSemanticColors semantic,
  ) {
    final label = record.operationLabel;
    if (record.type == RecordType.deal) {
      if (label == 'فروش') {
        return (color: const Color(0xFFB86A1E), icon: CupertinoIcons.arrow_up_right);
      }
      return (color: const Color(0xFF2F6FED), icon: CupertinoIcons.arrow_down_left);
    }
    if (label == 'دریافت') {
      return (color: semantic.positive, icon: CupertinoIcons.arrow_down_circle);
    }
    return (color: semantic.negative, icon: CupertinoIcons.arrow_up_circle);
  }

  Widget _pill({
    required ThemeData theme,
    required Color color,
    required IconData icon,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 8, 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettlementStatusLabel extends StatelessWidget {
  const _SettlementStatusLabel({required this.record});
  final AppRecord record;

  @override
  Widget build(BuildContext context) {
    final semantic = context.zarSemantic;
    final color = switch (record.status) {
      SettlementStatus.completed => semantic.positive,
      SettlementStatus.cancelled => Theme.of(context).colorScheme.error,
      SettlementStatus.open => const Color(0xFF4A453E),
    };
    return Text(
      record.statusLabel(),
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: color,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _HistoryEmptyState extends StatelessWidget {
  const _HistoryEmptyState({
    required this.hasQuery,
    required this.hasFilters,
    this.onClear,
  });

  final bool hasQuery;
  final bool hasFilters;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final title = hasQuery
        ? 'موردی پیدا نشد'
        : hasFilters
        ? 'موردی با این فیلترها پیدا نشد'
        : 'هنوز سابقه‌ای ثبت نشده';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(CupertinoIcons.clock, size: 32),
            const SizedBox(height: 10),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (!hasQuery && !hasFilters) ...[
              const SizedBox(height: 8),
              Text(
                'این فهرست معاملات و تعهدهاست. گردش فیزیکی صندوق را در تب صندوق ببینید.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
            if (onClear != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: onClear,
                child: const Text('پاک کردن فیلترها'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
