import '../zar_domain_models.dart';
import '../zar_id_generator.dart';
import 'zar_account.dart';
import 'zar_accounting_event.dart';
import 'zar_accounting_feature_flags.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_e2h_bank_instruments.dart';
import 'zar_e2h_coa.dart';
import 'zar_journal.dart';
import 'zar_physical_movement.dart';
import 'zar_post_accounting_event.dart';
import 'zar_trade_obligation.dart';

class ZarE2hBuiltEffects {
  const ZarE2hBuiltEffects({
    required this.journals,
    required this.movements,
    required this.obligationsCreated,
    required this.obligationsUpdated,
  });

  final List<ZarJournalEntry> journals;
  final List<ZarPhysicalAssetMovement> movements;
  final List<ZarTradeObligation> obligationsCreated;
  final List<ZarTradeObligation> obligationsUpdated;
}

/// Canonical E2-H posting on the existing ledger. No second writer.
class ZarE2hPosting {
  ZarE2hPosting(this.store);

  final ZarAccountingLedgerStore store;

  static const types = {
    ZarSettlementEconomicType.bankAccountRegister,
    ZarSettlementEconomicType.bankOpening,
    ZarSettlementEconomicType.bankTransferInitiate,
    ZarSettlementEconomicType.bankTransferConfirm,
    ZarSettlementEconomicType.bankTransferReturn,
    ZarSettlementEconomicType.posCapture,
    ZarSettlementEconomicType.posSettlement,
    ZarSettlementEconomicType.posCancel,
    ZarSettlementEconomicType.checkReceive,
    ZarSettlementEconomicType.checkIssue,
    ZarSettlementEconomicType.checkPresent,
    ZarSettlementEconomicType.checkCollect,
    ZarSettlementEconomicType.checkPay,
    ZarSettlementEconomicType.checkCancel,
    ZarSettlementEconomicType.checkReturn,
  };

  ZarE2hBuiltEffects build(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    ZarAccountingFeatureFlags.assertBankPosCheckFinancialPostingAllowed(
      actionFa: command.economicType.name,
    );
    _rejectDeferred(command.payload);
    ZarE2hCoa.assertCompatible(store);
    ZarE2hCoa.assertNoHistoricalPostingOnLegacy1200(store);
    switch (command.economicType) {
      case ZarSettlementEconomicType.bankAccountRegister:
        return _register(event, command);
      case ZarSettlementEconomicType.bankOpening:
        return _opening(event, command);
      case ZarSettlementEconomicType.bankTransferInitiate:
        return _initiate(event, command);
      case ZarSettlementEconomicType.bankTransferConfirm:
        return _confirm(event, command);
      case ZarSettlementEconomicType.bankTransferReturn:
        return _returnTransfer(event, command);
      case ZarSettlementEconomicType.posCapture:
        return _posCapture(event, command);
      case ZarSettlementEconomicType.posSettlement:
        return _posSettle(event, command);
      case ZarSettlementEconomicType.posCancel:
        return _posCancel(event, command);
      case ZarSettlementEconomicType.checkReceive:
        return _checkReceive(event, command);
      case ZarSettlementEconomicType.checkIssue:
        return _checkIssue(event, command);
      case ZarSettlementEconomicType.checkPresent:
        return _checkPresent(event, command);
      case ZarSettlementEconomicType.checkCollect:
        return _checkCollect(event, command);
      case ZarSettlementEconomicType.checkPay:
        return _checkPay(event, command);
      case ZarSettlementEconomicType.checkCancel:
        return _checkCancel(event, command);
      case ZarSettlementEconomicType.checkReturn:
        return _checkReturn(event, command);
      default:
        throw FormatException(
          'نوع اقتصادی پشتیبانی نمی‌شود: ${command.economicType.name}',
        );
    }
  }

  void _rejectDeferred(Map<String, Object?> payload) {
    final flags = [
      payload['endorse'],
      payload['endorsement'],
      payload['assign'],
      payload['partial'],
      payload['partialSettlement'],
      payload['advanceAgainstCheck'],
      payload['multiObligation'],
      payload['chargeback'],
      payload['overdraft'],
      payload['fxBank'],
      payload['goldBank'],
    ];
    if (flags.any((v) => v == true || '$v'.toLowerCase() == 'true')) {
      throw const FormatException(
        'عملیات معوق بانک/POS/چک در بسته DEV فعلی رد شد.',
      );
    }
    if ('${payload['kind'] ?? ''}'.contains('chargeback')) {
      throw const FormatException(
        'برگشت پس از تسویه کارتخوان معوق است و ثبت نمی‌شود.',
      );
    }
  }

  ZarE2hBuiltEffects _empty() => const ZarE2hBuiltEffects(
    journals: [],
    movements: [],
    obligationsCreated: [],
    obligationsUpdated: [],
  );

  ZarE2hBuiltEffects _register(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final id = _req(command.payload, 'bankAccountId');
    if (store.e2hCatalog.banks.containsKey(id)) {
      throw const FormatException('شناسه حساب بانکی تکراری است.');
    }
    if (store.accounts.containsKey('acct-bank-$id')) {
      throw const FormatException('شناسه منطقی حساب بانکی اشغال شده است.');
    }
    final used = {for (final a in store.accounts.values) a.code};
    final child = ZarE2hCoa.bankChild(
      workspaceId: store.workspaceId,
      bankAccountId: id,
      displayName: '${command.payload['displayName'] ?? id}',
      usedCodes: used,
    );
    store.accounts[child.accountId] = child;
    store.e2hCatalog.banks[id] = ZarE2hBankAccountRecord(
      workspaceId: store.workspaceId,
      bankAccountId: id,
      displayName: child.name,
    );
    return _empty();
  }

