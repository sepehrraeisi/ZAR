import 'dart:async';

import 'package:flutter/material.dart';
import '../../app_core.dart'
    show toPersianDigits, toPersianNumberText, formatJalaliDate, pickJalaliDate, pickCupertinoTime;
import 'package:shamsi_date/shamsi_date.dart';
import '../../application/zar_cash_projector.dart';
import '../../application/zar_phase_a2_store.dart';
import '../../data/zar_domain_repository.dart';
import '../../domain/zar_cash_entry.dart';
import '../../domain/zar_cashbox.dart';
import '../../domain/zar_domain_models.dart';
import '../../domain/zar_id_generator.dart';
import '../../domain/zar_payment_allocation.dart';
import '../editors/persian_numeric_input_formatter.dart';
import '../theme/zar_theme.dart';
import 'cashbox_delivery_card.dart';
import 'cashbox_obligation_card.dart';
import 'zar_active_cashbox_prefs.dart';
import 'zar_cashbox_picker_field.dart';

class CashboxScreen extends StatefulWidget {
  const CashboxScreen({super.key, required this.store, required this.businessId,
    required this.onOpenRecord, required this.onChanged, this.onOpenDailyReport,
    this.onOpenDailyReportForDate, this.onOpenFinancialReports,
    this.initialTab, this.tabNotifier,
    this.onReload, this.activeCashboxPrefs, this.onActiveCashboxChanged,
    this.canonicalCashProjection, this.financialUnavailable = false,
    this.meltedInventoryFa, this.fxInventoryFa, this.coinCanonicalInventoryFa,
    this.silverCanonicalInventoryFa, this.jewelryCanonicalInventoryFa,
    this.bankPosCheckFa, this.onOpenBankCheck, this.onOpenObservationalStocktake});
  final ZarPhaseA2Store store;
  final String businessId;
  final ValueChanged<String> onOpenRecord;
  final VoidCallback onChanged;
  final VoidCallback? onOpenDailyReport;
  final ValueChanged<Jalali>? onOpenDailyReportForDate;
  final VoidCallback? onOpenFinancialReports;
  final int? initialTab;
  final ValueNotifier<int>? tabNotifier;
  final Future<void> Function()? onReload;
  final ZarActiveCashboxPrefs? activeCashboxPrefs;
  final ValueChanged<String>? onActiveCashboxChanged;

  /// When Accounting Core is live, supply physical balances from canonical
  /// movements (same projector as Home). Legacy cash entries are not used.
  final ZarCashProjection Function(String cashboxId)? canonicalCashProjection;

  /// Foundation on but canonical repo unavailable — never fall back to legacy.
  final bool financialUnavailable;
  /// Canonical melted lot / ownership overlay; display only.
  final String Function(String cashboxId)? meltedInventoryFa;
  /// Canonical FX native-quantity overlay; display only.
  final String Function(String cashboxId)? fxInventoryFa;
  /// Canonical coin native-quantity overlay; display only.
  final String Function(String cashboxId)? coinCanonicalInventoryFa;
  /// Canonical silver native-quantity overlay; display only.
  final String Function(String cashboxId)? silverCanonicalInventoryFa;
  final String Function(String cashboxId)? jewelryCanonicalInventoryFa;
  final String Function(String cashboxId)? bankPosCheckFa;
  final VoidCallback? onOpenBankCheck;
  final VoidCallback? onOpenObservationalStocktake;
  @override
  State<CashboxScreen> createState() => _CashboxScreenState();
}

