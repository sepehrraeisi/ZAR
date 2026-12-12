import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_core.dart';
import '../../application/customer_operational_balance_projector.dart';
import 'person_list_card.dart';

export 'person_list_card.dart' show formatPersonPhoneDisplay;

enum PeopleQuickAction { call, receive, pay, settle }

class OperationalPeopleScreen extends StatefulWidget {
  const OperationalPeopleScreen({
    super.key,
    required this.people,
    required this.records,
    required this.archivedCount,
    required this.onAddPerson,
    required this.onOpenPerson,
    required this.onOpenArchive,
    this.balanceFor,
    this.isLoading = false,
    this.onImportContacts,
    this.onExportPeopleList,
    this.onQuickAction,
    this.financialUnavailable = false,
  });

  final List<AppPerson> people;
  final List<AppRecord> records;
  final int archivedCount;
  final VoidCallback onAddPerson;
  final ValueChanged<AppPerson> onOpenPerson;
  final VoidCallback onOpenArchive;
  final ZarCustomerOperationalBalance? Function(String)? balanceFor;
  final bool isLoading;
  final VoidCallback? onImportContacts;
  final VoidCallback? onExportPeopleList;
  final void Function(AppPerson person, PeopleQuickAction action)? onQuickAction;

  /// Foundation on but canonical balances unavailable — not «تسویه‌شده».
  final bool financialUnavailable;

  @override
  State<OperationalPeopleScreen> createState() =>
      _OperationalPeopleScreenState();
}

enum _PeopleSort { lastActivity, name, receivable, payable }

extension _PeopleSortLabel on _PeopleSort {
  String get label => switch (this) {
    _PeopleSort.lastActivity => 'آخرین فعالیت',
    _PeopleSort.name => 'نام (الفبا)',
    _PeopleSort.receivable => 'بیشترین طلب',
    _PeopleSort.payable => 'بیشترین بدهی',
  };
}

enum _PersonNetKind { settled, receivable, payable, asset }

class _OperationalPeopleScreenState extends State<OperationalPeopleScreen> {
  String _query = '';
  String _filter = 'all';
  _PeopleSort _sort = _PeopleSort.lastActivity;
  bool _fabExtended = true;

  static const _filters = [
    ('همه', 'all'),
    // Market: بدهکار = they owe us (receivable); طلبکار = we owe them (payable).
    ('بدهکاران', 'receivable'),
    ('طلبکاران', 'payable'),
    ('ارزی/طلایی', 'asset'),
    ('تسویه‌شده', 'settled'),
  ];

  ZarCustomerOperationalBalance? _balanceOf(AppPerson person) =>
      widget.balanceFor?.call(person.id);

  bool _bucketLive(ZarCustomerBalanceAssetBucket bucket) {
    final amount = bucket.amount.trim();
    return amount.isNotEmpty && amount != '0' && amount != '0.0';
  }

  bool _hasReceivable(ZarCustomerOperationalBalance b) =>
      b.receivableToman > BigInt.zero ||
      b.receivableAssetBuckets.any(_bucketLive);

  bool _hasPayable(ZarCustomerOperationalBalance b) =>
      b.payableToman > BigInt.zero || b.payableAssetBuckets.any(_bucketLive);

  bool _hasNonTomanAsset(ZarCustomerOperationalBalance b) =>
      b.receivableAssetBuckets.any((bucket) => !bucket.isToman && _bucketLive(bucket)) ||
      b.payableAssetBuckets.any((bucket) => !bucket.isToman && _bucketLive(bucket));

  _PersonNetKind _netKind(AppPerson person) {
    if (widget.financialUnavailable) return _PersonNetKind.asset;
    final b = _balanceOf(person);
    if (b == null) return _PersonNetKind.settled;
    final hasRecv = _hasReceivable(b);
    final hasPay = _hasPayable(b);
    // Prefer primary side when only one exists (incl. gold/FX-only buckets).
    if (hasRecv && !hasPay) return _PersonNetKind.receivable;
    if (hasPay && !hasRecv) return _PersonNetKind.payable;
    if (hasRecv && hasPay) {
      final net = b.receivableToman - b.payableToman;
      if (net > BigInt.zero) return _PersonNetKind.receivable;
      if (net < BigInt.zero) return _PersonNetKind.payable;
      return _PersonNetKind.asset;
    }
    return _PersonNetKind.settled;
  }

