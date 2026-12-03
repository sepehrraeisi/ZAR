import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/zar_domain_repository.dart';
import '../../domain/zar_cashbox.dart';
import '../../domain/zar_id_generator.dart';
import '../../app_core.dart';

/// Settings catalog: define / rename / archive operational tills.
class CashboxCatalogScreen extends StatefulWidget {
  const CashboxCatalogScreen({
    super.key,
    required this.cashboxes,
    required this.onSave,
    required this.onArchive,
    required this.onRestore,
    this.onReload,
    this.maxActive = 50,
  });

  final List<ZarCashbox> cashboxes;
  final Future<void> Function(ZarCashbox) onSave;
  final Future<void> Function(ZarCashbox) onArchive;
  final Future<void> Function(ZarCashbox) onRestore;
  final Future<void> Function()? onReload;
  final int maxActive;

  @override
  State<CashboxCatalogScreen> createState() => _CashboxCatalogScreenState();
}

class _CashboxCatalogScreenState extends State<CashboxCatalogScreen> {
  late final List<ZarCashbox> _items = [...widget.cashboxes];

  List<ZarCashbox> get _active =>
      _items.where((item) => !item.archived).toList(growable: false);
  List<ZarCashbox> get _archived =>
      _items.where((item) => item.archived).toList(growable: false);