class _CashboxScreenState extends State<CashboxScreen>
    with TickerProviderStateMixin {
  String? _assetFilter;
  String _activeCashboxId = zarDefaultCashboxId;
  bool _todayOnly = false;
  DateTime? _from, _through;
  TabController? _tabs;
  ValueNotifier<int>? _listenedTab;
  ZarPhaseA2Store get store => widget.store;
  List<ZarCashbox> get _activeTills => zarActiveCashboxes(store.cashboxes);
  ZarCashProjection get projection {
    if (widget.financialUnavailable) {
      return const ZarCashProjection([], []);
    }
    final canonical = widget.canonicalCashProjection;
    if (canonical != null) return canonical(_activeCashboxId);
    return const ZarCashProjector().project(
      entries: store.cashEntries,
      settlements: store.settlements,
      allocations: store.paymentAllocations,
      cashboxId: _activeCashboxId,
    );
  }

  String get _activeCashboxLabel {
    final match = store.cashboxes.where((c) => c.id == _activeCashboxId);
    return match.isEmpty ? zarDefaultCashboxName : match.first.name;
  }

  Future<void> _selectActiveCashbox(String id) async {
    setState(() => _activeCashboxId = id);
    widget.onActiveCashboxChanged?.call(id);
    await widget.activeCashboxPrefs?.write(widget.businessId, id);
  }

  Future<void> _restoreActiveCashbox() async {
    final prefs = widget.activeCashboxPrefs;
    if (prefs == null) {
      if (!mounted) return;
      final id = zarInitialCashboxSelection(store.cashboxes);
      setState(() => _activeCashboxId = id);
      widget.onActiveCashboxChanged?.call(id);
      return;
    }
    final id = await prefs.resolve(widget.businessId, store.cashboxes);
    if (!mounted) return;
    setState(() => _activeCashboxId = id);
    widget.onActiveCashboxChanged?.call(id);
  }

  String number(String value) => toPersianNumberText(value);
  String assetLabel(ZarAssetAmount asset) => toPersianNumberText(cashAssetLabel(asset));
  String date(DateTime value) {
    final local = value.toLocal();
    final hour = toPersianDigits(local.hour.toString().padLeft(2, '0'));
    final minute = toPersianDigits(local.minute.toString().padLeft(2, '0'));
    return '${formatJalaliDate(Jalali.fromDateTime(local))} · $hour:$minute';
  }

  @override
  void initState() {
    super.initState();
    _listenTabNotifier();
    unawaited(_restoreActiveCashbox());
  }

  @override
  void didUpdateWidget(covariant CashboxScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tabNotifier != oldWidget.tabNotifier) _listenTabNotifier();
    if (widget.businessId != oldWidget.businessId ||
        widget.activeCashboxPrefs != oldWidget.activeCashboxPrefs) {
      unawaited(_restoreActiveCashbox());
    } else {
      final resolved = zarInitialCashboxSelection(
        store.cashboxes,
        preferredId: _activeCashboxId,
      );
      if (resolved != _activeCashboxId) {
        setState(() => _activeCashboxId = resolved);
        widget.onActiveCashboxChanged?.call(resolved);
      }
    }
  }

  void _listenTabNotifier() {
    _listenedTab?.removeListener(_onTabRequest);
    _listenedTab = widget.tabNotifier;
    _listenedTab?.addListener(_onTabRequest);
  }

  void _onTabRequest() {
    final target = widget.tabNotifier!.value;
    if (_tabs != null && _tabs!.index != target) _tabs!.animateTo(target);
  }

  @override
  void dispose() {
    _listenedTab?.removeListener(_onTabRequest);
    _tabs?.dispose();
    super.dispose();
  }

  int get _pendingDeliveryCount => store.deals
    .where((d) => d.status != ZarDealStatus.cancelled)
    .where((d) => cashDeliveredForDeal(d, store.cashEntries, store.settlements)
      .entries.any((q) => cashCompare(q.value, cashQuantities(d.amount)[q.key] ?? '0') < 0))
    .length;

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs ??= TabController(length: 3, vsync: this,
      initialIndex: widget.initialTab?.clamp(0, 2) ?? 0);
    return AnimatedBuilder(
      animation: Listenable.merge([store, if (widget.tabNotifier != null) widget.tabNotifier]),
      builder: (context, _) {
        final p = projection;
        final now = DateTime.now();
        final rows = p.lines.where((row) => (_assetFilter == null || row.key == _assetFilter) &&
          (!_todayOnly || DateUtils.isSameDay(row.at.toLocal(), now)) &&
          (_from == null || !row.at.isBefore(_from!)) &&
          (_through == null || row.at.isBefore(_through!))).toList();
        return Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.financialUnavailable ? 'صندوق (ناموجود)' : 'صندوق',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                widget.financialUnavailable
                    ? 'منبع مالی Accounting Core در دسترس نیست'
                    : _activeCashboxLabel,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontFamily: 'Vazirmatn',
                      color: widget.financialUnavailable
                          ? Theme.of(context).colorScheme.error
                          : null,
                    ),
              ),
            ],
          ),
          actions: [
          if (widget.onOpenObservationalStocktake != null)
            IconButton(
              key: const ValueKey('tx15-open-observational-stocktake'),
              tooltip: 'انبارگردانی مشاهده‌ای',
              onPressed: widget.onOpenObservationalStocktake,
              icon: const Icon(Icons.fact_check_outlined),
            ),
          IconButton(
            key: const ValueKey('cashbox-filter-button'),
            tooltip: 'فیلتر صندوق',
            onPressed: _openFilterSheet,
            icon: Badge(
              isLabelVisible: _hasActiveFilters,
              smallSize: 8,
              child: Icon(
                _hasActiveFilters
                    ? Icons.filter_alt
                    : Icons.filter_alt_outlined,
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('cashbox-date-shortcut'),
            tooltip: 'گزارش یک روز',
            icon: const Icon(Icons.calendar_today_outlined),
            onPressed: () async {
              final picked = await pickJalaliDate(
                context,
                Jalali.fromDateTime(DateTime.now()),
              );
              if (picked != null) widget.onOpenDailyReportForDate?.call(picked);
            },
          ),
          PopupMenuButton<String>(
            key: const ValueKey('cashbox-more-button'),
            tooltip: 'گزینه‌های بیشتر',
            onSelected: (value) {
              if (value == 'report') widget.onOpenDailyReport?.call();
              if (value == 'financial') widget.onOpenFinancialReports?.call();
              if (value == 'transfer') _openTransfer();
            },
            itemBuilder: (_) => [
              if (_activeTills.length > 1)
                const PopupMenuItem(
                  value: 'transfer',
                  child: Text('انتقال بین صندوق‌ها'),
                ),
              if (widget.onOpenDailyReport != null)
                const PopupMenuItem(
                  key: ValueKey('cashbox-daily-report'),
                  value: 'report',
                  child: Text('گزارش روزانه امروز'),
                ),
              if (widget.onOpenFinancialReports != null)
                const PopupMenuItem(
                  key: ValueKey('cashbox-financial-reports'),
                  value: 'financial',
                  child: Text('گزارش‌های مالی'),
                ),
            ],
            icon: const Icon(Icons.more_vert),
          ),
        ], bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: TabBar(
              controller: tabs,
              indicatorColor: Theme.of(context).colorScheme.primary,
              indicatorSize: TabBarIndicatorSize.label,
              indicatorWeight: 3,
              dividerColor: Theme.of(context).dividerColor,
              labelColor: Theme.of(context).colorScheme.primary,
              unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
              tabs: [
                const Tab(text: 'مانده و گردش'),
                if (_pendingDeliveryCount > 0)
                  Tab(child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(child: Text('تحویل معاملات', maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, fontFamily: 'Vazirmatn'))),
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: context.zarSemantic.negative,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      alignment: Alignment.center,
                      child: Text(toPersianDigits(_pendingDeliveryCount.toString()),
                        style: TextStyle(fontSize: 10, height: 1, color: context.zarSemantic.onNegative)),
                    ),
                  ]))
                else
                  const Tab(text: 'تحویل معاملات'),
                const Tab(text: 'تعهدهای آینده'),
              ],
            ),
          )),
          body: TabBarView(controller: tabs, children: [
            _balancesAndJournal(p, rows, now),
            _deliveries(),
            _futureObligations(),
          ]),
        );
      },
    );
  }

  Widget _balancesAndJournal(ZarCashProjection p, List<ZarCashLine> rows, DateTime now) {
    final semantic = context.zarSemantic;
    final startOfToday = DateTime(now.year, now.month, now.day).toUtc();
    final visibleKeys = rows.map((r) => r.key).toSet();
    final filteredAll = p.lines.where((l) => visibleKeys.contains(l.key)).toList();
    final opening = filteredAll
      .where((l) => l.at.isBefore(startOfToday))
      .map((l) => l.running)
      .firstOrNull ?? '0';
    final inflow = filteredAll
      .where((l) => !l.at.isBefore(startOfToday) && l.direction == ZarSettlementDirection.receive)
      .fold('0', (sum, l) => cashAdd(sum, l.quantity));
    final outflow = filteredAll
      .where((l) => !l.at.isBefore(startOfToday) && l.direction == ZarSettlementDirection.deliver)
      .fold('0', (sum, l) => cashAdd(sum, l.quantity));

    final dayGroups = <String, List<ZarCashLine>>{};
    for (final row in rows) {
      final key = Jalali.fromDateTime(row.at.toLocal());
      (dayGroups['${key.year}-${key.month}-${key.day}'] ??= []).add(row);
    }

    return Stack(children: [
      ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 150), children: [
        if (p.balances.isEmpty) const Text('صندوق هنوز گردشی ندارد. موجودی واقعی فعلی را از «موجودی آغازین» وارد کنید. خریدهای قبلی، تحویل قطعی محسوب نشده‌اند.'),
        if (widget.meltedInventoryFa != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              widget.meltedInventoryFa!(_activeCashboxId),
              key: const ValueKey('cashbox-melted-inventory'),
            ),
          ),
        if (widget.fxInventoryFa != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              widget.fxInventoryFa!(_activeCashboxId),
              key: const ValueKey('cashbox-fx-inventory'),
            ),
          ),
        if (widget.coinCanonicalInventoryFa != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              widget.coinCanonicalInventoryFa!(_activeCashboxId),
              key: const ValueKey('cashbox-coin-inventory'),
            ),
          ),
        if (widget.silverCanonicalInventoryFa != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              widget.silverCanonicalInventoryFa!(_activeCashboxId),
              key: const ValueKey('cashbox-silver-inventory'),
            ),
          ),
        if (widget.jewelryCanonicalInventoryFa != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              widget.jewelryCanonicalInventoryFa!(_activeCashboxId),
              key: const ValueKey('cashbox-jewelry-inventory'),
            ),
          ),
        if (widget.bankPosCheckFa != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              widget.bankPosCheckFa!(_activeCashboxId),
              key: const ValueKey('cashbox-bank-pos-check'),
            ),
          ),
        if (widget.onOpenBankCheck != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton(
              key: const ValueKey('cashbox-open-bank-check'),
              onPressed: widget.onOpenBankCheck,
              child: const Text('بانک و چک'),
            ),
          ),
        if (_hasActiveFilters) ...[
          _ActiveFilterSummary(
            parts: _filterSummaryParts,
            onClear: _resetFilters,
            onOpen: _openFilterSheet,
          ),
          const SizedBox(height: 12),
        ],
        if (p.balances.isNotEmpty)
          SizedBox(
            height: 108,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: p.balances.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) => _assetCard(p.balances[index]),
            ),
          ),
        // Day strip only when a single asset key is in view — summing تومان with
        // grams/coins into one «مانده اول روز» is meaningless.
        if (p.balances.isNotEmpty && visibleKeys.length == 1) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(children: [
              _dayStat('مانده اول روز', number(opening), null),
              _dayDivider(context),
              _dayStat('ورودی', number(inflow), semantic.positive),
              _dayDivider(context),
              _dayStat('خروجی', number(outflow), semantic.negative),
            ]),
          ),
        ],
        const SizedBox(height: 20),
        for (final entry in dayGroups.entries) ...[
          Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${entry.key == _todayKey(now) ? 'امروز · ' : ''}${formatJalaliDate(Jalali.fromDateTime(entry.value.first.at.toLocal()))}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
              Text('مانده ${number(entry.value.first.running)}',
                style: Theme.of(context).textTheme.labelSmall),
            ],
          )),
          Card(clipBehavior: Clip.antiAlias, child: Column(children: [
            for (final (index, row) in entry.value.indexed) ...[
              if (index > 0) Divider(height: 1, color: Theme.of(context).dividerColor),
              ListTile(
                isThreeLine: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                title: Text('${row.direction == ZarSettlementDirection.receive ? '+' : '−'}${number(row.quantity)} · ${assetLabel(row.asset)}'),
                subtitle: Text(
                  '${row.label}${row.personId == null ? '' : ' · ${store.personName(row.personId!)}'}'
                  '${store.cashboxes.length > 1 ? '\n${zarCashboxAttributionLabel(zarResolveCashboxName(row.cashboxId, store.cashboxes))}' : ''}'
                  '\n${date(row.at)} · مانده ${number(row.running)}',
                ),
                onTap: () => _lineDetail(row),
              ),
            ],
          ])),
        ],
        if (!store.supportsCash) const Text('ثبت دفتر صندوق در این روش ذخیره‌سازی پشتیبانی نمی‌شود.'),
      ]),
      PositionedDirectional(
        bottom: 12, start: 12, end: 12,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))],
          ),
          child: Row(children: [
            Expanded(flex: 100, child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: semantic.positive,
                foregroundColor: semantic.onPositive,
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => _entry('receive'),
              icon: const Icon(Icons.south_west),
              label: const Text('دریافت'),
            )),
            const SizedBox(width: 8),
            Expanded(
              flex: 100,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: semantic.negative,
                  foregroundColor: semantic.onNegative,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => _entry('pay'),
                icon: const Icon(Icons.north_east),
                label: const Text('پرداخت'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 115,
              child: SizedBox(
                height: 48,
                child: PopupMenuButton<String>(
                  tooltip: 'سایر عملیات',
                  onSelected: (v) => _entry(v),
                  itemBuilder: (_) => [
                    if (store.cashEntries.isEmpty) const PopupMenuItem(value: 'opening', child: Text('موجودی آغازین')),
                    const PopupMenuItem(value: 'contribution', child: Text('آورده به صندوق')),
                    const PopupMenuItem(value: 'withdrawal', child: Text('برداشت شخصی')),
                    const PopupMenuItem(value: 'expense', child: Text('هزینه')),
                  ],
                  child: Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.more_horiz, size: 20),
                      const SizedBox(width: 6),
                      Flexible(child: Text('سایر عملیات', style: Theme.of(context).textTheme.labelLarge,
                        overflow: TextOverflow.ellipsis)),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }

  String _todayKey(DateTime now) => '${now.year}-${now.month}-${now.day}';

  Widget _assetCard(ZarCashBalance balance) {
    final selected = _assetFilter == balance.key ||
      (_assetFilter?.startsWith(balance.key.split('|').first) ?? false);
    final semantic = context.zarSemantic;
    final scaffold = Theme.of(context).scaffoldBackgroundColor;
    final negative = balance.quantity.startsWith('-');
    return GestureDetector(
      onTap: () => setState(() => _assetFilter = _assetFilter == balance.key ? null : balance.key),
      child: Container(
        width: 208,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(assetLabel(balance.asset), style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: selected ? scaffold : Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          Text('${number(balance.quantity)}${balance.key.startsWith('gold:') ? ' گرم' : ''}',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: negative ? semantic.negative : (selected ? scaffold : Theme.of(context).colorScheme.onSurface))),
        ]),
      ),
    );
  }

  Widget _dayStat(String label, String value, Color? color) => Expanded(child: Column(children: [
    Text(label, style: Theme.of(context).textTheme.labelSmall),
    const SizedBox(height: 2),
    Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color)),
  ]));

  Widget _dayDivider(BuildContext context) => Container(
    width: 1, height: 28, margin: const EdgeInsets.symmetric(horizontal: 8),
    color: Theme.of(context).colorScheme.onPrimaryContainer.withValues(alpha: .3),
  );


  bool get _hasActiveFilters =>
      _assetFilter != null || _todayOnly || _from != null;

  List<String> get _filterSummaryParts {
    const assetLabels = <(String, String)>[
      ('وجه نقد', 'currency:TOMAN'),
      ('طلا', 'gold:'),
      ('ارز', 'currency:'),
      ('سکه', 'coin:'),
    ];
    final parts = <String>[];
    if (_activeTills.length > 1) {
      parts.add(_activeCashboxLabel);
    }
    if (_assetFilter != null) {
      String? matchedLabel;
      for (final pair in assetLabels) {
        final kind = pair.$2;
        if (_assetFilter == kind || _assetFilter!.startsWith(kind)) {
          matchedLabel = pair.$1;
          break;
        }
      }
      parts.add(matchedLabel ?? 'دارایی');
    }
    if (_todayOnly) {
      parts.add('امروز');
    } else if (_from != null && _through != null) {
      final end = _through!.subtract(const Duration(days: 1));
      final fromLabel = formatJalaliDate(Jalali.fromDateTime(_from!));
      final throughLabel = formatJalaliDate(Jalali.fromDateTime(end));
      parts.add('$fromLabel تا $throughLabel');
    }
    return parts;
  }

  void _resetFilters() {
    setState(() {
      _assetFilter = null;
      _todayOnly = false;
      _from = null;
      _through = null;
    });
  }

  void _openFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text(
                  'فیلتر صندوق',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (_activeTills.length > 1) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                  child: Text(
                    'صندوق فعال',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ),
                for (final cashbox in _activeTills)
                  ListTile(
                    leading: const Icon(Icons.account_balance_wallet_outlined),
                    title: Text(cashbox.name),
                    trailing: cashbox.id == _activeCashboxId
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () {
                      Navigator.pop(sheetContext);
                      unawaited(_selectActiveCashbox(cashbox.id));
                    },
                  ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Text(
                  'نوع دارایی',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.all_inclusive),
                title: const Text('همه'),
                trailing: _assetFilter == null ? const Icon(Icons.check) : null,
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() => _assetFilter = null);
                },
              ),
              for (final (label, kind) in const [
                ('وجه نقد', 'currency:TOMAN'),
                ('طلا', 'gold:'),
                ('ارز', 'currency:'),
                ('سکه', 'coin:'),
              ])
                ListTile(
                  leading: Icon(switch (kind) {
                    'currency:TOMAN' => Icons.payments_outlined,
                    'gold:' => Icons.diamond_outlined,
                    'currency:' => Icons.currency_exchange,
                    _ => Icons.monetization_on_outlined,
                  }),
                  title: Text(label),
                  trailing: _assetFilter == kind ||
                          (_assetFilter?.startsWith(kind) ?? false)
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    setState(() => _assetFilter = kind);
                  },
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Text(
                  'زمان',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.date_range_outlined),
                title: const Text('همه'),
                trailing: !_todayOnly && _from == null
                    ? const Icon(Icons.check)
                    : null,
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() {
                    _todayOnly = false;
                    _from = null;
                    _through = null;
                  });
                },
              ),
              ListTile(
                leading: const Icon(Icons.today_outlined),
                title: const Text('امروز'),
                trailing: _todayOnly ? const Icon(Icons.check) : null,
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() {
                    _todayOnly = true;
                    _from = null;
                    _through = null;
                  });
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit_calendar_outlined),
                title: const Text('انتخاب بازه تاریخ'),
                subtitle: _from != null && _through != null
                    ? Text(
                        '${formatJalaliDate(Jalali.fromDateTime(_from!))} تا ${formatJalaliDate(Jalali.fromDateTime(_through!.subtract(const Duration(days: 1))))}',
                      )
                    : null,
                trailing: _from != null ? const Icon(Icons.check) : null,
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await _pickRange();
                },
              ),
              if (_hasActiveFilters)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: TextButton(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _resetFilters();
                    },
                    child: const Text('پاک کردن فیلترها'),
                  ),
                )
              else
                const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickRange() async {
    final start = await pickJalaliDate(context, Jalali.fromDateTime(_from ?? DateTime.now()));
    if (start == null || !mounted) return;
    final end = await pickJalaliDate(context, start);
    if (end == null || !mounted) return;
    final a = start.toDateTime(), b = end.toDateTime();
    if (b.isBefore(a)) return;
    setState(() { _from = a; _through = b.add(const Duration(days: 1)); _todayOnly = false; });
  }

  List<CashboxDeliveryAssetProgress> _pendingAssetsFor(ZarDeal deal) {
    final deliveredMap =
        cashDeliveredForDeal(deal, store.cashEntries, store.settlements);
    final assets = cashSplitAssets(deal.amount).fold<Map<String, ZarAssetAmount>>(
      {},
      (map, a) => map..putIfAbsent(cashQuantities(a).keys.single, () => a),
    );
    final pending = <CashboxDeliveryAssetProgress>[];
    for (final entry in assets.entries) {
      final total = cashQuantities(deal.amount)[entry.key] ?? '0';
      final delivered = deliveredMap[entry.key] ?? '0';
      final remaining = cashAdd(total, delivered, sign: -1);
      if (cashCompare(remaining, '0') <= 0) continue;
      pending.add(
        CashboxDeliveryAssetProgress(
          asset: entry.value,
          total: total,
          delivered: delivered,
          remaining: remaining,
        ),
      );
    }
    return pending;
  }

  Widget _deliveries() {
    final pendingDeals = store.deals
        .where((d) => d.status != ZarDealStatus.cancelled)
        .map((deal) => (deal: deal, assets: _pendingAssetsFor(deal)))
        .where((row) => row.assets.isNotEmpty)
        .toList(growable: false);

    if (pendingDeals.isEmpty) {
      return const CashboxDeliveryEmptyState();
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        CashboxDeliverySummary(count: pendingDeals.length),
        const SizedBox(height: 12),
        for (final row in pendingDeals) ...[
          CashboxDeliveryCard(
            deal: row.deal,
            personName: store.personName(row.deal.personId),
            pendingAssets: row.assets,
            onDeliverAsset: (asset, remaining) => _entry(
              'delivery',
              asset: asset,
              deliveryDeal: row.deal,
              maximum: remaining,
            ),
            onOpenDeal: () => widget.onOpenRecord(row.deal.id),
            onRegisterPayment: row.deal.pricing == null
                ? null
                : () => _entry(
                      row.deal.type == ZarDealType.buy ? 'pay' : 'receive',
                      asset: ZarCurrencyAssetAmount(
                        ZarCurrencyAmount(
                          code: 'TOMAN',
                          minorUnits: 1,
                          minorUnitScale: 0,
                        ),
                      ),
                      financialDeal: row.deal,
                    ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _futureObligations() {
    final now = DateTime.now().toUtc();
    final open = store.settlements.where((s) => s.isOpen).toList()
      ..sort((a, b) {
        final aOverdue = a.scheduledAt.isBefore(now);
        final bOverdue = b.scheduledAt.isBefore(now);
        if (aOverdue != bOverdue) return aOverdue ? -1 : 1;
        return a.scheduledAt.compareTo(b.scheduledAt);
      });
    final overdueCount =
        open.where((s) => s.scheduledAt.isBefore(now)).length;

    if (open.isEmpty) {
      return const CashboxObligationEmptyState();
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        CashboxObligationSummary(total: open.length, overdue: overdueCount),
        const SizedBox(height: 4),
        Text(
          'این تعهدها تا زمان انجام، ماندهٔ واقعی صندوق را تغییر نمی‌دهند.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 12),
        for (final settlement in open) ...[
          CashboxObligationCard(
            settlement: settlement,
            personName: store.personName(settlement.personId),
            overdue: settlement.scheduledAt.isBefore(now),
            onTap: () => widget.onOpenRecord(settlement.id),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Future<void> _lineDetail(ZarCashLine row) async {
    final e = row.entry;
    final canReverse = e != null && e.kind != ZarCashEntryKind.opening && e.kind != ZarCashEntryKind.reversal &&
      !store.cashEntries.any((r) => r.reversesId == e.id);
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (context) => SafeArea(
      child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(row.label, style: const TextStyle(fontSize: 20)),
        Text('${assetLabel(row.asset)}: ${number(row.quantity)}'),
        Text('مانده پس از سند: ${number(row.running)}'), Text(date(row.at)),
        if (e?.countedQuantity != null) Text('شمارش: ${number(e!.countedQuantity!)} · انتظار: ${number(e.expectedQuantity!)}'),
        if (row.settlement != null) TextButton(onPressed: () { Navigator.pop(context); widget.onOpenRecord(row.id); }, child: const Text('باز کردن سند')),
        if (canReverse) OutlinedButton(onPressed: () { Navigator.pop(context); _entry('reversal', asset: row.asset, reversal: e); }, child: const Text('ثبت برگشت با دلیل')),
      ])),
    ));
  }

  Future<void> _entry(String operation, {ZarAssetAmount? asset, String? expected,
    ZarDeal? deliveryDeal, ZarDeal? financialDeal, String? maximum, ZarCashEntry? reversal}) async {
    final saved = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, useSafeArea: true,
      builder: (_) => _CashEntrySheet(
        store: store,
        businessId: widget.businessId,
        cashboxId: _activeCashboxId,
        operation: operation,
        initialAsset: asset,
        expected: expected,
        deliveryDeal: deliveryDeal,
        financialDeal: financialDeal,
        maximum: maximum,
        reversal: reversal,
        onReload: widget.onReload,
      ));
    if (saved == true) widget.onChanged();
  }

  Future<void> _openTransfer() async {
    if (_activeTills.length < 2) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CashTransferSheet(
        store: store,
        businessId: widget.businessId,
        defaultFromCashboxId: _activeCashboxId,
        onReload: widget.onReload,
      ),
    );
    if (saved == true) widget.onChanged();
  }
}

class _CashTransferSheet extends StatefulWidget {
  const _CashTransferSheet({
    required this.store,
    required this.businessId,
    required this.defaultFromCashboxId,
    this.onReload,
  });
  final ZarPhaseA2Store store;
  final String businessId;
  final String defaultFromCashboxId;
  final Future<void> Function()? onReload;

  @override
  State<_CashTransferSheet> createState() => _CashTransferSheetState();
}

class _CashTransferSheetState extends State<_CashTransferSheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController(text: 'انتقال بین صندوق‌ها');
  final _purity = TextEditingController(text: '750');
  final _weight = TextEditingController(text: '0.5');
  late String _fromCashboxId;
  late String _toCashboxId;
  String _type = 'cash';
  String _currency = 'USD';
  ZarCoinType? _coin;
  String? _error;
  bool _saving = false;
  bool _reloading = false;
  bool _needsReload = false;

  @override
  void initState() {
    super.initState();
    final boxes = zarActiveCashboxes(widget.store.cashboxes);
    final preferred = zarInitialCashboxSelection(
      boxes,
      preferredId: widget.defaultFromCashboxId,
    );
    _fromCashboxId = preferred;
    _toCashboxId = boxes.firstWhere((c) => c.id != _fromCashboxId).id;
    _coin = widget.store.coinTypes.where((c) => !c.archived).firstOrNull;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _purity.dispose();
    _weight.dispose();
    super.dispose();
  }

  ZarAssetAmount _template() {
    switch (_type) {
      case 'gold':
        return ZarGoldAssetAmount(
          ZarGoldQuantity(
            decimal: '1',
            purity: normalizeGoldFineness(_purity.text),
          ),
        );
      case 'silver':
        return ZarSilverAssetAmount(
          ZarSilverQuantity(
            decimal: '1',
            purity: normalizeGoldFineness(_purity.text),
          ),
        );
      case 'coin':
        final coin = _coin;
        if (coin == null) {
          throw const FormatException('نوع سکه را انتخاب کنید.');
        }
        return ZarCoinBundleAmount([
          ZarCoinLine(
            id: zarNewId('coin'),
            coinTypeId: coin.id,
            coinTypeNameSnapshot: coin.name,
            quantity: 1,
            weightPerPieceGrams: coin.category == ZarCoinCategory.parsian
                ? normalizeDecimal(_weight.text)
                : coin.defaultWeightGrams,
            fineness: coin.category == ZarCoinCategory.parsian
                ? normalizeGoldFineness(_purity.text)
                : coin.defaultFineness,
          ),
        ]);
      case 'currency':
        return ZarCurrencyAssetAmount(
          ZarCurrencyAmount(code: _currency, minorUnits: 1),
        );
      default:
        return ZarCurrencyAssetAmount(
          ZarCurrencyAmount(
            code: 'TOMAN',
            minorUnits: 1,
            minorUnitScale: 0,
          ),
        );
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
      _needsReload = false;
    });
    try {
      if (_fromCashboxId == _toCashboxId) {
        throw const FormatException('صندوق مبدأ و مقصد باید متفاوت باشند.');
      }
      final note = _note.text.trim();
      if (note.isEmpty) {
        throw const FormatException('شرح یا دلیل را وارد کنید.');
      }
      final raw = normalizeDecimal(_amount.text);
      if (_type == 'cash') {
        final parsed = ZarExactDecimal.parse(raw);
        if (parsed.scale > 0) {
          throw const FormatException('مبلغ تومان باید عدد صحیح باشد.');
        }
      }
      final amount = cashWithQuantity(_template(), raw);
      final qty = cashQuantities(amount).values.single;
      if (cashCompare(qty, '0') <= 0) {
        throw const FormatException('مقدار باید بیشتر از صفر باشد.');
      }
      final transferId = zarNewId('xfer');
      final pair = zarBuildCashTransferPair(
        transferId: transferId,
        outId: zarNewId('cash'),
        inId: zarNewId('cash'),
        businessId: widget.businessId,
        fromCashboxId: _fromCashboxId,
        toCashboxId: _toCashboxId,
        amount: amount,
        occurredAt: DateTime.now().toUtc(),
        note: note,
      );
      await widget.store.transferCashBetweenCashboxes(
        out: pair.out,
        inEntry: pair.inEntry,
      );
      if (mounted) Navigator.pop(context, true);
    } on FormatException catch (error) {
      if (mounted) {
        setState(
          () => _error = 'ثبت انجام نشد: ${zarUserFacingFormatException(error)}',
        );
      }
    } catch (error) {
      if (!mounted) return;
      final conflict = error is ZarCloudWriteConflictException ? error : null;
      setState(() {
        _error = conflict?.message ??
            'تأیید ثبت انجام نشد؛ تلاش دوباره همان سند را ارسال می‌کند.';
        _needsReload =
            conflict?.needsReload == true && widget.onReload != null;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final boxes = zarActiveCashboxes(widget.store.cashboxes);
    final amountLabel = switch (_type) {
      'cash' => 'مبلغ (تومان)',
      'currency' => 'مقدار ارز',
      'gold' => 'وزن طلا (گرم)',
      'silver' => 'وزن نقره (گرم)',
      'coin' => 'تعداد سکه',
      _ => 'مقدار',
    };
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('انتقال بین صندوق‌ها',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey('xfer-from-$_fromCashboxId'),
                initialValue: _fromCashboxId,
                decoration: const InputDecoration(labelText: 'از صندوق'),
                items: [
                  for (final box in boxes)
                    DropdownMenuItem(value: box.id, child: Text(box.name)),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _fromCashboxId = value!),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey('xfer-to-$_toCashboxId'),
                initialValue: _toCashboxId,
                decoration: const InputDecoration(labelText: 'به صندوق'),
                items: [
                  for (final box in boxes)
                    DropdownMenuItem(value: box.id, child: Text(box.name)),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _toCashboxId = value!),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey('xfer-type-$_type'),
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'نوع دارایی'),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('وجه نقد')),
                  DropdownMenuItem(value: 'gold', child: Text('طلا')),
                  DropdownMenuItem(value: 'silver', child: Text('نقره')),
                  DropdownMenuItem(value: 'coin', child: Text('سکه')),
                  DropdownMenuItem(value: 'currency', child: Text('ارز')),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _type = value!),
              ),
              if (_type == 'currency') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('xfer-currency-$_currency'),
                  initialValue: _currency,
                  decoration: const InputDecoration(labelText: 'کد ارز'),
                  items: {
                    ...widget.store.currencyTypes
                        .where((c) => !c.archived)
                        .map((c) => c.code),
                    'USD',
                  }
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _currency = value!),
                ),
              ],
              if (_type == 'coin') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<ZarCoinType>(
                  key: ValueKey('xfer-coin-${_coin?.id}'),
                  initialValue: _coin,
                  decoration: const InputDecoration(labelText: 'نوع سکه'),
                  items: widget.store.coinTypes
                      .where((c) => !c.archived)
                      .map(
                        (c) => DropdownMenuItem(value: c, child: Text(c.name)),
                      )
                      .toList(),
                  onChanged:
                      _saving ? null : (value) => setState(() => _coin = value),
                ),
              ],
              if (_type == 'gold' ||
                  _type == 'silver' ||
                  (_type == 'coin' &&
                      _coin?.category == ZarCoinCategory.parsian)) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _purity,
                  enabled: !_saving,
                  decoration: const InputDecoration(labelText: 'عیار'),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [
                    PersianNumericInputFormatter(group: false),
                  ],
                ),
              ],
              if (_type == 'coin' &&
                  _coin?.category == ZarCoinCategory.parsian) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _weight,
                  enabled: !_saving,
                  decoration:
                      const InputDecoration(labelText: 'وزن هر سکه (گرم)'),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [
                    PersianNumericInputFormatter(group: false),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('cash-transfer-amount'),
                controller: _amount,
                enabled: !_saving,
                decoration: InputDecoration(labelText: amountLabel),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  PersianNumericInputFormatter(
                    group: _type == 'cash' || _type == 'currency',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _note,
                enabled: !_saving,
                decoration: const InputDecoration(labelText: 'شرح'),
                minLines: 1,
                maxLines: 3,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: context.zarSemantic.negative)),
              ],
              if (_needsReload) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const ValueKey('cash-transfer-reload'),
                  onPressed: _reloading
                      ? null
                      : () async {
                          setState(() => _reloading = true);
                          try {
                            await widget.onReload?.call();
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('اطلاعات از سرور تازه شد.'),
                              ),
                            );
                            Navigator.pop(this.context, false);
                          } finally {
                            if (mounted) setState(() => _reloading = false);
                          }
                        },
                  child: const Text('تازه‌سازی از سرور'),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('cash-transfer-save'),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('ثبت انتقال'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CashEntrySheet extends StatefulWidget {
  const _CashEntrySheet({
    required this.store,
    required this.businessId,
    required this.cashboxId,
    required this.operation,
    this.initialAsset,
    this.expected,
    this.deliveryDeal,
    this.financialDeal,
    this.maximum,
    this.reversal,
    this.onReload,
  });
  final ZarPhaseA2Store store;
  final String businessId, cashboxId, operation;
  final ZarAssetAmount? initialAsset;
  final String? expected, maximum;
  final ZarDeal? deliveryDeal, financialDeal;
  final ZarCashEntry? reversal;
  final Future<void> Function()? onReload;
  @override
  State<_CashEntrySheet> createState() => _CashEntrySheetState();
}

class _CashEntrySheetState extends State<_CashEntrySheet> {
  final _quantity = TextEditingController(), _reason = TextEditingController();
  final _purity = TextEditingController(text: '750'), _weight = TextEditingController(text: '0.5');
  final _id = zarNewId('cash');
  ZarCashEntry? _pendingEntry;
  ZarSettlement? _pendingSettlement;
  String _type = 'cash', _currency = 'USD';
  late String _cashboxId;
  ZarCoinType? _coin;
  String? _person, _error;
  bool _saving = false, _reloading = false, _needsReload = false, _future = false;
  DateTime _at = DateTime.now();
  bool get customer => widget.operation == 'receive' || widget.operation == 'pay';
  String number(String value) => toPersianNumberText(value);
  String assetLabel(ZarAssetAmount asset) => toPersianNumberText(cashAssetLabel(asset));
  String get title => switch (widget.operation) {
    'receive' => 'دریافت به صندوق', 'pay' => 'پرداخت از صندوق', 'opening' => 'موجودی آغازین',
    'count' => 'شمارش و تطبیق', 'delivery' => 'تحویل بابت معامله', 'reversal' => 'برگشت سند',
    'withdrawal' => 'برداشت شخصی', 'expense' => 'هزینه', _ => 'آورده به صندوق',
  };
  @override
  void initState() {
    super.initState();
    _cashboxId = zarInitialCashboxSelection(
      widget.store.cashboxes,
      preferredId: widget.reversal?.cashboxId ?? widget.cashboxId,
    );
    _person = widget.financialDeal?.personId;
    _quantity.text = toPersianNumberText(widget.maximum ?? (widget.reversal == null ? '' : cashQuantities(widget.reversal!.amount).values.single));
    _coin = widget.store.coinTypes.where((c) => !c.archived).firstOrNull;
    if (widget.operation == 'delivery') _reason.text = 'تحویل واقعی بابت معامله';
    if (widget.operation == 'opening') _reason.text = 'موجودی واقعی در شروع صندوق';
    if (widget.financialDeal != null) _reason.text = 'وجه بابت معامله';
  }
  @override
  void dispose() { _quantity.dispose(); _reason.dispose(); _purity.dispose(); _weight.dispose(); super.dispose(); }

  ZarAssetAmount template() {
    if (widget.initialAsset != null) return widget.initialAsset!;
    switch (_type) {
      case 'gold':
        return ZarGoldAssetAmount(
          ZarGoldQuantity(
            decimal: '1',
            purity: normalizeGoldFineness(_purity.text),
          ),
        );
      case 'silver':
        return ZarSilverAssetAmount(
          ZarSilverQuantity(
            decimal: '1',
            purity: normalizeGoldFineness(_purity.text),
          ),
        );
      case 'coin':
        final coin = _coin;
        if (coin == null) throw const FormatException('نوع سکه را انتخاب کنید.');
        return ZarCoinBundleAmount([ZarCoinLine(id: _id, coinTypeId: coin.id,
          coinTypeNameSnapshot: coin.name, quantity: 1,
          weightPerPieceGrams: coin.category == ZarCoinCategory.parsian ? normalizeDecimal(_weight.text) : coin.defaultWeightGrams,
          fineness: coin.category == ZarCoinCategory.parsian ? normalizeGoldFineness(_purity.text) : coin.defaultFineness)]);
      default: return ZarCurrencyAssetAmount(ZarCurrencyAmount(code: _type == 'cash' ? 'TOMAN' : _currency, minorUnits: 1, minorUnitScale: _type == 'cash' ? 0 : 2));
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(top: false, child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85 - MediaQuery.viewInsetsOf(context).bottom * .15),
      child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          if (zarShowsCashboxPicker(widget.store.cashboxes) &&
              widget.reversal == null) ...[
            ZarCashboxPickerField(
              cashboxes: widget.store.cashboxes,
              selectedId: zarResolveSelectedCashboxId(
                _cashboxId,
                widget.store.cashboxes,
              ),
              enabled: !_saving,
              onSelected: (id) => setState(() => _cashboxId = id),
            ),
            const SizedBox(height: 14),
          ],
          if (widget.initialAsset != null) ...[
            Text(
              assetLabel(widget.initialAsset!),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 14),
          ] else ...[
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'نوع دارایی'),
              items: const [
                DropdownMenuItem(value: 'cash', child: Text('وجه نقد')),
                DropdownMenuItem(value: 'gold', child: Text('طلا')),
                DropdownMenuItem(value: 'silver', child: Text('نقره')),
                DropdownMenuItem(value: 'coin', child: Text('سکه')),
                DropdownMenuItem(value: 'currency', child: Text('ارز')),
              ],
              onChanged: _saving ? null : (v) => setState(() => _type = v!),
            ),
            if (_type == 'currency') ...[
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _currency,
                decoration: const InputDecoration(labelText: 'کد ارز'),
                items: {
                  ...widget.store.currencyTypes
                      .where((c) => !c.archived)
                      .map((c) => c.code),
                  'USD',
                }
                    .map(
                      (c) => DropdownMenuItem(value: c, child: Text(c)),
                    )
                    .toList(),
                onChanged:
                    _saving ? null : (v) => setState(() => _currency = v!),
              ),
            ],
            if (_type == 'coin') ...[
              const SizedBox(height: 14),
              DropdownButtonFormField<ZarCoinType>(
                initialValue: _coin,
                decoration: const InputDecoration(labelText: 'نوع سکه'),
                items: widget.store.coinTypes
                    .where((c) => !c.archived)
                    .map(
                      (c) => DropdownMenuItem(value: c, child: Text(c.name)),
                    )
                    .toList(),
                onChanged: _saving ? null : (v) => setState(() => _coin = v),
              ),
            ],
            if (_type == 'gold' ||
                _type == 'silver' ||
                (_type == 'coin' &&
                    _coin?.category == ZarCoinCategory.parsian)) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _purity,
                enabled: !_saving,
                decoration: const InputDecoration(labelText: 'عیار'),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [
                  PersianNumericInputFormatter(group: false),
                ],
              ),
            ],
            if (_type == 'coin' &&
                _coin?.category == ZarCoinCategory.parsian) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _weight,
                enabled: !_saving,
                decoration:
                    const InputDecoration(labelText: 'وزن هر سکه (گرم)'),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [
                  PersianNumericInputFormatter(group: false),
                ],
              ),
            ],
            const SizedBox(height: 14),
          ],
          if (customer) ...[
            DropdownButtonFormField<String>(
              initialValue: _person,
              decoration: const InputDecoration(labelText: 'طرف حساب'),
              items: widget.store.domainPeople
                  .where((p) => !p.archived || p.id == _person)
                  .map(
                    (p) => DropdownMenuItem(
                      value: p.id,
                      child: Text(p.displayName),
                    ),
                  )
                  .toList(),
              onChanged: _saving || widget.financialDeal != null
                  ? null
                  : (v) => setState(() => _person = v),
            ),
            const SizedBox(height: 14),
          ],
          if (widget.maximum != null) ...[
            Text(
              'حداکثر باقی‌مانده: ${number(widget.maximum!)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 8),
          ],
          if (widget.expected != null) ...[
            Text(
              'مانده محاسباتی: ${number(widget.expected!)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            key: const ValueKey('cash-quantity'),
            controller: _quantity,
            enabled: !_saving && widget.reversal == null,
            decoration: InputDecoration(
              labelText: widget.operation == 'count'
                  ? 'مقدار شمارش‌شده'
                  : 'مقدار / مبلغ',
            ),
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [PersianNumericInputFormatter()],
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('cash-reason'),
            controller: _reason,
            enabled: !_saving,
            decoration: const InputDecoration(labelText: 'شرح / دلیل'),
            maxLines: 2,
          ),
          if (customer && widget.financialDeal == null) ...[
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('برای آینده (هنوز انجام نشده)'),
              value: _future,
              onChanged: _saving
                  ? null
                  : (v) => setState(() {
                        _future = v;
                        _at = DateTime.now();
                      }),
            ),
          ],
          if (_future)
            TextButton(
              onPressed: _saving ? null : _pickDate,
              child: Text(
                'سررسید: ${formatJalaliDate(Jalali.fromDateTime(_at))} ${toPersianDigits(_at.hour.toString().padLeft(2, '0'))}:${toPersianDigits(_at.minute.toString().padLeft(2, '0'))}',
              ),
            ),
          if (widget.operation == 'opening') ...[
            const SizedBox(height: 8),
            Text(
              'از زمان این ثبت، گردش‌های قبل از آن در مانده این دارایی منظور نمی‌شوند؛ سوابق حفظ می‌شوند. برای مانده صفر نیازی به ثبت آغازین نیست.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('cash-save'),
            onPressed: (_saving || _reloading) ? null : _save,
            child: Text(
              _saving || _reloading ? 'در حال ثبت…' : 'ثبت و تأیید',
            ),
          ),
          if (_needsReload) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              key: const ValueKey('cash-reload'),
              onPressed: (_saving || _reloading) ? null : _reload,
              child: const Text('تازه‌سازی از سرور'),
            ),
          ],
        ],
      )),
    )),
  );

  Future<void> _pickDate() async {
    final day = await pickJalaliDate(context, Jalali.fromDateTime(_at));
    if (day == null || !mounted) return;
    final time = await pickCupertinoTime(context, TimeOfDay.fromDateTime(_at));
    final g = day.toGregorian();
    if (time != null && mounted) setState(() => _at = DateTime(g.year, g.month, g.day, time.hour, time.minute));
  }

  Future<void> _reload() async {
    final reload = widget.onReload;
    if (reload == null || _reloading || _saving) return;
    setState(() {
      _reloading = true;
      _error = null;
    });
    try {
      await reload();
      if (!mounted) return;
      setState(() {
        _reloading = false;
        _needsReload = false;
        _error = 'اطلاعات از سرور تازه شد. دوباره ذخیره کنید.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _reloading = false;
        _error = 'تازه‌سازی ناموفق بود. اتصال را بررسی کنید.';
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() { _saving = true; _error = null; _needsReload = false; });
    try {
      if (_pendingEntry != null || _pendingSettlement != null) {
        await _persistPending();
        if (mounted) Navigator.pop(context, true);
        return;
      }
      // Validate required fields before normalizeDecimal so empty amounts show
      // Persian copy, not an English FormatException mid-flow.
      if (customer && _person == null) {
        throw const FormatException('طرف حساب را انتخاب کنید.');
      }
      if (_reason.text.trim().isEmpty) {
        throw const FormatException('شرح یا دلیل را وارد کنید.');
      }
      if (_future) {
        final now = DateTime.now();
        final startOfToday = DateTime(now.year, now.month, now.day);
        // Same calendar day is allowed (shops schedule «امروز»); only past days reject.
        if (_at.isBefore(startOfToday)) {
          throw const FormatException('سررسید نمی‌تواند قبل از امروز باشد.');
        }
      }
      final raw = normalizeDecimal(_quantity.text);
      final base = template();
      if (widget.operation != 'count' && cashCompare(raw, '0') <= 0) {
        throw const FormatException('مقدار باید بیشتر از صفر باشد.');
      }
      var quantity = raw;
      var direction = widget.operation == 'pay' || widget.operation == 'withdrawal' || widget.operation == 'expense'
        ? ZarSettlementDirection.deliver : ZarSettlementDirection.receive;
      String? expected;
      if (widget.operation == 'count') {
        final tillId = zarResolveSelectedCashboxId(
          _cashboxId,
          widget.store.cashboxes,
        );
        final current = const ZarCashProjector().project(
          entries: widget.store.cashEntries,
          settlements: widget.store.settlements,
          allocations: widget.store.paymentAllocations,
          cashboxId: tillId,
        );
        final key = cashQuantities(base).keys.single;
        expected = current.balances.where((b) => b.key == key).firstOrNull?.quantity ?? '0';
        final delta = cashAdd(raw, expected, sign: -1);
        if (delta == '0') {
          if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('شمارش با مانده صندوق برابر است؛ اختلافی وجود ندارد.'))); Navigator.pop(context, true); }
          return;
        }
        direction = delta.startsWith('-') ? ZarSettlementDirection.deliver : ZarSettlementDirection.receive;
        quantity = delta.replaceFirst('-', '');
      }
      if (widget.deliveryDeal != null) {
        final deal = widget.deliveryDeal!;
        final key = cashQuantities(base).keys.single;
        final delivered = cashDeliveredForDeal(deal, widget.store.cashEntries, widget.store.settlements)[key] ?? '0';
        final remaining = cashAdd(cashQuantities(deal.amount)[key]!, delivered, sign: -1);
        if (cashCompare(quantity, remaining) > 0) throw const FormatException('مقدار از باقی‌مانده معامله بیشتر است.');
        direction = deal.type == ZarDealType.buy ? ZarSettlementDirection.receive : ZarSettlementDirection.deliver;
      }
      if (widget.reversal != null) direction = widget.reversal!.direction == ZarSettlementDirection.receive ? ZarSettlementDirection.deliver : ZarSettlementDirection.receive;
      final amount = cashWithQuantity(base, quantity);
      final now = DateTime.now().toUtc();
      if (customer) {
        if (widget.financialDeal != null) {
          final d = widget.financialDeal!;
          final linked = widget.store.settlements.where((s) => s.dealId == d.id && s.status == ZarSettlementStatus.completed && s.direction == direction);
          var paid = BigInt.zero;
          final assignedSources = widget.store.paymentAllocations.map((r) => r.settlementId).toSet();
          for (final s in linked) { if (!assignedSources.contains(s.id)) paid += zarWholeToman(s.amount) ?? BigInt.zero; }
          for (final r in widget.store.paymentAllocations.where((r) => r.targetType == ZarPaymentAllocationTarget.deal && r.targetId == d.id)) {
            if (widget.store.settlementById(r.settlementId)?.status == ZarSettlementStatus.completed) paid += BigInt.from(r.amount.wholeTomans);
          }
          final remaining = BigInt.from(d.pricing!.totalToman.wholeTomans) - paid;
          if (zarWholeToman(amount)! > remaining) throw const FormatException('مبلغ از باقی‌مانده تسویه معامله بیشتر است؛ پیش‌پرداخت را به صورت دریافت/پرداخت آزاد ثبت کنید.');
        }
        _pendingSettlement = ZarSettlement(id: _id, businessId: widget.financialDeal?.businessId ?? widget.businessId,
          personId: _person!, dealId: widget.financialDeal?.id, direction: direction, amount: amount,
          scheduledAt: _future ? _at.toUtc() : now, hasTime: true,
          status: _future ? ZarSettlementStatus.open : ZarSettlementStatus.completed,
          completedAt: _future ? null : now, completedBy: _future ? null : widget.store.actorId,
          note: _reason.text.trim(), createdBy: widget.store.actorId, createdAt: now, updatedAt: now,
          createdFromDevice: widget.store.deviceRef,
          updatedFromDevice: widget.store.deviceRef,
          cashboxId: zarResolveSelectedCashboxId(
            _cashboxId,
            widget.store.cashboxes,
          ));
      } else {
        final kind = switch (widget.operation) {
          'opening' => ZarCashEntryKind.opening, 'count' => ZarCashEntryKind.adjustment,
          'delivery' => ZarCashEntryKind.delivery, 'reversal' => ZarCashEntryKind.reversal,
          'withdrawal' => ZarCashEntryKind.withdrawal, 'expense' => ZarCashEntryKind.expense,
          _ => ZarCashEntryKind.contribution,
        };
        _pendingEntry = ZarCashEntry(
          id: _id,
          businessId:
              widget.deliveryDeal?.businessId ??
              widget.reversal?.businessId ??
              widget.businessId,
          cashboxId: zarResolveSelectedCashboxId(
            widget.reversal?.cashboxId ?? _cashboxId,
            widget.store.cashboxes,
          ),
          kind: kind,
          direction: direction,
          amount: amount,
          occurredAt: now,
          note: _reason.text.trim(),
          dealId: widget.deliveryDeal?.id, reversesId: widget.reversal?.id,
          countedQuantity: expected == null ? null : raw, expectedQuantity: expected);
      }
      await _persistPending();
      if (mounted) Navigator.pop(context, true);
    } on FormatException catch (e) {
      _pendingEntry = null; _pendingSettlement = null;
      if (mounted) {
        setState(
          () => _error = 'ثبت انجام نشد: ${zarUserFacingFormatException(e)}',
        );
      }
    } catch (error) {
      if (!mounted) return;
      final conflict = error is ZarCloudWriteConflictException ? error : null;
      if (conflict?.needsReload == true) {
        _pendingEntry = null;
        _pendingSettlement = null;
      }
      setState(() {
        _error = conflict?.message ??
            'تأیید ثبت انجام نشد؛ تلاش دوباره همان سند را ارسال می‌کند.';
        _needsReload =
            conflict?.needsReload == true && widget.onReload != null;
      });
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _persistPending() async {
    if (_pendingEntry != null) await widget.store.appendCashEntry(_pendingEntry!);
    if (_pendingSettlement != null) await widget.store.saveCashSettlement(_pendingSettlement!);
  }
}

class _ActiveFilterSummary extends StatelessWidget {
  const _ActiveFilterSummary({
    required this.parts,
    required this.onClear,
    required this.onOpen,
  });

  final List<String> parts;
  final VoidCallback onClear;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
          child: Row(
            children: [
              Icon(
                Icons.filter_alt,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  parts.join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'پاک کردن فیلتر',
                icon: const Icon(Icons.close, size: 18),
                onPressed: onClear,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
