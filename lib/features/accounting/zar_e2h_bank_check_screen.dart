import 'package:flutter/material.dart';

import '../../application/accounting/zar_e2h_bank_pos_check_queries.dart';
import '../../application/accounting/zar_financial_commands.dart';
import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';

/// Bounded DEV Bank/Check operational surface. Not a professional redesign.
class ZarE2hBankCheckScreen extends StatefulWidget {
  const ZarE2hBankCheckScreen({
    super.key,
    required this.accountingRepo,
    required this.commands,
    required this.permissions,
    required this.workspaceId,
    required this.actorId,
  });

  final ZarPersistentAccountingRepository accountingRepo;
  final ZarFinancialCommands commands;
  final ZarUserPermissionSnapshot permissions;
  final String workspaceId;
  final String actorId;

  @override
  State<ZarE2hBankCheckScreen> createState() => _ZarE2hBankCheckScreenState();
}

class _ZarE2hBankCheckScreenState extends State<ZarE2hBankCheckScreen> {
  final _bankId = TextEditingController(text: 'A');
  final _destBankId = TextEditingController(text: 'B');
  final _cashboxId = TextEditingController(text: 'main');
  final _amount = TextEditingController();
  final _fee = TextEditingController(text: '0');
  final _transferId = TextEditingController();
  final _evidence = TextEditingController();
  final _personId = TextEditingController();
  final _obligationId = TextEditingController();
  final _captureId = TextEditingController();
  final _checkId = TextEditingController();
  final _issuer = TextEditingController();
  final _drawerBank = TextEditingController();
  final _series = TextEditingController();
  final _number = TextEditingController();
  final _originalEventId = TextEditingController();
  final _dueDate = TextEditingController();
  final _statement = TextEditingController();
  final _statementBankId = TextEditingController(text: 'A');
  final _statementItems = TextEditingController();
  String _status = '';
  ZarE2hReconEvidence? _appliedStatement;

  @override
  void dispose() {
    _bankId.dispose();
    _destBankId.dispose();
    _cashboxId.dispose();
    _amount.dispose();
    _fee.dispose();
    _transferId.dispose();
    _evidence.dispose();
    _personId.dispose();
    _obligationId.dispose();
    _captureId.dispose();
    _checkId.dispose();
    _issuer.dispose();
    _drawerBank.dispose();
    _series.dispose();
    _number.dispose();
    _originalEventId.dispose();
    _dueDate.dispose();
    _statement.dispose();
    _statementBankId.dispose();
    _statementItems.dispose();
    super.dispose();
  }

  ZarE2hConsumerSnapshot get _snap => ZarE2hProductionConsumers.reports(
    accountingRepo: widget.accountingRepo,
    permissions: widget.permissions,
    workspaceId: widget.workspaceId,
    actorId: widget.actorId,
    scope: ZarAccountingEffectScope.operational,
    bankAccountId: _bankId.text.trim(),
    statement: _appliedStatement,
  );

  String _gross() => _amount.text.trim();

  String _feeText() {
    final fee = _fee.text.trim();
    return fee.isEmpty ? '0' : fee;
  }

  String _net() {
    final gross = BigInt.tryParse(_gross());
    final fee = BigInt.tryParse(_feeText());
    if (gross == null || fee == null) return _gross();
    return (gross - fee).toString();
  }

  String _originalForCancel() {
    final typed = _originalEventId.text.trim();
    if (typed.isNotEmpty) return typed;
    final catalog = widget.accountingRepo.memoryStore.e2hCatalog;
    final capture = catalog.captures[_captureId.text.trim()];
    if (capture != null) return capture.captureEventId;
    final check = catalog.checks[_checkId.text.trim()];
    if (check != null) return check.originEventId;
    final transfer = catalog.transfers[_transferId.text.trim()];
    if (transfer != null) return transfer.initiationEventId;
    return '';
  }

