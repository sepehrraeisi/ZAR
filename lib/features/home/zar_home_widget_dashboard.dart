import 'package:flutter/material.dart';

import '../../domain/industry/zar_industry_types.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../theme/zar_appearance.dart';
import 'zar_home_widget_models.dart';
import 'zar_home_widget_registry.dart';

/// Canonical values for Home widgets — caller supplies engine projections.
/// Missing market values must stay null (never book-substituted).
class ZarHomeWidgetValues {
  const ZarHomeWidgetValues({
    this.cashToman,
    this.receivablesToman,
    this.payablesToman,
    this.pendingDeliveryCount,
    this.custodySummaryFa,
    this.periodProfitToman,
    this.bookEquityToman,
    this.marketNetWorthToman,
    this.marketAvailable = false,
    this.goldEquivalentBookFa,
    this.goldEquivalentMarketFa,
    this.duesCount = 0,
    this.syncLabelFa = 'عادی',
    this.syncWarning = false,
    this.meltedGoldInventoryFa,
    this.manufacturedGoldInventoryFa,
    this.fxInventoryFa,
    this.coinInventoryFa,
    this.silverInventoryFa,
    this.jewelryCatalogFa,
    this.bankPosCheckFa,
    this.financialUnavailable = false,
  });

  final BigInt? cashToman;
  final BigInt? receivablesToman;
  final BigInt? payablesToman;
  final int? pendingDeliveryCount;
  final String? custodySummaryFa;
  final BigInt? periodProfitToman;
  final BigInt? bookEquityToman;
  final BigInt? marketNetWorthToman;
  final bool marketAvailable;
  final String? goldEquivalentBookFa;
  final String? goldEquivalentMarketFa;
  final int duesCount;
  final String syncLabelFa;
  final bool syncWarning;
  final String? meltedGoldInventoryFa;
  final String? manufacturedGoldInventoryFa;
  final String? fxInventoryFa;
  final String? coinInventoryFa;
  final String? silverInventoryFa;
  final String? jewelryCatalogFa;
  final String? bankPosCheckFa;

  /// Foundation enabled but canonical financial source unavailable.
  /// Widgets must show ناموجود — never fabricated zero/profit.
  final bool financialUnavailable;
}

typedef ZarHomeAmountFormatter = String Function(BigInt value);

/// Customizable Home dashboard with edit mode (drag handles + a11y move).
class ZarHomeWidgetDashboard extends StatefulWidget {
  const ZarHomeWidgetDashboard({
    super.key,
    required this.layout,
    required this.values,
    required this.permissions,
    required this.activities,
    required this.formatToman,
    required this.onSaveLayout,
    this.onCancelEdit,
    this.onOpenQuickAdd,
    this.onOpenCashbox,
    this.onOpenDues,
    this.initiallyEditing = false,
  });

  final ZarHomeLayout layout;
  final ZarHomeWidgetValues values;
  final ZarUserPermissionSnapshot permissions;
  final Set<ZarBusinessActivity> activities;
  final ZarHomeAmountFormatter formatToman;
  final ValueChanged<ZarHomeLayout> onSaveLayout;
  final VoidCallback? onCancelEdit;
  final VoidCallback? onOpenQuickAdd;
  final VoidCallback? onOpenCashbox;
  final VoidCallback? onOpenDues;
  final bool initiallyEditing;

  @override
  State<ZarHomeWidgetDashboard> createState() => _ZarHomeWidgetDashboardState();
}

class _ZarHomeWidgetDashboardState extends State<ZarHomeWidgetDashboard> {
  late ZarHomeLayout _draft;
  late bool _editing;

  @override
  void initState() {
    super.initState();
    _draft = widget.layout;
    _editing = widget.initiallyEditing;
  }