  bool _matchesFilter(AppPerson person) {
    if (widget.financialUnavailable && _filter == 'settled') return false;
    final b = _balanceOf(person);
    return switch (_filter) {
      // طلب/بدهی include every live receivable/payable bucket, not only TOMAN net.
      'receivable' => b != null && _hasReceivable(b),
      'payable' => b != null && _hasPayable(b),
      'settled' => _netKind(person) == _PersonNetKind.settled,
      'asset' => b != null && _hasNonTomanAsset(b),
      _ => true,
    };
  }

  int _countFilter(String filter) {
    final previous = _filter;
    _filter = filter;
    try {
      return widget.people.where(_matchesFilter).length;
    } finally {
      _filter = previous;
    }
  }

  String get _filterLabel {
    for (final (label, value) in _filters) {
      if (value == _filter) return label;
    }
    return 'همه';
  }

  Set<String> get _duplicateNames {
    final counts = <String, int>{};
    for (final person in widget.people) {
      final key = person.name.trim();
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return counts.entries
        .where((e) => e.key.isNotEmpty && e.value > 1)
        .map((e) => e.key)
        .toSet();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim();
    final filtered = widget.people
        .where(
          (person) =>
              (query.isEmpty ||
                  person.name.contains(query) ||
                  (person.phone ?? '').contains(query) ||
                  toPersianDigits(person.phone ?? '').contains(query) ||
                  phoneToEnglishDigits(person.phone ?? '').contains(query)) &&
              _matchesFilter(person),
        )
        .toList(growable: false);

    final sorted = filtered.toList(growable: false)..sort(_comparePeople);
    final duplicates = _duplicateNames;
    final theme = Theme.of(context);
    final filterActive = _filter != 'all';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.financialUnavailable ? 'اشخاص (ناموجود)' : 'اشخاص',
        ),
        actions: [
          PopupMenuButton<String>(
            key: const ValueKey('people-more-button'),
            tooltip: 'گزینه‌های بیشتر',
            offset: const Offset(0, 48),
            onSelected: (value) {
              switch (value) {
                case 'archive':
                  widget.onOpenArchive();
                case 'import':
                  widget.onImportContacts?.call();
                case 'export':
                  widget.onExportPeopleList?.call();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'archive',
                child: Text('بایگانی'),
              ),
              PopupMenuItem(
                value: 'import',
                enabled: widget.onImportContacts != null,
                child: const Text('ورود از مخاطبین'),
              ),
              PopupMenuItem(
                value: 'export',
                enabled: widget.onExportPeopleList != null,
                child: const Text('خروجی فهرست اشخاص'),
              ),
            ],
            icon: const Icon(CupertinoIcons.ellipsis_vertical),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: _fabExtended
            ? FloatingActionButton.extended(
                key: const ValueKey('people-add-fab'),
                heroTag: 'people-add-person',
                onPressed: widget.onAddPerson,
                backgroundColor: theme.colorScheme.primaryContainer,
                foregroundColor: theme.colorScheme.onPrimaryContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                icon: const Icon(CupertinoIcons.person_add),
                label: const Text('شخص جدید'),
              )
            : FloatingActionButton(
                key: const ValueKey('people-add-fab-mini'),
                heroTag: 'people-add-person',
                onPressed: widget.onAddPerson,
                backgroundColor: theme.colorScheme.primaryContainer,
                foregroundColor: theme.colorScheme.onPrimaryContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(CupertinoIcons.person_add),
              ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      body: Column(
        children: [
          if (widget.financialUnavailable)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                'منبع مالی Accounting Core در دسترس نیست؛ مانده‌ها جایگزین legacy نشده‌اند.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'جستجوی نام یا شماره…',
                      isDense: true,
                      prefixIcon: const Icon(CupertinoIcons.search, size: 20),
                      suffixIcon: IconButton(
                        tooltip: 'اسکن QR',
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        icon: const Icon(
                          CupertinoIcons.qrcode_viewfinder,
                          size: 20,
                        ),
                        onPressed: () =>
                            ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'اسکن QR در نسخه بعدی فعال می‌شود.',
                            ),
                          ),
                        ),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide(
                          color: theme.colorScheme.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  key: const ValueKey('people-sort-button'),
                  tooltip: 'مرتب‌سازی: ${_sort.label}',
                  onPressed: _openSortSheet,
                  icon: const Icon(CupertinoIcons.sort_down),
                ),
                IconButton(
                  key: const ValueKey('people-filter-button'),
                  tooltip: 'فیلتر: $_filterLabel',
                  onPressed: _openFilterSheet,
                  icon: Badge(
                    isLabelVisible: filterActive,
                    smallSize: 8,
                    child: Icon(
                      filterActive
                          ? Icons.filter_alt
                          : Icons.filter_alt_outlined,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'مشتری‌ها و اشخاص',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Text(
                  '${toPersianDigits(sorted.length.toString())} نفر'
                  '${filterActive ? ' · $_filterLabel' : ''}'
                  ' · ${_sort.label}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (duplicates.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Material(
                color: theme.colorScheme.secondaryContainer.withValues(
                  alpha: 0.55,
                ),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Text(
                    'چند نفر نام یکسان دارند؛ شماره یا شناسه برای تمایز نشان داده شده. '
                    'اگر تکراری‌اند، از جزئیات یکی را بایگانی کنید.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
            ),
          Expanded(
            child: widget.isLoading
                ? const _PeopleLoadingSkeleton()
                : sorted.isEmpty
                    ? _PeopleEmptyState(
                        hasQuery: query.isNotEmpty || filterActive,
                        onClearQuery: query.isEmpty && !filterActive
                            ? null
                            : () => setState(() {
                                  _query = '';
                                  _filter = 'all';
                                }),
                        onAddPerson: widget.onAddPerson,
                      )
                    : NotificationListener<UserScrollNotification>(
                        onNotification: (notification) {
                          final direction = notification.direction;
                          if (direction == ScrollDirection.reverse &&
                              _fabExtended) {
                            setState(() => _fabExtended = false);
                          } else if (direction == ScrollDirection.forward &&
                              !_fabExtended) {
                            setState(() => _fabExtended = true);
                          }
                          return false;
                        },
                        child: _buildPeopleList(sorted, duplicates),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeopleList(
    List<AppPerson> sorted,
    Set<String> duplicates,
  ) {
    final useStickyLetters =
        _sort == _PeopleSort.name && sorted.length >= 8;

    if (!useStickyLetters) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 108),
        itemCount: sorted.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, index) => _buildPersonTile(
          sorted[index],
          duplicates: duplicates,
        ),
      );
    }

    final sections = <String, List<AppPerson>>{};
    for (final person in sorted) {
      final trimmed = person.name.trim();
      final letter =
          trimmed.isEmpty ? '#' : String.fromCharCode(trimmed.runes.first);
      sections.putIfAbsent(letter, () => []).add(person);
    }
    final keys = sections.keys.toList(growable: false);

    return CustomScrollView(
      slivers: [
        for (final letter in keys) ...[
          SliverPersistentHeader(
            pinned: true,
            delegate: _LetterHeaderDelegate(letter: letter),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final people = sections[letter]!;
                  if (index.isOdd) return const SizedBox(height: 12);
                  final person = people[index ~/ 2];
                  return _buildPersonTile(person, duplicates: duplicates);
                },
                childCount: sections[letter]!.length * 2 - 1,
              ),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 108)),
      ],
    );
  }

  Widget _buildPersonTile(
    AppPerson person, {
    required Set<String> duplicates,
  }) {
    final open = widget.records
        .where(
          (record) =>
              record.personId == person.id &&
              record.isObligation &&
              record.status == SettlementStatus.open,
        )
        .length;
    final deals = widget.records
        .where(
          (record) =>
              record.personId == person.id && record.type == RecordType.deal,
        )
        .length;
    final last = _lastActivity(person.id);
    final balance = widget.balanceFor?.call(person.id);
    final nameKey = person.name.trim();
    final disambiguator = duplicates.contains(nameKey)
        ? _disambiguatorFor(person)
        : null;

    return KeyedSubtree(
      key: ValueKey('person-card-${person.id}'),
      child: Dismissible(
        key: ValueKey('person-swipe-${person.id}'),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            await _handleQuickAction(person, PeopleQuickAction.call);
          } else {
            _showQuickSheet(person);
          }
          return false;
        },
        background: _swipeBg(
          context,
          alignment: Alignment.centerRight,
          color: Theme.of(context).colorScheme.primaryContainer,
          icon: CupertinoIcons.phone,
          label: 'تماس',
        ),
        secondaryBackground: _swipeBg(
          context,
          alignment: Alignment.centerLeft,
          color: Theme.of(context).colorScheme.secondaryContainer,
          icon: CupertinoIcons.money_dollar,
          label: 'اقدام سریع',
        ),
        child: PersonListCard(
          person: person,
          balance: balance,
          openCount: open,
          dealCount: deals,
          lastActivity: last,
          subtitle: disambiguator,
          onTap: () => widget.onOpenPerson(person),
        ),
      ),
    );
  }

  String _disambiguatorFor(AppPerson person) {
    final phone = (person.phone ?? '').trim();
    if (phone.isNotEmpty) return formatPersonPhoneDisplay(phone);
    final id = person.id;
    if (id.length <= 6) return id;
    return '…${id.substring(id.length - 4)}';
  }

  Future<void> _handleQuickAction(
    AppPerson person,
    PeopleQuickAction action,
  ) async {
    if (action == PeopleQuickAction.call) {
      final phone = (person.phone ?? '').trim();
      if (phone.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('شماره تماسی ثبت نشده است.')),
        );
        return;
      }
      final uri = Uri(scheme: 'tel', path: phoneToEnglishDigits(phone));
      await launchUrl(uri);
      return;
    }
    final custom = widget.onQuickAction;
    if (custom != null) {
      custom(person, action);
      return;
    }
    widget.onOpenPerson(person);
  }

