import 'package:flutter/material.dart';

import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../data/local/zar_persistent_accounting_repository.dart';

/// DEV product path for capture-only observational stocktake.
/// Recording a count never adjusts accounting inventory.
class ZarObservationalStocktakeSheet extends StatefulWidget {
  const ZarObservationalStocktakeSheet({
    super.key,
    required this.repo,
    required this.permissions,
    required this.actorId,
    required this.cashboxId,
    required this.assetIdentityKey,
    required this.unit,
    required this.ownership,
    required this.cutoffAt,
    this.knownCashboxIds = const {},
  });

  final ZarPersistentAccountingRepository repo;
  final ZarUserPermissionSnapshot permissions;
  final String actorId;
  final String cashboxId;
  final String assetIdentityKey;
  final String unit;
  final ZarOwnershipKind ownership;
  final DateTime cutoffAt;
  final Set<String> knownCashboxIds;

  @override
  State<ZarObservationalStocktakeSheet> createState() =>
      _ZarObservationalStocktakeSheetState();
}

class _ZarObservationalStocktakeSheetState
    extends State<ZarObservationalStocktakeSheet> {
  final _observed = TextEditingController();
  final _reason = TextEditingController(text: 'شمارش ویترین');
  String? _error;
  bool _busy = false;

  String get _book {
    try {
      final identity = ZarStocktakeCapture.requireEligibleIdentity(
        widget.assetIdentityKey,
      );
      return ZarStocktakeCapture.bookQuantityAtCutoff(
        store: widget.repo.memoryStore,
        cashboxId: widget.cashboxId,
        identity: identity,
        ownership: widget.ownership,
        cutoffAt: widget.cutoffAt,
        scope: ZarAccountingEffectScope.operational,
      );
    } on Object {
      return 'ناموجود';
    }
  }

  String get _difference {
    try {
      return ZarStocktakeCapture.signedDifference(
        observedQuantity: _observed.text.trim().isEmpty ? '0' : _observed.text,
        bookQuantity: _book == 'ناموجود' ? '0' : _book,
      );
    } on Object {
      return '—';
    }
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repo.recordStocktakeCapture(
        permissions: widget.permissions,
        knownCashboxIds: widget.knownCashboxIds,
        request: ZarStocktakeCaptureRequest(
          workspaceId: widget.repo.workspaceId,
          cashboxId: widget.cashboxId,
          assetIdentityKey: widget.assetIdentityKey,
          unit: widget.unit,
          ownership: widget.ownership,
          cutoffAt: widget.cutoffAt,
          observedQuantity: _observed.text,
          reason: _reason.text,
          actorId: widget.actorId,
          idempotencyKey:
              'tx15-${widget.cashboxId}-${widget.assetIdentityKey}-${widget.cutoffAt.toUtc().toIso8601String()}-${_observed.text.trim()}',
        ),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } on Object catch (error) {
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _observed.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'انبارگردانی مشاهده‌ای',
              key: const ValueKey('tx15-stocktake-title'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'ثبت شمارش موجودی حسابداری را اصلاح نمی‌کند.',
              key: ValueKey('tx15-stocktake-nonposting'),
            ),
            const SizedBox(height: 12),
            Text('محل/صندوق: ${widget.cashboxId}'),
            Text('هویت دارایی: ${widget.assetIdentityKey}'),
            Text('واحد: ${widget.unit}'),
            Text(
              'مالکیت/امانت: ${widget.ownership == ZarOwnershipKind.owned ? 'متعلق' : 'امانی'}',
            ),
            Text('cutoff: ${widget.cutoffAt.toUtc().toIso8601String()}'),
            Text(
              'موجودی دفتری: $_book',
              key: const ValueKey('tx15-book-quantity'),
            ),
            TextField(
              key: const ValueKey('tx15-observed-quantity'),
              controller: _observed,
              decoration: const InputDecoration(labelText: 'مقدار شمارش‌شده'),
              onChanged: (_) => setState(() {}),
            ),
            Text(
              'اختلاف مشاهده‌شده: $_difference',
              key: const ValueKey('tx15-observed-difference'),
            ),
            TextField(
              key: const ValueKey('tx15-reason'),
              controller: _reason,
              decoration: const InputDecoration(labelText: 'دلیل'),
            ),
            if (_error != null) Text(_error!, key: const ValueKey('tx15-error')),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('tx15-record-observation'),
              onPressed: _busy ? null : _submit,
              child: const Text('ثبت مشاهده'),
            ),
          ],
        ),
      ),
    );
  }
}
