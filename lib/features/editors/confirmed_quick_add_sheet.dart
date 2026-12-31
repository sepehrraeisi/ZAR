import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../app_core.dart';
import '../../data/zar_domain_repository.dart';
import '../../domain/accounting/zar_accounting_feature_flags.dart';
import '../../domain/accounting/zar_manufactured_tx14_posting.dart';
import '../../domain/accounting/zar_tx16_conversion.dart';
import 'persian_numeric_input_formatter.dart';
import '../../domain/zar_amount_formatter.dart';
import '../../domain/zar_cash_entry.dart';
import '../../domain/zar_cashbox.dart';
import '../../domain/zar_domain_models.dart';
import '../../domain/zar_id_generator.dart';
import 'quick_entry_preferences.dart';
import '../../application/customer_operational_balance_projector.dart';
import '../inventory/zar_cashbox_picker_field.dart';
import '../theme/zar_theme.dart';

class ConfirmedQuickAddSheet extends StatefulWidget {
  const ConfirmedQuickAddSheet({
    super.key,
    required this.people,
    required this.onSave,
    this.onReload,
    this.coinTypes = const [],
    this.currencies = const [],
    this.initialReminder = '۱۵ دقیقه',
    this.recentPeople = const [],
    this.preferenceStore,
    this.initialOperation,
    this.initialAsset,
    this.initialCurrencyCode,
    this.initialGoldFineness,
    this.initialCoinTypeId,
    this.initialPersonId,
    this.initialDate,
    this.balanceFor,
    this.tx16ObligationRemainingFor,
    this.deals = const [],
    this.cashboxes = const [],
    this.preferredCashboxId,
    this.enabledTradingAssetLabels,
    this.manufacturedCommercialPreview,
    this.manufacturedCommercialConfirmation,
  });
  final List<AppPerson> people;
  final Future<void> Function(QuickAddDraft draft) onSave;
  final Future<void> Function()? onReload;
  final List<ZarCoinType> coinTypes;
  final List<ZarCurrencyType> currencies;
  final String initialReminder;
  final List<AppPerson> recentPeople;
  final QuickEntryPreferenceStore? preferenceStore;
  final String? initialOperation;
  final String? initialAsset;
  final String? initialCurrencyCode;
  final String? initialGoldFineness;
  final String? initialCoinTypeId;
  final String? initialPersonId;
  final Jalali? initialDate;
  final ZarCustomerOperationalBalance? Function(String personId)? balanceFor;
  final String? Function(String personId, String obligationId)?
  tx16ObligationRemainingFor;
  final List<ZarDeal> deals;
  final List<ZarCashbox> cashboxes;

  /// Workspace active till; form can still override per document.
  final String? preferredCashboxId;

  /// Industry-adaptive filter (null = full catalog). Cash/settlement tools stay available.
  final List<String>? enabledTradingAssetLabels;

  /// Optional TX-14 commercial component lines for manufactured Quick Add.
  final List<String> Function(String pieceId)? manufacturedCommercialPreview;

  /// Exact user-confirmed manufactured snapshot. Preferred over preview lines.
  final ZarManufacturedQuickAddConfirmation? Function(String pieceId)?
  manufacturedCommercialConfirmation;
  @override
  State<ConfirmedQuickAddSheet> createState() => _ConfirmedQuickAddSheetState();
}

class _ConfirmedQuickAddSheetState extends State<ConfirmedQuickAddSheet> {
  String? _operation, _asset, _currencyCode;
  AppPerson? _person;
  final _amount = TextEditingController();
  final _fineness = TextEditingController(text: '۷۵۰');
  final _reference = TextEditingController(text: '۷۵۰');
  final _rate = TextEditingController();
  final _note = TextEditingController();
  final _meltedLotId = TextEditingController();
  final _agreedConsideration = TextEditingController();
  ZarGoldUnit _weightUnit = ZarGoldUnit.gram;
  ZarGoldUnit _priceUnit = ZarGoldUnit.gram;
  bool _more = false,
      _settlementValue = false,
      _saving = false,
      _submitted = false,
      _selectionExpanded = true,
      _metadataExpanded = false,
      _notesExpanded = false,
      _customPurity = false,
      _startedInput = false,
      _silverFinenessConfirmed = false;
  String _silverConfirmedFineness = '';

  /// Kept across confirm retries so accounting idempotency roots stay stable.
  String? _stableOperationId;
  late Jalali _date;
  TimeOfDay? _time;
  DateTime? _customReminderAt;
  late String _reminder = widget.initialReminder;
  String? _error;
  bool _needsReload = false;
  bool _reloading = false;
  final List<_CoinDraftRow> _coinRows = [];
  late final QuickEntryPreferenceStore _preferenceStore;
  String? _preferredCoinTypeId;
  final _amountFocus = FocusNode();
  final _rateFocus = FocusNode();
  late String _selectedCashboxId;

  /// Simple Mode: کامل / جزئی / بدون
  String _fulfillmentMode = 'کامل';
  final _deliveredQty = TextEditingController();
  final _settledToman = TextEditingController();
  final _jewelryMetal = TextEditingController();
  final _jewelryStone = TextEditingController();
  final _jewelryFineness = TextEditingController(text: '750');
  final _jewelrySerial = TextEditingController();
  final _jewelryCertificate = TextEditingController();
  bool _jewelryCustody = false;
  final _manufacturedPieceId = TextEditingController();
  ZarManufacturedQuickAddConfirmation? _shownManufacturedConfirmation;
  final _tx16Rate = TextEditingController();
  final _tx16RateAt = TextEditingController();
  final _tx16Cash = TextEditingController();
  final _tx16ObligationId = TextEditingController();
  bool _tx16ConfirmReceipt = false;

  bool get _isSettlement => _operation == 'دریافت' || _operation == 'تحویل';
  bool get _showTx16ConversionFields =>
      ZarAccountingFeatureFlags.fxArConversionSettlementEnabled &&
      _operation == 'دریافت' &&
      _asset == 'ارز' &&
      !_isCash;
  bool get _isTrade => _operation == 'خرید' || _operation == 'فروش';
  bool get _isGold => _asset == 'طلا';
  bool get _isSilver => _asset == 'نقره';
  bool get _isJewelry => _asset == 'جواهر';
  bool get _isManufactured =>
      _asset == 'طلای ساخته‌شده' ||
      (_asset ?? '').startsWith('mgold:piece:');
  bool get _isWeightMetal => _isGold || _isSilver;
  bool get _isCash => _asset == 'وجه نقد';
  bool get _isCurrency => _asset == 'ارز' || _isCash;
  bool get _isCoin => _asset == 'سکه';
  bool get _needsPricing => !_isSettlement || _settlementValue;

  String get _operationDisplay =>
      _operation == 'تحویل' ? 'پرداخت' : _operation ?? '';
  String get _effectiveReminder {
    if (_reminder == 'بدون یادآوری') return '';
    if (_customReminderAt != null) return 'سفارشی';
    return _time == null ? '' : _reminder;
  }

  CurrencyOption? get _selectedCurrency {
    final code = _currencyCode;
    if (code == null) return null;
    for (final currency in widget.currencies) {
      if (currency.code == code && !currency.archived) {
        return currencyOptionFromDomain(currency);
      }
    }
    return currencyByCode(code);
  }

  List<CurrencyOption> get _activeCurrencyOptions {
    final active = widget.currencies
        .where((currency) => !currency.archived)
        .map(currencyOptionFromDomain)
        .toList(growable: false);
    return widget.currencies.isEmpty ? kCurrencyOptions : active;
  }

