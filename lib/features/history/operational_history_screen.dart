import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../app_core.dart';
import '../../domain/zar_cashbox.dart';
import '../reminders/reminder_model.dart' show dueDateTimeFromJalali;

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

    return Scaffold(
      appBar: AppBar(title: const Text('تاریخچه')),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 48,
              child: TextField(
                key: const ValueKey('history-search'),
                controller: _searchController,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(CupertinoIcons.search, size: 20),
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
            const SizedBox(height: 10),
            SizedBox(
              key: const ValueKey('history-operation-filters'),
              height: 40,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 4),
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
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('history-advanced-filter'),
                  onPressed: _openAdvancedFilters,
                  icon: const Icon(
                    CupertinoIcons.slider_horizontal_3,
                    size: 17,
                  ),
                  label: Text(
                    _advanced.activeCount == 0
                        ? 'فیلترها'
                        : 'فیلترها (${toPersianDigits(_advanced.activeCount.toString())})',
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
                if (hasFilters)
                  TextButton(
                    key: const ValueKey('history-clear-filters'),
                    onPressed: _clearFilters,
                    child: const Text('پاک کردن فیلترها'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  _dateDropdownChip(context),
                  const SizedBox(width: 6),
                  _personDropdownChip(context),
                  const SizedBox(width: 6),
                  _assetDropdownChip(context),
                  if (widget.cashboxes.length > 1) ...[
                    const SizedBox(width: 6),
                    _cashboxDropdownChip(context),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              textDirection: TextDirection.rtl,
              children: [
                Text(
                  'فعالیت‌ها',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${toPersianDigits(items.length.toString())} مورد',
                  key: const ValueKey('history-result-count'),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: items.isEmpty
                  ? _HistoryEmptyState(
                      hasQuery: _query.trim().isNotEmpty,
                      hasFilters: hasFilters,
                      onClear: hasFilters || _query.trim().isNotEmpty
                          ? _clearAll
                          : null,
                    )
                  : Builder(
                      key: const ValueKey('history-list'),
                      builder: (context) {
                        final today = Jalali.fromDateTime(DateTime.now());
                        final yesterday = today.addDays(-1);
                        final sections = <String, List<AppRecord>>{};
                        for (final record in items) {
                          final key =
                              '${record.date.year}-${record.date.month}-${record.date.day}';
                          (sections[key] ??= []).add(record);
                        }
                        final rows = <Widget>[];
                        for (final group in sections.entries) {
                          final first = group.value.first.date;
                          final header = isSameJalali(first, today)
                              ? 'امروز · ${formatJalaliDate(first)}'
                              : isSameJalali(first, yesterday)
                              ? 'دیروز · ${formatJalaliDate(first)}'
                              : formatJalaliDate(first);
                          rows.add(Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 4),
                            child: Row(
                              textDirection: TextDirection.rtl,
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  header,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: theme
                                        .colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  '${toPersianDigits(group.value.length.toString())} مورد',
                                  style: theme.textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ));
                          for (final record in group.value) {
                            rows.add(_HistoryCard(
                              key: ValueKey('history-record-${record.id}'),
                              record: record,
                              personName: widget.personName(record.personId),
                              cashboxAttribution: zarCashboxAttributionForId(
                                record.cashboxId,
                                widget.cashboxes,
                              ),
                              onTap: widget.onTapRecord == null
                                  ? null
                                  : () => widget.onTapRecord!(record),
                            ));
                            rows.add(const SizedBox(height: 8));
                          }
                        }
                        return ListView(
                          padding: const EdgeInsets.only(bottom: 28),
                          children: rows,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Jalali get _todayJalali => Jalali.fromDateTime(DateTime.now());

  ({Jalali from, Jalali to})? _rangeForPreset(String preset) {
    final today = _todayJalali;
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

  String get _dateChipLabel {
    final from = _advanced.from;
    final to = _advanced.to;
    if (from == null || to == null) return 'این هفته';
    if (from == to) {
      if (from == _todayJalali) return 'امروز';
      if (from == _todayJalali.addDays(-1)) return 'دیروز';
    }
    if (from == _rangeForPreset('این هفته')?.from) return 'این هفته';
    if (from == _rangeForPreset('این ماه')?.from) return 'این ماه';
    return 'بازه دلخواه';
  }

  Widget _historyDropdownChip({
    required String iconDefault,
    required String icon,
    required String label,
    required List<PopupMenuEntry<String>> items,
    required ValueChanged<String> onSelected,
    Key? key,
  }) => PopupMenuButton<String>(
    key: key,
    onSelected: onSelected,
    itemBuilder: (_) => items,
    child: Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_iconByName(icon), size: 16,
            color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(width: 4),
          const Icon(CupertinoIcons.chevron_down, size: 14),
        ],
      ),
    ),
  );

  static IconData _iconByName(String name) => switch (name) {
    'calendar_today' => CupertinoIcons.calendar,
    'person' => CupertinoIcons.person,
    'diamond' => CupertinoIcons.tag,
    'wallet' => CupertinoIcons.money_dollar_circle,
    _ => CupertinoIcons.tag,
  };

  Widget _dateDropdownChip(BuildContext context) {
    final presets = ['امروز', 'دیروز', 'این هفته', 'این ماه'];
    return _historyDropdownChip(
      key: const ValueKey('history-date-chip'),
      icon: 'calendar_today',
      iconDefault: 'calendar_today',
      label: _dateChipLabel,
      items: [
        for (final preset in presets)
          PopupMenuItem(value: preset, child: Text(preset)),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'custom', child: Text('بازه دلخواه…')),
      ],
      onSelected: (value) {
        if (value == 'custom') {
          _openAdvancedFilters();
          return;
        }
        final range = _rangeForPreset(value);
        setState(() {
          _advanced = _advanced.copyWith(from: range?.from, to: range?.to);
        });
      },
    );
  }

  Widget _personDropdownChip(BuildContext context) {
    final selectedId = _advanced.personId;
    final selected = widget.people
        .where((person) => person.id == selectedId)
        .firstOrNull;
    return _historyDropdownChip(
      key: const ValueKey('history-person-chip'),
      icon: 'person',
      iconDefault: 'person',
      label: selected?.name ?? 'شخص',
      items: [
        const PopupMenuItem(value: 'all', child: Text('همه اشخاص')),
        for (final person in widget.people)
          PopupMenuItem(value: person.id, child: Text(person.name)),
      ],
      onSelected: (value) => setState(() {
        _advanced = _advanced.copyWith(
          personId: value == 'all' ? null : value,
        );
      }),
    );
  }

  Widget _cashboxDropdownChip(BuildContext context) {
    final selectedId = _advanced.cashboxId;
  final selected = widget.cashboxes
      .where((cashbox) => cashbox.id == selectedId)
      .firstOrNull;
    return _historyDropdownChip(
      key: const ValueKey('history-cashbox-chip'),
      icon: 'wallet',
      iconDefault: 'wallet',
      label: selected?.name ?? 'صندوق',
      items: [
        const PopupMenuItem(value: 'all', child: Text('همه صندوق‌ها')),
        for (final cashbox in widget.cashboxes)
          PopupMenuItem(value: cashbox.id, child: Text(cashbox.name)),
      ],
      onSelected: (value) => setState(() {
        _advanced = _advanced.copyWith(
          cashboxId: value == 'all' ? null : value,
        );
      }),
    );
  }

  Widget _assetDropdownChip(BuildContext context) {
    const options = [
      ('all', 'همه دارایی‌ها'),
      ('gold', 'طلا'),
      ('coin', 'سکه'),
      ('currency', 'ارز'),
      ('cash', 'وجه نقد'),
    ];
    return _historyDropdownChip(
      key: const ValueKey('history-asset-chip'),
      icon: 'diamond',
      iconDefault: 'diamond',
      label: options
          .where((option) => option.$1 == _advanced.asset.name)
          .map((option) => option.$2)
          .firstOrNull ?? 'دارایی',
      items: [
        for (final (value, label) in options)
          PopupMenuItem(value: value, child: Text(label)),
      ],
      onSelected: (value) => setState(() {
        _advanced = _advanced.copyWith(
          asset: HistoryAssetFilter.values
              .where((asset) => asset.name == value)
              .first,
        );
      }),
    );
  }

  Widget _operationChip(
    BuildContext context,
    String label,
    HistoryFilter value,
  ) {    final selected = _operation == value;
    final theme = Theme.of(context);
    return ChoiceChip(
      key: ValueKey('history-operation-${value.name}'),
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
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
    record.type == RecordType.settlement && record.operationLabel == 'تحویل',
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
      if (record.type != RecordType.settlement ||
          record.status != SettlementStatus.cancelled) {
        return false;
      }
      break;
  }
  if (advanced.from != null && record.date.compareTo(advanced.from!) < 0) {
    return false;
  }
  if (advanced.to != null && record.date.compareTo(advanced.to!) > 0) {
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
    dueDateTimeFromJalali(record.date, record.time).isBefore(now);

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

String _normalizeHistoryQuery(String value) =>
    value.trim().toLowerCase().replaceAll('ي', 'ی').replaceAll('ك', 'ک');

class _HistoryAdvancedFilterSheet extends StatefulWidget {
  const _HistoryAdvancedFilterSheet({
    required this.initial,
    required this.people,
  });

  final HistoryAdvancedFilters initial;
  final List<AppPerson> people;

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
            Text('فیلترهای پیشرفته', style: theme.textTheme.titleLarge),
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
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            textDirection: TextDirection.ltr,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                key: ValueKey('history-chevron-${record.id}'),
                width: 36,
                height: 72,
                child: const Center(
                  child: Icon(CupertinoIcons.chevron_left, size: 18),
                ),
              ),
              const SizedBox(width: 8),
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
                          Expanded(
                            child: Text(
                              personName,
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _OperationPill(record: record),
                        ],
                      ),
                      const SizedBox(height: 5),
                      _assetSummary(context),
                      if (cashboxAttribution != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          cashboxAttribution!,
                          textAlign: TextAlign.right,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if ((record.note ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          record.note!.trim(),
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 5),
                      Wrap(
                        textDirection: TextDirection.rtl,
                        spacing: 8,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            formatJalaliDate(record.date),
                            style: theme.textTheme.bodySmall,
                          ),
                          Text(
                            record.timeLabel(),
                            style: theme.textTheme.bodySmall,
                          ),
                          if (record.type == RecordType.settlement)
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

  Widget _assetSummary(BuildContext context) {
    final theme = Theme.of(context);
    final summary = recordAssetSummary(record);
    // All currency codes (including TOMAN→تومان) render as an LTR amount
    // block so the unit stays physically left of the number.
    final currencyAmount = record.currencyCode != null;
    return Align(
      alignment: Alignment.centerRight,
      child: Directionality(
        textDirection: currencyAmount ? TextDirection.ltr : TextDirection.rtl,
        child: Text(
          summary,
          textAlign: currencyAmount ? TextAlign.left : TextAlign.right,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _OperationPill extends StatelessWidget {
  const _OperationPill({required this.record});
  final AppRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDeal = record.type == RecordType.deal;
    if (record.status == SettlementStatus.cancelled) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          'لغو شده',
          style: theme.textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.error,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }
    final color = isDeal
        ? theme.colorScheme.primary
        : record.operationLabel == 'دریافت'
        ? const Color(0xFF2F7D4C)
        : const Color(0xFF8C5A2B);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        record.operationDisplayLabel,
        style: theme.textTheme.bodySmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SettlementStatusLabel extends StatelessWidget {
  const _SettlementStatusLabel({required this.record});
  final AppRecord record;

  @override
  Widget build(BuildContext context) {
    final color = switch (record.status) {
      SettlementStatus.completed => const Color(0xFF2F7D4C),
      SettlementStatus.cancelled => Theme.of(context).colorScheme.error,
      SettlementStatus.open => Theme.of(context).textTheme.bodyMedium?.color,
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
