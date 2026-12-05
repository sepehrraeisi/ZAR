import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../app_core.dart';
import '../../data/zar_domain_repository.dart';
import '../../domain/zar_amount_formatter.dart';
import '../../domain/zar_amount_parser.dart';
import '../../domain/zar_cashbox.dart';
import '../../domain/zar_domain_models.dart';
import '../../domain/zar_id_generator.dart';
import '../inventory/zar_cashbox_picker_field.dart';
import 'persian_numeric_input_formatter.dart';

/// Person editor that owns the persistence attempt. It never dismisses the
/// sheet until the supplied async save callback succeeds.
class ConfirmedPersonEditorSheet extends StatefulWidget {
  const ConfirmedPersonEditorSheet({
    super.key,
    this.existing,
    this.initialName,
    this.initialPhone,
    required this.onSave,
    this.onReload,
  });

  final AppPerson? existing;
  final String? initialName;
  final String? initialPhone;
  final Future<void> Function(AppPerson person) onSave;
  /// Reloads the cloud snapshot after a conflict that needs a fresh copy.
  final Future<void> Function()? onReload;

  @override
  State<ConfirmedPersonEditorSheet> createState() =>
      _ConfirmedPersonEditorSheetState();
}

class _ConfirmedPersonEditorSheetState
    extends State<ConfirmedPersonEditorSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? widget.initialName ?? '',
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.existing?.phone ?? widget.initialPhone ?? '',
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.existing?.note ?? '',
  );

  bool _saving = false;
  bool _reloading = false;
  String? _error;
  bool _needsReload = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    final person = AppPerson(
      id: widget.existing?.id ?? zarNewId('p'),
      name: name,
      phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      archived: widget.existing?.archived ?? false,
    );

    try {
      await widget.onSave(person);
      if (mounted) Navigator.of(context).pop(person);
    } catch (error) {
      if (!mounted) return;
      final conflict = error is ZarCloudWriteConflictException ? error : null;
      setState(() {
        _saving = false;
        _error = conflict?.message ?? 'اطلاعات ثبت نشد. دوباره تلاش کنید.';
        _needsReload = conflict?.needsReload == true && widget.onReload != null;
      });
    }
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

  @override
  Widget build(BuildContext context) {
    return _ConfirmedSheetFrame(
      title: widget.existing == null ? 'افزودن شخص' : 'ویرایش شخص',
      saving: _saving || _reloading,
      error: _error,
      onSave: _save,
      onReload: _needsReload ? _reload : null,
      child: Column(
        children: [
          TextField(
            controller: _name,
            enabled: !_saving,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'نام'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _phone,
            enabled: !_saving,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.right,
            decoration: const InputDecoration(
              labelText: 'شماره تماس (اختیاری)',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _note,
            enabled: !_saving,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'یادداشت (اختیاری)'),
          ),
        ],
      ),
    );
  }
}

/// Record editor with the same confirmed-write contract. Currency choice and
/// formatted value remain explicit while the surrounding sheet stays RTL.
class ConfirmedRecordEditorSheet extends StatefulWidget {
  const ConfirmedRecordEditorSheet({
    super.key,
    required this.record,
    required this.personName,
    required this.onSave,
    this.onReload,
    this.currencies = const [],
    this.cashboxes = const [],
  });

  final AppRecord record;
  final String personName;
  final Future<void> Function(AppRecord record) onSave;
  final Future<void> Function()? onReload;
  final List<ZarCurrencyType> currencies;
  final List<ZarCashbox> cashboxes;

  @override
  State<ConfirmedRecordEditorSheet> createState() =>
      _ConfirmedRecordEditorSheetState();
}