  @override
  void initState() {
    super.initState();
    _selectedCashboxId = zarInitialCashboxSelection(
      widget.cashboxes,
      preferredId: widget.preferredCashboxId,
    );
    // A transaction always starts with the local registration timestamp.
    // Reminder scheduling remains independent and may still be disabled.
    final now = DateTime.now();
    _date = widget.initialDate ?? Jalali.fromDateTime(now);
    _time = TimeOfDay.fromDateTime(now);
    _operation = widget.initialOperation;
    final settlementStart =
        widget.initialOperation == 'دریافت' ||
        widget.initialOperation == 'تحویل';
    _asset = widget.initialAsset ?? (settlementStart ? 'وجه نقد' : null);
    _selectionExpanded = widget.initialAsset == null && !settlementStart;
    _currencyCode =
        widget.initialCurrencyCode ?? (_asset == 'وجه نقد' ? 'TOMAN' : null);
    if (widget.initialPersonId != null) {
      final selected = widget.people.where(
        (item) => item.id == widget.initialPersonId,
      );
      if (selected.isNotEmpty) _person = selected.first;
    }
    if (widget.initialAsset == 'طلا') {
      _fineness.text = widget.initialGoldFineness ?? '';
    } else if (widget.initialAsset == 'نقره') {
      _fineness.text =
          widget.initialGoldFineness ??
          toPersianNumberText(zarDefaultSilverFineness);
    }
    _preferenceStore =
        widget.preferenceStore ?? SharedPreferencesQuickEntryPreferenceStore();
    if (widget.initialAsset == 'سکه' && widget.coinTypes.isNotEmpty) {
      final selected = widget.coinTypes.where(
        (item) => item.id == widget.initialCoinTypeId,
      );
      _coinRows.add(
        _CoinDraftRow(
          selected.isEmpty ? widget.coinTypes.first : selected.first,
        ),
      );
    }
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final preferences = await _preferenceStore.load();
      if (!mounted || _startedInput) return;
      setState(() {
        if (widget.initialAsset == null) {
          _weightUnit = preferences.weightUnit;
          _priceUnit = preferences.priceUnit;
        }
        if (widget.initialAsset == 'نقره') {
          _fineness.text = toPersianNumberText(zarDefaultSilverFineness);
        } else if (widget.initialAsset != 'طلا' &&
            widget.initialAsset != 'جواهر') {
          _fineness.text = toPersianNumberText(preferences.goldPurity);
        }
        _reference.text = preferences.priceUnit == ZarGoldUnit.gram
            ? '۷۵۰'
            : '۷۰۵';
        if (widget.initialCurrencyCode == null) {
          _currencyCode = preferences.currencyCode;
        }
        _preferredCoinTypeId = preferences.coinTypeId;
        if (widget.initialAsset == 'سکه' &&
            widget.initialCoinTypeId == null &&
            _coinRows.isEmpty &&
            widget.coinTypes.isNotEmpty) {
          final preferred = widget.coinTypes.where(
            (item) => item.id == preferences.coinTypeId,
          );
          _coinRows.add(
            _CoinDraftRow(
              preferred.isEmpty ? widget.coinTypes.first : preferred.first,
            ),
          );
        }
      });
    } catch (_) {
      // Preferences are a convenience only; Quick Entry must remain usable.
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _amount,
      _fineness,
      _reference,
      _rate,
      _note,
      _meltedLotId,
      _agreedConsideration,
      _deliveredQty,
      _settledToman,
      _jewelryMetal,
      _jewelryStone,
      _jewelryFineness,
      _jewelrySerial,
      _jewelryCertificate,
      _manufacturedPieceId,
      _tx16Rate,
      _tx16RateAt,
      _tx16Cash,
      _tx16ObligationId,
    ]) {
      controller.dispose();
    }
    for (final row in _coinRows) {
      row.dispose();
    }
    _amountFocus.dispose();
    _rateFocus.dispose();
    super.dispose();
  }

  bool _positiveInteger(String value) {
    final normalized = normalizeDecimal(value);
    final parsed = int.tryParse(normalized);
    return parsed != null && parsed > 0;
  }

  String? _amountError() {
    if (!_submitted) return null;
    if (_amount.text.trim().isEmpty) {
      return _isCash ? 'مبلغ (تومان) الزامی است.' : 'مقدار الزامی است.';
    }
    if (_isCoin) {
      return null;
    }
    try {
      final value = ZarExactDecimal.parse(_amount.text);
      if (value.unscaled <= BigInt.zero) return 'مقدار باید بیشتر از صفر باشد.';
    } catch (_) {
      return 'مقدار واردشده معتبر نیست.';
    }
    return null;
  }

  String? _rateError() {
    if (!_submitted || !_needsPricing || _isCash || _isCoin) return null;
    if (_rate.text.trim().isEmpty) return 'قیمت الزامی است.';
    try {
      if (ZarExactDecimal.parse(_rate.text).unscaled <= BigInt.zero) {
        return 'قیمت باید بیشتر از صفر باشد.';
      }
    } catch (_) {
      return 'قیمت واردشده معتبر نیست.';
    }
    return null;
  }

  String? _finenessError(String value, {String label = 'عیار'}) {
    if (!_submitted) return null;
    if (value.trim().isEmpty) return '$label الزامی است.';
    try {
      normalizeGoldFineness(value);
    } catch (_) {
      return '$label باید بین ۱ تا ۱۰۰۰ باشد.';
    }
    return null;
  }

  ZarDealPricing? _pricing() {
    if (!_needsPricing ||
        _isCash ||
        _amount.text.trim().isEmpty ||
        _rate.text.trim().isEmpty) {
      return null;
    }
    try {
      if (_isGold) {
        return ZarGoldDealPricing.calculate(
          fineness: _fineness.text,
          priceReferenceFineness: _reference.text,
          inputWeight: _amount.text,
          inputWeightUnit: _weightUnit,
          priceUnit: _priceUnit,
          pricePerUnitToman: ZarTomanAmount(
            int.parse(normalizeDecimal(_rate.text)),
          ),
        );
      }
      if (_isSilver) {
        return ZarSilverDealPricing.calculate(
          fineness: _fineness.text,
          priceReferenceFineness: _reference.text.trim().isEmpty
              ? _fineness.text
              : _reference.text,
          inputWeight: _amount.text,
          inputWeightUnit: _weightUnit,
          priceUnit: _priceUnit,
          pricePerUnitToman: ZarTomanAmount(
            int.parse(normalizeDecimal(_rate.text)),
          ),
        );
      }
      return ZarCurrencyDealPricing.calculate(
        amount: _amount.text,
        tomanPerUnit: _rate.text,
      );
    } on FormatException {
      return null;
    }
  }

  bool _validate() {
    if (_operation == null || _asset == null || _person == null) return false;
    if (_isCoin) {
      if (_coinRows.isEmpty) return false;
      for (final row in _coinRows) {
        if (row.type == null || !_positiveInteger(row.quantity.text)) {
          return false;
        }
        if (_needsPricing &&
            (row.price.text.trim().isEmpty ||
                !_positiveInteger(row.price.text))) {
          return false;
        }
        if (row.method == ZarCoinPricingMethod.perGram &&
            row.weight.text.trim().isEmpty) {
          return false;
        }
      }
      return true;
    }
    if (_isJewelry) {
      if (_fineness.text.trim().isEmpty) return false;
      if (_jewelryMetal.text.trim().isEmpty ||
          _jewelryStone.text.trim().isEmpty ||
          _jewelryFineness.text.trim().isEmpty) {
        return false;
      }
      if (_amount.text.trim().isEmpty) _amount.text = '1';
      if (normalizeDecimal(_amount.text) != '1') return false;
      if (_isTrade && _rateError() != null && _agreedConsideration.text.trim().isEmpty) {
        return false;
      }
      if (_isSettlement && _settlementValue && _rate.text.trim().isEmpty) {
        return false;
      }
      return true;
    }
    if (_isManufactured) {
      if (_manufacturedPieceId.text.trim().isEmpty) return false;
      if (_amountError() != null) return false;
      if (_isTrade && _agreedConsideration.text.trim().isEmpty) return false;
      return true;
    }
    if (_amountError() != null ||
        (_isWeightMetal && _finenessError(_fineness.text) != null) ||
        (_asset == 'ارز' && _currencyCode == null) ||
        _rateError() != null) {
      return false;
    }
    return !_needsPricing || _isCash || _pricing() != null;
  }

  bool get _ready => _validate();

  void _selectOperation(String value) {
    setState(() {
      _startedInput = true;
      _operation = value;
      if (!_isSettlement) {
        _settlementValue = false;
        _reminder = '';
      }
      if (!_isSettlement && _asset == 'وجه نقد') {
        _asset = null;
        _currencyCode = null;
      }
    });
    // پرداخت/دریافت نقدی: پیش‌فرض وجه نقد تا کاربر اشتباه طلا/ارز نزند.
    // Keep the asset chooser expanded so switching to ارز/طلا stays one tap
    // (do not go through _selectAsset — that collapses the selection chrome).
    if (_isSettlement &&
        (_asset == null ||
            _asset == 'طلا' ||
            _asset == 'نقره' ||
            _asset == 'ارز' ||
            _asset == 'سکه')) {
      setState(() {
        _asset = 'وجه نقد';
        _currencyCode = 'TOMAN';
        _selectionExpanded = true;
      });
    }
  }

  void _selectAsset(String value) => setState(() {
    _startedInput = true;
    final assetChanged = _asset != value;
    _asset = value;
    _selectionExpanded = false;
    if (assetChanged) {
      _amount.clear();
      _rate.clear();
      _more = false;
      _customPurity = false;
      if (value == 'نقره') {
        _fineness.text = toPersianNumberText(zarDefaultSilverFineness);
        _reference.text = toPersianNumberText(zarDefaultSilverFineness);
        _weightUnit = ZarGoldUnit.gram;
        _priceUnit = ZarGoldUnit.gram;
        _silverFinenessConfirmed = false;
        _silverConfirmedFineness = '';
      } else if (value != 'طلا') {
        _fineness.text = '۷۵۰';
        _reference.text = '۷۵۰';
        _weightUnit = ZarGoldUnit.gram;
        _priceUnit = ZarGoldUnit.gram;
      }
    }
    _currencyCode = value == 'ارز'
        ? (_currencyCode ?? 'USD')
        : value == 'وجه نقد'
        ? 'TOMAN'
        : null;
    if (value == 'سکه' && _coinRows.isEmpty && widget.coinTypes.isNotEmpty) {
      final preferredMatches = _preferredCoinTypeId == null
          ? const <ZarCoinType>[]
          : widget.coinTypes
                .where((item) => item.id == _preferredCoinTypeId)
                .toList(growable: false);
      final preferred = preferredMatches.isEmpty
          ? null
          : preferredMatches.first;
      _coinRows.add(_CoinDraftRow(preferred ?? widget.coinTypes.first));
    }
    if (value == 'وجه نقد') _settlementValue = false;
    if (zarRecordSupportsCashboxAttribution(assetLabel: value)) {
      _selectedCashboxId = zarInitialCashboxSelection(
        widget.cashboxes,
        preferredId: _selectedCashboxId.isNotEmpty
            ? _selectedCashboxId
            : widget.preferredCashboxId,
      );
    }
  });

  void _markStarted() {
    if (!_startedInput) setState(() => _startedInput = true);
  }

  ({
    List<ZarCoinLine> lines,
    ZarCoinDealPricing? dealPricing,
    ZarCoinSettlementValuation? settlementValuation,
  })?
  _coinData() {
    if (!_isCoin || _coinRows.isEmpty) return null;
    try {
      final lines = <ZarCoinLine>[];
      final prices = <ZarCoinLinePricing>[];
      for (final row in _coinRows) {
        final type = row.type;
        if (type == null || !_positiveInteger(row.quantity.text)) return null;
        if (_needsPricing &&
            (row.price.text.trim().isEmpty ||
                !_positiveInteger(row.price.text))) {
          return null;
        }
        final line = ZarCoinLine(
          id: row.id,
          coinTypeId: type.id,
          coinTypeNameSnapshot: type.name,
          quantity: int.parse(normalizeDecimal(row.quantity.text)),
          weightPerPieceGrams: row.weight.text.trim().isEmpty
              ? type.defaultWeightGrams
              : row.weight.text,
          fineness: row.fineness.text.trim().isEmpty
              ? type.defaultFineness
              : row.fineness.text,
        );
        lines.add(line);
        if (_needsPricing) {
          prices.add(
            ZarCoinLinePricing.calculate(
              line: line,
              method: row.method,
              unitPriceToman: ZarTomanAmount(
                int.parse(normalizeDecimal(row.price.text)),
              ),
              priceReferenceFineness: row.reference.text,
            ),
          );
        }
      }
      return (
        lines: lines,
        dealPricing: !_isSettlement ? ZarCoinDealPricing(lines: prices) : null,
        settlementValuation: _isSettlement && _settlementValue
            ? ZarCoinSettlementValuation(lines: prices)
            : null,
      );
    } catch (_) {
      return null;
    }
  }

  void _selectPriceUnit(ZarGoldUnit value) => setState(() {
    _startedInput = true;
    _priceUnit = value;
    if (_isSilver) {
      _reference.text = _fineness.text.trim().isEmpty
          ? toPersianNumberText(zarDefaultSilverFineness)
          : _fineness.text;
    } else {
      _reference.text = value == ZarGoldUnit.gram ? '۷۵۰' : '۷۰۵';
    }
  });

  bool get _hasMeaningfulInput =>
      _operation != null ||
      _asset != null ||
      _person != null ||
      _amount.text.trim().isNotEmpty ||
      _rate.text.trim().isNotEmpty ||
      _note.text.trim().isNotEmpty ||
      _coinRows.any(
        (row) => row.price.text.trim().isNotEmpty || row.quantity.text != '۱',
      ) ||
      (_operation != null && _effectiveReminder.isNotEmpty);

  Future<bool> _confirmDismiss() async {
    if (!_hasMeaningfulInput) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('اطلاعات واردشده حذف شود؟'),
        content: const Text('اطلاعات ثبت‌نشده از بین می‌رود.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('ادامه ویرایش'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف اطلاعات'),
          ),
        ],
      ),
    );
    return discard == true;
  }

  Future<void> _savePreferences() async {
    try {
      await _preferenceStore.save(
        QuickEntryPreferences(
          weightUnit: _weightUnit,
          priceUnit: _priceUnit,
          goldPurity: normalizeGoldFineness(_fineness.text),
          currencyCode: _currencyCode ?? 'USD',
          coinTypeId: _coinRows.isEmpty
              ? _preferredCoinTypeId
              : _coinRows.first.type?.id,
        ),
      );
    } catch (_) {
      // A preference write must never turn a successful transaction into an error.
    }
  }

  Future<void> _save() async {
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (!_ready || _saving) {
      _focusFirstInvalid();
      if (!_ready && mounted) {
        setState(() {
          _error = 'لطفاً مقدار، عیار و قیمت را کامل و درست وارد کنید.';
        });
      }
      return;
    }
    if (_isSilver &&
        (!_silverFinenessConfirmed ||
            normalizeGoldFineness(_silverConfirmedFineness) !=
                normalizeGoldFineness(_fineness.text))) {
      setState(() {
        _error = 'عیار نقره پیش‌پر شده باید پیش از ثبت صریحاً تأیید شود.';
        _silverFinenessConfirmed = false;
      });
      return;
    }
    if (_showTx16ConversionFields && _tx16Cash.text.trim().isNotEmpty) {
      final cash = normalizeDecimal(_tx16Cash.text.trim());
      if (cash.contains('.') &&
          RegExp(r'[1-9]').hasMatch(cash.split('.').last)) {
        setState(() {
          _error = 'جزء نقد تومانی کسری رد شد.';
        });
        return;
      }
    }
    if ((_isSilver || _isJewelry || _isManufactured) &&
        (_operation == 'خرید' || _operation == 'فروش') &&
        _agreedConsideration.text.trim().isNotEmpty) {
      final agreed = normalizeDecimal(_agreedConsideration.text.trim());
      if (agreed.contains('.') &&
          RegExp(r'[1-9]').hasMatch(agreed.split('.').last)) {
        setState(() {
          _error = _isJewelry
              ? 'مبلغ توافق‌شده جواهر باید تومان صحیح باشد.'
              : _isManufactured
              ? 'مبلغ توافقی طلای ساخته‌شده باید تومان صحیح باشد.'
              : 'مبلغ توافق‌شده نقره باید تومان صحیح باشد.';
        });
        return;
      }
    }
    if (_isManufactured && _isTrade) {
      final pieceId = _manufacturedPieceId.text.trim();
      final confirmation =
          widget.manufacturedCommercialConfirmation?.call(pieceId);
      if (widget.manufacturedCommercialConfirmation != null &&
          confirmation == null) {
        setState(() {
          _error =
              'اسنپ‌شات تجاری تأییدشده برای این قطعه موجود نیست؛ ثبت مسدود شد.';
        });
        return;
      }
      _shownManufacturedConfirmation = confirmation;
      if (confirmation != null) {
        final agreed = normalizeDecimal(_agreedConsideration.text.trim())
            .split('.')
            .first;
        if (BigInt.parse(agreed) != confirmation.agreedConsiderationToman) {
          setState(() {
            _error =
                'مبلغ توافقی با اسنپ‌شات تأییدشده هم‌خوان نیست.';
          });
          return;
        }
      }
    }
    if (_isJewelry &&
        _isSettlement &&
        _settlementValue &&
        _rate.text.trim().isNotEmpty) {
      final valued = normalizeDecimal(_rate.text.trim());
      if (valued.contains('.') &&
          RegExp(r'[1-9]').hasMatch(valued.split('.').last)) {
        setState(() {
          _error = 'ارزش اختیاری جواهر باید تومان صحیح باشد.';
        });
        return;
      }
    }
    final pricing = _pricing();
    final coinData = _coinData();
    final cashboxId = zarRecordSupportsCashboxAttribution(assetLabel: _asset)
        ? zarResolveSelectedCashboxId(_selectedCashboxId, widget.cashboxes)
        : null;
    final draft = QuickAddDraft(
      operation: _operation!,
      asset: _asset!,
      personId: _person!.id,
      amount: _amount.text.trim(),
      date: _date,
      time: _time,
      reminder: _isSettlement ? _effectiveReminder : '',
      customReminderAt: _isSettlement ? _customReminderAt : null,
      note: _note.text.trim(),
      currencyCode: _isCurrency ? (_currencyCode ?? 'TOMAN') : null,
      goldFineness: _isJewelry
          ? _fineness.text.trim()
          : _isManufactured
          ? _manufacturedPieceId.text.trim()
          : _isWeightMetal
          ? normalizeGoldFineness(_fineness.text)
          : null,
      manufacturedPieceId: _isManufactured
          ? _manufacturedPieceId.text.trim()
          : null,
      manufacturedPricingSnapshotId:
          _shownManufacturedConfirmation?.pricingSnapshotId,
      manufacturedSnapshotFingerprint:
          _shownManufacturedConfirmation?.contentFingerprint,
      manufacturedIdentityKey: _shownManufacturedConfirmation?.identityKey,
      manufacturedWorkspaceId: _shownManufacturedConfirmation?.workspaceId,
      manufacturedAgreedConsiderationToman: _isManufactured
          ? normalizeDecimal(_agreedConsideration.text.trim()).split('.').first
          : null,
      tx16ObligationId: _tx16ObligationId.text.trim().isEmpty
          ? null
          : _tx16ObligationId.text.trim(),
      tx16AgreedRateToman: _tx16Rate.text.trim().isEmpty
          ? null
          : normalizeDecimal(_tx16Rate.text.trim()),
      tx16AgreedRateAt: _tx16RateAt.text.trim().isEmpty
          ? null
          : _tx16RateAt.text.trim(),
      tx16TomanCashAmount: _tx16Cash.text.trim().isEmpty
          ? null
          : normalizeDecimal(_tx16Cash.text.trim()),
      tx16ConfirmReceipt: _tx16ConfirmReceipt,
      jewelryPieceId: _isJewelry ? _fineness.text.trim() : null,
      jewelryMetalNetGrams: _isJewelry ? _jewelryMetal.text.trim() : null,
      jewelryStoneCarats: _isJewelry ? _jewelryStone.text.trim() : null,
      jewelryMetalFineness: _isJewelry
          ? normalizeGoldFineness(_jewelryFineness.text)
          : null,
      jewelrySerial: _isJewelry ? _jewelrySerial.text.trim() : null,
      jewelryCertificate: _isJewelry ? _jewelryCertificate.text.trim() : null,
      jewelryCustody: _isJewelry && _jewelryCustody,
      goldPriceReferenceFineness: _isWeightMetal && pricing != null
          ? normalizeGoldFineness(
              _isSilver && _reference.text.trim().isEmpty
                  ? _fineness.text
                  : _reference.text,
            )
          : null,
      goldInputUnit: _isWeightMetal ? _weightUnit.name : null,
      goldPriceUnit: _isWeightMetal && pricing != null ? _priceUnit.name : null,
      tomanRate: _isJewelry || _isManufactured
          ? (_agreedConsideration.text.trim().isNotEmpty
                ? normalizeDecimal(_agreedConsideration.text.trim())
                : (_rate.text.trim().isEmpty
                      ? null
                      : normalizeDecimal(_rate.text.trim())))
          : switch (pricing) {
              ZarGoldDealPricing(:final pricePerUnitToman) ||
              ZarSilverDealPricing(
                :final pricePerUnitToman,
              ) => pricePerUnitToman.wholeTomans.toString(),
              ZarCurrencyDealPricing(:final tomanPerUnit) => tomanPerUnit,
              _ => null,
            },
      totalToman: _isJewelry || _isManufactured
          ? (_agreedConsideration.text.trim().isNotEmpty
                ? normalizeDecimal(_agreedConsideration.text.trim())
                : (_rate.text.trim().isEmpty
                      ? null
                      : normalizeDecimal(_rate.text.trim())))
          : _postedGoldConsideration(pricing),
      coinLines: coinData?.lines ?? const [],
      coinDealPricing: coinData?.dealPricing,
      coinSettlementValuation: coinData?.settlementValuation,
      cashboxId: cashboxId,
      fulfillmentMode: _isTrade ? _fulfillmentMode : 'کامل',
      deliveredQuantity: _isTrade
          ? (_fulfillmentMode == 'کامل'
                ? _amount.text.trim()
                : _fulfillmentMode == 'بدون'
                ? ''
                : _deliveredQty.text.trim())
          : null,
      settledToman: _isTrade
          ? (_fulfillmentMode == 'کامل'
                ? _postedGoldConsideration(pricing)
                : _fulfillmentMode == 'بدون'
                ? '0'
                : _settledToman.text.trim())
          : (_isJewelry &&
                    _isSettlement &&
                    _settlementValue &&
                    _rate.text.trim().isNotEmpty
                ? normalizeDecimal(_rate.text.trim())
                : null),
      operationIdentity: _stableOperationId ??= zarNewId('n'),
      meltedLotId: _isGold && _operation == 'فروش'
          ? _meltedLotId.text.trim()
          : null,
      silverFinenessConfirmed: _isSilver && _silverFinenessConfirmed,
      silverConfirmedFineness: _isSilver && _silverFinenessConfirmed
          ? normalizeGoldFineness(_silverConfirmedFineness)
          : null,
    );
    late final String confirmationText;
    try {
      confirmationText =
          _isCoin ? _coinConfirmation(coinData!) : _confirmation(pricing);
    } on FormatException catch (e) {
      setState(() => _error = e.message);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_submitLabel),
        content: Text(confirmationText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('بازبینی'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأیید و ثبت'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(draft);
      await _savePreferences();
      if (mounted) {
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(SnackBar(content: Text('$_submitLabel ثبت شد.')));
        Navigator.pop(context, draft);
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() {
          _error = zarUserFacingFormatException(error);
          _needsReload = false;
        });
      }
    } catch (error) {
      if (mounted) {
        final conflict = error is ZarCloudWriteConflictException ? error : null;
        setState(() {
          _error = conflict?.message ?? zarUserFacingSaveError(error);
          _needsReload =
              conflict?.needsReload == true && widget.onReload != null;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reloadFromServer() async {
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
        _error = 'اطلاعات از سرور تازه شد. دوباره ثبت کنید.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _reloading = false;
        _error = 'تازه‌سازی ناموفق بود. اتصال را بررسی کنید.';
      });
    }
  }

  void _focusFirstInvalid() {
    if (_person == null) return;
    if (!_isCoin && _amountError() != null) {
      _amountFocus.requestFocus();
      return;
    }
    if (!_isCoin && _rateError() != null) _rateFocus.requestFocus();
  }

  String? _postedGoldConsideration(ZarDealPricing? pricing) {
    if (((_isGold || _isSilver || _asset == 'ارز') || _isJewelry) &&
        (_operation == 'خرید' || _operation == 'فروش')) {
      final agreed = _agreedConsideration.text.trim();
      if (agreed.isNotEmpty) {
        final normalized = normalizeDecimal(agreed);
        // Silver and jewelry agreed consideration stay exact; fractional Toman
        // is not silently truncated. The production shell fail-closes instead.
        if (_isSilver) return normalized;
        if (_isJewelry) return normalized;
        return normalized.split('.').first;
      }
    }
    return pricing?.totalToman.wholeTomans.toString();
  }

  String get _submitLabel =>
      'ثبت ${_operation == 'تحویل' ? 'پرداخت' : _operation ?? ''} ${_asset ?? ''}'
          .trim();
  String _toman(int value) => toPersianNumberText(value.toString());
  String _confirmation(ZarDealPricing? pricing) {
    if (_showTx16ConversionFields && _tx16ConfirmReceipt) {
      final qty = normalizeDecimal(_amount.text.trim());
      final rate = _tx16Rate.text.trim().isEmpty
          ? ''
          : normalizeDecimal(_tx16Rate.text.trim());
      var equivalent = '';
      var remaining = '';
      try {
        if (rate.isNotEmpty) {
          equivalent = ZarTx16Conversion.exactEquivalentToman(
            quantity: qty,
            agreedRateToman: rate,
          ).toString();
        }
      } on FormatException {
        equivalent = '';
      }
      final selectedRemaining = _person == null
          ? null
          : widget.tx16ObligationRemainingFor?.call(
              _person!.id,
              _tx16ObligationId.text.trim(),
            );
      if (selectedRemaining != null &&
          selectedRemaining.trim().isNotEmpty &&
          equivalent.isNotEmpty) {
        var cashPart = BigInt.zero;
        if (_tx16Cash.text.trim().isNotEmpty) {
          cashPart = ZarTx16Conversion.optionalTomanCash(
            normalizeDecimal(_tx16Cash.text.trim()),
          );
        }
        final after =
            BigInt.parse(selectedRemaining) - BigInt.parse(equivalent) - cashPart;
        remaining = after < BigInt.zero
            ? 'ناموجود'
            : toPersianNumberText(after.toString());
      }
      return '${_person!.name}\nطلب تومانی: ${_tx16ObligationId.text.trim()}\n'
          'مانده طلب انتخاب‌شده: ${selectedRemaining == null || selectedRemaining.trim().isEmpty ? 'ناموجود' : toPersianNumberText(selectedRemaining)}'
          '\nارز: ${zarCurrencyCodeLabel(_currencyCode)}\n'
          'مقدار: ${toPersianDigits(qty)}\n'
          'نرخ توافقی: ${toPersianDigits(rate)}\n'
          'زمان توافق: ${_tx16RateAt.text.trim()}\n'
          'معادل توافقی: ${equivalent.isEmpty ? 'ناموجود' : toPersianNumberText(equivalent)} تومان'
          '${_tx16Cash.text.trim().isEmpty ? '' : '\nنقد تومانی: ${toPersianNumberText(normalizeDecimal(_tx16Cash.text.trim()))}'}'
          '${remaining.isEmpty ? '' : '\nمانده طلب پس از دریافت: $remaining'}'
          '\nتأیید دریافت واقعی ارز';
    }
    final unit = _isWeightMetal
        ? (_weightUnit == ZarGoldUnit.gram ? 'گرم' : 'مثقال')
        : zarCurrencyCodeLabel(_currencyCode);
    if (_isJewelry) {
      final pieceId = _fineness.text.trim();
      final identity =
          '${_person!.name}\nجواهر $pieceId\nتعداد: ۱ قطعه\nفلز ${_jewelryMetal.text.trim()} گرم\nسنگ ${_jewelryStone.text.trim()} قیراط';
      if (_isTrade) {
        final posted = (_postedGoldConsideration(pricing) ?? '').trim();
        if (posted.isEmpty) {
          throw const FormatException(
            'مبلغ توافق‌شده جواهر باید تومان صحیح باشد.',
          );
        }
        return '$identity\nمبلغ توافق‌شده: ${toPersianNumberText(posted)} تومان';
      }
      if (_isSettlement && _settlementValue && pricing != null) {
        return '$identity\nارزش اختیاری: ${toPersianNumberText(pricing.totalToman.wholeTomans.toString())} تومان';
      }
      return identity;
    }
    if (_isManufactured) {
      final pieceId = _manufacturedPieceId.text.trim();
      final confirmation =
          _shownManufacturedConfirmation ??
          widget.manufacturedCommercialConfirmation?.call(pieceId);
      final preview = confirmation?.persianConfirmationLines() ??
          widget.manufacturedCommercialPreview?.call(pieceId) ??
          const <String>[];
      final agreed = (_agreedConsideration.text.trim().isNotEmpty
              ? _agreedConsideration.text
              : _rate.text)
          .trim();
      if (confirmation != null &&
          agreed.isNotEmpty &&
          BigInt.parse(normalizeDecimal(agreed).split('.').first) !=
              confirmation.agreedConsiderationToman) {
        throw const FormatException(
          'مبلغ توافقی با اسنپ‌شات تأییدشده هم‌خوان نیست.',
        );
      }
      return [
        _person!.name,
        'طلای ساخته‌شده $pieceId',
        if (confirmation != null) 'اسنپ‌شات: ${confirmation.pricingSnapshotId}',
        ...preview,
        if (agreed.isNotEmpty)
          'مبلغ توافقی نهایی: ${toPersianNumberText(normalizeDecimal(agreed).split('.').first)} تومان',
      ].join('\n');
    }
    if (_isSilver) {
      final fineness = normalizeGoldFineness(_fineness.text);
      final identity =
          '${_person!.name}\n${toPersianDigits(normalizeDecimal(_amount.text))} $unit'
          '\nعیار: ${toPersianNumberText(fineness)}';
      if (_isTrade) {
        final posted = (_postedGoldConsideration(pricing) ?? '').trim();
        if (posted.isEmpty) {
          throw const FormatException(
            'مبلغ توافق‌شده نقره باید تومان صحیح باشد.',
          );
        }
        final postedWhole = int.parse(
          normalizeDecimal(posted).split('.').first,
        );
        return '$identity\nمبلغ توافق‌شده: ${_toman(postedWhole)} تومان';
      }
      if (_isSettlement && _settlementValue && pricing != null) {
        return '$identity\nارزش اختیاری: ${_toman(pricing.totalToman.wholeTomans)} تومان';
      }
      return identity;
    }
    return '${_person!.name}\n${toPersianDigits(normalizeDecimal(_amount.text))} $unit'
        '${pricing == null ? '' : '\nمبلغ کل: ${_toman(pricing.totalToman.wholeTomans)} تومان'}';
  }

  String _coinConfirmation(
    ({
      List<ZarCoinLine> lines,
      ZarCoinDealPricing? dealPricing,
      ZarCoinSettlementValuation? settlementValuation,
    })
    data,
  ) {
    final lines = data.lines
        .map(
          (line) =>
              '${toPersianDigits(line.quantity.toString())} × ${line.coinTypeNameSnapshot}',
        )
        .join('\n');
    final total =
        data.dealPricing?.totalToman ?? data.settlementValuation?.totalToman;
    return '${_person!.name}\n$lines${total == null ? '' : '\nجمع کل: ${_toman(total.wholeTomans)} تومان'}';
  }

  String? _summary() {
    final pricing = _pricing();
    if (pricing == null) return null;
    if (pricing is ZarCurrencyDealPricing) {
      return 'مبلغ کل: ${_toman(pricing.totalToman.wholeTomans)} تومان';
    }
    if (pricing is ZarSilverDealPricing) {
      final unit = pricing.inputWeightUnit == ZarGoldUnit.gram
          ? 'گرم'
          : 'مثقال';
      final priceUnit = pricing.priceUnit == ZarGoldUnit.gram ? 'گرم' : 'مثقال';
      return '${toPersianDigits(pricing.inputWeight)} $unit '
          '(${toPersianDigits(pricing.normalizedWeightGrams)} گرم)\n'
          'مقدار تعدیل‌شده: ${toPersianDigits(pricing.equivalentQuantityInPriceUnit)} $priceUnit\n'
          'مبلغ کل: ${_toman(pricing.totalToman.wholeTomans)} تومان';
    }
    if (pricing is! ZarGoldDealPricing) return null;
    final gold = pricing;
    final other = gold.inputWeightUnit == ZarGoldUnit.gram
        ? gold.equivalentWeightMesghal
        : gold.normalizedWeightGrams;
    return '${toPersianDigits(gold.inputWeight)} ${gold.inputWeightUnit == ZarGoldUnit.gram ? 'گرم' : 'مثقال'} = '
        '${toPersianDigits(other)} ${gold.inputWeightUnit == ZarGoldUnit.gram ? 'مثقال' : 'گرم'}\n'
        'مقدار تعدیل‌شده: ${toPersianDigits(gold.equivalentQuantityInPriceUnit)} ${gold.priceUnit == ZarGoldUnit.gram ? 'گرم' : 'مثقال'}\n'
        'مبلغ کل: ${_toman(gold.totalToman.wholeTomans)} تومان';
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // Cap sheet height only; pad for the keyboard separately. Subtracting
    // keyboard from maxHeight *and* padding the same inset collapses the
    // scroll body to a white strip (especially on short phones + silver form).
    final maxHeight = MediaQuery.sizeOf(context).height * .92;
    // WillPopScope also intercepts barrier/drag dismissal so a dirty draft is never lost.
    // ignore: deprecated_member_use
    return WillPopScope(
      onWillPop: _confirmDismiss,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: keyboard),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: maxHeight.clamp(120, double.infinity),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _sheetHeader(),
                  Flexible(
                    fit: FlexFit.loose,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _formContent(),
                    ),
                  ),
                  _stickySubmit(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sheetHeader() => Column(
    children: [
      Center(
        child: Container(
          width: 46,
          height: 4,
          decoration: BoxDecoration(
            color: Theme.of(context).dividerColor,
            borderRadius: BorderRadius.circular(100),
          ),
        ),
      ),
      Row(
        children: [
          Expanded(
            child: Text(
              'ثبت سریع',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: 'بستن',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            onPressed: _saving
                ? null
                : () async {
                    if (await _confirmDismiss() && mounted) {
                      Navigator.pop(context);
                    }
                  },
            icon: const Icon(CupertinoIcons.xmark),
          ),
        ],
      ),
    ],
  );

  Widget _formContent() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 4),
      _selectionBlock(),
      if (_asset != null) ...[
        const SizedBox(height: 10),
        _transactionFields(),
        if (_showTx16ConversionFields) _tx16ConversionFields(),
        if (_isSettlement && !_isCash)
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('محاسبه ارزش مالی'),
            subtitle: const Text('اختیاری؛ فقط برای محاسبه همین ثبت'),
            value: _settlementValue,
            onChanged: (v) => setState(() {
              _startedInput = true;
              _settlementValue = v;
            }),
          ),
        if (_needsPricing && !_isCash && !_isCoin) ...[
          const SizedBox(height: 8),
          _pricingFields(),
        ],
        const SizedBox(height: 8),
        _metadataSection(),
        if (_error != null) ...[
          const SizedBox(height: 8),
          _fieldError(_error!),
          if (_needsReload) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: (_saving || _reloading) ? null : _reloadFromServer,
                child: Text(
                  _reloading ? 'در حال تازه‌سازی…' : 'تازه‌سازی از سرور',
                ),
              ),
            ),
          ],
        ],
      ],
    ],
  );

  Widget _selectionBlock() {
    if (_operation != null && _asset != null && !_selectionExpanded) {
      return Row(
        children: [
          Expanded(
            child: Text(
              '$_operationDisplay · $_asset',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _selectionExpanded = true),
            child: const Text('تغییر'),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('نوع عملیات'),
        _operationTiles(
          ['خرید', 'فروش', 'دریافت', 'تحویل'],
          _operation,
          _selectOperation,
        ),
        if (_operation != null) ...[
          const SizedBox(height: 10),
          _label('نوع دارایی'),
          _choices(_filteredAssetChoices(), _asset, _selectAsset),
        ],
      ],
    );
  }

  List<String> _filteredAssetChoices() {
    final base = _isSettlement
        ? ['وجه نقد', 'طلا', 'نقره', 'جواهر', 'سکه', 'ارز']
        : ['طلا', 'نقره', 'جواهر', 'سکه', 'ارز'];
    final enabled = widget.enabledTradingAssetLabels;
    if (enabled == null || enabled.isEmpty) return base;
    final filtered = base
        .where((a) => a == 'وجه نقد' || enabled.contains(a))
        .toList();
    return filtered.isEmpty ? base : filtered;
  }

  /// Latest priced gold deal rate per gram for the active fineness, exact only
  /// when that deal was priced per gram.
  String? _lastGoldRate() {
    for (final deal in widget.deals) {
      final pricing = deal.pricing;
      if (pricing is! ZarGoldDealPricing) continue;
      if (deal.status == ZarDealStatus.cancelled) continue;
      if (pricing.priceUnit != ZarGoldUnit.gram) continue;
      if (_isGold &&
          _fineness.text.trim().isNotEmpty &&
          pricing.fineness != _fineness.text.trim() &&
          pricing.fineness != normalizeDecimal(_fineness.text.trim())) {
        continue;
      }
      final perGram = pricing.pricePerUnitToman.wholeTomans;
      return toPersianNumberText(perGram.toString());
    }
    return null;
  }

  /// Latest priced gold deal rate per gram for the active fineness, exact only
  (String, Color)? _personBalanceTag(BuildContext context) {
    final balance = widget.balanceFor?.call(_person?.id ?? '');
    if (balance == null) return null;
    final semantic = context.zarSemantic;
    final net = balance.receivableToman - balance.payableToman;
    final hasRecv =
        balance.receivableToman > BigInt.zero ||
        balance.receivableAssetBuckets.any((b) => !_bucketIsZero(b));
    final hasPay =
        balance.payableToman > BigInt.zero ||
        balance.payableAssetBuckets.any((b) => !_bucketIsZero(b));
    if (!hasRecv && !hasPay) return null;
    // Market colloquial: receivable net → بدهکار؛ payable net → طلبکار.
    if (net > BigInt.zero) {
      return (
        'بدهکار ${toPersianNumberText(net.toString())} تومان',
        semantic.positive,
      );
    }
    if (net < BigInt.zero) {
      return (
        'طلبکار ${toPersianNumberText((-net).toString())} تومان',
        semantic.negative,
      );
    }
    if (hasRecv && !hasPay) {
      return ('بدهکار (غیرنقدی)', semantic.positive);
    }
    if (hasPay && !hasRecv) {
      return ('طلبکار (غیرنقدی)', semantic.negative);
    }
    return ('مانده ارزی/طلایی دارد', _mutedColor(context));
  }

  bool _bucketIsZero(ZarCustomerBalanceAssetBucket bucket) {
    final amount = bucket.amount.trim();
    return amount.isEmpty || amount == '0' || amount == '0.0';
  }

  Color _mutedColor(BuildContext context) =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  Widget _tx16ConversionFields() => _card([
    const Text('دریافت ارز بابت طلب تومانی'),
    TextField(
      key: const ValueKey('tx16-obligation-id'),
      controller: _tx16ObligationId,
      decoration: const InputDecoration(labelText: 'شناسه طلب تومانی'),
    ),
    TextField(
      key: const ValueKey('tx16-agreed-rate'),
      controller: _tx16Rate,
      decoration: const InputDecoration(labelText: 'نرخ توافقی تومان'),
    ),
    TextField(
      key: const ValueKey('tx16-agreed-rate-at'),
      controller: _tx16RateAt,
      decoration: const InputDecoration(
        labelText: 'زمان توافق نرخ (ISO UTC)',
      ),
    ),
    TextField(
      key: const ValueKey('tx16-toman-cash'),
      controller: _tx16Cash,
      decoration: const InputDecoration(
        labelText: 'جزء نقد تومانی اختیاری',
      ),
    ),
    CheckboxListTile(
      key: const ValueKey('tx16-confirm-receipt'),
      contentPadding: EdgeInsets.zero,
      value: _tx16ConfirmReceipt,
      onChanged: (v) => setState(() => _tx16ConfirmReceipt = v ?? false),
      title: const Text('تأیید دریافت واقعی ارز'),
      subtitle: const Text('توافق به‌تنهایی دریافت مالی نیست.'),
    ),
  ]);

  Widget _transactionFields() => _card([
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: _person == null
          ? CircleAvatar(
              radius: 18,
              backgroundColor: Theme.of(
                context,
              ).colorScheme.surfaceContainerHigh,
              child: const Icon(CupertinoIcons.person, size: 18),
            )
          : CircleAvatar(
              radius: 18,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Text(
                _person!.name.trim().isEmpty ? '-' : _person!.name.trim()[0],
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
      title: const Text('طرف حساب'),
      subtitle: Text(_person?.name ?? 'انتخاب طرف حساب'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_person != null && _personBalanceTag(context) != null)
            Container(
              height: 22,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _personBalanceTag(context)!.$2.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _personBalanceTag(context)!.$1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _personBalanceTag(context)!.$2,
                ),
              ),
            ),
          const SizedBox(width: 6),
          const Icon(CupertinoIcons.chevron_down),
        ],
      ),
      onTap: () async {
        final selected = await showPersonPickerBottomSheet(
          context,
          widget.people,
          recentPeople: widget.recentPeople,
        );
        if (mounted && selected != null) {
          setState(() {
            _startedInput = true;
            _person = selected;
          });
        }
      },
    ),
    if (_submitted && _person == null)
      _fieldError('انتخاب طرف حساب الزامی است.'),
    if (_asset == 'ارز')
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('نوع ارز'),
        subtitle: Text(_selectedCurrency?.displayLabel ?? 'انتخاب نوع ارز'),
        trailing: const Icon(CupertinoIcons.chevron_down),
        onTap: () async {
          final selected = await showCurrencyPickerBottomSheet(
            context,
            _currencyCode,
            options: _activeCurrencyOptions,
          );
          if (mounted && selected != null) {
            setState(() {
              _startedInput = true;
              _currencyCode = selected.code;
            });
          }
        },
      ),
    if (zarRecordSupportsCashboxAttribution(assetLabel: _asset)) ...[
      const SizedBox(height: 10),
      ZarCashboxPickerField(
        cashboxes: widget.cashboxes,
        selectedId: zarResolveSelectedCashboxId(
          _selectedCashboxId,
          widget.cashboxes,
        ),
        enabled: !_saving,
        onSelected: (id) => setState(() {
          _startedInput = true;
          _selectedCashboxId = id;
        }),
      ),
    ],
    if (_isTrade && !_isCoin) ...[
      const SizedBox(height: 10),
      Text('وضعیت معامله', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        children: [
          for (final mode in const ['کامل', 'جزئی', 'بدون'])
            ChoiceChip(
              label: Text(mode == 'بدون' ? 'بدون تحویل/تسویه' : mode),
              selected: _fulfillmentMode == mode,
              onSelected: _saving
                  ? null
                  : (_) => setState(() {
                      _startedInput = true;
                      _fulfillmentMode = mode;
                    }),
            ),
        ],
      ),
      if (_fulfillmentMode == 'جزئی') ...[
        const SizedBox(height: 8),
        TextField(
          controller: _deliveredQty,
          decoration: const InputDecoration(labelText: 'مقدار تحویل‌شده'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            PersianNumericInputFormatter(decimal: true, group: true),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _settledToman,
          decoration: const InputDecoration(
            labelText: 'مبلغ پرداخت/دریافت (تومان)',
          ),
          keyboardType: TextInputType.number,
          inputFormatters: [
            PersianNumericInputFormatter(decimal: false, group: true),
          ],
        ),
      ],
    ],
    if (_isCoin)
      _coinEditor()
    else if (_isWeightMetal)
      _goldInputRow()
    else
      _amountField(),
    if (_isWeightMetal) _metalPurityPicker(),
    if (_isManufactured) ...[
      const SizedBox(height: 10),
      TextField(
        key: const ValueKey('quick-add-manufactured-piece-id'),
        controller: _manufacturedPieceId,
        decoration: const InputDecoration(labelText: 'شناسه قطعه طلای ساخته‌شده'),
        onChanged: (_) {
          _markStarted();
          setState(() {});
        },
      ),
    ],
    if (_isJewelry) ...[
      const SizedBox(height: 10),
      TextField(
        key: const ValueKey('quick-add-jewelry-piece-id'),
        controller: _fineness,
        decoration: const InputDecoration(labelText: 'شناسه قطعه جواهر'),
        onChanged: (_) {
          _markStarted();
          setState(() {});
        },
      ),
      TextField(
        key: const ValueKey('quick-add-jewelry-metal'),
        controller: _jewelryMetal,
        decoration: const InputDecoration(labelText: 'وزن خالص فلز (گرم)'),
        onChanged: (_) {
          _markStarted();
          setState(() {});
        },
      ),
      TextField(
        key: const ValueKey('quick-add-jewelry-stone'),
        controller: _jewelryStone,
        decoration: const InputDecoration(labelText: 'سنگ (قیراط)'),
        onChanged: (_) {
          _markStarted();
          setState(() {});
        },
      ),
      TextField(
        key: const ValueKey('quick-add-jewelry-fineness'),
        controller: _jewelryFineness,
        decoration: const InputDecoration(labelText: 'عیار فلز'),
        onChanged: (_) {
          _markStarted();
          setState(() {});
        },
      ),
      TextField(
        key: const ValueKey('quick-add-jewelry-serial'),
        controller: _jewelrySerial,
        decoration: const InputDecoration(labelText: 'سریال (اختیاری)'),
        onChanged: (_) {
          _markStarted();
          setState(() {});
        },
      ),
      TextField(
        key: const ValueKey('quick-add-jewelry-certificate'),
        controller: _jewelryCertificate,
        decoration: const InputDecoration(labelText: 'شماره گواهی (اختیاری)'),
        onChanged: (_) {
          _markStarted();
          setState(() {});
        },
      ),
      if (_isSettlement)
        SwitchListTile(
          key: const ValueKey('quick-add-jewelry-custody'),
          contentPadding: EdgeInsets.zero,
          title: const Text('قطعه امانی'),
          value: _jewelryCustody,
          onChanged: (v) => setState(() => _jewelryCustody = v),
        ),
    ],
    if (_isGold && _operation == 'فروش') ...[
      const SizedBox(height: 10),
      TextField(
        key: const ValueKey('quick-add-melted-lot-id'),
        controller: _meltedLotId,
        enabled: !_saving,
        decoration: const InputDecoration(
          labelText: 'شناسه محموله فروش',
          hintText: 'انتخاب صریح محموله الزامی است',
        ),
        onChanged: (_) {
          _markStarted();
          setState(() {});
        },
      ),
    ],
  ]);

  Widget _amountField() => TextField(
    controller: _amount,
    focusNode: _amountFocus,
    inputFormatters: [
      PersianNumericInputFormatter(decimal: !_isCash, group: true),
    ],
    keyboardType: TextInputType.numberWithOptions(decimal: !_isCash),
    textInputAction: _needsPricing
        ? TextInputAction.next
        : TextInputAction.done,
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.right,
    decoration: InputDecoration(
      labelText: _isCash ? 'مبلغ (تومان)' : 'مقدار',
      errorText: _amountError(),
    ),
    onChanged: (_) {
      _markStarted();
      setState(() {});
    },
    onSubmitted: (_) {
      if (_needsPricing) _rateFocus.requestFocus();
    },
  );

  Widget _goldInputRow() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: TextField(
          controller: _amount,
          focusNode: _amountFocus,
          inputFormatters: const [PersianNumericInputFormatter(group: false)],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.right,
          decoration: InputDecoration(
            labelText: 'وزن',
            errorText: _amountError(),
          ),
          onChanged: (_) {
            _markStarted();
            setState(() {});
          },
          onSubmitted: (_) => _rateFocus.requestFocus(),
        ),
      ),
      const SizedBox(width: 8),
      _unitDropdown(
        _weightUnit,
        (v) => setState(() {
          _startedInput = true;
          _weightUnit = v;
        }),
        price: false,
      ),
    ],
  );

  Widget _unitDropdown(
    ZarGoldUnit selected,
    ValueChanged<ZarGoldUnit> changed, {
    required bool price,
  }) => SizedBox(
    width: 112,
    child: DropdownButtonFormField<ZarGoldUnit>(
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(labelText: price ? 'واحد قیمت' : 'واحد وزن'),
      items: [ZarGoldUnit.gram, ZarGoldUnit.mesghal]
          .map(
            (unit) => DropdownMenuItem(
              value: unit,
              child: Text(
                price
                    ? (unit == ZarGoldUnit.gram ? 'تومان/گرم' : 'تومان/مثقال')
                    : (unit == ZarGoldUnit.gram ? 'گرم' : 'مثقال'),
              ),
            ),
          )
          .toList(),
      onChanged: (value) {
        if (value != null) changed(value);
      },
    ),
  );

  Widget _metalPurityPicker() => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('عیار واقعی'),
        _choices(
          _isSilver
              ? const ['925', '999']
              : const ['705', '740', '750', '875', '916', '999.9'],
          _customPurity ? null : _fineness.text,
          (value) => setState(() {
            _startedInput = true;
            _customPurity = false;
            _fineness.text = toPersianNumberText(value);
            if (_isSilver) {
              _reference.text = toPersianNumberText(value);
              _silverFinenessConfirmed = false;
              _silverConfirmedFineness = '';
            }
          }),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => setState(() {
            _startedInput = true;
            _customPurity = true;
            if (_isSilver) {
              _silverFinenessConfirmed = false;
              _silverConfirmedFineness = '';
            }
          }),
          child: Text(_customPurity ? 'عیار سفارشی' : 'عیار دیگر'),
        ),
        if (_isSilver)
          CheckboxListTile(
            key: const ValueKey('silver-fineness-confirm'),
            value: _silverFinenessConfirmed,
            onChanged: (v) => setState(() {
              _startedInput = true;
              _silverFinenessConfirmed = v ?? false;
              _silverConfirmedFineness = _silverFinenessConfirmed
                  ? normalizeGoldFineness(_fineness.text)
                  : '';
            }),
            title: const Text('عیار نقره را تأیید می‌کنم'),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
        if (_customPurity)
          TextField(
            controller: _fineness,
            inputFormatters: const [PersianNumericInputFormatter(group: false)],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              labelText: 'عیار واقعی',
              errorText: _finenessError(_fineness.text),
            ),
            onChanged: (_) {
              _markStarted();
              if (_isSilver) {
                _silverFinenessConfirmed = false;
                _silverConfirmedFineness = '';
              }
              setState(() {});
            },
          ),
      ],
    ),
  );

  Widget _pricingFields() => _card([
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _rate,
            focusNode: _rateFocus,
            inputFormatters: [
              PersianNumericInputFormatter(
                decimal: !_isWeightMetal,
                group: true,
              ),
            ],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              labelText: _isWeightMetal
                  ? 'قیمت هر ${_priceUnit == ZarGoldUnit.gram ? 'گرم' : 'مثقال'} (تومان)'
                  : 'نرخ هر واحد ارز (تومان)',
              errorText: _rateError(),
            ),
            onChanged: (_) {
              _markStarted();
              setState(() {});
            },
          ),
        ),
        if (_isWeightMetal) ...[
          const SizedBox(width: 8),
          _unitDropdown(_priceUnit, _selectPriceUnit, price: true),
        ],
      ],
    ),
    if (_isWeightMetal) ...[
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (_lastGoldRate() case final lastRate?)
            ActionChip(
              key: const ValueKey('quick-add-last-rate'),
              label: Text('نرخ آخرین معامله: ${toPersianNumberText(lastRate)}'),
              onPressed: () => setState(() {
                _startedInput = true;
                _rate.text = toPersianNumberText(lastRate);
              }),
            ),
          FilterChip(
            label: const Text('اجرت ۰٪'),
            selected: true,
            showCheckmark: false,
            onSelected: null,
          ),
        ],
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          onPressed: () => setState(() => _more = !_more),
          child: Text(_more ? 'بستن گزینه‌های بیشتر' : 'گزینه‌های بیشتر'),
        ),
      ),
      if (_more)
        TextField(
          controller: _reference,
          inputFormatters: const [PersianNumericInputFormatter(group: false)],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.right,
          decoration: InputDecoration(
            labelText: 'عیار مرجع قیمت',
            errorText: _finenessError(_reference.text, label: 'عیار مرجع'),
          ),
          onChanged: (_) {
            _markStarted();
            setState(() {});
          },
        ),
    ],
    if (_summary() case final summary?) ...[
      const SizedBox(height: 10),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          summary,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            height: 1.65,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
        ),
      ),
    ],
    if (((_isGold || _isSilver || _asset == 'ارز') ||
            _isJewelry ||
            _isManufactured) &&
        (_operation == 'خرید' || _operation == 'فروش')) ...[
      const SizedBox(height: 10),
      TextField(
        key: const ValueKey('quick-add-agreed-consideration'),
        controller: _agreedConsideration,
        enabled: !_saving,
        decoration: const InputDecoration(
          labelText: 'مبلغ توافقی (تومان)',
          hintText: 'خالی = پیش‌نمایش مظنه؛ تفاوت نیازمند توضیح است',
        ),
        keyboardType: TextInputType.number,
        inputFormatters: [
          PersianNumericInputFormatter(
            decimal: _isSilver,
            group: true,
          ),
        ],
        onChanged: (_) {
          _markStarted();
          setState(() {});
        },
      ),
    ],
  ]);

  Widget _metadataSection() => _metadataExpanded
      ? _card([
          _metadataDateRow(),
          _metadataTimeRow(),
          if (_isSettlement) _metadataReminderRow(),
          if (_notesExpanded)
            _noteField()
          else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => setState(() => _notesExpanded = true),
                icon: const Icon(CupertinoIcons.add, size: 16),
                label: const Text('افزودن توضیحات'),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => setState(() => _metadataExpanded = false),
              child: const Text('بستن جزئیات'),
            ),
          ),
        ])
      : _card([
          Row(
            children: [
              Expanded(
                child: Text(
                  '$_metadataDateLabel · $_timeLabel · ${_effectiveReminder.isEmpty ? 'بدون یادآوری' : _effectiveReminder}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _metadataExpanded = true),
                child: const Text('ویرایش'),
              ),
            ],
          ),
          if (!_notesExpanded && _note.text.trim().isEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => setState(() {
                  _metadataExpanded = true;
                  _notesExpanded = true;
                }),
                icon: const Icon(CupertinoIcons.add, size: 16),
                label: const Text('افزودن توضیحات'),
              ),
            ),
        ]);

  String get _timeLabel {
    final time = _time;
    if (time == null) return '—';
    return '${toPersianDigits(time.hour.toString().padLeft(2, '0'))}:${toPersianDigits(time.minute.toString().padLeft(2, '0'))}';
  }

  String get _metadataDateLabel =>
      isSameJalali(_date, Jalali.now()) ? 'امروز' : formatJalaliDate(_date);
  Widget _metadataDateRow() => ListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: const Text('تاریخ ثبت'),
    subtitle: Text(formatJalaliDate(_date)),
    trailing: const Icon(CupertinoIcons.calendar, size: 20),
    onTap: () async {
      final value = await pickJalaliDate(context, _date);
      if (mounted && value != null) setState(() => _date = value);
    },
  );
  Widget _metadataTimeRow() => ListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: const Text('ساعت ثبت'),
    subtitle: Text(_timeLabel),
    trailing: const Icon(CupertinoIcons.time, size: 20),
    onTap: () async {
      final value = await pickCupertinoTime(context, _time);
      if (mounted && value != null) {
        setState(() {
          _startedInput = true;
          _time = value;
          if (_reminder.isEmpty) _reminder = widget.initialReminder;
        });
      }
    },
  );
  Widget _metadataReminderRow() => ListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: const Text('یادآوری'),
    subtitle: Text(
      _effectiveReminder.isEmpty ? 'بدون یادآوری' : _effectiveReminder,
    ),
    trailing: const Icon(CupertinoIcons.bell, size: 20),
    onTap: _time == null
        ? () => ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(
              content: Text('برای یادآوری دقیقه‌ای ابتدا ساعت را انتخاب کنید.'),
            ),
          )
        : () async {
            final value = await showReminderTextPickerBottomSheet(
              context,
              _reminder,
            );
            if (mounted && value != null) {
              if (value == 'سفارشی') {
                final date = await pickJalaliDate(context, _date);
                if (!mounted || date == null) return;
                final time = await pickCupertinoTime(context, null);
                if (!mounted || time == null) return;
                final gregorian = date.toGregorian();
                setState(() {
                  _startedInput = true;
                  _reminder = value;
                  _customReminderAt = DateTime(
                    gregorian.year,
                    gregorian.month,
                    gregorian.day,
                    time.hour,
                    time.minute,
                  ).toUtc();
                });
              } else {
                setState(() {
                  _startedInput = true;
                  _reminder = value;
                  _customReminderAt = null;
                });
              }
            }
          },
  );
  Widget _noteField() => TextField(
    controller: _note,
    maxLines: 2,
    decoration: const InputDecoration(labelText: 'توضیحات (اختیاری)'),
    onChanged: (_) => _markStarted(),
  );

  Widget _stickySubmit() => Container(
    width: double.infinity,
    padding: const EdgeInsets.only(top: 8, bottom: 8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
    ),
    child: SizedBox(
      height: 48,
      child: FilledButton(
        onPressed: _saving ? null : _save,
        child: _saving
            ? const CupertinoActivityIndicator()
            : Text(_submitLabel),
      ),
    ),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
  Widget _operationTiles(
    List<String> values,
    String? selected,
    ValueChanged<String> changed,
  ) {
    final theme = Theme.of(context);
    final icons = {
      'خرید': Icons.shopping_bag_outlined,
      'فروش': Icons.sell_outlined,
      'دریافت': Icons.south_west,
      'تحویل': Icons.north_east,
    };
    return Row(
      children: [
        for (final (index, v) in values.indexed) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _saving ? null : () => changed(v),
              child: Container(
                height: 64,
                decoration: BoxDecoration(
                  color:
                      toPersianNumberText(selected ?? '') ==
                          toPersianNumberText(v)
                      ? theme.colorScheme.primary
                      : theme.colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icons[v] ?? Icons.circle,
                      size: 20,
                      color:
                          toPersianNumberText(selected ?? '') ==
                              toPersianNumberText(v)
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      toPersianDigits(v == 'تحویل' ? 'پرداخت' : v),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color:
                            toPersianNumberText(selected ?? '') ==
                                toPersianNumberText(v)
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _choices(
    List<String> values,
    String? selected,
    ValueChanged<String> changed,
  ) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: values
        .map(
          (v) => ChoiceChip(
            label: Text(toPersianDigits(v == 'تحویل' ? 'پرداخت' : v)),
            selected:
                toPersianNumberText(selected ?? '') == toPersianNumberText(v),
            showCheckmark: false,
            onSelected: _saving ? null : (_) => changed(v),
          ),
        )
        .toList(),
  );
  Widget _coinEditor() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (index, row) in _coinRows.indexed) ...[
        if (index > 0) const Divider(height: 28),
        Row(
          children: [
            Expanded(
              child: Text(
                'سکه ${toPersianDigits((index + 1).toString())}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (_coinRows.length > 1)
              IconButton(
                onPressed: () => setState(() {
                  _coinRows.removeAt(index).dispose();
                }),
                icon: const Icon(CupertinoIcons.delete),
              ),
          ],
        ),
        DropdownButtonFormField<ZarCoinType>(
          initialValue: row.type,
          decoration: const InputDecoration(labelText: 'نوع سکه'),
          items: widget.coinTypes
              .where((item) => !item.archived || item.id == row.type?.id)
              .map(
                (item) => DropdownMenuItem(value: item, child: Text(item.name)),
              )
              .toList(),
          onChanged: (value) => setState(() {
            _startedInput = true;
            row.selectType(value);
          }),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: row.quantity,
          inputFormatters: [PersianNumericInputFormatter(decimal: false)],
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.right,
          decoration: InputDecoration(
            labelText: 'تعداد',
            errorText: _submitted && !_positiveInteger(row.quantity.text)
                ? 'تعداد باید بیشتر از صفر باشد.'
                : null,
          ),
          onChanged: (_) {
            _markStarted();
            setState(() {});
          },
        ),
        if (row.weighted) ...[
          const SizedBox(height: 10),
          TextField(
            controller: row.weight,
            inputFormatters: [PersianNumericInputFormatter(group: false)],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.right,
            decoration: const InputDecoration(labelText: 'وزن هر سکه (گرم)'),
            onChanged: (_) {
              _markStarted();
              setState(() {});
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: row.fineness,
            inputFormatters: [PersianNumericInputFormatter(group: false)],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.right,
            decoration: const InputDecoration(labelText: 'عیار'),
            onChanged: (_) {
              _markStarted();
              setState(() {});
            },
          ),
        ],
        if (_needsPricing) ...[
          const SizedBox(height: 10),
          if (row.weighted)
            _choices(
              const ['هر قطعه', 'هر گرم'],
              row.method == ZarCoinPricingMethod.perPiece
                  ? 'هر قطعه'
                  : 'هر گرم',
              (value) => setState(() {
                _startedInput = true;
                row.method = value == 'هر قطعه'
                    ? ZarCoinPricingMethod.perPiece
                    : ZarCoinPricingMethod.perGram;
              }),
            ),
          const SizedBox(height: 10),
          TextField(
            controller: row.price,
            inputFormatters: [PersianNumericInputFormatter(decimal: false)],
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              labelText: row.method == ZarCoinPricingMethod.perPiece
                  ? 'قیمت هر قطعه (تومان)'
                  : 'قیمت هر گرم (تومان)',
              errorText:
                  _submitted &&
                      _needsPricing &&
                      !_positiveInteger(row.price.text)
                  ? 'قیمت باید بیشتر از صفر باشد.'
                  : null,
            ),
            onChanged: (_) {
              _markStarted();
              setState(() {});
            },
          ),
          if (row.method == ZarCoinPricingMethod.perGram) ...[
            TextButton(
              onPressed: () => setState(() {
                _startedInput = true;
                row.more = !row.more;
              }),
              child: Text(row.more ? 'بستن جزئیات بیشتر' : 'جزئیات بیشتر'),
            ),
            if (row.more)
              TextField(
                controller: row.reference,
                inputFormatters: [PersianNumericInputFormatter(group: false)],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.right,
                decoration: const InputDecoration(labelText: 'عیار مرجع قیمت'),
                onChanged: (_) {
                  _markStarted();
                  setState(() {});
                },
              ),
          ],
          if (_coinRowTotal(row) case final total?)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'جمع ردیف: ${_toman(total)} تومان',
                style: const TextStyle(
                  color: Color(0xFF9A6700),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ],
      const SizedBox(height: 8),
      TextButton.icon(
        onPressed: widget.coinTypes.where((e) => !e.archived).isEmpty
            ? null
            : () => setState(
                () => _coinRows.add(
                  _CoinDraftRow(
                    widget.coinTypes.firstWhere((e) => !e.archived),
                  ),
                ),
              ),
        icon: const Icon(CupertinoIcons.add),
        label: const Text('افزودن سکه دیگر'),
      ),
      if (_coinTotal() case final total?)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF9A6700).withValues(alpha: .08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            'جمع کل معامله: ${_toman(total)} تومان',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
    ],
  );

  int? _coinRowTotal(_CoinDraftRow row) {
    try {
      final data = _coinData();
      final pricing =
          data?.dealPricing?.lines ?? data?.settlementValuation?.lines;
      if (pricing == null) return null;
      for (final item in pricing) {
        if (item.lineId == row.id) return item.rowTotalToman.wholeTomans;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  int? _coinTotal() =>
      _coinData()?.dealPricing?.totalToman.wholeTomans ??
      _coinData()?.settlementValuation?.totalToman.wholeTomans;
  Widget _card(List<Widget> children) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: Theme.of(context).dividerColor),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    ),
  );
  Widget _fieldError(String text) => Text(
    text,
    style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
  );
}

class _CoinDraftRow {
  _CoinDraftRow(ZarCoinType type)
    : id = zarNewId('coin-line'),
      type = type,
      method = type.defaultPricingMethod,
      weight = TextEditingController(
        text: toPersianNumberText(type.defaultWeightGrams ?? ''),
      ),
      fineness = TextEditingController(
        text: toPersianNumberText(type.defaultFineness ?? '750'),
      );
  final String id;
  ZarCoinType? type;
  ZarCoinPricingMethod method;
  bool more = false;
  final quantity = TextEditingController(text: '۱');
  final TextEditingController weight;
  final TextEditingController fineness;
  final price = TextEditingController();
  final reference = TextEditingController(text: '۷۵۰');
  bool get weighted =>
      type?.category == ZarCoinCategory.parsian ||
      method == ZarCoinPricingMethod.perGram;
  void selectType(ZarCoinType? value) {
    type = value;
    if (value == null) return;
    method = value.defaultPricingMethod;
    weight.text = toPersianNumberText(value.defaultWeightGrams ?? '');
    fineness.text = toPersianNumberText(value.defaultFineness ?? '750');
  }

  void dispose() {
    quantity.dispose();
    weight.dispose();
    fineness.dispose();
    price.dispose();
    reference.dispose();
  }
}