  void _showQuickSheet(AppPerson person) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(CupertinoIcons.phone),
              title: const Text('تماس'),
              enabled: (person.phone ?? '').trim().isNotEmpty,
              onTap: () {
                Navigator.pop(sheetContext);
                _handleQuickAction(person, PeopleQuickAction.call);
              },
            ),
            ListTile(
              leading: const Icon(CupertinoIcons.arrow_down_circle),
              title: const Text('ثبت دریافت'),
              onTap: () {
                Navigator.pop(sheetContext);
                _handleQuickAction(person, PeopleQuickAction.receive);
              },
            ),
            ListTile(
              leading: const Icon(CupertinoIcons.arrow_up_circle),
              title: const Text('ثبت پرداخت'),
              onTap: () {
                Navigator.pop(sheetContext);
                _handleQuickAction(person, PeopleQuickAction.pay);
              },
            ),
            ListTile(
              leading: const Icon(CupertinoIcons.checkmark_seal),
              title: const Text('تسویه / جزئیات'),
              onTap: () {
                Navigator.pop(sheetContext);
                _handleQuickAction(person, PeopleQuickAction.settle);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _swipeBg(
    BuildContext context, {
    required Alignment alignment,
    required Color color,
    required IconData icon,
    required String label,
  }) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (alignment == Alignment.centerLeft) ...[
            Text(label),
            const SizedBox(width: 8),
            Icon(icon),
          ] else ...[
            Icon(icon),
            const SizedBox(width: 8),
            Text(label),
          ],
        ],
      ),
    );
  }

  void _openSortSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                'مرتب‌سازی',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final sort in _PeopleSort.values)
              ListTile(
                leading: const Icon(CupertinoIcons.sort_down),
                title: Text(sort.label),
                trailing: sort == _sort
                    ? const Icon(CupertinoIcons.check_mark)
                    : null,
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() => _sort = sort);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _openFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                'فیلتر اشخاص',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final (label, value) in _filters)
              ListTile(
                leading: Icon(
                  value == 'all'
                      ? Icons.people_outline
                      : Icons.filter_alt_outlined,
                ),
                title: Text(
                  '$label ${toPersianDigits(_countFilter(value).toString())}',
                ),
                trailing: value == _filter
                    ? const Icon(CupertinoIcons.check_mark)
                    : null,
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() => _filter = value);
                },
              ),
          ],
        ),
      ),
    );
  }

  AppRecord? _lastActivity(String personId) {
    final items = widget.records
        .where((record) => record.personId == personId)
        .toList(growable: false);
    if (items.isEmpty) return null;
    items.sort((a, b) {
      final date = b.date.compareTo(a.date);
      if (date != 0) return date;
      final aMinutes = (a.time?.hour ?? -1) * 60 + (a.time?.minute ?? 0);
      final bMinutes = (b.time?.hour ?? -1) * 60 + (b.time?.minute ?? 0);
      return bMinutes.compareTo(aMinutes);
    });
    return items.first;
  }

  int _comparePeople(AppPerson a, AppPerson b) {
    switch (_sort) {
      case _PeopleSort.name:
        return a.name.compareTo(b.name);
      case _PeopleSort.lastActivity:
        final aLast = _lastActivity(a.id);
        final bLast = _lastActivity(b.id);
        if (aLast == null && bLast == null) return a.name.compareTo(b.name);
        if (aLast == null) return 1;
        if (bLast == null) return -1;
        final date = bLast.date.compareTo(aLast.date);
        if (date != 0) return date;
        final aMinutes =
            (aLast.time?.hour ?? -1) * 60 + (aLast.time?.minute ?? 0);
        final bMinutes =
            (bLast.time?.hour ?? -1) * 60 + (bLast.time?.minute ?? 0);
        final timeCmp = bMinutes.compareTo(aMinutes);
        if (timeCmp != 0) return timeCmp;
        return a.name.compareTo(b.name);
      case _PeopleSort.receivable:
      case _PeopleSort.payable:
        ({int tier, BigInt amount}) rank(AppPerson person) {
          final balance = widget.balanceFor?.call(person.id);
          if (balance == null) return (tier: 3, amount: BigInt.zero);
          final net = balance.receivableToman - balance.payableToman;
          final hasRecv = _hasReceivable(balance);
          final hasPay = _hasPayable(balance);
          if (_sort == _PeopleSort.receivable) {
            if (net > BigInt.zero) return (tier: 0, amount: net);
            if (hasRecv && !hasPay) return (tier: 1, amount: BigInt.zero);
            if (net < BigInt.zero || hasPay) return (tier: 2, amount: net.abs());
            return (tier: 3, amount: BigInt.zero);
          }
          if (net < BigInt.zero) return (tier: 0, amount: -net);
          if (hasPay && !hasRecv) return (tier: 1, amount: BigInt.zero);
          if (net > BigInt.zero || hasRecv) return (tier: 2, amount: net.abs());
          return (tier: 3, amount: BigInt.zero);
        }
        final rankA = rank(a);
        final rankB = rank(b);
        final tierCmp = rankA.tier.compareTo(rankB.tier);
        if (tierCmp != 0) return tierCmp;
        final amountCmp = rankB.amount.compareTo(rankA.amount);
        if (amountCmp != 0) return amountCmp;
        return a.name.compareTo(b.name);
    }
  }
}

