import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_core.dart';
import '../../application/customer_operational_balance_projector.dart';
import '../../domain/zar_amount_formatter.dart';
import '../../domain/zar_domain_models.dart';
import '../theme/zar_theme.dart';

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
  });

  final List<AppPerson> people;
  final List<AppRecord> records;
  final int archivedCount;
  final VoidCallback onAddPerson;
  final ValueChanged<AppPerson> onOpenPerson;
  final VoidCallback onOpenArchive;
  final ZarCustomerOperationalBalance Function(String)? balanceFor;
  final bool isLoading;
  final VoidCallback? onImportContacts;
  final VoidCallback? onExportPeopleList;
  final void Function(AppPerson person, PeopleQuickAction action)? onQuickAction;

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

  ZarCustomerOperationalBalance? _balanceOf(AppPerson person) =>
      widget.balanceFor?.call(person.id);

  _PersonNetKind _netKind(AppPerson person) {
    final b = _balanceOf(person);
    if (b == null) return _PersonNetKind.settled;
    final net = b.receivableToman - b.payableToman;
    final hasAssetBuckets =
        b.receivableAssetBuckets.isNotEmpty || b.payableAssetBuckets.isNotEmpty;
    if (net > BigInt.zero) return _PersonNetKind.receivable;
    if (net < BigInt.zero) return _PersonNetKind.payable;
    if (hasAssetBuckets) return _PersonNetKind.asset;
    return _PersonNetKind.settled;
  }

  bool _matchesFilter(AppPerson person) {
    final kind = _netKind(person);
    return switch (_filter) {
      'receivable' => kind == _PersonNetKind.receivable,
      'payable' => kind == _PersonNetKind.payable,
      'settled' => kind == _PersonNetKind.settled,
      'asset' => kind == _PersonNetKind.asset,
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('اشخاص'),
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
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: animation,
          child: child,
        ),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'جستجوی نام یا شماره…',
                prefixIcon: const Icon(CupertinoIcons.search),
                suffixIcon: IconButton(
                  tooltip: 'اسکن QR',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Icon(CupertinoIcons.qrcode_viewfinder),
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('اسکن QR در نسخه بعدی فعال می‌شود.'),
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
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'مشتری‌ها و اشخاص',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Text(
                  '${toPersianDigits(sorted.length.toString())} نفر',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                InputChip(
                  key: const ValueKey('people-sort-button'),
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(CupertinoIcons.sort_down, size: 16),
                  label: Text(
                    _sort.label,
                    style: theme.textTheme.labelSmall,
                  ),
                  onPressed: _openSortSheet,
                ),
                const SizedBox(width: 8),
                for (final (label, value) in const [
                  ('همه', 'all'),
                  ('طلبکاران', 'receivable'),
                  ('بدهکاران', 'payable'),
                  ('ارزی/طلایی', 'asset'),
                  ('تسویه‌شده', 'settled'),
                ]) ...[
                  FilterChip(
                    label: Text(
                      '$label ${toPersianDigits(_countFilter(value).toString())}',
                    ),
                    selected: _filter == value,
                    showCheckmark: false,
                    onSelected: (v) =>
                        setState(() => _filter = v ? value : 'all'),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          if (duplicates.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Material(
                color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                        hasQuery: query.isNotEmpty,
                        onClearQuery: query.isEmpty
                            ? null
                            : () => setState(() => _query = ''),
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
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, index) => _buildPersonTile(
          sorted[index],
          duplicates: duplicates,
        ),
      );
    }

    final sections = <String, List<AppPerson>>{};
    for (final person in sorted) {
      final trimmed = person.name.trim();
      final letter = trimmed.isEmpty ? '#' : String.fromCharCode(trimmed.runes.first);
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
                  if (index.isOdd) return const SizedBox(height: 8);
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
    final kind = _netKind(person);
    final nameKey = person.name.trim();
    final disambiguator = duplicates.contains(nameKey)
        ? _disambiguatorFor(person)
        : null;

    return KeyedSubtree(
      key: ValueKey('person-card-${person.id}'),
      child: _PersonCard(
        person: person,
        balance: balance,
        kind: kind,
        openCount: open,
        dealCount: deals,
        lastActivity: last,
        disambiguator: disambiguator,
        onTap: () => widget.onOpenPerson(person),
        onQuickAction: (action) => _handleQuickAction(person, action),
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
        // Tier 0 = matches the sort axis (طلب or بدهی), higher amount first.
        // Lower tiers sink everyone else so settled / empty never float to top.
        ({int tier, BigInt amount}) rank(AppPerson person) {
          final balance = widget.balanceFor?.call(person.id);
          if (balance == null) return (tier: 3, amount: BigInt.zero);
          final net = balance.receivableToman - balance.payableToman;
          final hasAsset = balance.receivableAssetBuckets.isNotEmpty ||
              balance.payableAssetBuckets.isNotEmpty;
          if (_sort == _PeopleSort.receivable) {
            if (net > BigInt.zero) return (tier: 0, amount: net);
            if (net < BigInt.zero) return (tier: 1, amount: -net);
            if (hasAsset) return (tier: 2, amount: BigInt.zero);
            return (tier: 3, amount: BigInt.zero);
          }
          if (net < BigInt.zero) return (tier: 0, amount: -net);
          if (net > BigInt.zero) return (tier: 1, amount: net);
          if (hasAsset) return (tier: 2, amount: BigInt.zero);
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

class _PersonCard extends StatelessWidget {
  const _PersonCard({
    required this.person,
    required this.openCount,
    required this.dealCount,
    required this.lastActivity,
    required this.kind,
    required this.onTap,
    required this.onQuickAction,
    this.balance,
    this.disambiguator,
  });

  final AppPerson person;
  final int openCount;
  final int dealCount;
  final AppRecord? lastActivity;
  final ZarCustomerOperationalBalance? balance;
  final _PersonNetKind kind;
  final String? disambiguator;
  final VoidCallback onTap;
  final ValueChanged<PeopleQuickAction> onQuickAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.zarSemantic;
    final edgeColor = switch (kind) {
      _PersonNetKind.receivable => semantic.positive,
      _PersonNetKind.payable => semantic.negative,
      _PersonNetKind.asset => theme.colorScheme.primary,
      _PersonNetKind.settled => theme.colorScheme.outlineVariant,
    };
    final statusLabel = switch (kind) {
      _PersonNetKind.receivable => 'طلبکار',
      _PersonNetKind.payable => 'بدهکار',
      _PersonNetKind.asset => 'مانده ارزی',
      _PersonNetKind.settled => 'تسویه‌شده',
    };
    final statusFg = switch (kind) {
      _PersonNetKind.receivable => semantic.positive,
      _PersonNetKind.payable => semantic.negative,
      _PersonNetKind.asset => theme.colorScheme.primary,
      _PersonNetKind.settled => theme.colorScheme.onSurfaceVariant,
    };
    final statusBg = switch (kind) {
      _PersonNetKind.receivable => semantic.positiveContainer,
      _PersonNetKind.payable => semantic.negativeContainer,
      _PersonNetKind.asset => theme.colorScheme.primaryContainer,
      _PersonNetKind.settled => theme.colorScheme.surfaceContainerHighest,
    };

    final settledCompact = kind == _PersonNetKind.settled;
    final phone = (person.phone ?? '').trim();
    final initial = person.name.trim().isEmpty ? 'ـ' : person.name.trim()[0];

    final card = Material(
      color: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: () => _showQuickSheet(context),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            textDirection: TextDirection.rtl,
            children: [
              Container(width: 4, color: edgeColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: settledCompact
                      ? _buildSettledRow(
                          context,
                          initial: initial,
                          statusLabel: statusLabel,
                          statusFg: statusFg,
                          statusBg: statusBg,
                          phone: phone,
                        )
                      : _buildBalanceBody(
                          context,
                          initial: initial,
                          statusLabel: statusLabel,
                          statusFg: statusFg,
                          statusBg: statusBg,
                          phone: phone,
                          semantic: semantic,
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 4),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    tooltip: 'جزئیات',
                    onPressed: onTap,
                    icon: const Icon(CupertinoIcons.chevron_left, size: 18),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Dismissible(
      key: ValueKey('person-swipe-${person.id}'),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          onQuickAction(PeopleQuickAction.call);
        } else {
          _showQuickSheet(context);
        }
        return false;
      },
      background: _swipeBg(
        context,
        alignment: Alignment.centerRight,
        color: semantic.positiveContainer,
        icon: CupertinoIcons.phone,
        label: 'تماس',
      ),
      secondaryBackground: _swipeBg(
        context,
        alignment: Alignment.centerLeft,
        color: theme.colorScheme.primaryContainer,
        icon: CupertinoIcons.money_dollar,
        label: 'اقدام سریع',
      ),
      child: card,
    );
  }

  Widget _buildSettledRow(
    BuildContext context, {
    required String initial,
    required String statusLabel,
    required Color statusFg,
    required Color statusBg,
    required String phone,
  }) {
    final theme = Theme.of(context);
    return Row(
      textDirection: TextDirection.rtl,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _NeutralAvatar(initial: initial),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      person.name,
                      style: theme.textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusChip(
                    label: statusLabel,
                    foreground: statusFg,
                    background: statusBg,
                  ),
                ],
              ),
              if (disambiguator != null) ...[
                const SizedBox(height: 2),
                _PhoneLine(value: disambiguator!),
              ] else if (phone.isNotEmpty) ...[
                const SizedBox(height: 2),
                _PhoneLine(value: phone),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBalanceBody(
    BuildContext context, {
    required String initial,
    required String statusLabel,
    required Color statusFg,
    required Color statusBg,
    required String phone,
    required ZarSemanticColors semantic,
  }) {
    final theme = Theme.of(context);
    final hero = _heroLine(semantic);
    final assetLine = _assetDetailLine();
    final recv = balance?.receivableToman ?? BigInt.zero;
    final pay = balance?.payableToman ?? BigInt.zero;
    final recvBuckets = balance?.receivableAssetBuckets ?? const [];
    final payBuckets = balance?.payableAssetBuckets ?? const [];
    final showRecv = recv > BigInt.zero || recvBuckets.isNotEmpty;
    final showPay = pay > BigInt.zero || payBuckets.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          textDirection: TextDirection.rtl,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _NeutralAvatar(initial: initial),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          person.name,
                          style: theme.textTheme.titleSmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StatusChip(
                        label: statusLabel,
                        foreground: statusFg,
                        background: statusBg,
                      ),
                    ],
                  ),
                  if (disambiguator != null) ...[
                    const SizedBox(height: 2),
                    _PhoneLine(value: disambiguator!),
                  ] else if (phone.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    _PhoneLine(value: phone),
                  ],
                  if (dealCount > 0 || openCount > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (dealCount > 0)
                          '${toPersianDigits(dealCount.toString())} معامله',
                        if (openCount > 0)
                          '${toPersianDigits(openCount.toString())} مورد باز',
                      ].join(' · '),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: openCount > 0
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (hero != null) ...[
          const SizedBox(height: 8),
          Text(
            hero.text,
            style: theme.textTheme.titleSmall?.copyWith(
              color: hero.color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        if (assetLine != null) ...[
          const SizedBox(height: 2),
          Text(
            assetLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (showRecv || showPay) ...[
          const SizedBox(height: 8),
          Row(
            textDirection: TextDirection.rtl,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showRecv)
                Expanded(
                  child: _SideBalanceColumn(
                    label: 'طلب',
                    sign: '+',
                    color: semantic.positive,
                    toman: recv,
                    buckets: recvBuckets,
                  ),
                ),
              if (showRecv && showPay) const SizedBox(width: 10),
              if (showPay)
                Expanded(
                  child: _SideBalanceColumn(
                    label: 'بدهی',
                    sign: '−',
                    color: semantic.negative,
                    toman: pay,
                    buckets: payBuckets,
                  ),
                ),
            ],
          ),
        ],
        if (lastActivity != null) ...[
          const SizedBox(height: 8),
          Text(
            _lastActivityLabel(lastActivity!),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  ({String text, Color color})? _heroLine(ZarSemanticColors semantic) {
    if (balance == null) return null;
    final net = balance!.receivableToman - balance!.payableToman;
    if (net > BigInt.zero) {
      return (
        text: '+${_formatCompactToman(net)} طلبکار',
        color: semantic.positive,
      );
    }
    if (net < BigInt.zero) {
      return (
        text: '−${_formatCompactToman(-net)} بدهکار',
        color: semantic.negative,
      );
    }
    if (kind == _PersonNetKind.asset) {
      return (
        text: 'مانده ارزی/طلایی',
        color: semantic.positive,
      );
    }
    return null;
  }

  String? _assetDetailLine() {
    if (balance == null) return null;
    final parts = <String>[];
    for (final bucket in [
      ...balance!.receivableAssetBuckets,
      ...balance!.payableAssetBuckets,
    ]) {
      if (bucket.assetType == ZarAssetType.currency && bucket.isToman) {
        continue;
      }
      parts.add(_bucketShort(bucket));
      if (parts.length >= 3) break;
    }
    if (parts.isEmpty) return null;
    return parts.join(' · ');
  }

  String _bucketShort(ZarCustomerBalanceAssetBucket bucket) {
    final amount = _formatBucketAmount(bucket.amount);
    return switch (bucket.assetType) {
      ZarAssetType.currency =>
        '$amount ${zarCurrencyCodeLabel(bucket.currencyCode)}',
      ZarAssetType.gold => '$amount گرم طلا',
      ZarAssetType.silver => '$amount گرم نقره',
      ZarAssetType.coin => '$amount ${bucket.displayName ?? 'سکه'}',
    };
  }

  String _lastActivityLabel(AppRecord record) {
    final now = DateTime.now();
    final today = Jalali.fromDateTime(now);
    final time = record.time == null
        ? ''
        : ' ${record.timeLabel()}';
    final when = isSameJalali(record.date, today)
        ? 'امروز$time'
        : '${toPersianDigits(record.date.day.toString())} ${monthName(record.date.month)}$time';
    return 'آخرین فعالیت: $when';
  }

  void _showQuickSheet(BuildContext context) {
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
                onQuickAction(PeopleQuickAction.call);
              },
            ),
            ListTile(
              leading: const Icon(CupertinoIcons.arrow_down_circle),
              title: const Text('ثبت دریافت'),
              onTap: () {
                Navigator.pop(sheetContext);
                onQuickAction(PeopleQuickAction.receive);
              },
            ),
            ListTile(
              leading: const Icon(CupertinoIcons.arrow_up_circle),
              title: const Text('ثبت پرداخت'),
              onTap: () {
                Navigator.pop(sheetContext);
                onQuickAction(PeopleQuickAction.pay);
              },
            ),
            ListTile(
              leading: const Icon(CupertinoIcons.checkmark_seal),
              title: const Text('تسویه / جزئیات'),
              onTap: () {
                Navigator.pop(sheetContext);
                onQuickAction(PeopleQuickAction.settle);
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
}

class _SideBalanceColumn extends StatelessWidget {
  const _SideBalanceColumn({
    required this.label,
    required this.sign,
    required this.color,
    required this.toman,
    required this.buckets,
  });

  final String label;
  final String sign;
  final Color color;
  final BigInt toman;
  final List<ZarCustomerBalanceAssetBucket> buckets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = <String>[];
    if (toman > BigInt.zero) {
      lines.add('$sign${_formatCompactToman(toman)}');
    }
    for (final bucket in buckets.take(2)) {
      if (bucket.assetType == ZarAssetType.currency && bucket.isToman) continue;
      final amount = _formatBucketAmount(bucket.amount);
      final unit = switch (bucket.assetType) {
        ZarAssetType.currency => zarCurrencyCodeLabel(bucket.currencyCode),
        ZarAssetType.gold => 'گرم طلا',
        ZarAssetType.silver => 'گرم نقره',
        ZarAssetType.coin => bucket.displayName ?? 'سکه',
      };
      lines.add('$sign$amount $unit');
    }
    if (lines.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(color: color),
          ),
          const SizedBox(height: 2),
          for (final line in lines)
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.foreground,
    required this.background,
  });

  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _NeutralAvatar extends StatelessWidget {
  const _NeutralAvatar({required this.initial});

  final String initial;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CircleAvatar(
      radius: 18,
      backgroundColor: theme.colorScheme.surfaceContainerHighest,
      child: Text(
        initial,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Phone lines stay visually under the name (RTL start) while the digits
/// themselves render as a stable LTR run — spaces/`+` from contacts no longer
/// flip the glyph order inside Persian UI.
class _PhoneLine extends StatelessWidget {
  const _PhoneLine({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(
          formatPersonPhoneDisplay(value),
          textAlign: TextAlign.left,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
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
                  ? 'عبارت جستجو را تغییر دهید یا فیلتر را بردارید.'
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
                child: const Text('پاک کردن جستجو'),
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
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, __) => Container(
        height: 72,
        decoration: BoxDecoration(
          color: base.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}

/// Normalize contact phones for display: Persian digits and collapsed spaces.
/// Callers wrap this in an LTR [Directionality] so `+` / grouped runs stay
/// stable under RTL parents.
String formatPersonPhoneDisplay(String raw) {
  final trimmed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (trimmed.isEmpty) return trimmed;
  return toPersianDigits(trimmed);
}

String _formatCompactToman(BigInt amount) {
  final abs = amount.abs();
  if (abs >= BigInt.from(1000000000)) {
    final billions = abs ~/ BigInt.from(1000000000);
    final rem = (abs % BigInt.from(1000000000)) ~/ BigInt.from(100000000);
    final core = rem == BigInt.zero
        ? toPersianDigits(billions.toString())
        : '${toPersianDigits(billions.toString())}٫${toPersianDigits(rem.toString())}';
    return '$core میلیارد تومان';
  }
  if (abs >= BigInt.from(1000000)) {
    final millions = abs ~/ BigInt.from(1000000);
    final rem = (abs % BigInt.from(1000000)) ~/ BigInt.from(100000);
    final core = rem == BigInt.zero
        ? toPersianDigits(millions.toString())
        : '${toPersianDigits(millions.toString())}٫${toPersianDigits(rem.toString())}';
    return '$core میلیون تومان';
  }
  return ZarAmountFormatter.toman(abs);
}

String _formatBucketAmount(String input) {
  final parts = input.split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '٬',
  );
  final value = parts.length == 1 ? whole : '$whole٫${parts[1]}';
  return toPersianDigits(value);
}
