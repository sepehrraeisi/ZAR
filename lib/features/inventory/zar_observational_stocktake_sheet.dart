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
    required this.cutoffAt,
    this.assetIdentityKey,
    this.unit,
    this.ownership = ZarOwnershipKind.owned,
    this.knownCashboxIds = const {},
  });

  final ZarPersistentAccountingRepository repo;
  final ZarUserPermissionSnapshot permissions;
  final String actorId;
  final String cashboxId;
  final String? assetIdentityKey;
  final String? unit;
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
  late final TextEditingController _cutoff;
  String? _error;
  bool _busy = false;
  late String _identityKey;
  late ZarOwnershipKind _ownership;
  late List<ZarAssetIdentity> _eligible;

  @override
  void initState() {
    super.initState();
    _cutoff = TextEditingController(
      text: widget.cutoffAt.toUtc().toIso8601String(),
    );
    _ownership = widget.ownership;
    _eligible = ZarStocktakeCapture.eligibleIdentitiesAtLocation(
      store: widget.repo.memoryStore,
      cashboxId: widget.cashboxId,
    );
    final requested = (widget.assetIdentityKey ?? '').trim();
    if (requested.isNotEmpty) {
      _identityKey = requested;
    } else if (_eligible.isNotEmpty) {
      _identityKey = _eligible.first.key;
    } else {
      _identityKey = '';
    }
  }

  DateTime get _cutoffAt {
    return DateTime.parse(_cutoff.text.trim()).toUtc();
  }

  String get _unit {
    if (_identityKey.isEmpty) return '';
    try {
      return ZarStocktakeCapture.nativeUnitFor(
        ZarStocktakeCapture.requireEligibleIdentity(_identityKey),
      );
    } on Object {
      return widget.unit ?? '';
    }
  }

  String get _book {
    try {
      if (_identityKey.isEmpty) return 'ناموجود';
      final identity = ZarStocktakeCapture.requireEligibleIdentity(_identityKey);
      return ZarStocktakeCapture.bookQuantityAtCutoff(
        store: widget.repo.memoryStore,
        cashboxId: widget.cashboxId,
        identity: identity,
        ownership: _ownership,
        cutoffAt: _cutoffAt,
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
      if (_identityKey.isEmpty) {
        throw const FormatException(
          'هویت دارایی واجد شرایط در این محل موجود نیست.',
        );
      }
      await widget.repo.recordStocktakeCapture(
        permissions: widget.permissions,
        knownCashboxIds: widget.knownCashboxIds,
        request: ZarStocktakeCaptureRequest(
          workspaceId: widget.repo.workspaceId,
          cashboxId: widget.cashboxId,
          assetIdentityKey: _identityKey,
          unit: _unit,
          ownership: _ownership,
          cutoffAt: _cutoffAt,
          observedQuantity: _observed.text,
          reason: _reason.text,
          actorId: widget.actorId,
          idempotencyKey:
              'tx15-${widget.cashboxId}-$_identityKey-${_cutoffAt.toIso8601String()}-${_ownership.name}-${_observed.text.trim()}',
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
    _cutoff.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SingleChildScrollView(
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
              if (_eligible.isEmpty)
                const Text(
                  'هویت واجد شرایط برای شمارش در این محل یافت نشد.',
                  key: ValueKey('tx15-no-eligible-identity'),
                )
              else
                DropdownButtonFormField<String>(
                  key: const ValueKey('tx15-identity'),
                  initialValue: _eligible.any((e) => e.key == _identityKey)
                      ? _identityKey
                      : _eligible.first.key,
                  items: [
                    for (final identity in _eligible)
                      DropdownMenuItem(
                        value: identity.key,
                        child: Text(identity.key),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _identityKey = value);
                  },
                  decoration: const InputDecoration(labelText: 'هویت دارایی'),
                ),
              Text('واحد: $_unit', key: const ValueKey('tx15-unit')),
              DropdownButtonFormField<ZarOwnershipKind>(
                key: const ValueKey('tx15-ownership'),
                initialValue: _ownership,
                items: const [
                  DropdownMenuItem(
                    value: ZarOwnershipKind.owned,
                    child: Text('متعلق'),
                  ),
                  DropdownMenuItem(
                    value: ZarOwnershipKind.consignment,
                    child: Text('امانی'),
                  ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _ownership = value);
                },
                decoration: const InputDecoration(labelText: 'مالکیت/امانت'),
              ),
              TextField(
                key: const ValueKey('tx15-cutoff'),
                controller: _cutoff,
                decoration: const InputDecoration(labelText: 'cutoff'),
                onChanged: (_) => setState(() {}),
              ),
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
      ),
    );
  }
}