  @override
  Widget build(BuildContext context) {
    final active = _active;
    final archived = _archived;
    return Scaffold(
      appBar: AppBar(title: const Text('صندوق‌ها')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Text(
            '${toPersianDigits(active.length.toString())} صندوق فعال',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'صندوق فعال از بالای صفحهٔ صندوق، پیش‌فرض همهٔ اسناد می‌شود. '
            'داخل هر فرم هم می‌توانید برای همان سند عوضش کنید.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (archived.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => _openArchived(context),
                child: Text(
                  'بایگانی‌شده‌ها (${toPersianDigits(archived.length.toString())})',
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (active.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text('صندوق فعالی ثبت نشده است.'),
            )
          else
            ...active.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _CashboxRow(
                  item: item,
                  onOpen: () => _edit(context, item),
                  onArchive: item.id == zarDefaultCashboxId
                      ? null
                      : () => unawaited(_archiveFromList(item)),
                ),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: active.length >= widget.maxActive
                ? null
                : () => _edit(context),
            icon: const Icon(Icons.add),
            label: const Text('افزودن صندوق'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _archiveFromList(ZarCashbox item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بایگانی صندوق'),
        content: Text(
          '«${item.name}» از فهرست فعال‌ها خارج می‌شود. '
          'اسناد قبلی حفظ می‌شوند و می‌توانید بعداً بازگردانی کنید.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('بایگانی'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final archived = item.copyWith(
        archived: true,
        updatedAt: DateTime.now().toUtc(),
      );
      await widget.onArchive(archived);
      if (!mounted) return;
      setState(() {
        final i = _items.indexWhere((row) => row.id == archived.id);
        if (i >= 0) _items[i] = archived;
      });
    } catch (err) {
      if (!mounted) return;
      final message = err is ZarCloudWriteConflictException
          ? err.message
          : 'بایگانی انجام نشد.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _openArchived(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ArchivedCashboxesPage(
          items: _archived,
          onRestore: (item) async {
            await widget.onRestore(item);
            if (!mounted) return;
            setState(() {
              final i = _items.indexWhere((row) => row.id == item.id);
              if (i >= 0) {
                _items[i] = item.copyWith(
                  archived: false,
                  updatedAt: DateTime.now().toUtc(),
                );
              }
            });
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _edit(BuildContext context, [ZarCashbox? existing]) async {
    final saved = await showModalBottomSheet<ZarCashbox>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _CashboxEditorSheet(
        existing: existing,
        activeNames: _active
            .where((row) => row.id != existing?.id)
            .map((row) => row.name.trim())
            .toSet(),
        onSave: widget.onSave,
        onArchive: widget.onArchive,
      ),
    );
    if (saved == null || !mounted) return;
    setState(() {
      final i = _items.indexWhere((row) => row.id == saved.id);
      if (i >= 0) {
        _items[i] = saved;
      } else {
        _items.add(saved);
      }
    });
  }
}

class _CashboxRow extends StatelessWidget {
  const _CashboxRow({
    required this.item,
    required this.onOpen,
    this.onArchive,
  });

  final ZarCashbox item;
  final VoidCallback onOpen;
  final VoidCallback? onArchive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(8, 10, 16, 10),
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              const SizedBox(
                width: 44,
                height: 44,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Icon(Icons.chevron_left),
                ),
              ),
              if (onArchive != null)
                IconButton(
                  tooltip: 'بایگانی',
                  onPressed: onArchive,
                  icon: const Icon(Icons.archive_outlined),
                ),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: theme.textTheme.titleMedium),
                      if (item.id == zarDefaultCashboxId) ...[
                        const SizedBox(height: 2),
                        Text(
                          'پیش‌فرض سیستم',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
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
}

class _CashboxEditorSheet extends StatefulWidget {
  const _CashboxEditorSheet({
    required this.existing,
    required this.activeNames,
    required this.onSave,
    required this.onArchive,
  });

  final ZarCashbox? existing;
  final Set<String> activeNames;
  final Future<void> Function(ZarCashbox) onSave;
  final Future<void> Function(ZarCashbox) onArchive;

  @override
  State<_CashboxEditorSheet> createState() => _CashboxEditorSheetState();
}

class _CashboxEditorSheetState extends State<_CashboxEditorSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.existing?.name ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final trimmed = _name.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _error = 'نام صندوق را وارد کنید.');
      return;
    }
    if (widget.activeNames.contains(trimmed)) {
      setState(() => _error = 'صندوقی با این نام از قبل هست.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final now = DateTime.now().toUtc();
      final existing = widget.existing;
      final row = existing == null
          ? ZarCashbox(
              id: zarNewId('cbox'),
              name: trimmed,
              createdAt: now,
              updatedAt: now,
            )
          : existing.copyWith(name: trimmed, updatedAt: now);
      await widget.onSave(row);
      if (mounted) Navigator.pop(context, row);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = err is ZarCloudWriteConflictException
            ? err.message
            : 'ثبت انجام نشد. دوباره تلاش کنید.';
      });
    }
  }

  Future<void> _archive() async {
    final existing = widget.existing;
    if (existing == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final archived = existing.copyWith(
        archived: true,
        updatedAt: DateTime.now().toUtc(),
      );
      await widget.onArchive(archived);
      if (mounted) Navigator.pop(context, archived);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = err is ZarCloudWriteConflictException
            ? err.message
            : 'بایگانی انجام نشد.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            existing == null ? 'صندوق جدید' : 'ویرایش صندوق',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            enabled: !_busy,
            decoration: const InputDecoration(labelText: 'نام صندوق'),
            textInputAction: TextInputAction.done,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(existing == null ? 'افزودن' : 'ذخیره'),
          ),
          if (existing != null && existing.id != zarDefaultCashboxId) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : _archive,
              child: const Text('بایگانی صندوق'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ArchivedCashboxesPage extends StatelessWidget {
  const _ArchivedCashboxesPage({
    required this.items,
    required this.onRestore,
  });

  final List<ZarCashbox> items;
  final Future<void> Function(ZarCashbox) onRestore;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('صندوق‌های بایگانی‌شده')),
      body: ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final item = items[index];
          return ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Theme.of(context).dividerColor),
            ),
            title: Text(item.name),
            trailing: TextButton(
              onPressed: () => unawaited(onRestore(item)),
              child: const Text('بازگردانی'),
            ),
          );
        },
      ),
    );
  }
}