  @override
  void didUpdateWidget(covariant ZarHomeWidgetDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editing && oldWidget.layout != widget.layout) {
      _draft = widget.layout;
    }
  }

  List<ZarHomeWidgetInstance> get _ordered =>
      (_draft.widgets.toList()..sort((a, b) => a.order.compareTo(b.order)));

  void _enterEdit() {
    setState(() {
      _editing = true;
      _draft = widget.layout;
    });
  }

  void _cancel() {
    setState(() {
      _editing = false;
      _draft = widget.layout;
    });
    widget.onCancelEdit?.call();
  }

  void _save() {
    final normalized = ZarHomeWidgetRegistry.sanitize(
      _draft,
      activities: widget.activities,
      permissions: widget.permissions,
    );
    widget.onSaveLayout(normalized);
    setState(() {
      _editing = false;
      _draft = normalized;
    });
  }

  void _resetDefaults() {
    final defaults = ZarHomeWidgetRegistry.defaultLayoutFor(
      activities: widget.activities,
      permissions: widget.permissions,
    );
    setState(() => _draft = defaults);
  }

  void _move(ZarHomeWidgetId id, int delta) {
    final items = _ordered;
    final index = items.indexWhere((w) => w.id == id);
    if (index < 0) return;
    final target = index + delta;
    if (target < 0 || target >= items.length) return;
    final reordered = [...items];
    final item = reordered.removeAt(index);
    reordered.insert(target, item);
    setState(() {
      _draft = _draft.copyWith(
        widgets: [
          for (var i = 0; i < reordered.length; i++)
            reordered[i].copyWith(order: i * 10),
        ],
      );
    });
  }

  void _toggleVisible(ZarHomeWidgetId id) {
    if (id == ZarHomeWidgetId.syncStatus) return;
    setState(() {
      _draft = _draft.copyWith(
        widgets: [
          for (final w in _draft.widgets)
            if (w.id == id) w.copyWith(visible: !w.visible) else w,
        ],
      );
    });
  }

  Future<void> _addWidget() async {
    final existing = _draft.widgets.map((w) => w.id).toSet();
    final candidates = ZarHomeWidgetRegistry.catalog.where((def) {
      if (existing.contains(def.id)) {
        final current = _draft.widgets.firstWhere((w) => w.id == def.id);
        return !current.visible;
      }
      return ZarHomeWidgetRegistry.isAllowed(
        def: def,
        activities: widget.activities,
        permissions: widget.permissions,
      );
    }).toList(growable: false);
    if (candidates.isEmpty || !mounted) return;
    final selected = await showModalBottomSheet<ZarHomeWidgetId>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('افزودن ویجت')),
            for (final def in candidates)
              ListTile(
                title: Text(def.titleFa),
                onTap: () => Navigator.pop(context, def.id),
              ),
          ],
        ),
      ),
    );
    if (selected == null) return;
    setState(() {
      final maxOrder = _draft.widgets.fold<int>(
        0,
        (m, w) => w.order > m ? w.order : m,
      );
      final existingIndex = _draft.widgets.indexWhere((w) => w.id == selected);
      if (existingIndex >= 0) {
        _draft = _draft.copyWith(
          widgets: [
            for (final w in _draft.widgets)
              if (w.id == selected) w.copyWith(visible: true) else w,
          ],
        );
      } else {
        _draft = _draft.copyWith(
          widgets: [
            ..._draft.widgets,
            ZarHomeWidgetInstance(
              id: selected,
              order: maxOrder + 10,
              visible: true,
            ),
          ],
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible = _editing
        ? _ordered
        : _ordered.where((w) => w.visible).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: ZarGlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _editing ? 'ویرایش چیدمان' : 'میز کار',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        _editing
                            ? 'جابه‌جایی، نمایش و افزودن ویجت'
                            : 'داشبورد شخصی‌سازی‌شده',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (!_editing)
                  FilledButton.tonalIcon(
                    key: const ValueKey('home-edit-layout'),
                    onPressed: _enterEdit,
                    icon: const Icon(Icons.dashboard_customize_outlined),
                    label: const Text('چیدمان'),
                  )
                else ...[
                  TextButton(
                    onPressed: _resetDefaults,
                    child: const Text('پیش‌فرض'),
                  ),
                  TextButton(onPressed: _cancel, child: const Text('لغو')),
                  FilledButton(onPressed: _save, child: const Text('ذخیره')),
                ],
              ],
            ),
          ),
        ),
        if (_editing)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'با دسته جابه‌جا کنید یا از دکمه‌های بالا/پایین استفاده کنید. وضعیت همگام‌سازی پنهان نمی‌شود.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (_editing)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: OutlinedButton.icon(
              onPressed: _addWidget,
              icon: const Icon(Icons.add),
              label: const Text('افزودن ویجت'),
            ),
          ),
        for (final instance in visible)
          if (_editing || instance.visible)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: _editing
                  ? _EditableTile(
                      instance: instance,
                      title: ZarHomeWidgetRegistry.definition(instance.id)
                              ?.titleFa ??
                          instance.id.name,
                      onMoveUp: () => _move(instance.id, -1),
                      onMoveDown: () => _move(instance.id, 1),
                      onToggleVisible: () => _toggleVisible(instance.id),
                      child: _widgetBody(instance.id),
                    )
                  : _widgetBody(instance.id),
            ),
        if (!_editing && widget.onOpenQuickAdd != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: FilledButton.tonalIcon(
              key: const ValueKey('home-quick-add'),
              onPressed: widget.onOpenQuickAdd,
              icon: const Icon(Icons.add),
              label: const Text('ثبت سریع'),
            ),
          ),
      ],
    );
  }

  Widget _widgetBody(ZarHomeWidgetId id) {
    final v = widget.values;
    final fmt = widget.formatToman;
    switch (id) {
      case ZarHomeWidgetId.syncStatus:
        return _MetricCard(
          key: const ValueKey('home-widget-sync'),
          title: 'وضعیت همگام‌سازی',
          value: v.syncLabelFa,
          warning: v.syncWarning,
          alwaysShow: true,
        );
      case ZarHomeWidgetId.cashBalance:
        return _MetricCard(
          key: const ValueKey('home-widget-cash'),
          title: 'موجودی صندوق',
          value: v.financialUnavailable
              ? 'ناموجود'
              : (v.cashToman == null ? '—' : fmt(v.cashToman!)),
          onTap: widget.onOpenCashbox,
          warning: v.financialUnavailable,
          subtitle: v.bankPosCheckFa,
        );
      case ZarHomeWidgetId.receivables:
        return _MetricCard(
          title: 'طلب',
          value: v.financialUnavailable
              ? 'ناموجود'
              : (v.receivablesToman == null ? '—' : fmt(v.receivablesToman!)),
          warning: v.financialUnavailable,
        );
      case ZarHomeWidgetId.payables:
        return _MetricCard(
          title: 'بدهی',
          value: v.financialUnavailable
              ? 'ناموجود'
              : (v.payablesToman == null ? '—' : fmt(v.payablesToman!)),
          warning: v.financialUnavailable,
        );
      case ZarHomeWidgetId.pendingDeliveries:
        return _MetricCard(
          title: 'تحویل معلق',
          value: '${v.pendingDeliveryCount ?? 0}',
        );
      case ZarHomeWidgetId.custody:
        return _MetricCard(
          title: 'امانت',
          value: v.custodySummaryFa ?? '۰',
        );
      case ZarHomeWidgetId.meltedGoldInventory:
        return _MetricCard(
          key: const ValueKey('home-widget-melted-gold'),
          title: 'موجودی آب‌شده',
          value: v.meltedGoldInventoryFa ?? '—',
          subtitle: 'گرم / عیار',
        );
      case ZarHomeWidgetId.manufacturedGoldInventory:
        return _MetricCard(
          key: const ValueKey('home-widget-manufactured-gold'),
          title: 'موجودی مصنوعات',
          value: v.manufacturedGoldInventoryFa ?? '—',
        );
      case ZarHomeWidgetId.fxInventory:
        return _MetricCard(
          key: const ValueKey('home-widget-fx'),
          title: 'موجودی ارز',
          value: v.fxInventoryFa ?? '—',
        );
      case ZarHomeWidgetId.coinInventory:
        return _MetricCard(
          key: const ValueKey('home-widget-coin'),
          title: 'موجودی سکه',
          value: v.coinInventoryFa ?? '—',
        );
      case ZarHomeWidgetId.silverInventory:
        return _MetricCard(
          key: const ValueKey('home-widget-silver'),
          title: 'موجودی نقره',
          value: v.silverInventoryFa ?? '—',
        );
      case ZarHomeWidgetId.jewelryCatalog:
        return _MetricCard(
          key: const ValueKey('home-widget-jewelry'),
          title: 'کاتالوگ جواهر',
          value: v.jewelryCatalogFa ?? '—',
        );
      case ZarHomeWidgetId.periodProfit:
        return _MetricCard(
          title: 'سود خالص دوره',
          value: v.financialUnavailable
              ? 'ناموجود'
              : (v.periodProfitToman == null ? '—' : fmt(v.periodProfitToman!)),
          sensitive: true,
          warning: v.financialUnavailable,
        );
      case ZarHomeWidgetId.bookEquity:
        return _MetricCard(
          title: 'حقوق دفتری',
          value: v.financialUnavailable
              ? 'ناموجود'
              : (v.bookEquityToman == null ? '—' : fmt(v.bookEquityToman!)),
          sensitive: true,
          warning: v.financialUnavailable,
        );
      case ZarHomeWidgetId.marketNetWorth:
        return _MetricCard(
          title: 'ارزش روز بازار',
          value: v.financialUnavailable ||
                  !v.marketAvailable ||
                  v.marketNetWorthToman == null
              ? 'ناموجود'
              : fmt(v.marketNetWorthToman!),
          subtitle: v.financialUnavailable
              ? 'منبع مالی در دسترس نیست'
              : (!v.marketAvailable ? 'جایگزین دفتری نشده است' : null),
          sensitive: true,
          warning: v.financialUnavailable,
        );
      case ZarHomeWidgetId.goldEquivalent:
        return _MetricCard(
          title: 'معادل طلا',
          value: v.goldEquivalentBookFa ?? '—',
          subtitle: v.goldEquivalentMarketFa == null
              ? 'بازار: ناموجود'
              : 'بازار: ${v.goldEquivalentMarketFa}',
          sensitive: true,
        );
      case ZarHomeWidgetId.marketRates:
        return const _MetricCard(
          title: 'نرخ بازار',
          value: 'مدیریتی',
          subtitle: 'نرخ نامعتبر ⇒ ارزش روز کامل ارائه نمی‌شود',
          sensitive: true,
        );
      case ZarHomeWidgetId.duesReminders:
        return _MetricCard(
          title: 'سررسیدها',
          value: '${v.duesCount} مورد',
          onTap: widget.onOpenDues,
        );
      case ZarHomeWidgetId.recentActivity:
        return const _MetricCard(
          title: 'فعالیت اخیر',
          value: 'از تاریخچه',
        );
      case ZarHomeWidgetId.quickShortcuts:
        return _MetricCard(
          title: 'میانبرهای روزانه',
          value: 'ثبت سریع',
          onTap: widget.onOpenQuickAdd,
        );
    }
  }
}