class _ConfirmedRecordEditorSheetState
    extends State<ConfirmedRecordEditorSheet> {
  late final TextEditingController _amount = TextEditingController(
    text: _numericInputFromDisplay(widget.record.amountDisplay),
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.record.note ?? '',
  );
  late String? _currencyCode =
      widget.record.currencyCode ??
      (widget.record.assetLabel == 'وجه نقد'
          ? 'TOMAN'
          : widget.record.assetLabel == 'ارز'
          ? 'USD'
          : null);
  late String _selectedCashboxId;

  bool _saving = false;
  bool _reloading = false;
  String? _error;
  bool _needsReload = false;

  CurrencyOption? get _selectedCurrency {
    final code = _currencyCode;
    if (code == null) return null;
    for (final currency in widget.currencies) {
      if (currency.code == code) return currencyOptionFromDomain(currency);
    }
    return currencyByCode(code);
  }

  @override
  void initState() {
    super.initState();
    _selectedCashboxId = zarInitialCashboxSelection(
      widget.cashboxes,
      preferredId: widget.record.cashboxId,
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final rawAmount = _amount.text.trim();
    if (rawAmount.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final isFx = widget.record.assetLabel == 'ارز';
      final isCash = widget.record.assetLabel == 'وجه نقد';
      final amountDisplay = (isFx || isCash) && _currencyCode != null
          ? ZarAmountFormatter.currency(
              ZarAmountParser.currency(rawAmount, code: _currencyCode!),
            )
          : rawAmount;
      final cashboxId = zarRecordSupportsCashboxAttribution(
            assetLabel: widget.record.assetLabel,
          )
          ? zarResolveSelectedCashboxId(
              _selectedCashboxId,
              widget.cashboxes,
            )
          : null;
      final updated = widget.record.copyWith(
        amountDisplay: amountDisplay,
        goldInputWeight: (isFx || isCash) ? null : rawAmount,
        goldInputUnit: (isFx || isCash) ? null : 'gram',
        currencyCode: isCash
            ? 'TOMAN'
            : isFx
            ? _currencyCode
            : null,
        note: _note.text.trim(),
        cashboxId: cashboxId,
      );

      await widget.onSave(updated);
      if (mounted) Navigator.of(context).pop(updated);
    } on FormatException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _needsReload = false;
        _error = 'مقدار واردشده معتبر نیست.';
      });
    } catch (error) {
      if (!mounted) return;
      final conflict = error is ZarCloudWriteConflictException ? error : null;
      setState(() {
        _saving = false;
        _error = conflict?.message ?? 'اطلاعات ثبت نشد. دوباره تلاش کنید.';
        _needsReload = conflict?.needsReload == true && widget.onReload != null;
      });
    }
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

  @override
  Widget build(BuildContext context) {
    return _ConfirmedSheetFrame(
      title: 'ویرایش تعهد',
      saving: _saving || _reloading,
      error: _error,
      onSave: _save,
      onReload: _needsReload ? _reload : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InputDecorator(
            decoration: const InputDecoration(
              labelText: 'طرف حساب',
              enabled: false,
            ),
            child: Text(
              widget.personName,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontFamily: 'Vazirmatn',
                  ),
            ),
          ),
          if (widget.record.assetLabel == 'ارز') ...[
            const SizedBox(height: 14),
            InkWell(
              onTap: _saving
                  ? null
                  : () async {
                      final selected = await showCurrencyPickerBottomSheet(
                        context,
                        _currencyCode,
                        options: widget.currencies.isEmpty
                            ? kCurrencyOptions
                            : widget.currencies
                                  .where((currency) => !currency.archived)
                                  .map(currencyOptionFromDomain)
                                  .toList(growable: false),
                      );
                      if (mounted && selected != null) {
                        setState(() => _currencyCode = selected.code);
                      }
                    },
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'نوع ارز',
                  suffixIcon: Icon(CupertinoIcons.chevron_down, size: 18),
                ),
                child: Text(
                  _selectedCurrency?.displayLabel ?? 'انتخاب نوع ارز',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ),
          ],
          if (zarRecordSupportsCashboxAttribution(
            assetLabel: widget.record.assetLabel,
          )) ...[
            const SizedBox(height: 14),
            ZarCashboxPickerField(
              cashboxes: widget.cashboxes,
              selectedId: zarResolveSelectedCashboxId(
                _selectedCashboxId,
                widget.cashboxes,
              ),
              enabled: !_saving,
              onSelected: (id) => setState(() => _selectedCashboxId = id),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _amount,
            enabled: !_saving,
            inputFormatters: [
              PersianNumericInputFormatter(
                decimal: true,
                group:
                    widget.record.assetLabel == 'ارز' ||
                    widget.record.assetLabel == 'وجه نقد',
              ),
            ],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.right,
            decoration: const InputDecoration(labelText: 'مبلغ/مقدار'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _note,
            enabled: !_saving,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'توضیحات'),
          ),
        ],
      ),
    );
  }
}

String _numericInputFromDisplay(String input) =>
    input.replaceAll(RegExp(r'[^0-9۰-۹٠-٩.,٬٫]'), '').trim();

class _ConfirmedSheetFrame extends StatelessWidget {
  const _ConfirmedSheetFrame({
    required this.title,
    required this.child,
    required this.saving,
    required this.error,
    required this.onSave,
    this.onReload,
  });

  final String title;
  final Widget child;
  final bool saving;
  final String? error;
  final VoidCallback onSave;
  final VoidCallback? onReload;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(context).viewInsets.bottom + 22,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 14),
              child,
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: saving ? null : onSave,
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CupertinoActivityIndicator(),
                        )
                      : const Text('ذخیره'),
                ),
              ),
              if (onReload != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: saving ? null : onReload,
                    child: const Text('تازه‌سازی از سرور'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