  Future<void> _post(
    ZarSettlementEconomicType type,
    Map<String, Object?> payload,
  ) async {
    final result = widget.commands.postE2h(
      permissions: widget.permissions,
      workspaceId: widget.workspaceId,
      actorId: widget.actorId,
      economicType: type,
      payload: payload,
      effectiveAt: DateTime.now().toUtc(),
    );
    setState(() {
      _status = result.allowed
          ? 'ثبت شد'
          : (result.denialFa ?? 'رد شد');
    });
  }

  void _applyRecon() {
    final amountText = _statement.text.trim();
    final signed = <ZarE2hReconSignedItem>[];
    for (final raw in _statementItems.text.split(',')) {
      final part = raw.trim();
      if (part.isEmpty) continue;
      final bits = part.split(':');
      if (bits.length != 2) {
        setState(() => _status = 'اقلام صورتحساب باید مبلغ:جهت باشند.');
        return;
      }
      signed.add(
        ZarE2hReconSignedItem(
          amountToman: BigInt.parse(bits[0].trim()),
          direction: bits[1].trim().toLowerCase(),
        ),
      );
    }
    setState(() {
      _appliedStatement = ZarE2hReconEvidence(
        bankAccountId: _statementBankId.text.trim(),
        statementToman: amountText.isEmpty ? null : BigInt.parse(amountText),
        asOf: DateTime.now().toUtc(),
        items: const [],
        signedItems: signed,
      );
      _status = 'شاهد تطبیق ثبت شد؛ اختلاف به‌عنوان ثبت مالی اعمال نشد.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final snap = _snap;
    return Scaffold(
      appBar: AppBar(title: const Text('بانک و چک')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(snap.reportsFa, key: const ValueKey('e2h-ops-canonical')),
          const SizedBox(height: 12),
          const Text(
            'عملیات پشتیبانی‌شده از فرمان canonical ثبت می‌شود. واگذاری، تسویه جزئی، برگشت پس از تسویه و اضافه‌برداشت در این بسته در دسترس نیست.',
          ),
          TextField(controller: _bankId, decoration: const InputDecoration(labelText: 'شناسه بانک')),
          TextField(controller: _destBankId, decoration: const InputDecoration(labelText: 'بانک مقصد')),
          TextField(controller: _cashboxId, decoration: const InputDecoration(labelText: 'شناسه صندوق')),
          TextField(controller: _amount, decoration: const InputDecoration(labelText: 'مبلغ تومان')),
          TextField(controller: _fee, decoration: const InputDecoration(labelText: 'کارمزد کارتخوان')),
          TextField(controller: _transferId, decoration: const InputDecoration(labelText: 'شناسه انتقال')),
          TextField(controller: _evidence, decoration: const InputDecoration(labelText: 'شاهد مالی')),
          TextField(controller: _personId, decoration: const InputDecoration(labelText: 'شخص')),
          TextField(controller: _obligationId, decoration: const InputDecoration(labelText: 'تعهد')),
          TextField(controller: _captureId, decoration: const InputDecoration(labelText: 'شناسه کارتخوان')),
          TextField(controller: _checkId, decoration: const InputDecoration(labelText: 'شناسه چک')),
          TextField(controller: _issuer, decoration: const InputDecoration(labelText: 'صادرکننده چک')),
          TextField(controller: _drawerBank, decoration: const InputDecoration(labelText: 'بانک چک')),
          TextField(controller: _series, decoration: const InputDecoration(labelText: 'سری')),
          TextField(controller: _number, decoration: const InputDecoration(labelText: 'شماره')),
          TextField(controller: _originalEventId, decoration: const InputDecoration(labelText: 'رویداد اصلی')),
          TextField(controller: _dueDate, decoration: const InputDecoration(labelText: 'سررسید چک')),
          TextField(controller: _statement, decoration: const InputDecoration(labelText: 'مانده صورتحساب')),
          TextField(controller: _statementBankId, decoration: const InputDecoration(labelText: 'بانک صورتحساب')),
          TextField(controller: _statementItems, decoration: const InputDecoration(labelText: 'اقلام صورتحساب مبلغ:debit|credit')),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                key: const ValueKey('e2h-register-bank'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.bankAccountRegister,
                  {
                    'bankAccountId': _bankId.text.trim(),
                    'displayName': _bankId.text.trim(),
                  },
                ),
                child: const Text('ثبت بانک'),
              ),
              FilledButton(
                key: const ValueKey('e2h-register-dest-bank'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.bankAccountRegister,
                  {
                    'bankAccountId': _destBankId.text.trim(),
                    'displayName': _destBankId.text.trim(),
                  },
                ),
                child: const Text('ثبت بانک مقصد'),
              ),
              FilledButton(
                key: const ValueKey('e2h-transfer-cash-bank'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.bankTransferInitiate,
                  {
                    'transferId': _transferId.text.trim(),
                    'sourceKind': 'cashbox',
                    'sourceId': _cashboxId.text.trim(),
                    'destinationKind': 'bank',
                    'destinationId': _bankId.text.trim(),
                    'amountToman': _gross(),
                    'sourceDebitEvidenceRef': _evidence.text.trim(),
                    'sourceDebitConfirmed': true,
                  },
                ),
                child: const Text('انتقال صندوق به بانک'),
              ),
              FilledButton(
                key: const ValueKey('e2h-transfer-bank-cash'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.bankTransferInitiate,
                  {
                    'transferId': _transferId.text.trim(),
                    'sourceKind': 'bank',
                    'sourceId': _bankId.text.trim(),
                    'destinationKind': 'cashbox',
                    'destinationId': _cashboxId.text.trim(),
                    'amountToman': _gross(),
                    'sourceDebitEvidenceRef': _evidence.text.trim(),
                    'sourceDebitConfirmed': true,
                  },
                ),
                child: const Text('انتقال بانک به صندوق'),
              ),
              FilledButton(
                key: const ValueKey('e2h-transfer-bank-bank'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.bankTransferInitiate,
                  {
                    'transferId': _transferId.text.trim(),
                    'sourceKind': 'bank',
                    'sourceId': _bankId.text.trim(),
                    'destinationKind': 'bank',
                    'destinationId': _destBankId.text.trim(),
                    'amountToman': _gross(),
                    'sourceDebitEvidenceRef': _evidence.text.trim(),
                    'sourceDebitConfirmed': true,
                  },
                ),
                child: const Text('انتقال بانک به بانک'),
              ),
              FilledButton(
                key: const ValueKey('e2h-confirm-transfer'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.bankTransferConfirm,
                  {
                    'transferId': _transferId.text.trim(),
                    'originalEventId': _originalForCancel(),
                    'sourceKind': widget.accountingRepo.memoryStore.e2hCatalog
                        .transfers[_transferId.text.trim()]
                        ?.sourceKind,
                    'sourceId': widget.accountingRepo.memoryStore.e2hCatalog
                        .transfers[_transferId.text.trim()]
                        ?.sourceId,
                    'destinationKind': widget.accountingRepo.memoryStore.e2hCatalog
                        .transfers[_transferId.text.trim()]
                        ?.destinationKind,
                    'destinationId': widget.accountingRepo.memoryStore.e2hCatalog
                        .transfers[_transferId.text.trim()]
                        ?.destinationId,
                    'amountToman': widget.accountingRepo.memoryStore.e2hCatalog
                        .transfers[_transferId.text.trim()]
                        ?.amountToman
                        .toString(),
                    'evidenceRef': _evidence.text.trim(),
                  },
                ),
                child: const Text('تأیید تسویه انتقال'),
              ),
              FilledButton(
                key: const ValueKey('e2h-return-transfer'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.bankTransferReturn,
                  {
                    'transferId': _transferId.text.trim(),
                    'originalEventId': _originalForCancel(),
                    'evidenceRef': _evidence.text.trim(),
                  },
                ),
                child: const Text('برگشت انتقال'),
              ),
              FilledButton(
                key: const ValueKey('e2h-pos-capture'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.posCapture,
                  {
                    'captureId': _captureId.text.trim(),
                    'personId': _personId.text.trim(),
                    'obligationId': _obligationId.text.trim(),
                    'bankAccountId': _bankId.text.trim(),
                    'grossToman': _gross(),
                    'feeToman': _feeText(),
                    'netToman': _net(),
                  },
                ),
                child: const Text('پذیرش کارتخوان'),
              ),
              FilledButton(
                key: const ValueKey('e2h-pos-settle'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.posSettlement,
                  {
                    'captureId': _captureId.text.trim(),
                    'bankAccountId': _bankId.text.trim(),
                    'evidenceRef': _evidence.text.trim(),
                  },
                ),
                child: const Text('تسویه کارتخوان'),
              ),
              FilledButton(
                key: const ValueKey('e2h-pos-cancel'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.posCancel,
                  {
                    'captureId': _captureId.text.trim(),
                    'originalEventId': _originalForCancel(),
                  },
                ),
                child: const Text('لغو کارتخوان'),
              ),
              FilledButton(
                key: const ValueKey('e2h-check-receive'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.checkReceive,
                  {
                    'checkId': _checkId.text.trim(),
                    'personId': _personId.text.trim(),
                    'obligationId': _obligationId.text.trim(),
                    'bankAccountId': _bankId.text.trim(),
                    'amountToman': _gross(),
                    'issuerId': _issuer.text.trim(),
                    'drawerBank': _drawerBank.text.trim(),
                    'series': _series.text.trim(),
                    'number': _number.text.trim(),
                    'dueDate': _dueDate.text.trim(),
                  },
                ),
                child: const Text('دریافت چک'),
              ),
              FilledButton(
                key: const ValueKey('e2h-check-issue'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.checkIssue,
                  {
                    'checkId': _checkId.text.trim(),
                    'personId': _personId.text.trim(),
                    'obligationId': _obligationId.text.trim(),
                    'bankAccountId': _bankId.text.trim(),
                    'amountToman': _gross(),
                    'issuerId': _issuer.text.trim(),
                    'drawerBank': _drawerBank.text.trim(),
                    'series': _series.text.trim(),
                    'number': _number.text.trim(),
                    'dueDate': _dueDate.text.trim(),
                  },
                ),
                child: const Text('صدور چک'),
              ),
              FilledButton(
                key: const ValueKey('e2h-check-present'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.checkPresent,
                  {'checkId': _checkId.text.trim()},
                ),
                child: const Text('ارائه چک'),
              ),
              FilledButton(
                key: const ValueKey('e2h-check-collect'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.checkCollect,
                  {
                    'checkId': _checkId.text.trim(),
                    'bankAccountId': _bankId.text.trim(),
                    'evidenceRef': _evidence.text.trim(),
                  },
                ),
                child: const Text('وصول چک'),
              ),
              FilledButton(
                key: const ValueKey('e2h-check-pay'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.checkPay,
                  {
                    'checkId': _checkId.text.trim(),
                    'bankAccountId': _bankId.text.trim(),
                    'evidenceRef': _evidence.text.trim(),
                  },
                ),
                child: const Text('پرداخت چک'),
              ),
              FilledButton(
                key: const ValueKey('e2h-check-cancel'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.checkCancel,
                  {
                    'checkId': _checkId.text.trim(),
                    'originalEventId': _originalForCancel(),
                  },
                ),
                child: const Text('لغو چک'),
              ),
              FilledButton(
                key: const ValueKey('e2h-check-return'),
                onPressed: () => _post(
                  ZarSettlementEconomicType.checkReturn,
                  {
                    'checkId': _checkId.text.trim(),
                    'originalEventId': _originalForCancel(),
                    'evidenceRef': _evidence.text.trim(),
                    'bankEvidenceRef': _evidence.text.trim(),
                  },
                ),
                child: const Text('برگشت چک'),
              ),
              FilledButton(
                key: const ValueKey('e2h-apply-recon'),
                onPressed: _applyRecon,
                child: const Text('تطبیق دستی'),
              ),
            ],
          ),
          if (_status.isNotEmpty) Text(_status, key: const ValueKey('e2h-ops-status')),
        ],
      ),
    );
  }
}