  ZarE2hBuiltEffects _opening(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final id = _requireBank(command.payload);
    final amount = _positive(command.payload['amountToman']);
    final bank = _bankAccount(id);
    final equity = store.requireRole(ZarAccountSystemRole.openingEquity);
    return ZarE2hBuiltEffects(
      journals: [
        _journal(event, 'BOPEN-${event.eventId}', [
          _debit(bank.accountId, amount),
          _credit(equity.accountId, amount),
        ], 'افتتاحیه بانک'),
      ],
      movements: const [],
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  ZarE2hBuiltEffects _initiate(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final transferId = _req(command.payload, 'transferId');
    if (store.e2hCatalog.transfers.containsKey(transferId)) {
      throw const FormatException('شناسه انتقال تکراری است.');
    }
    final sourceKind = _kind(command.payload['sourceKind']);
    final destKind = _kind(command.payload['destinationKind']);
    final sourceId = _req(command.payload, 'sourceId');
    final destId = _req(command.payload, 'destinationId');
    if (sourceKind == destKind && sourceId == destId) {
      throw const FormatException('انتقال به همان حساب مجاز نیست.');
    }
    if (sourceKind == 'transit' || destKind == 'transit') {
      throw const FormatException('وجوه در راه قابل خرج نیست.');
    }
    _rejectFailedStatus(command.payload);
    final sourceDebit = _requireSourceDebitWitness(command.payload);
    final amount = _positive(command.payload['amountToman']);
    _assertSpendable(sourceKind, sourceId, amount, event.effectiveAt);
    final source = _endpointAccount(sourceKind, sourceId);
    final transit = store.requireRole(ZarAccountSystemRole.fundsInTransit);
    final movements = <ZarPhysicalAssetMovement>[];
    if (sourceKind == 'cashbox') {
      movements.add(_cashMove(event, sourceId, '-$amount'));
    }
    store.e2hCatalog.transfers[transferId] = ZarE2hTransferRecord(
      workspaceId: store.workspaceId,
      transferId: transferId,
      sourceKind: sourceKind,
      sourceId: sourceId,
      destinationKind: destKind,
      destinationId: destId,
      amountToman: amount,
      businessState: 'pending_settlement',
      initiationEventId: event.eventId,
      evidenceRef: sourceDebit,
      effectiveAt: event.effectiveAt,
    );
    return ZarE2hBuiltEffects(
      journals: [
        _journal(event, 'BXFER-${event.eventId}', [
          _debit(
            transit.accountId,
            amount,
            cashboxId: sourceKind == 'cashbox' ? sourceId : null,
          ),
          _credit(
            source.accountId,
            amount,
            cashboxId: sourceKind == 'cashbox' ? sourceId : null,
          ),
        ], 'آغاز انتقال بانکی'),
      ],
      movements: movements,
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  ZarE2hBuiltEffects _confirm(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final transfer = _requireTransfer(command.payload);
    if (transfer.businessState == 'confirmed_settlement') {
      throw const FormatException('تأیید تکراری انتقال رد شد.');
    }
    if (!transfer.isOutstanding) {
      throw const FormatException('تأیید انتقال در این وضعیت مجاز نیست.');
    }
    _assertNotBefore(
      event.effectiveAt,
      transfer.effectiveAt,
      'تأیید انتقال قبل از آغاز رد شد.',
    );
    _requireEvidence(command.payload);
    _assertTransferTerms(command.payload, transfer, event);
    final dest = _endpointAccount(
      transfer.destinationKind,
      transfer.destinationId,
    );
    final transit = store.requireRole(ZarAccountSystemRole.fundsInTransit);
    final movements = <ZarPhysicalAssetMovement>[];
    if (transfer.destinationKind == 'cashbox') {
      movements.add(
        _cashMove(event, transfer.destinationId, '${transfer.amountToman}'),
      );
    }
    store.e2hCatalog.transfers[transfer.transferId] = transfer.copyWith(
      businessState: 'confirmed_settlement',
      settlementEventId: event.eventId,
      evidenceRef: '${command.payload['evidenceRef']}',
      settledAt: event.effectiveAt,
    );
    return ZarE2hBuiltEffects(
      journals: [
        _journal(event, 'BSET-${event.eventId}', [
          _debit(
            dest.accountId,
            transfer.amountToman,
            cashboxId: transfer.destinationKind == 'cashbox'
                ? transfer.destinationId
                : null,
          ),
          _credit(transit.accountId, transfer.amountToman),
        ], 'تأیید تسویه انتقال بانکی'),
      ],
      movements: movements,
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  ZarE2hBuiltEffects _returnTransfer(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final transfer = _requireTransfer(command.payload);
    _requireEvidence(command.payload);
    final original = '${command.payload['originalEventId'] ?? ''}'.trim();
    if (original.isEmpty || original != transfer.initiationEventId) {
      throw const FormatException('پیوند رویداد اصلی انتقال الزامی است.');
    }
    _assertNotBefore(
      event.effectiveAt,
      transfer.effectiveAt,
      'برگشت انتقال قبل از آغاز رد شد.',
    );
    if (transfer.businessState == 'confirmed_settlement') {
      _assertNotBefore(
        event.effectiveAt,
        transfer.settledAt,
        'برگشت انتقال قبل از تأیید رد شد.',
      );
    }
    final transit = store.requireRole(ZarAccountSystemRole.fundsInTransit);
    final source = _endpointAccount(transfer.sourceKind, transfer.sourceId);
    final journals = <ZarJournalEntry>[];
    final movements = <ZarPhysicalAssetMovement>[];
    if (transfer.isOutstanding) {
      journals.add(
        _journal(event, 'BRET-${event.eventId}', [
          _debit(
            source.accountId,
            transfer.amountToman,
            cashboxId: transfer.sourceKind == 'cashbox'
                ? transfer.sourceId
                : null,
          ),
          _credit(transit.accountId, transfer.amountToman),
        ], 'برگشت تأییدشده وجوه به مبدأ'),
      );
      if (transfer.sourceKind == 'cashbox') {
        movements.add(
          _cashMove(event, transfer.sourceId, '${transfer.amountToman}'),
        );
      }
    } else if (transfer.businessState == 'confirmed_settlement') {
      _assertSpendable(
        transfer.destinationKind,
        transfer.destinationId,
        transfer.amountToman,
        event.effectiveAt,
      );
      final dest = _endpointAccount(
        transfer.destinationKind,
        transfer.destinationId,
      );
      journals.add(
        _journal(event, 'BREV1-${event.eventId}', [
          _debit(transit.accountId, transfer.amountToman),
          _credit(
            dest.accountId,
            transfer.amountToman,
            cashboxId: transfer.destinationKind == 'cashbox'
                ? transfer.destinationId
                : null,
          ),
        ], 'ابطال تسویه مقصد'),
      );
      journals.add(
        _journal(event, 'BREV2-${event.eventId}', [
          _debit(
            source.accountId,
            transfer.amountToman,
            cashboxId: transfer.sourceKind == 'cashbox'
                ? transfer.sourceId
                : null,
          ),
          _credit(transit.accountId, transfer.amountToman),
        ], 'بازگشت وجوه به مبدأ'),
      );
      if (transfer.destinationKind == 'cashbox') {
        movements.add(
          _cashMove(event, transfer.destinationId, '-${transfer.amountToman}'),
        );
      }
      if (transfer.sourceKind == 'cashbox') {
        movements.add(
          _cashMove(event, transfer.sourceId, '${transfer.amountToman}'),
        );
      }
    } else {
      throw const FormatException('برگشت انتقال در این وضعیت مجاز نیست.');
    }
    store.e2hCatalog.transfers[transfer.transferId] = transfer.copyWith(
      businessState: 'reversed',
      reversalEventId: event.eventId,
      evidenceRef: '${command.payload['evidenceRef']}',
      reversedAt: event.effectiveAt,
    );
    return ZarE2hBuiltEffects(
      journals: journals,
      movements: movements,
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  ZarE2hBuiltEffects _posCapture(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final captureId = _req(command.payload, 'captureId');
    if (store.e2hCatalog.captures.containsKey(captureId)) {
      throw const FormatException('شناسه دریافت کارتخوان تکراری است.');
    }
    _rejectFailedStatus(command.payload);
    if (command.payload['accepted'] == false ||
        '${command.payload['accepted']}'.toLowerCase() == 'false') {
      throw const FormatException('پذیرش ناموفق کارتخوان ثبت مالی ندارد.');
    }
    final personId = _req(command.payload, 'personId');
    final bankId = _requireBank(command.payload);
    final gross = _positive(
      command.payload['grossToman'] ?? command.payload['amountToman'],
    );
    final fee = _nonNegative(command.payload['feeToman'] ?? '0');
    final net = command.payload['netToman'] == null
        ? gross - fee
        : BigInt.parse('${command.payload['netToman']}');
    if (net < BigInt.zero || gross != net + fee) {
      throw const FormatException('جمع ناخالص باید برابر خالص به‌علاوه کارمزد باشد.');
    }
    final target = _requireAr(command.payload, personId, event);
    final remaining = BigInt.parse(target.remainingQuantity);
    if (gross > remaining) {
      throw const FormatException('مبلغ کارتخوان از مانده طلب بیشتر است.');
    }
    final updated = target.copyWithRemaining(
      (remaining - gross).toString(),
      closedAt: remaining - gross == BigInt.zero ? event.effectiveAt : null,
    );
    final clearing = store.requireRole(ZarAccountSystemRole.posClearing);
    final ar = store.requireRole(ZarAccountSystemRole.arControl);
    store.e2hCatalog.captures[captureId] = ZarE2hPosCaptureRecord(
      workspaceId: store.workspaceId,
      captureId: captureId,
      personId: personId,
      obligationId: target.obligationId,
      bankAccountId: bankId,
      grossToman: gross,
      feeToman: fee,
      netToman: net,
      lifecycle: 'accepted',
      captureEventId: event.eventId,
      capturedAt: event.effectiveAt,
    );
    return ZarE2hBuiltEffects(
      journals: [
        _journal(event, 'POSC-${event.eventId}', [
          _debit(clearing.accountId, gross, personId: personId),
          _credit(ar.accountId, gross, personId: personId),
        ], 'پذیرش کارتخوان — طبقه‌بندی مجدد طلب'),
      ],
      movements: const [],
      obligationsCreated: const [],
      obligationsUpdated: [updated],
    );
  }

  ZarE2hBuiltEffects _posSettle(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final capture = _requireCapture(command.payload);
    if (capture.lifecycle == 'cancelled') {
      throw const FormatException('تسویه کارتخوان لغوشده رد شد.');
    }
    if (capture.lifecycle != 'accepted') {
      throw const FormatException('تسویه تکراری کارتخوان رد شد.');
    }
    _assertNotBefore(
      event.effectiveAt,
      capture.capturedAt,
      'تسویه کارتخوان قبل از پذیرش رد شد.',
    );
    final bankId = _requireBank(command.payload);
    if (bankId != capture.bankAccountId) {
      throw const FormatException('بانک تسویه با هویت دریافت هم‌خوان نیست.');
    }
    final gross = command.payload['grossToman'] == null
        ? capture.grossToman
        : BigInt.parse('${command.payload['grossToman']}');
    final fee = command.payload['feeToman'] == null
        ? capture.feeToman
        : BigInt.parse('${command.payload['feeToman']}');
    final net = command.payload['netToman'] == null
        ? capture.netToman
        : BigInt.parse('${command.payload['netToman']}');
    if (gross != capture.grossToman ||
        fee != capture.feeToman ||
        net != capture.netToman ||
        gross != net + fee) {
      throw const FormatException('مبالغ تسویه کارتخوان با دریافت پذیرفته‌شده یکی نیست.');
    }
    _requireEvidence(command.payload);
    final bank = _bankAccount(bankId);
    final feeAcct = store.requireRole(ZarAccountSystemRole.merchantFeeExpense);
    final clearing = store.requireRole(ZarAccountSystemRole.posClearing);
    store.e2hCatalog.captures[capture.captureId] = capture.copyWith(
      lifecycle: 'settled',
      settlementEventId: event.eventId,
      closedAt: event.effectiveAt,
    );
    return ZarE2hBuiltEffects(
      journals: [
        _journal(event, 'POSS-${event.eventId}', [
          if (net > BigInt.zero) _debit(bank.accountId, net),
          if (fee > BigInt.zero) _debit(feeAcct.accountId, fee),
          _credit(clearing.accountId, gross),
        ], 'تسویه بانکی کارتخوان'),
      ],
      movements: const [],
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  ZarE2hBuiltEffects _posCancel(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final capture = _requireCapture(command.payload);
    if (capture.lifecycle != 'accepted') {
      throw const FormatException('لغو فقط برای دریافت تسویه‌نشده مجاز است.');
    }
    _assertNotBefore(
      event.effectiveAt,
      capture.capturedAt,
      'لغو کارتخوان قبل از پذیرش رد شد.',
    );
    final original = '${command.payload['originalEventId'] ?? ''}'.trim();
    if (original != capture.captureEventId) {
      throw const FormatException('پیوند رویداد اصلی کارتخوان الزامی است.');
    }
    final target = store.obligations[capture.obligationId];
    if (target == null) {
      throw const FormatException('تعهد اصلی کارتخوان یافت نشد.');
    }
    final restored = BigInt.parse(target.remainingQuantity) + capture.grossToman;
    if (restored > BigInt.parse(target.originalQuantity)) {
      throw const FormatException('بازگشت طلب از تخصیص اصلی بیشتر است.');
    }
    final updated = target.copyWithRemaining(restored.toString());
    final ar = store.requireRole(ZarAccountSystemRole.arControl);
    final clearing = store.requireRole(ZarAccountSystemRole.posClearing);
    store.e2hCatalog.captures[capture.captureId] = capture.copyWith(
      lifecycle: 'cancelled',
      closedAt: event.effectiveAt,
    );
    return ZarE2hBuiltEffects(
      journals: [
        _journal(event, 'POSX-${event.eventId}', [
          _debit(ar.accountId, capture.grossToman, personId: capture.personId),
          _credit(
            clearing.accountId,
            capture.grossToman,
            personId: capture.personId,
          ),
        ], 'لغو دریافت کارتخوان'),
      ],
      movements: const [],
      obligationsCreated: const [],
      obligationsUpdated: [updated],
    );
  }

  ZarE2hBuiltEffects _checkReceive(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    return _checkOpen(event, command, direction: 'receivable');
  }

  ZarE2hBuiltEffects _checkIssue(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    return _checkOpen(event, command, direction: 'payable');
  }

  ZarE2hBuiltEffects _checkOpen(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command, {
    required String direction,
  }) {
    final checkId = _req(command.payload, 'checkId');
    if (store.e2hCatalog.checks.containsKey(checkId)) {
      throw const FormatException('شناسه چک تکراری است.');
    }
    final physical = ZarE2hInstrumentCatalog.physicalIdentity(
      issuer: _req(command.payload, 'issuerId'),
      bank: _req(command.payload, 'drawerBank'),
      series: _req(command.payload, 'series'),
      number: _req(command.payload, 'number'),
    );
    final existingId = store.e2hCatalog.physicalChecks[physical];
    if (existingId != null) {
      final existing = store.e2hCatalog.checks[existingId];
      if (existing != null &&
          existing.lifecycle != 'cancelled' &&
          existing.lifecycle != 'returned') {
        throw const FormatException('هویت فیزیکی چک تکراری است.');
      }
    }
    final personId = _req(command.payload, 'personId');
    final bankId = _requireBank(command.payload);
    final amount = _positive(command.payload['amountToman']);
    final target = direction == 'receivable'
        ? _requireAr(command.payload, personId, event)
        : _requireAp(command.payload, personId, event);
    final remaining = BigInt.parse(target.remainingQuantity);
    if (amount != remaining && command.payload['allowPartial'] == true) {
      throw const FormatException('تسویه جزئی چک معوق است.');
    }
    if (amount > remaining) {
      throw const FormatException('مبلغ چک از مانده تعهد بیشتر است.');
    }
    if (amount != remaining) {
      throw const FormatException('بسته DEV فقط تخصیص کل چک را می‌پذیرد.');
    }
    final updated = target.copyWithRemaining(
      '0',
      closedAt: event.effectiveAt,
    );
    final notes = store.requireRole(
      direction == 'receivable'
          ? ZarAccountSystemRole.notesReceivable
          : ZarAccountSystemRole.notesPayable,
    );
    final control = store.requireRole(
      direction == 'receivable'
          ? ZarAccountSystemRole.arControl
          : ZarAccountSystemRole.apControl,
    );
    store.e2hCatalog.checks[checkId] = ZarE2hCheckRecord(
      workspaceId: store.workspaceId,
      checkId: checkId,
      physicalIdentity: physical,
      direction: direction,
      personId: personId,
      obligationId: target.obligationId,
      bankAccountId: bankId,
      amountToman: amount,
      lifecycle: direction == 'receivable' ? 'received' : 'issued',
      originEventId: event.eventId,
      dueDate: command.payload['dueDate'] as String?,
      originAt: event.effectiveAt,
    );
    store.e2hCatalog.physicalChecks[physical] = checkId;
    final lines = direction == 'receivable'
        ? [
            _debit(notes.accountId, amount, personId: personId),
            _credit(control.accountId, amount, personId: personId),
          ]
        : [
            _debit(control.accountId, amount, personId: personId),
            _credit(notes.accountId, amount, personId: personId),
          ];
    return ZarE2hBuiltEffects(
      journals: [
        _journal(
          event,
          direction == 'receivable' ? 'CHKR-${event.eventId}' : 'CHKI-${event.eventId}',
          lines,
          direction == 'receivable' ? 'دریافت چک' : 'صدور چک',
        ),
      ],
      movements: const [],
      obligationsCreated: const [],
      obligationsUpdated: [updated],
    );
  }

  ZarE2hBuiltEffects _checkPresent(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final check = _requireCheck(command.payload);
    if (!check.isOutstanding) {
      throw const FormatException('ارائه چک در این وضعیت مجاز نیست.');
    }
    _assertNotBefore(
      event.effectiveAt,
      check.originAt,
      'ارائه چک قبل از صدور/دریافت رد شد.',
    );
    store.e2hCatalog.checks[check.checkId] = check.copyWith(
      lifecycle: 'presented',
      presented: true,
      presentedAt: _latestPresentation(check.presentedAt, event.effectiveAt),
    );
    return _empty();
  }

  ZarE2hBuiltEffects _checkCollect(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final check = _requireCheck(command.payload);
    if (check.direction != 'receivable') {
      throw const FormatException('وصول فقط برای چک دریافتی مجاز است.');
    }
    if (check.lifecycle == 'collected') {
      throw const FormatException('وصول تکراری چک رد شد.');
    }
    if (!check.isOutstanding) {
      throw const FormatException('وصول چک در این وضعیت مجاز نیست.');
    }
    _assertNotBefore(
      event.effectiveAt,
      check.originAt,
      'وصول چک قبل از دریافت رد شد.',
    );
    _assertNotBefore(
      event.effectiveAt,
      check.presentedAt,
      'وصول چک قبل از ارائه رد شد.',
    );
    _requireEvidence(command.payload);
    final bankId = _requireBank(command.payload);
    if (bankId != check.bankAccountId) {
      throw const FormatException('بانک وصول با هویت چک هم‌خوان نیست.');
    }
    final bank = _bankAccount(bankId);
    final notes = store.requireRole(ZarAccountSystemRole.notesReceivable);
    store.e2hCatalog.checks[check.checkId] = check.copyWith(
      lifecycle: 'collected',
      clearanceEventId: event.eventId,
      closingEventId: event.eventId,
      closedAt: event.effectiveAt,
    );
    return ZarE2hBuiltEffects(
      journals: [
        _journal(event, 'CHKC-${event.eventId}', [
          _debit(bank.accountId, check.amountToman),
          _credit(notes.accountId, check.amountToman, personId: check.personId),
        ], 'وصول بانکی چک'),
      ],
      movements: const [],
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  ZarE2hBuiltEffects _checkPay(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final check = _requireCheck(command.payload);
    if (check.direction != 'payable') {
      throw const FormatException('پرداخت فقط برای چک پرداختنی مجاز است.');
    }
    if (check.lifecycle == 'paid') {
      throw const FormatException('پرداخت تکراری چک رد شد.');
    }
    if (!check.isOutstanding) {
      throw const FormatException('پرداخت چک در این وضعیت مجاز نیست.');
    }
    _assertNotBefore(
      event.effectiveAt,
      check.originAt,
      'پرداخت چک قبل از صدور رد شد.',
    );
    _assertNotBefore(
      event.effectiveAt,
      check.presentedAt,
      'پرداخت چک قبل از ارائه رد شد.',
    );
    _requireEvidence(command.payload);
    final bankId = _requireBank(command.payload);
    if (bankId != check.bankAccountId) {
      throw const FormatException('بانک پرداخت با هویت چک هم‌خوان نیست.');
    }
    _assertSpendable('bank', bankId, check.amountToman, event.effectiveAt);
    final bank = _bankAccount(bankId);
    final notes = store.requireRole(ZarAccountSystemRole.notesPayable);
    store.e2hCatalog.checks[check.checkId] = check.copyWith(
      lifecycle: 'paid',
      clearanceEventId: event.eventId,
      closingEventId: event.eventId,
      closedAt: event.effectiveAt,
    );
    return ZarE2hBuiltEffects(
      journals: [
        _journal(event, 'CHKP-${event.eventId}', [
          _debit(notes.accountId, check.amountToman, personId: check.personId),
          _credit(bank.accountId, check.amountToman),
        ], 'پرداخت بانکی چک'),
      ],
      movements: const [],
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  ZarE2hBuiltEffects _checkCancel(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final check = _requireCheck(command.payload);
    if (!check.isOutstanding) {
      throw const FormatException('لغو چک فقط قبل از وصول/پرداخت مجاز است.');
    }
    _assertNotBefore(
      event.effectiveAt,
      check.originAt,
      'لغو چک قبل از صدور/دریافت رد شد.',
    );
    _assertNotBefore(
      event.effectiveAt,
      check.presentedAt,
      'لغو چک قبل از ارائه رد شد.',
    );
    final original = '${command.payload['originalEventId'] ?? ''}'.trim();
    if (original != check.originEventId) {
      throw const FormatException('پیوند رویداد اصلی چک الزامی است.');
    }
    return _restoreCheck(event, check, lifecycle: 'cancelled');
  }

  ZarE2hBuiltEffects _checkReturn(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final check = _requireCheck(command.payload);
    final original = '${command.payload['originalEventId'] ?? ''}'.trim();
    if (original != check.originEventId) {
      throw const FormatException('پیوند رویداد اصلی چک الزامی است.');
    }
    _assertNotBefore(
      event.effectiveAt,
      check.originAt,
      'برگشت چک قبل از صدور/دریافت رد شد.',
    );
    _assertNotBefore(
      event.effectiveAt,
      check.presentedAt,
      'برگشت چک قبل از ارائه رد شد.',
    );
    if (check.isOutstanding) {
      return _restoreCheck(event, check, lifecycle: 'returned');
    }
    _assertNotBefore(
      event.effectiveAt,
      check.closedAt,
      'برگشت چک قبل از وصول/پرداخت رد شد.',
    );
    if (check.lifecycle != 'collected' && check.lifecycle != 'paid') {
      throw const FormatException('برگشت چک در این وضعیت مجاز نیست.');
    }
    _requireEvidence(command.payload);
    final bankEvidence = '${command.payload['bankEvidenceRef'] ?? ''}'.trim();
    if (bankEvidence.isEmpty) {
      throw const FormatException(
        'برگشت پس از وصول/پرداخت بدون شاهد بانکی رد شد.',
      );
    }
    if (check.direction == 'receivable') {
      _assertSpendable(
        'bank',
        check.bankAccountId,
        check.amountToman,
        event.effectiveAt,
      );
    }
    final bank = _bankAccount(check.bankAccountId);
    final notes = store.requireRole(
      check.direction == 'receivable'
          ? ZarAccountSystemRole.notesReceivable
          : ZarAccountSystemRole.notesPayable,
    );
    final reverseClear = check.direction == 'receivable'
        ? [
            _debit(notes.accountId, check.amountToman, personId: check.personId),
            _credit(bank.accountId, check.amountToman),
          ]
        : [
            _debit(bank.accountId, check.amountToman),
            _credit(notes.accountId, check.amountToman, personId: check.personId),
          ];
    final restored = _restoreCheck(
      event,
      check.copyWith(lifecycle: check.direction == 'receivable' ? 'received' : 'issued'),
      lifecycle: 'returned',
      extraJournals: [
        _journal(event, 'CHKV-${event.eventId}', reverseClear, 'ابطال وصول/پرداخت بانکی چک'),
      ],
    );
    return restored;
  }

  ZarE2hBuiltEffects _restoreCheck(
    ZarAccountingEvent event,
    ZarE2hCheckRecord check, {
    required String lifecycle,
    List<ZarJournalEntry> extraJournals = const [],
  }) {
    final target = store.obligations[check.obligationId];
    if (target == null) {
      throw const FormatException('تعهد اصلی چک یافت نشد.');
    }
    final restored = BigInt.parse(target.remainingQuantity) + check.amountToman;
    if (restored > BigInt.parse(target.originalQuantity)) {
      throw const FormatException('بازگشت تعهد از تخصیص اصلی بیشتر است.');
    }
    final updated = target.copyWithRemaining(restored.toString());
    final notes = store.requireRole(
      check.direction == 'receivable'
          ? ZarAccountSystemRole.notesReceivable
          : ZarAccountSystemRole.notesPayable,
    );
    final control = store.requireRole(
      check.direction == 'receivable'
          ? ZarAccountSystemRole.arControl
          : ZarAccountSystemRole.apControl,
    );
    store.e2hCatalog.checks[check.checkId] = check.copyWith(
      lifecycle: lifecycle,
      closingEventId: event.eventId,
      closedAt: event.effectiveAt,
    );
    store.e2hCatalog.physicalChecks.remove(check.physicalIdentity);
    final lines = check.direction == 'receivable'
        ? [
            _debit(control.accountId, check.amountToman, personId: check.personId),
            _credit(notes.accountId, check.amountToman, personId: check.personId),
          ]
        : [
            _debit(notes.accountId, check.amountToman, personId: check.personId),
            _credit(control.accountId, check.amountToman, personId: check.personId),
          ];
    return ZarE2hBuiltEffects(
      journals: [
        ...extraJournals,
        _journal(event, 'CHKX-${event.eventId}', lines, 'برگشت/لغو چک'),
      ],
      movements: const [],
      obligationsCreated: const [],
      obligationsUpdated: [updated],
    );
  }

  ZarTradeObligation _requireAr(
    Map<String, Object?> payload,
    String personId,
    ZarAccountingEvent event,
  ) {
    final obligationId = '${payload['obligationId'] ?? ''}'.trim();
    if (obligationId.isEmpty) {
      throw const FormatException('obligationId صریح الزامی است.');
    }
    final found = store.obligations[obligationId];
    if (found == null || found.workspaceId != event.workspaceId) {
      throw const FormatException('تعهد هدف یافت نشد.');
    }
    if (found.personId != personId) {
      throw const FormatException('شخص تعهد با فرمان هم‌خوان نیست.');
    }
    if (!found.isRecognizedReceivable || !found.isOpen) {
      throw const FormatException('طلب شناسایی‌شده باز لازم است.');
    }
    return found;
  }

  ZarTradeObligation _requireAp(
    Map<String, Object?> payload,
    String personId,
    ZarAccountingEvent event,
  ) {
    final obligationId = '${payload['obligationId'] ?? ''}'.trim();
    if (obligationId.isEmpty) {
      throw const FormatException('obligationId صریح الزامی است.');
    }
    final found = store.obligations[obligationId];
    if (found == null || found.workspaceId != event.workspaceId) {
      throw const FormatException('تعهد هدف یافت نشد.');
    }
    if (found.personId != personId) {
      throw const FormatException('شخص تعهد با فرمان هم‌خوان نیست.');
    }
    if (!found.isRecognizedPayable || !found.isOpen) {
      throw const FormatException('بدهی شناسایی‌شده باز لازم است.');
    }
    return found;
  }

  void _assertSpendable(
    String kind,
    String id,
    BigInt amount,
    DateTime asOf,
  ) {
    if (kind == 'cashbox') {
      final available = cashSpendable(id, asOf: asOf);
      if (available < amount) {
        throw FormatException('موجودی نقد صندوق مبدأ کافی نیست (موجود: $available).');
      }
      _assertCashPathNonNegative(id, asOf, amount);
      return;
    }
    if (kind == 'bank') {
      final bank = _bankAccount(id);
      final bal = spendableBalance(bank.accountId, asOf: asOf);
      if (bal < amount) {
        throw FormatException('موجودی تأییدشده بانک مبدأ کافی نیست (موجود: $bal).');
      }
      _assertBankPathNonNegative(bank.accountId, asOf, amount);
      return;
    }
    throw const FormatException('مبدأ انتقال نامعتبر است.');
  }

  /// Confirmed balance only. Provisional inbound credits are excluded.
  BigInt signedBalance(String accountId, {DateTime? asOf}) {
    return _accountSigned(
      accountId,
      asOf: asOf,
      includeProvisionalOutgoing: false,
    );
  }

  /// Confirmed effects plus pending outgoing reservations. Inbound provisional
  /// funds stay unspendable until acknowledgement.
  BigInt spendableBalance(String accountId, {DateTime? asOf}) {
    return _accountSigned(
      accountId,
      asOf: asOf,
      includeProvisionalOutgoing: true,
    );
  }

  /// Operational cash at [asOf]. Pending local inbound cash remains usable
  /// until acknowledgement; confirmed vs operational stay distinct in reports.
  BigInt cashSpendable(String cashboxId, {DateTime? asOf}) {
    return ZarExactDecimal.parse(
      store.cashboxQuantity(
        cashboxId: cashboxId,
        identity: ZarAssetIdentity.currency('TOMAN'),
        ownershipFilter: ZarOwnershipKind.owned,
        asOf: asOf,
        scope: ZarAccountingEffectScope.operational,
      ),
    ).unscaled;
  }

  BigInt _accountSigned(
    String accountId, {
    DateTime? asOf,
    required bool includeProvisionalOutgoing,
  }) {
    final account = store.accounts[accountId];
    if (account == null) return BigInt.zero;
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final j in store.journals.values) {
      if (j.status != ZarJournalStatus.posted) continue;
      if (asOf != null && j.effectiveAt.isAfter(asOf)) continue;
      final confirmed = store.isConfirmedEvent(j.eventId);
      final provisional =
          store.eventSyncStatus[j.eventId] ==
          ZarAccountingLedgerStore.syncProvisional;
      if (!confirmed && !(includeProvisionalOutgoing && provisional)) continue;
      for (final line in j.lines) {
        if (line.accountId != accountId) continue;
        if (!confirmed && provisional) {
          final reduces = account.normalBalance == ZarNormalBalance.debit
              ? line.creditToman > BigInt.zero
              : line.debitToman > BigInt.zero;
          if (!reduces) continue;
        }
        debit += line.debitToman;
        credit += line.creditToman;
      }
    }
    return account.normalBalance == ZarNormalBalance.debit
        ? debit - credit
        : credit - debit;
  }

  void _assertBankPathNonNegative(
    String accountId,
    DateTime asOf,
    BigInt debitAmount,
  ) {
    final points = <({DateTime at, BigInt delta})>[];
    final account = store.accounts[accountId];
    if (account == null) {
      throw const FormatException('حساب بانکی یافت نشد.');
    }
    for (final j in store.journals.values) {
      if (j.status != ZarJournalStatus.posted) continue;
      if (!store.isOperationalEvent(j.eventId) &&
          !store.isConfirmedEvent(j.eventId)) {
        continue;
      }
      var lineDebit = BigInt.zero;
      var lineCredit = BigInt.zero;
      for (final line in j.lines) {
        if (line.accountId != accountId) continue;
        lineDebit += line.debitToman;
        lineCredit += line.creditToman;
      }
      if (lineDebit == BigInt.zero && lineCredit == BigInt.zero) continue;
      final confirmed = store.isConfirmedEvent(j.eventId);
      if (!confirmed) {
        final reduces = account.normalBalance == ZarNormalBalance.debit
            ? lineCredit > BigInt.zero
            : lineDebit > BigInt.zero;
        if (!reduces) continue;
      }
      final signed = account.normalBalance == ZarNormalBalance.debit
          ? lineDebit - lineCredit
          : lineCredit - lineDebit;
      points.add((at: j.effectiveAt, delta: signed));
    }
    points.add((at: asOf, delta: -debitAmount));
    points.sort((a, b) => a.at.compareTo(b.at));
    var bal = BigInt.zero;
    for (final p in points) {
      bal += p.delta;
      if (bal < BigInt.zero) {
        throw const FormatException(
          'برداشت بانکی مانده مؤخر را منفی می‌کند؛ بیش‌برداشت مجاز نیست.',
        );
      }
    }
  }

  void _assertCashPathNonNegative(
    String cashboxId,
    DateTime asOf,
    BigInt debitAmount,
  ) {
    final points = <({DateTime at, BigInt delta})>[];
    for (final m in store.movements.values) {
      if (m.workspaceId != store.workspaceId) continue;
      if (m.cashboxId != cashboxId) continue;
      if (m.assetIdentity.key != 'currency:TOMAN') continue;
      if (m.ownership != ZarOwnershipKind.owned) continue;
      if (!store.isOperationalEvent(m.eventId)) continue;
      final delta = ZarExactDecimal.parseSigned(m.quantityDelta).unscaled;
      points.add((at: m.effectiveAt, delta: delta));
    }
    points.add((at: asOf, delta: -debitAmount));
    points.sort((a, b) => a.at.compareTo(b.at));
    var bal = BigInt.zero;
    for (final p in points) {
      bal += p.delta;
      if (bal < BigInt.zero) {
        throw const FormatException(
          'برداشت نقد مانده مؤخر را منفی می‌کند؛ بیش‌برداشت مجاز نیست.',
        );
      }
    }
  }

  void _assertNotBefore(DateTime current, DateTime? origin, String message) {
    if (origin != null && current.isBefore(origin)) {
      throw FormatException(message);
    }
  }

  DateTime _latestPresentation(DateTime? prior, DateTime next) =>
      prior == null || next.isAfter(prior) ? next : prior;

  ZarAccount _endpointAccount(String kind, String id) {
    if (kind == 'cashbox') {
      return store.requireRole(ZarAccountSystemRole.cashbox(id));
    }
    if (kind == 'bank') return _bankAccount(id);
    throw const FormatException('حساب مبدأ/مقصد نامعتبر است.');
  }

  ZarAccount _bankAccount(String bankAccountId) {
    final rec = store.e2hCatalog.banks[bankAccountId];
    if (rec == null || rec.workspaceId != store.workspaceId || !rec.active) {
      throw const FormatException('حساب بانکی در این فضای کاری یافت نشد.');
    }
    ZarE2hCoa.assertBankChild(store, bankAccountId);
    final account = store.requireRole(ZarAccountSystemRole.bank(bankAccountId));
    if (account.accountId != rec.accountId) {
      throw const FormatException('هویت حساب بانکی با نگاشت دفتر هم‌خوان نیست.');
    }
    return account;
  }

  String _requireBank(Map<String, Object?> payload) {
    final id = _req(payload, 'bankAccountId');
    _bankAccount(id);
    return id;
  }

  ZarE2hTransferRecord _requireTransfer(Map<String, Object?> payload) {
    final id = _req(payload, 'transferId');
    final found = store.e2hCatalog.transfers[id];
    if (found == null || found.workspaceId != store.workspaceId) {
      throw const FormatException('انتقال بانکی یافت نشد.');
    }
    return found;
  }

  ZarE2hPosCaptureRecord _requireCapture(Map<String, Object?> payload) {
    final id = _req(payload, 'captureId');
    final found = store.e2hCatalog.captures[id];
    if (found == null || found.workspaceId != store.workspaceId) {
      throw const FormatException('دریافت کارتخوان یافت نشد.');
    }
    return found;
  }

  ZarE2hCheckRecord _requireCheck(Map<String, Object?> payload) {
    final id = _req(payload, 'checkId');
    final found = store.e2hCatalog.checks[id];
    if (found == null || found.workspaceId != store.workspaceId) {
      throw const FormatException('چک یافت نشد.');
    }
    return found;
  }

  void _requireEvidence(Map<String, Object?> payload) {
    final ref = '${payload['evidenceRef'] ?? ''}'.trim();
    if (ref.isEmpty) {
      throw const FormatException('شاهد مالی تأییدشده الزامی است.');
    }
  }

  void _rejectFailedStatus(Map<String, Object?> payload) {
    final status = '${payload['status'] ?? payload['lifecycle'] ?? ''}'
        .trim()
        .toLowerCase();
    if (status == 'failed' ||
        status == 'rejected' ||
        payload['failedBeforeDebit'] == true ||
        '${payload['failedBeforeDebit']}'.toLowerCase() == 'true') {
      throw const FormatException(
        'وضعیت ناموفق شاهد خروج واقعی وجوه نیست و ثبت مالی ندارد.',
      );
    }
  }

  String _requireSourceDebitWitness(Map<String, Object?> payload) {
    final dedicated = '${payload['sourceDebitEvidenceRef'] ?? ''}'.trim();
    final kind = '${payload['evidenceKind'] ?? ''}'.trim().toLowerCase();
    final shared = '${payload['evidenceRef'] ?? ''}'.trim();
    final confirmed =
        payload['sourceDebitConfirmed'] == true ||
        '${payload['sourceDebitConfirmed']}'.toLowerCase() == 'true';
    final witness = dedicated.isNotEmpty
        ? dedicated
        : ((kind == 'sourcedebit' || kind == 'remittance') ? shared : '');
    if (witness.isEmpty || !confirmed) {
      throw const FormatException(
        'شاهد دستی خروج وجوه از مبدأ برای ثبت مالی انتقال الزامی است.',
      );
    }
    return witness;
  }

  void _assertTransferTerms(
    Map<String, Object?> payload,
    ZarE2hTransferRecord transfer,
    ZarAccountingEvent event,
  ) {
    final original = '${payload['originalEventId'] ?? ''}'.trim();
    if (original.isEmpty || original != transfer.initiationEventId) {
      throw const FormatException('پیوند رویداد اصلی انتقال الزامی است.');
    }
    void match(String key, String expected) {
      if (!payload.containsKey(key)) return;
      final got = '${payload[key] ?? ''}'.trim();
      if (got.isNotEmpty && got != expected) {
        throw const FormatException('شرایط تأیید با انتقال اصلی هم‌خوان نیست.');
      }
    }

    match('workspaceId', event.workspaceId);
    match('sourceKind', transfer.sourceKind);
    match('sourceId', transfer.sourceId);
    match('destinationKind', transfer.destinationKind);
    match('destinationId', transfer.destinationId);
    if (payload.containsKey('amountToman') &&
        '${payload['amountToman'] ?? ''}'.trim().isNotEmpty &&
        BigInt.parse('${payload['amountToman']}') != transfer.amountToman) {
      throw const FormatException('شرایط تأیید با انتقال اصلی هم‌خوان نیست.');
    }
  }

  String _kind(Object? raw) {
    final v = '${raw ?? ''}'.trim();
    if (v == 'cashbox' || v == 'bank' || v == 'transit') return v;
    throw const FormatException('نوع حساب انتقال باید صندوق یا بانک باشد.');
  }

  String _req(Map<String, Object?> payload, String key) {
    final v = '${payload[key] ?? ''}'.trim();
    if (v.isEmpty) throw FormatException('$key الزامی است.');
    return v;
  }

  BigInt _positive(Object? raw) {
    final v = BigInt.parse('$raw');
    if (v <= BigInt.zero) {
      throw const FormatException('مبلغ تومان باید مثبت باشد.');
    }
    return v;
  }

  BigInt _nonNegative(Object? raw) {
    final v = BigInt.parse('$raw');
    if (v < BigInt.zero) {
      throw const FormatException('کارمزد نمی‌تواند منفی باشد.');
    }
    return v;
  }

  ZarPhysicalAssetMovement _cashMove(
    ZarAccountingEvent event,
    String cashboxId,
    String delta,
  ) => ZarPhysicalAssetMovement(
    movementId: zarNewId('pam'),
    workspaceId: event.workspaceId,
    eventId: event.eventId,
    cashboxId: cashboxId,
    assetIdentity: ZarAssetIdentity.currency('TOMAN'),
    quantityDelta: delta,
    ownership: ZarOwnershipKind.owned,
    effectiveAt: event.effectiveAt,
  );

  ZarJournalEntry _journal(
    ZarAccountingEvent event,
    String documentNumber,
    List<ZarJournalLine> lines,
    String memo,
  ) => ZarJournalEntry(
    journalId: zarNewId('jrn'),
    workspaceId: event.workspaceId,
    eventId: event.eventId,
    documentNumber: documentNumber,
    effectiveAt: event.effectiveAt,
    createdAt: event.createdAt,
    periodId: store.openPeriod!.periodId,
    status: ZarJournalStatus.posted,
    policyVersion: store.policy.version,
    actorId: event.actorId,
    lines: lines,
    memo: memo,
  );

  ZarJournalLine _debit(
    String accountId,
    BigInt amount, {
    String? cashboxId,
    String? personId,
  }) => ZarJournalLine(
    lineId: zarNewId('jln'),
    accountId: accountId,
    debitToman: amount,
    creditToman: BigInt.zero,
    cashboxId: cashboxId,
    personId: personId,
  );

  ZarJournalLine _credit(
    String accountId,
    BigInt amount, {
    String? cashboxId,
    String? personId,
  }) => ZarJournalLine(
    lineId: zarNewId('jln'),
    accountId: accountId,
    debitToman: BigInt.zero,
    creditToman: amount,
    cashboxId: cashboxId,
    personId: personId,
  );
}