class _LetterHeaderDelegate extends SliverPersistentHeaderDelegate {
  _LetterHeaderDelegate({required this.letter});

  final String letter;

  @override
  double get minExtent => 32;

  @override
  double get maxExtent => 32;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final theme = Theme.of(context);
    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            letter,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _LetterHeaderDelegate oldDelegate) =>
      oldDelegate.letter != letter;
}

class _PeopleEmptyState extends StatelessWidget {
  const _PeopleEmptyState({
    required this.hasQuery,
    required this.onAddPerson,
    this.onClearQuery,
  });

  final bool hasQuery;
  final VoidCallback onAddPerson;
  final VoidCallback? onClearQuery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasQuery ? CupertinoIcons.search : CupertinoIcons.person_2,
              size: 36,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              hasQuery ? 'نتیجه‌ای پیدا نشد' : 'هنوز شخصی ثبت نشده',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              hasQuery
                  ? 'عبارت جستجو یا فیلتر را تغییر دهید.'
                  : 'اولین شخص را اضافه کنید تا مانده‌ها اینجا دیده شوند.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            if (hasQuery && onClearQuery != null)
              TextButton(
                onPressed: onClearQuery,
                child: const Text('پاک کردن جستجو و فیلتر'),
              )
            else
              FilledButton.tonalIcon(
                onPressed: onAddPerson,
                icon: const Icon(CupertinoIcons.person_add),
                label: const Text('شخص جدید'),
              ),
          ],
        ),
      ),
    );
  }
}

class _PeopleLoadingSkeleton extends StatelessWidget {
  const _PeopleLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 108),
      itemCount: 6,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => Container(
        height: 180,
        decoration: BoxDecoration(
          color: base.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}