class _EditableTile extends StatelessWidget {
  const _EditableTile({
    required this.instance,
    required this.title,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onToggleVisible,
    required this.child,
  });

  final ZarHomeWidgetInstance instance;
  final String title;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onToggleVisible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ZarGlassPanel(
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.drag_handle, size: 22),
              const SizedBox(width: 8),
              Expanded(child: Text(title)),
              IconButton(
                tooltip: 'انتقال به بالا',
                onPressed: onMoveUp,
                icon: const Icon(Icons.keyboard_arrow_up),
              ),
              IconButton(
                tooltip: 'انتقال به پایین',
                onPressed: onMoveDown,
                icon: const Icon(Icons.keyboard_arrow_down),
              ),
              if (instance.id != ZarHomeWidgetId.syncStatus)
                IconButton(
                  tooltip: instance.visible ? 'پنهان کردن' : 'نمایش',
                  onPressed: onToggleVisible,
                  icon: Icon(
                    instance.visible
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
            ],
          ),
          IgnorePointer(child: Opacity(opacity: 0.85, child: child)),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    super.key,
    required this.title,
    required this.value,
    this.subtitle,
    this.onTap,
    this.warning = false,
    this.sensitive = false,
    this.alwaysShow = false,
  });

  final String title;
  final String value;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool warning;
  final bool sensitive;
  final bool alwaysShow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glass = context.zarGlass;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                glass.fill,
                theme.colorScheme.surface.withValues(alpha: 0.92),
              ],
            ),
            border: Border.all(
              color: warning
                  ? theme.colorScheme.error.withValues(alpha: 0.45)
                  : glass.stroke,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.labelLarge?.copyWith(
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    if (sensitive)
                      Icon(
                        Icons.lock_outline,
                        size: 14,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    if (warning)
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 16,
                        color: theme.colorScheme.error,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
