import '../zar_domain_models.dart';
import '../zar_id_generator.dart';
import 'zar_account.dart';
import 'zar_accounting_event.dart';
import 'zar_accounting_feature_flags.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_asset_posting_validation.dart';
import 'zar_inventory_accounting.dart';
import 'zar_jewelry_piece.dart';
import 'zar_e2h_posting.dart';
import '../../data/local/zar_c4_trusted_atomic_authority.dart';
import 'zar_c4_noloss_policy.dart';
import 'zar_canonical_command.dart';
import 'zar_cost_basis.dart';
import 'zar_correction_posting.dart';
import 'zar_cost_layer_reconciliation.dart';
import 'zar_journal.dart';
import 'zar_manufactured_purchase_binding.dart';
import 'zar_manufactured_sale_binding.dart';
import 'zar_manufactured_tx14_posting.dart';
import 'zar_manufactured_tx14_reconstruct.dart';
import 'zar_tx16_conversion.dart';
import 'zar_tx16_conversion_posting.dart';
import 'zar_physical_movement.dart';
import 'zar_posting_receipt.dart';
import 'zar_trade_obligation.dart';

/// Command envelope for the central posting path.
class ZarPostAccountingCommand {
  ZarPostAccountingCommand({
    required this.workspaceId,
    required this.idempotencyKey,
    required this.actorId,
    required this.economicType,
    required this.effectiveAt,
    required this.payload,
  });

  final String workspaceId;
  final String idempotencyKey;
  final String actorId;
  final ZarSettlementEconomicType economicType;
  final DateTime effectiveAt;

  /// Structured payload — fingerprint is derived for idempotency.
  final Map<String, Object?> payload;

  String fingerprint() => ZarCanonicalAccountingCommand.fingerprint(
    workspaceId: workspaceId,
    economicType: economicType,
    effectiveAt: effectiveAt,
    payload: payload,
  );
}

/// Central posting engine — local authoritative rules for P1 slice.
class ZarPostAccountingEvent {
  ZarPostAccountingEvent(this.store);

  final ZarAccountingLedgerStore store;

  ZarPostingReceipt post(
    ZarPostAccountingCommand command, {
    Object? c4TrustedAtomicAuthority,
  }) {
    ZarAccountingFeatureFlags.assertWriterConfigurationLegal();
    store.assertWorkspace(command.workspaceId);
    store.assertFinancialPoster(command.actorId);
    if (ZarC4NoLossPolicy.isC4EconomicType(command.economicType)) {
      ZarC4NoLossPolicy.assertLabAuthorized(store);
      if (!zarIsC4TrustedAtomicAuthority(c4TrustedAtomicAuthority)) {
        throw const FormatException(
          'ارسال C4 فقط از مسیر اتمیک مخزن با پیوند محموله/سابقه مجاز است.',
        );
      }
    }

    final fingerprint = command.fingerprint();
    final existingId = store.idempotencyToEventId[command.idempotencyKey];
    if (existingId != null) {
      final priorFp = store.idempotencyFingerprint[command.idempotencyKey];
      if (priorFp != fingerprint) {
        throw const FormatException('کلید تکرار با محتوای متفاوت رد شد.');
      }
      // Replay of a committed key returns the original receipt even if the
      // covering period was locked afterwards.
      final event = store.events[existingId]!;
      final storedPayload = store.eventCommandPayloads[existingId] ?? const {};
      if (ZarTx16Conversion.isType(command.economicType) ||
          ZarTx16Conversion.isType(event.economicType) ||
          ZarTx16Conversion.looksLikeConversionPayload(storedPayload) ||
          ZarTx16Conversion.looksLikeConversionPayload(command.payload)) {
        if (event.economicType != command.economicType) {
          throw const FormatException(
            'طبقه‌بندی ذخیره‌شده تبدیل ارز با محتوای رویداد هم‌خوان نیست.',
          );
        }
        ZarTx16Conversion.requirePersistedIntegrity(store, event);
      }
      final replayObligation =
          '${storedPayload['obligationId'] ?? command.payload['obligationId'] ?? ''}'
              .trim();
      if (event.economicType == ZarSettlementEconomicType.collection &&
          ZarTx16Conversion.workspaceHasConversionLineage(store)) {
        ZarTx16Conversion.assertSnapshotIntegrity(store);
      } else if (event.economicType == ZarSettlementEconomicType.collection &&
          replayObligation.isNotEmpty &&
          ZarTx16Conversion.obligationTouchedByConversion(
            store: store,
            obligationId: replayObligation,
          )) {
        ZarTx16Conversion.assertSnapshotIntegrity(store);
      } else if (ZarTx16Conversion.workspaceHasConversionLineage(store) &&
          ZarTx16Conversion.isArAllocationType(event.economicType) &&
          event.economicType != ZarSettlementEconomicType.collection) {
        ZarTx16Conversion.assertSnapshotIntegrity(store);
      }
      return ZarPostingReceipt(
        event: event,
        journals: store.journals.values
            .where((j) => j.eventId == existingId)
            .toList(growable: false),
        movements: store.movements.values
            .where((m) => m.eventId == existingId)
            .toList(growable: false),
        obligationsCreated: store.obligations.values
            .where((o) => o.eventId == existingId)
            .toList(growable: false),
        obligationsUpdated: const [],
        costLayersUpserted: store.costLayers.values
            .where((c) => c.acquisitionEventId == existingId)
            .toList(growable: false),
        replayed: true,
        postedAt: event.createdAt,
      );
    }

    store.assertPeriodOpen(command.effectiveAt);
    store.ensureInventoryCoinRole();
    store.ensureInventorySilverRole();
    if (_commandTouchesJewelry(command) &&
        ZarAccountingFeatureFlags.jewelryFinancialPostingEnabled) {
      store.ensureInventoryJewelryRole();
      store.ensureJewelryRevenueAccount();
    }
    if (ZarManufacturedTx14Posting.enabled) {
      ZarManufacturedTx14Posting.rejectDeferredPostAcquisitionCost(
        command.payload,
      );
    }

    final now = DateTime.now().toUtc();
    final event = ZarAccountingEvent(
      eventId: zarNewId('aev'),
      workspaceId: command.workspaceId,
      idempotencyKey: command.idempotencyKey,
      economicType: command.economicType,
      effectiveAt: command.effectiveAt.toUtc(),
      createdAt: now,
      actorId: command.actorId,
      payloadFingerprint: fingerprint,
      sourceDealId: command.payload['dealId'] as String?,
      sourceSettlementId: command.payload['settlementId'] as String?,
      memo: command.payload['memo'] as String?,
    );

    final built = _buildEffects(event, command);

    // Atomic apply: validate journals first, then commit with rollback.
    for (final journal in built.journals) {
      store.assertDocumentNumberUnique(
        workspaceId: journal.workspaceId,
        periodId: journal.periodId,
        documentNumber: journal.documentNumber,
      );
      for (final line in journal.lines) {
        store.assertAccountPostable(line.accountId);
        store.assertLineDimensions(line);
      }
      if (journal.totalDebit != journal.totalCredit) {
        throw const FormatException('سند نامتوازن رد شد.');
      }
    }

    final snapshot = store.exportSnapshot();
    try {
      store.events[event.eventId] = event;
      // In-memory / lab posts are confirmed until a persistence layer marks
      // them provisional (or rejected/conflict after sync).
      store.eventSyncStatus[event.eventId] =
          ZarAccountingLedgerStore.syncAcknowledged;
      store.idempotencyToEventId[command.idempotencyKey] = event.eventId;
      store.idempotencyFingerprint[command.idempotencyKey] = fingerprint;
      for (final j in built.journals) {
        store.journals[j.journalId] = j;
      }
      for (final m in built.movements) {
        store.movements[m.movementId] = m;
      }
      for (final o in built.obligationsCreated) {
        store.obligations[o.obligationId] = o;
        // A payable or receivable recognized and settled in the same event is
        // stored already reduced. The scope contract needs that settlement as
        // a fulfilment, the same as a later update.
        final original = ZarExactDecimal.parse(o.originalQuantity);
        final remaining = ZarExactDecimal.parse(o.remainingQuantity);
        final fulfilled = original.add(
          ZarExactDecimal.parseSigned('-${remaining.toString()}'),
        );
        final reverseRestore = fulfilled.unscaled < BigInt.zero;
        if (fulfilled.unscaled > BigInt.zero || reverseRestore) {
          store.obligationFulfilments.add(
            ZarObligationFulfilment(
              fulfilmentId: zarNewId('ful'),
              obligationId: o.obligationId,
              workspaceId: o.workspaceId,
              eventId: event.eventId,
              quantity: (reverseRestore
                      ? remaining.add(
                          ZarExactDecimal.parseSigned('-${original.toString()}'),
                        )
                      : fulfilled)
                  .toString(),
              at: event.effectiveAt,
              before: original.toString(),
              after: remaining.toString(),
            ),
          );
        }
      }
      for (final o in built.obligationsUpdated) {
        final prior = store.obligations[o.obligationId];
        if (prior != null) {
          final before = ZarExactDecimal.parse(prior.remainingQuantity);
          final after = ZarExactDecimal.parse(o.remainingQuantity);
          final fulfilled = before.add(
            ZarExactDecimal.parseSigned('-${after.toString()}'),
          );
          final reverseRestore = fulfilled.unscaled < BigInt.zero;
          if (fulfilled.unscaled > BigInt.zero || reverseRestore) {
            store.obligationFulfilments.add(
              ZarObligationFulfilment(
                fulfilmentId: zarNewId('ful'),
                obligationId: o.obligationId,
                workspaceId: o.workspaceId,
                eventId: event.eventId,
                quantity: (reverseRestore
                        ? after.add(
                            ZarExactDecimal.parseSigned('-${before.toString()}'),
                          )
                        : fulfilled)
                    .toString(),
                at: event.effectiveAt,
                before: before.toString(),
                after: after.toString(),
              ),
            );
          }
        }
        store.obligations[o.obligationId] = o;
      }
      for (final layer in built.costLayersUpserted) {
        store.costLayers[layer.layerId] = layer;
      }
      store.rememberEventPayloadAuthority(event.eventId, command.payload);
      final booking = ZarManufacturedTx14Booking.captureFromReceipt(
        event: event,
        payload: command.payload,
        journals: built.journals,
        movements: built.movements,
        obligationsUpdated: built.obligationsUpdated,
        accounts: store.accounts.values,
        obligation:
            store.obligations['${command.payload['obligationId'] ?? ''}'],
      );
      if (booking != null) {
        store.eventTx14Bookings[event.eventId] = booking;
      }
      if (debugFailAfterPartialWrite) {
        throw const FormatException('شبیه‌سازی شکست نوشتن اتمی');
      }
      final cogsValidZero = built.journals.any(
        (j) => (j.memo ?? '').contains('cogs:validZero'),
      );
      store.audits.add(
        ZarAuditEvent(
          auditId: zarNewId('aud'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          actorId: event.actorId,
          action: 'post',
          at: now,
          detail: cogsValidZero
              ? '${event.economicType.name};cogs:validZero'
              : event.economicType.name,
        ),
      );
    } catch (e) {
      store.restoreSnapshot(snapshot);
      rethrow;
    }

    return ZarPostingReceipt(
      event: event,
      journals: built.journals,
      movements: built.movements,
      obligationsCreated: built.obligationsCreated,
      obligationsUpdated: built.obligationsUpdated,
      costLayersUpserted: built.costLayersUpserted,
      replayed: false,
      postedAt: now,
    );
  }

  /// Test-only hook: when true, commit throws after partial map writes so
  /// callers can assert snapshot rollback. Never enable in production paths.
  bool debugFailAfterPartialWrite = false;

  /// Posts a reversing journal for [original] with an independent effective date.
  /// Does not invent physical returns — only GL mirror reverse.
  ZarPostingReceipt postJournalReversal({
    required ZarJournalEntry original,
    required String actorId,
    required DateTime effectiveAt,
    required String idempotencyKey,
    required String reason,
  }) {
    final reverseLines = original.lines
        .map(
          (l) => ZarJournalLine(
            lineId: zarNewId('jl'),
            accountId: l.accountId,
            debitToman: l.creditToman,
            creditToman: l.debitToman,
            personId: l.personId,
            cashboxId: l.cashboxId,
            branchId: l.branchId,
            assetIdentityKey: l.assetIdentityKey,
            quantity: l.quantity,
            originalCurrencyCode: l.originalCurrencyCode,
            valuationRate: l.valuationRate,
            valuationDate: l.valuationDate,
            valuationBasis: l.valuationBasis,
            sourceDocumentId: l.sourceDocumentId,
            memo: l.memo,
          ),
        )
        .toList(growable: false);

    // reverseLines computed only to validate original is reversible; engine
    // re-derives from the stored journal (never trusts client lines).
    if (reverseLines.isEmpty) {
      throw const FormatException('سند اصلی خط قابل ابطال ندارد.');
    }
    return post(
      ZarPostAccountingCommand(
        workspaceId: original.workspaceId,
        idempotencyKey: idempotencyKey,
        actorId: actorId,
        economicType: ZarSettlementEconomicType.adjustment,
        effectiveAt: effectiveAt,
        payload: {
          'kind': 'journal_reversal',
          'reversesJournalId': original.journalId,
          'documentNumber': 'REV-${original.documentNumber}',
          'reason': reason,
          'memo': 'ابطال سند ${original.documentNumber};reason=$reason',
        },
      ),
    );
  }

  _BuiltEffects _buildEffects(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    switch (command.economicType) {
      case ZarSettlementEconomicType.opening:
        return _openingCapital(event, command);
      case ZarSettlementEconomicType.contribution:
        return _ownerContribution(event, command);
      case ZarSettlementEconomicType.withdrawal:
        return _ownerWithdrawal(event, command);
      case ZarSettlementEconomicType.expense:
        return _expense(event, command);
      case ZarSettlementEconomicType.transfer:
        return _transfer(event, command);
      case ZarSettlementEconomicType.collection:
        return _collection(event, command);
      case ZarSettlementEconomicType.deposit:
        return _deposit(event, command);
      case ZarSettlementEconomicType.payablePayment:
        return _payablePayment(event, command);
      case ZarSettlementEconomicType.delivery:
        return _physicalDelivery(event, command);
      case ZarSettlementEconomicType.tradeAgreement:
        return _tradeAgreement(event, command);
      case ZarSettlementEconomicType.customerAdvance:
        return _customerAdvance(event, command);
      case ZarSettlementEconomicType.supplierPrepayment:
        return _supplierPrepayment(event, command);
      case ZarSettlementEconomicType.depositRefund:
        return _depositRefund(event, command);
      case ZarSettlementEconomicType.openingInventory:
        return _openingInventory(event, command);
      case ZarSettlementEconomicType.openingReceivable:
        return _openingReceivable(event, command);
      case ZarSettlementEconomicType.openingPayable:
        return _openingPayable(event, command);
      case ZarSettlementEconomicType.adjustment:
        return _journalReversalAdjustment(event, command);
      case ZarSettlementEconomicType.saleReturn:
        return _fromCorrection(
          ZarCorrectionPosting.saleReturn(
            store: store,
            event: event,
            payload: command.payload,
          ),
        );
      case ZarSettlementEconomicType.purchaseReturn:
        return _fromCorrection(
          ZarCorrectionPosting.purchaseReturn(
            store: store,
            event: event,
            payload: command.payload,
          ),
        );
      case ZarSettlementEconomicType.agreementCancellation:
        return _fromCorrection(
          ZarCorrectionPosting.cancelAgreement(
            store: store,
            event: event,
            payload: command.payload,
          ),
        );
      case ZarSettlementEconomicType.manualJournal:
        return _fromCorrection(
          ZarCorrectionPosting.manualJournal(
            store: store,
            event: event,
            payload: command.payload,
          ),
        );
      case ZarSettlementEconomicType.physicalTransformation:
        return _physicalTransformation(event, command);
      case ZarSettlementEconomicType.physicalTransformationReversal:
        return _physicalTransformationReversal(event, command);
      case ZarSettlementEconomicType.bankAccountRegister:
      case ZarSettlementEconomicType.bankOpening:
      case ZarSettlementEconomicType.bankTransferInitiate:
      case ZarSettlementEconomicType.bankTransferConfirm:
      case ZarSettlementEconomicType.bankTransferReturn:
      case ZarSettlementEconomicType.posCapture:
      case ZarSettlementEconomicType.posSettlement:
      case ZarSettlementEconomicType.posCancel:
      case ZarSettlementEconomicType.checkReceive:
      case ZarSettlementEconomicType.checkIssue:
      case ZarSettlementEconomicType.checkPresent:
      case ZarSettlementEconomicType.checkCollect:
      case ZarSettlementEconomicType.checkPay:
      case ZarSettlementEconomicType.checkCancel:
      case ZarSettlementEconomicType.checkReturn:
        final e2h = ZarE2hPosting(store).build(event, command);
        return _BuiltEffects(
          journals: e2h.journals,
          movements: e2h.movements,
          obligationsCreated: e2h.obligationsCreated,
          obligationsUpdated: e2h.obligationsUpdated,
        );
      case ZarSettlementEconomicType.fxArConversionAgreement:
      case ZarSettlementEconomicType.fxArConversionReceipt:
      case ZarSettlementEconomicType.fxArConversionReceiptReversal:
        final tx16 = ZarTx16ConversionPosting(store).build(event, command);
        return _BuiltEffects(
          journals: tx16.journals,
          movements: tx16.movements,
          obligationsCreated: tx16.obligationsCreated,
          obligationsUpdated: tx16.obligationsUpdated,
          costLayersUpserted: tx16.costLayersUpserted,
        );
      default:
        throw FormatException(
          'نوع اقتصادی پشتیبانی نمی‌شود: ${command.economicType.name}',
        );
    }
  }

  /// A GL mirror is safe only for an independent manual journal that did not
  /// post a movement, obligation, fulfilment, or cost layer. Opening cash and
  /// cash expense are not exceptions: both move physical TOMAN.
  bool _journalOnlyReversalAllowed(ZarAccountingEvent source) {
    if (source.economicType != ZarSettlementEconomicType.manualJournal) {
      return false;
    }
    final id = source.eventId;
    if (store.movements.values.any((m) => m.eventId == id)) return false;
    if (store.obligations.values.any((o) => o.eventId == id)) return false;
    if (store.obligationFulfilments.any((f) => f.eventId == id)) return false;
    if (store.costLayers.values.any((l) => l.acquisitionEventId == id)) {
      return false;
    }
    return true;
  }

  static String? _reasonFromMemo(String memo) {
    for (final part in memo.split(';')) {
      if (part.startsWith('reason=')) {
        final value = part.substring('reason='.length).trim();
        if (value.isNotEmpty) return value;
      }
    }
    return null;
  }

  _BuiltEffects _fromCorrection(ZarCorrectionEffects effects) {
    return _BuiltEffects(
      journals: effects.journals,
      movements: effects.movements,
      obligationsCreated: effects.obligationsCreated,
      obligationsUpdated: effects.obligationsUpdated,
      costLayersUpserted: effects.costLayersUpserted,
    );
  }

  _BuiltEffects _journalReversalAdjustment(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    if (command.payload['kind'] != 'journal_reversal') {
      throw const FormatException('تعدیل پشتیبانی‌نشده در P1.');
    }
    // Client-authored lines are ignored — engine derives reverse lines.
    if (command.payload.containsKey('lines')) {
      throw const FormatException(
        'خطوط ابطال باید از سند اصلی استخراج شوند، نه از کلاینت.',
      );
    }
    final reversesId = command.payload['reversesJournalId']! as String;
    final original = store.journals[reversesId];
    if (original == null) {
      throw const FormatException('سند اصلی برای ابطال یافت نشد.');
    }
    if (original.workspaceId != store.workspaceId) {
      throw const FormatException('ابطال بین فضای کاری مجاز نیست.');
    }
    final already = store.journals.values.any(
      (j) =>
          j.reversesJournalId == reversesId &&
          j.status == ZarJournalStatus.posted,
    );
    if (already) {
      throw const FormatException('این سند قبلاً ابطال شده است.');
    }
    final reason = (command.payload['reason'] as String?)?.trim();
    final memo = command.payload['memo'] as String? ?? '';
    final auditedReason = (reason != null && reason.isNotEmpty)
        ? reason
        : _reasonFromMemo(memo);
    if (auditedReason == null) {
      throw const FormatException(
        'ابطال سند بدون دلیل قابل‌رسی قابل ثبت نیست.',
      );
    }
    final source = store.events[original.eventId];
    if (source == null || source.workspaceId != store.workspaceId) {
      throw const FormatException('رویداد سند اصلی برای ابطال یافت نشد.');
    }
    final sourceStatus = store.eventSyncStatus[source.eventId];
    if (sourceStatus != ZarAccountingLedgerStore.syncAcknowledged &&
        sourceStatus != ZarAccountingLedgerStore.syncProvisional) {
      throw const FormatException(
        'وضعیت رویداد اصلی برای ابطال دفتری قابل‌اتکا نیست.',
      );
    }
    if (event.effectiveAt.isBefore(source.effectiveAt)) {
      throw const FormatException(
        'تاریخ ابطال نمی‌تواند قبل از تاریخ مؤثر سند اصلی باشد.',
      );
    }
    if (!_journalOnlyReversalAllowed(source)) {
      throw const FormatException(
        'این سند اثر موجودی، صندوق، تعهد یا بها دارد؛ '
        'ابطال دفتری به‌تنهایی مجاز نیست و باید از برگشت یا اصلاح اقتصادی استفاده شود.',
      );
    }
    final lines = original.lines
        .map(
          (l) => ZarJournalLine(
            lineId: zarNewId('jl'),
            accountId: l.accountId,
            debitToman: l.creditToman,
            creditToman: l.debitToman,
            personId: l.personId,
            cashboxId: l.cashboxId,
            branchId: l.branchId,
            assetIdentityKey: l.assetIdentityKey,
            quantity: l.quantity,
            originalCurrencyCode: l.originalCurrencyCode,
            valuationRate: l.valuationRate,
            valuationDate: l.valuationDate,
            valuationBasis: l.valuationBasis,
            sourceDocumentId: l.sourceDocumentId,
            memo: l.memo,
          ),
        )
        .toList(growable: false);
    // Original stays posted so as-of reports before the reversal effective
    // date still show historical truth; the reversing JE nets after its date.
    final journal = _journal(
      event: event,
      documentNumber:
          (command.payload['documentNumber'] as String?) ??
          'REV-${original.documentNumber}',
      lines: lines,
      memo:
          command.payload['memo'] as String? ??
          'ابطال سند ${original.documentNumber}',
      reversesJournalId: reversesId,
    );
    return _BuiltEffects(
      journals: [journal],
      movements: const [],
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  _BuiltEffects _openingCapital(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final amount = _requirePositiveToman(command.payload['amountToman']);
    final cashboxId = command.payload['cashboxId']! as String;
    final cash = store.requireRole(ZarAccountSystemRole.cashbox(cashboxId));
    final capital = store.requireRole(ZarAccountSystemRole.capital);
    final journal = _journal(
      event: event,
      documentNumber: 'OPEN-${event.eventId}',
      lines: [
        _debit(cash.accountId, amount, cashboxId: cashboxId),
        _credit(capital.accountId, amount),
      ],
      memo: 'افتتاحیه سرمایه نقدی',
    );
    final movement = ZarPhysicalAssetMovement(
      movementId: zarNewId('pam'),
      workspaceId: event.workspaceId,
      eventId: event.eventId,
      cashboxId: cashboxId,
      assetIdentity: ZarAssetIdentity.currency('TOMAN'),
      quantityDelta: amount.toString(),
      ownership: ZarOwnershipKind.owned,
      effectiveAt: event.effectiveAt,
    );
    return _BuiltEffects(
      journals: [journal],
      movements: [movement],
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  /// Owner cash contribution — increases capital, never revenue.
  _BuiltEffects _ownerContribution(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final amount = _requirePositiveToman(command.payload['amountToman']);
    final cashboxId = command.payload['cashboxId']! as String;
    final cash = store.requireRole(ZarAccountSystemRole.cashbox(cashboxId));
    final capital = store.requireRole(ZarAccountSystemRole.capital);
    final journal = _journal(
      event: event,
      documentNumber: 'CONT-${event.eventId}',
      lines: [
        _debit(cash.accountId, amount, cashboxId: cashboxId),
        _credit(capital.accountId, amount),
      ],
      memo: 'آورده مالک',
    );
    final movement = ZarPhysicalAssetMovement(
      movementId: zarNewId('pam'),
      workspaceId: event.workspaceId,
      eventId: event.eventId,
      cashboxId: cashboxId,
      assetIdentity: ZarAssetIdentity.currency('TOMAN'),
      quantityDelta: amount.toString(),
      ownership: ZarOwnershipKind.owned,
      effectiveAt: event.effectiveAt,
    );
    return _BuiltEffects(
      journals: [journal],
      movements: [movement],
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  /// Owner cash withdrawal — drawings, never operating expense.
  _BuiltEffects _ownerWithdrawal(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final amount = _requirePositiveToman(command.payload['amountToman']);
    final cashboxId = command.payload['cashboxId']! as String;
    final cash = store.requireRole(ZarAccountSystemRole.cashbox(cashboxId));
    final drawings = store.requireRole(ZarAccountSystemRole.drawings);
    final journal = _journal(
      event: event,
      documentNumber: 'DRAW-${event.eventId}',
      lines: [
        _debit(drawings.accountId, amount),
        _credit(cash.accountId, amount, cashboxId: cashboxId),
      ],
      memo: 'برداشت مالک',
    );
    final movement = ZarPhysicalAssetMovement(
      movementId: zarNewId('pam'),
      workspaceId: event.workspaceId,
      eventId: event.eventId,
      cashboxId: cashboxId,
      assetIdentity: ZarAssetIdentity.currency('TOMAN'),
      quantityDelta: '-$amount',
      ownership: ZarOwnershipKind.owned,
      effectiveAt: event.effectiveAt,
    );
    return _BuiltEffects(
      journals: [journal],
      movements: [movement],
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  bool _commandTouchesJewelry(ZarPostAccountingCommand command) {
    bool jewelryKey(Object? raw) =>
        '${raw ?? ''}'.trim().startsWith(ZarAssetIdentity.jewelryPiecePrefix);
    if ('${command.payload['assetType'] ?? ''}'.trim().toLowerCase() ==
        'jewelry') {
      return true;
    }
    if (jewelryKey(command.payload['assetIdentityKey'])) return true;
    if (jewelryKey(command.payload['jewelryPieceId'])) return true;
    final pieceId = '${command.payload['pieceId'] ?? ''}'.trim();
    final assetKey = '${command.payload['assetIdentityKey'] ?? ''}'.trim();
    if (pieceId.isNotEmpty &&
        (jewelryKey(assetKey) ||
            jewelryKey('${command.payload['jewelryPieceId'] ?? ''}') ||
            '${command.payload['assetLabel'] ?? ''}' == 'جواهر')) {
      return true;
    }
    final obligationId = '${command.payload['obligationId'] ?? ''}'.trim();
    if (obligationId.isNotEmpty) {
      final obligation = store.obligations[obligationId];
      if (obligation != null && obligation.assetIdentity.isJewelryPiece) {
        return true;
      }
    }
    final originalId = '${command.payload['originalEventId'] ?? ''}'.trim();
    if (originalId.isNotEmpty) {
      for (final movement in store.movements.values) {
        if (movement.eventId == originalId &&
            movement.assetIdentity.isJewelryPiece) {
          return true;
        }
      }
    }
    return false;
  }

  void _assertNewCoinInventoryAllowed(ZarAssetIdentity asset) {
    if (asset.assetType == ZarAssetType.jewelry) {
      ZarAccountingFeatureFlags.assertJewelryFinancialPostingAllowed(
        asset,
        actionFa: 'موجودی جواهر',
      );
      ZarJewelryIdentityGate.requireStructural(asset);
      store.ensureInventoryJewelryRole();
      store.ensureJewelryRevenueAccount();
      if (store.historicalJewelryCarryingOnGoldUnproven()) {
        throw const FormatException(
          'بهای تاریخی جواهر روی حساب ۱۴۰۰ قابل اثبات نیست؛ ثبت موجودی جواهر جدید مسدود است.',
        );
      }
      return;
    }
    if (asset.assetType == ZarAssetType.silver) {
      ZarSilverIdentityGate.requireStructural(asset);
      if (store.historicalSilverCarryingOnGoldUnproven()) {
        throw const FormatException(
          'بهای تاریخی نقره روی حساب ۱۴۰۰ قابل اثبات نیست؛ ثبت موجودی نقره جدید مسدود است.',
        );
      }
      return;
    }
    if (asset.assetType != ZarAssetType.coin) return;
    ZarCoinIdentityGate.requireStructural(asset);
    if (store.historicalCoinCarryingOnGoldUnproven()) {
      throw const FormatException(
        'بهای تاریخی سکه روی حساب ۱۴۰۰ قابل اثبات نیست؛ ثبت موجودی سکه جدید مسدود است.',
      );
    }
  }

  /// Resolve revenue CoA by asset identity (do not lump FX into gold sales).
  ZarAccount _revenueAccountForAsset(ZarAssetIdentity asset) {
    final preferredCode = switch (asset.assetType) {
      ZarAssetType.currency => '4400',
      ZarAssetType.silver => '4200',
      ZarAssetType.coin => '4300',
      ZarAssetType.gold => '4100',
      ZarAssetType.manufacturedGold => '4100',
      ZarAssetType.jewelry => '4600',
    };
    for (final a in store.accounts.values) {
      if (a.workspaceId == store.workspaceId &&
          a.code == preferredCode &&
          a.postingAllowed) {
        if (asset.assetType == ZarAssetType.jewelry) {
          if (a.accountId != 'acct-4600' ||
              a.accountType != ZarAccountType.revenue ||
              a.normalBalance != ZarNormalBalance.credit ||
              a.name.trim() != 'فروش جواهر') {
            throw const FormatException(
              'حساب فروش جواهر ۴۶۰۰ ناسازگار است؛ ثبت مسدود شد.',
            );
          }
        }
        return a;
      }
    }
    if (asset.assetType == ZarAssetType.jewelry) {
      throw const FormatException(
        'حساب فروش جواهر ۴۶۰۰ در دسترس نیست؛ سقوط به فروش طلا/ارز/اجرت مجاز نیست.',
      );
    }
    return store.requireRole(ZarAccountSystemRole.revenueSales);
  }

  _BuiltEffects _expense(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final amount = _requirePositiveToman(command.payload['amountToman']);
    final cashboxId = command.payload['cashboxId']! as String;
    final cash = store.requireRole(ZarAccountSystemRole.cashbox(cashboxId));
    final expense = store.requireRole(ZarAccountSystemRole.expenseOperating);
    final journal = _journal(
      event: event,
      documentNumber: 'EXP-${event.eventId}',
      lines: [
        _debit(expense.accountId, amount),
        _credit(cash.accountId, amount, cashboxId: cashboxId),
      ],
      memo: 'هزینه عملیاتی',
    );
    final movement = ZarPhysicalAssetMovement(
      movementId: zarNewId('pam'),
      workspaceId: event.workspaceId,
      eventId: event.eventId,
      cashboxId: cashboxId,
      assetIdentity: ZarAssetIdentity.currency('TOMAN'),
      quantityDelta: '-$amount',
      ownership: ZarOwnershipKind.owned,
      effectiveAt: event.effectiveAt,
    );
    return _BuiltEffects(
      journals: [journal],
      movements: [movement],
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  _BuiltEffects _transfer(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final fromId = command.payload['fromCashboxId']! as String;
    final toId = command.payload['toCashboxId']! as String;
    if (fromId == toId) {
      throw const FormatException('انتقال داخل یک صندوق مجاز نیست.');
    }
    final group = zarNewId('xfer');
    final assetKey = command.payload['assetIdentityKey'] as String?;
    final qtyRaw = command.payload['quantity'] as String?;

    // Multi-asset physical transfer (gold/USD/…). Not a sale — no P&L.
    if (assetKey != null &&
        assetKey != 'currency:TOMAN' &&
        qtyRaw != null &&
        qtyRaw.trim().isNotEmpty) {
      final asset = ZarAssetIdentity.parse(assetKey);
      ZarAccountingFeatureFlags.assertManufacturedFinancialPostingAllowed(
        asset,
        actionFa: 'انتقال',
      );
      ZarAccountingFeatureFlags.assertJewelryFinancialPostingAllowed(
        asset,
        actionFa: 'انتقال جواهر',
      );
      final qty = qtyRaw.trim();
      if (asset.isJewelryPiece) {
        ZarJewelryIdentityGate.requireStructural(asset);
        if (ZarExactDecimal.parse(qty).toString() != '1') {
          throw const FormatException(
            'انتقال قطعه جواهر فقط با تعداد دقیقاً ۱ مجاز است.',
          );
        }
        final catalog = store.jewelryCatalog.require(
          asset.jewelryPieceId ?? '',
        );
        if (!catalog.active || catalog.ownership != ZarOwnershipKind.owned) {
          throw const FormatException(
            'انتقال فقط برای قطعه جواهر مالک‌شده فعال مجاز است.',
          );
        }
        if (catalog.cashboxId.trim() != fromId.trim()) {
          throw const FormatException(
            'صندوق مبدأ انتقال با مکان فعلی قطعه هم‌خوان نیست.',
          );
        }
      }
      ZarExactDecimal.parse(qty);
      final available = store.cashboxQuantity(
        cashboxId: fromId,
        identity: asset,
        ownershipFilter: ZarOwnershipKind.owned,
      );
      final headroom = ZarExactDecimal.parse(
        available,
      ).add(ZarExactDecimal.parseSigned('-$qty'));
      if (headroom.unscaled < BigInt.zero) {
        throw FormatException(
          'موجودی فیزیکی صندوق مبدأ کافی نیست (موجود: $available، درخواست: $qty).',
        );
      }
      if (asset.isJewelryPiece) {
        final catalog = store.jewelryCatalog.require(
          asset.jewelryPieceId ?? '',
        );
        store.jewelryCatalog.upsert(catalog.copyWith(cashboxId: toId));
      }
      return _BuiltEffects(
        journals: const [],
        movements: [
          ZarPhysicalAssetMovement(
            movementId: zarNewId('pam'),
            workspaceId: event.workspaceId,
            eventId: event.eventId,
            cashboxId: fromId,
            assetIdentity: asset,
            quantityDelta: '-$qty',
            ownership: ZarOwnershipKind.owned,
            effectiveAt: event.effectiveAt,
            transferGroupId: group,
          ),
          ZarPhysicalAssetMovement(
            movementId: zarNewId('pam'),
            workspaceId: event.workspaceId,
            eventId: event.eventId,
            cashboxId: toId,
            assetIdentity: asset,
            quantityDelta: qty,
            ownership: ZarOwnershipKind.owned,
            effectiveAt: event.effectiveAt,
            transferGroupId: group,
          ),
        ],
        obligationsCreated: const [],
        obligationsUpdated: const [],
      );
    }

    final amount = _requirePositiveToman(command.payload['amountToman']);
    final from = store.requireRole(ZarAccountSystemRole.cashbox(fromId));
    final to = store.requireRole(ZarAccountSystemRole.cashbox(toId));
    final availableCash = store.cashboxQuantity(
      cashboxId: fromId,
      identity: ZarAssetIdentity.currency('TOMAN'),
      ownershipFilter: ZarOwnershipKind.owned,
    );
    final cashHeadroom = ZarExactDecimal.parse(
      availableCash,
    ).add(ZarExactDecimal.parseSigned('-$amount'));
    if (cashHeadroom.unscaled < BigInt.zero) {
      throw FormatException(
        'موجودی نقد صندوق مبدأ کافی نیست (موجود: $availableCash).',
      );
    }
    final journal = _journal(
      event: event,
      documentNumber: 'XFER-${event.eventId}',
      lines: [
        _debit(to.accountId, amount, cashboxId: toId),
        _credit(from.accountId, amount, cashboxId: fromId),
      ],
      memo: 'انتقال داخلی صندوق',
    );
    return _BuiltEffects(
      journals: [journal],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: fromId,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          quantityDelta: '-$amount',
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
          transferGroupId: group,
        ),
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: toId,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          quantityDelta: amount.toString(),
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
          transferGroupId: group,
        ),
      ],
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  /// Opening AR then collections reduce receivable — never invent payable.
  _BuiltEffects _collection(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final amount = _requirePositiveToman(command.payload['amountToman']);
    final cashboxId = command.payload['cashboxId']! as String;
    final personId = command.payload['personId']! as String;
    final obligationId = command.payload['obligationId'] as String?;

    final ZarTradeObligation target;
    if (obligationId != null) {
      final found = store.obligations[obligationId];
      if (found == null) {
        throw const FormatException('تعهد هدف یافت نشد.');
      }
      _assertCollectionTarget(
        target: found,
        workspaceId: event.workspaceId,
        personId: personId,
        effectiveAt: event.effectiveAt,
      );
      target = found;
    } else {
      final open = store.obligations.values
          .where(
            (o) =>
                o.workspaceId == event.workspaceId &&
                o.personId == personId &&
                o.direction == ZarObligationDirection.receive &&
                o.assetIdentity.key == 'currency:TOMAN' &&
                o.isRecognizedReceivable &&
                o.isOpen,
          )
          .toList();
      if (open.length == 1) {
        target = open.first;
      } else if (open.isEmpty) {
        throw const FormatException(
          'طلب شناسایی‌شده برای وصول یافت نشد (تعهد اجرایی فروش ≠ AR).',
        );
      } else {
        throw const FormatException(
          'چند تعهد باز؛ obligationId صریح الزامی است.',
        );
      }
    }
    if (!target.isRecognizedReceivable) {
      throw const FormatException(
        'وصول فقط روی حساب دریافتنی شناسایی‌شده مجاز است.',
      );
    }
    if (ZarTx16Conversion.obligationTouchedByConversion(
      store: store,
      obligationId: target.obligationId,
    )) {
      ZarTx16Conversion.assertCurrentObligationState(
        store: store,
        obligationId: target.obligationId,
      );
    }
    final remaining = BigInt.parse(target.remainingQuantity);
    if (amount > remaining) {
      throw const FormatException('مبلغ وصول از مانده طلب بیشتر است.');
    }
    final nextRemaining = remaining - amount;
    final updated = target.copyWithRemaining(
      nextRemaining.toString(),
      closedAt: nextRemaining == BigInt.zero ? event.effectiveAt : null,
    );

    final cash = store.requireRole(ZarAccountSystemRole.cashbox(cashboxId));
    final ar = store.requireRole(ZarAccountSystemRole.arControl);
    final journal = _journal(
      event: event,
      documentNumber: 'COL-${event.eventId}',
      lines: [
        _debit(
          cash.accountId,
          amount,
          cashboxId: cashboxId,
          personId: personId,
        ),
        _credit(ar.accountId, amount, personId: personId),
      ],
      memo: 'وصول طلب',
    );
    return _BuiltEffects(
      journals: [journal],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          quantityDelta: amount.toString(),
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
      ],
      obligationsCreated: const [],
      obligationsUpdated: [updated],
    );
  }

  _BuiltEffects _deposit(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final amount = _requirePositiveToman(command.payload['amountToman']);
    final cashboxId = command.payload['cashboxId']! as String;
    final personId = command.payload['personId']! as String;
    final cash = store.requireRole(ZarAccountSystemRole.cashbox(cashboxId));
    final deposits = store.requireRole(ZarAccountSystemRole.customerDeposits);
    final journal = _journal(
      event: event,
      documentNumber: 'DEP-${event.eventId}',
      lines: [
        _debit(
          cash.accountId,
          amount,
          cashboxId: cashboxId,
          personId: personId,
        ),
        _credit(deposits.accountId, amount, personId: personId),
      ],
      memo: 'ودیعه مشتری',
    );
    final obligation = ZarTradeObligation(
      obligationId: zarNewId('tob'),
      workspaceId: event.workspaceId,
      eventId: event.eventId,
      personId: personId,
      direction: ZarObligationDirection.deliver,
      assetIdentity: ZarAssetIdentity.currency('TOMAN'),
      originalQuantity: amount.toString(),
      remainingQuantity: amount.toString(),
      unitLabel: 'TOMAN',
      openedAt: event.effectiveAt,
      economicKind: ZarObligationEconomicKind.customerDeposit,
    );
    return _BuiltEffects(
      journals: [journal],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          quantityDelta: amount.toString(),
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
      ],
      obligationsCreated: [obligation],
      obligationsUpdated: const [],
    );
  }

  /// Pay down recognized AP — never invent AP from client boolean.
  /// For executory monetary legs, use supplierPrepayment instead.
  _BuiltEffects _payablePayment(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final amount = _requirePositiveToman(command.payload['amountToman']);
    final cashboxId = command.payload['cashboxId']! as String;
    final personId = command.payload['personId']! as String;
    final obligationId = command.payload['obligationId'] as String?;
    ZarTradeObligation? target;
    if (obligationId != null) {
      target = store.obligations[obligationId];
    } else {
      final open = store.obligations.values
          .where(
            (o) =>
                o.workspaceId == event.workspaceId &&
                o.personId == personId &&
                o.direction == ZarObligationDirection.deliver &&
                o.assetIdentity.key == 'currency:TOMAN' &&
                o.isRecognizedPayable &&
                o.isOpen,
          )
          .toList();
      if (open.length == 1) target = open.first;
      if (open.length > 1) {
        throw const FormatException(
          'چند بدهی باز؛ obligationId صریح الزامی است.',
        );
      }
    }
    if (target == null || !target.isOpen) {
      throw const FormatException('بدهی شناسایی‌شده برای پرداخت یافت نشد.');
    }
    if (target.personId != personId ||
        target.workspaceId != event.workspaceId) {
      throw const FormatException('تعهد پرداختنی با شخص/فضا هم‌خوان نیست.');
    }
    if (!target.isRecognizedPayable) {
      throw const FormatException(
        'پرداخت بدهی فقط روی AP شناسایی‌شده؛ برای پیش‌پرداخت از supplierPrepayment استفاده کنید.',
      );
    }
    final remaining = BigInt.parse(target.remainingQuantity);
    if (amount > remaining) {
      throw const FormatException('مبلغ پرداخت از مانده بدهی بیشتر است.');
    }
    final next = remaining - amount;
    final updated = target.copyWithRemaining(
      next.toString(),
      closedAt: next == BigInt.zero ? event.effectiveAt : null,
    );
    final cash = store.requireRole(ZarAccountSystemRole.cashbox(cashboxId));
    final ap = store.requireRole(ZarAccountSystemRole.apControl);
    final journal = _journal(
      event: event,
      documentNumber: 'PAY-${event.eventId}',
      lines: [
        _debit(ap.accountId, amount, personId: personId),
        _credit(
          cash.accountId,
          amount,
          cashboxId: cashboxId,
          personId: personId,
        ),
      ],
      memo: 'پرداخت بدهی شناسایی‌شده',
    );
    return _BuiltEffects(
      journals: [journal],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          quantityDelta: '-$amount',
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
      ],
      obligationsCreated: const [],
      obligationsUpdated: [updated],
    );
  }

  _BuiltEffects _supplierPrepayment(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final amount = _requirePositiveToman(command.payload['amountToman']);
    final cashboxId = command.payload['cashboxId']! as String;
    final personId = command.payload['personId']! as String;
    final tradeId = command.payload['tradeId'] as String?;
    final cash = store.requireRole(ZarAccountSystemRole.cashbox(cashboxId));
    final advances = store.requireRole(ZarAccountSystemRole.supplierAdvances);
    final journal = _journal(
      event: event,
      documentNumber: 'SPP-${event.eventId}',
      lines: [
        _debit(advances.accountId, amount, personId: personId),
        _credit(
          cash.accountId,
          amount,
          cashboxId: cashboxId,
          personId: personId,
        ),
      ],
      memo: 'پیش‌پرداخت تأمین‌کننده',
    );
    // Prepayment creates a supplier-advance asset only. Do NOT reduce the
    // executory monetary leg here — recognition applies advances against AP
    // so remaining payment = unrecognized executory + recognized AP.
    if (tradeId != null) {
      final linked = store.obligations.values
          .where(
            (o) =>
                o.workspaceId == event.workspaceId &&
                o.linkedTradeId == tradeId,
          )
          .toList();
      final manufacturedLine = linked.any(
        (o) => o.assetIdentity.isManufacturedGold,
      );
      if (manufacturedLine) {
        // B3-R3: manufactured-linked prepay must target the intended open
        // purchase line for the same supplier — no silent cross-line apply.
        final openPurchase = linked.where(
          (o) =>
              o.isOpen &&
              o.personId == personId &&
              o.assetIdentity.isManufacturedGold &&
              o.direction == ZarObligationDirection.receive &&
              o.economicKind == ZarObligationEconomicKind.executoryTrade,
        );
        if (openPurchase.isEmpty) {
          throw const FormatException(
            'پیش‌پرداخت باید به خط خرید باز طلای ساخته‌شده و تأمین‌کننده صحیح پیوند بخورد.',
          );
        }
        // Excess beyond sealed consideration invents refund/credit semantics —
        // reject explicitly (no new refund path in B3).
        final consideration = openPurchase
            .map((o) => BigInt.parse(o.totalConsiderationToman ?? '0'))
            .fold(BigInt.zero, (a, b) => a > b ? a : b);
        var alreadyPrepaid = BigInt.zero;
        for (final o in store.obligations.values) {
          if (o.workspaceId != event.workspaceId) continue;
          if (o.linkedTradeId != tradeId) continue;
          if (o.economicKind != ZarObligationEconomicKind.supplierPrepayment) {
            continue;
          }
          if (!o.isOpen) continue;
          alreadyPrepaid += BigInt.parse(o.remainingQuantity);
        }
        if (alreadyPrepaid + amount > consideration) {
          throw const FormatException(
            'پیش‌پرداخت بیش از مبلغ توافق خرید طلای ساخته‌شده رد شد.',
          );
        }
      } else {
        final hasTrade = linked.any((o) => o.personId == personId && o.isOpen);
        if (!hasTrade) {
          throw const FormatException(
            'پیش‌پرداخت باید به معامله و شخص معتبر همان فضای کاری متصل باشد.',
          );
        }
      }
    }
    return _BuiltEffects(
      journals: [journal],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          quantityDelta: '-$amount',
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
      ],
      obligationsCreated: [
        ZarTradeObligation(
          obligationId: zarNewId('tob'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          personId: personId,
          direction: ZarObligationDirection.receive,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: amount.toString(),
          remainingQuantity: amount.toString(),
          unitLabel: 'TOMAN',
          openedAt: event.effectiveAt,
          economicKind: ZarObligationEconomicKind.supplierPrepayment,
          linkedTradeId: tradeId,
        ),
      ],
      obligationsUpdated: const [],
    );
  }

  _BuiltEffects _customerAdvance(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final amount = _requirePositiveToman(command.payload['amountToman']);
    final cashboxId = command.payload['cashboxId']! as String;
    final personId = command.payload['personId']! as String;
    final tradeId = command.payload['tradeId'] as String?;
    if (tradeId != null) {
      final linksManufactured = store.obligations.values.any(
        (o) =>
            o.workspaceId == event.workspaceId &&
            o.linkedTradeId == tradeId &&
            o.assetIdentity.isManufacturedGold,
      );
      if (linksManufactured) {
        throw const FormatException(
          'پیش‌دریافت مشتری به خرید طلای ساخته‌شده پیوند نمی‌خورد (خارج از B3).',
        );
      }
    }
    final cash = store.requireRole(ZarAccountSystemRole.cashbox(cashboxId));
    final advances = store.requireRole(ZarAccountSystemRole.customerAdvances);
    final journal = _journal(
      event: event,
      documentNumber: 'CAD-${event.eventId}',
      lines: [
        _debit(
          cash.accountId,
          amount,
          cashboxId: cashboxId,
          personId: personId,
        ),
        _credit(advances.accountId, amount, personId: personId),
      ],
      memo: 'پیش‌دریافت مشتری (قبل از انتقال کنترل)',
    );
    return _BuiltEffects(
      journals: [journal],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          quantityDelta: amount.toString(),
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
      ],
      obligationsCreated: [
        ZarTradeObligation(
          obligationId: zarNewId('tob'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          personId: personId,
          direction: ZarObligationDirection.deliver,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: amount.toString(),
          remainingQuantity: amount.toString(),
          unitLabel: 'TOMAN',
          openedAt: event.effectiveAt,
          economicKind: ZarObligationEconomicKind.customerAdvance,
          linkedTradeId: tradeId,
        ),
      ],
      obligationsUpdated: const [],
    );
  }

  _BuiltEffects _depositRefund(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final amount = _requirePositiveToman(command.payload['amountToman']);
    final cashboxId = command.payload['cashboxId']! as String;
    final personId = command.payload['personId']! as String;
    final obligationId = command.payload['obligationId'] as String?;
    ZarTradeObligation? target;
    if (obligationId != null) {
      target = store.obligations[obligationId];
    } else {
      final open = store.obligations.values
          .where(
            (o) =>
                o.workspaceId == event.workspaceId &&
                o.personId == personId &&
                o.economicKind == ZarObligationEconomicKind.customerDeposit &&
                o.isOpen,
          )
          .toList();
      if (open.length == 1) target = open.first;
      if (open.length > 1) {
        throw const FormatException(
          'چند ودیعه باز؛ obligationId صریح الزامی است.',
        );
      }
    }
    if (target == null ||
        target.economicKind != ZarObligationEconomicKind.customerDeposit) {
      throw const FormatException('ودیعه مشتری برای استرداد یافت نشد.');
    }
    final remaining = BigInt.parse(target.remainingQuantity);
    if (amount > remaining) {
      throw const FormatException('مبلغ استرداد از مانده ودیعه بیشتر است.');
    }
    final next = remaining - amount;
    final updated = target.copyWithRemaining(
      next.toString(),
      closedAt: next == BigInt.zero ? event.effectiveAt : null,
    );
    final cash = store.requireRole(ZarAccountSystemRole.cashbox(cashboxId));
    final deposits = store.requireRole(ZarAccountSystemRole.customerDeposits);
    return _BuiltEffects(
      journals: [
        _journal(
          event: event,
          documentNumber: 'DRF-${event.eventId}',
          lines: [
            _debit(deposits.accountId, amount, personId: personId),
            _credit(
              cash.accountId,
              amount,
              cashboxId: cashboxId,
              personId: personId,
            ),
          ],
          memo: 'استرداد ودیعه مشتری',
        ),
      ],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          quantityDelta: '-$amount',
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
      ],
      obligationsCreated: const [],
      obligationsUpdated: [updated],
    );
  }

  _BuiltEffects _openingInventory(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final qtyRaw = command.payload['quantity']! as String;
    final cost = _requirePositiveToman(command.payload['carryingCostToman']);
    final cashboxId = command.payload['cashboxId']! as String;
    final asset = _resolveAssetIdentity(command.payload);
    if (asset.isManufacturedGold) {
      throw const FormatException(
        'افتتاحیه موجودی طلای ساخته‌شده خارج از محدوده B3 است.',
      );
    }
    if (asset.isJewelryPiece) {
      throw const FormatException(
        'افتتاحیه موجودی جواهر در این بسته پشتیبانی نمی‌شود؛ تحصیل باید از مسیر خرید باشد.',
      );
    }
    _assertNewCoinInventoryAllowed(asset);
    final canonical = ZarAssetPostingValidation.requireValidPostingQuantity(
      asset: asset,
      quantity: qtyRaw,
      unitLabel: command.payload['unit'] as String?,
      trustedCurrencyCodes: store.trustedCurrencyCodes,
    );
    final qty = canonical.quantity;
    final invRole = ZarInventoryAccounting.inventoryRoleForAsset(asset);
    final inv = store.requireRole(invRole);
    final opening = store.requireRole(ZarAccountSystemRole.openingEquity);
    final method = asset.assetType == ZarAssetType.currency
        ? store
              .policy
              .meltedGoldCostMethod // FX uses same MWA machinery
        : store.policy.meltedGoldCostMethod;
    final layer = ZarMovingWeightedAverage.acquireOnto(
      existing: store.costLayerForAsset(asset.key),
      workspaceId: event.workspaceId,
      asset: asset,
      acquiredQuantity: qty,
      acquisitionCostToman: cost,
      acquisitionEventId: event.eventId,
      effectiveAt: event.effectiveAt,
      policy: store.policy,
      method: method,
    );
    return _BuiltEffects(
      journals: [
        _journal(
          event: event,
          documentNumber: 'OINV-${event.eventId}',
          lines: [
            _debit(inv.accountId, cost),
            _credit(opening.accountId, cost),
          ],
          memo: 'افتتاحیه موجودی با بهای تاریخی',
        ),
      ],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: asset,
          quantityDelta: qty,
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
      ],
      obligationsCreated: const [],
      obligationsUpdated: const [],
      costLayersUpserted: [layer],
    );
  }

  void _rejectUnsupportedNativeFxOpening(Map<String, Object?> payload) {
    final assetKey = '${payload['assetIdentityKey'] ?? ''}'.trim();
    final quantity = '${payload['quantity'] ?? ''}'.trim();
    final nativeFx =
        assetKey.startsWith('currency:') && assetKey != 'currency:TOMAN';
    if (nativeFx || (quantity.isNotEmpty && nativeFx)) {
      throw const FormatException(
        'افتتاح طلب/بدهی ارزی بومی شناسایی‌شده بدون سیاست حسابداری و بهای تاریخی مجاز نیست.',
      );
    }
    if (quantity.isNotEmpty &&
        assetKey.isNotEmpty &&
        assetKey != 'currency:TOMAN') {
      throw const FormatException(
        'افتتاح طلب/بدهی ارزی بومی شناسایی‌شده بدون سیاست حسابداری و بهای تاریخی مجاز نیست.',
      );
    }
  }

  _BuiltEffects _openingReceivable(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    _rejectUnsupportedNativeFxOpening(command.payload);
    final amount = _requirePositiveToman(command.payload['amountToman']);
    final personId = command.payload['personId']! as String;
    final ar = store.requireRole(ZarAccountSystemRole.arControl);
    final opening = store.requireRole(ZarAccountSystemRole.openingEquity);
    return _BuiltEffects(
      journals: [
        _journal(
          event: event,
          documentNumber: 'OAR-${event.eventId}',
          lines: [
            _debit(ar.accountId, amount, personId: personId),
            _credit(opening.accountId, amount),
          ],
          memo: 'افتتاحیه طلب اشخاص',
        ),
      ],
      movements: const [],
      obligationsCreated: [
        ZarTradeObligation(
          obligationId: zarNewId('tob'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          personId: personId,
          direction: ZarObligationDirection.receive,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: amount.toString(),
          remainingQuantity: amount.toString(),
          unitLabel: 'TOMAN',
          openedAt: event.effectiveAt,
          economicKind: ZarObligationEconomicKind.recognizedReceivable,
        ),
      ],
      obligationsUpdated: const [],
    );
  }

  _BuiltEffects _openingPayable(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    _rejectUnsupportedNativeFxOpening(command.payload);
    final amount = _requirePositiveToman(command.payload['amountToman']);
    final personId = command.payload['personId']! as String;
    final ap = store.requireRole(ZarAccountSystemRole.apControl);
    final opening = store.requireRole(ZarAccountSystemRole.openingEquity);
    return _BuiltEffects(
      journals: [
        _journal(
          event: event,
          documentNumber: 'OAP-${event.eventId}',
          lines: [
            _debit(opening.accountId, amount),
            _credit(ap.accountId, amount, personId: personId),
          ],
          memo: 'افتتاحیه بدهی اشخاص',
        ),
      ],
      movements: const [],
      obligationsCreated: [
        ZarTradeObligation(
          obligationId: zarNewId('tob'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          personId: personId,
          direction: ZarObligationDirection.deliver,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: amount.toString(),
          remainingQuantity: amount.toString(),
          unitLabel: 'TOMAN',
          openedAt: event.effectiveAt,
          economicKind: ZarObligationEconomicKind.recognizedPayable,
        ),
      ],
      obligationsUpdated: const [],
    );
  }

  /// Physical delivery with optional economic control transfer.
  /// Buy receive + transferControl → inventory + recognized AP + cost basis.
  /// Sell deliver + transferControl → COGS + revenue + AR (or apply advances).
  _BuiltEffects _physicalDelivery(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final obligationId = command.payload['obligationId']! as String;
    final qtyRaw = command.payload['quantity']! as String;
    final cashboxId = command.payload['cashboxId']! as String;
    final target = store.obligations[obligationId];
    if (target == null ||
        target.workspaceId != event.workspaceId ||
        !target.isOpen) {
      throw const FormatException('تعهد تحویل معتبر یافت نشد.');
    }
    final requestedTransfer = command.payload['transferControl'];
    if (target.assetIdentity.isJewelryPiece &&
        target.economicKind == ZarObligationEconomicKind.custody &&
        requestedTransfer == true) {
      throw const FormatException(
        'امانت جواهر با ادعای انتقال کنترل به موجودی مالکیتی تبدیل نمی‌شود.',
      );
    }
    if (target.assetIdentity.isJewelryPiece &&
        target.economicKind != ZarObligationEconomicKind.custody &&
        target.direction == ZarObligationDirection.deliver &&
        requestedTransfer == false) {
      throw const FormatException(
        'تحویل مالکیتی جواهر با transferControl به امانت تبدیل نمی‌شود.',
      );
    }
    final rawRequestedAssetKey = '${command.payload['assetIdentityKey'] ?? ''}';
    if (target.assetIdentity.isJewelryPiece &&
        rawRequestedAssetKey.isNotEmpty) {
      if (rawRequestedAssetKey != rawRequestedAssetKey.trim()) {
        throw const FormatException(
          'شناسه جواهر نباید فاصلهٔ ابتدا/انتها داشته باشد.',
        );
      }
      if (rawRequestedAssetKey != target.assetIdentity.key) {
        throw const FormatException(
          'قطعه تحویل با تعهد اصلی جواهر هم‌خوان نیست.',
        );
      }
    }
    final transferControl =
        (target.economicKind == ZarObligationEconomicKind.custody)
        ? false
        : command.payload['transferControl'] != false; // Simple Mode default
    if (target.direction == ZarObligationDirection.receive) {
      ZarAccountingFeatureFlags.assertManufacturedPurchaseReceiveAllowed(
        target.assetIdentity,
        actionFa: 'تحویل خرید',
      );
    } else {
      ZarAccountingFeatureFlags.assertManufacturedSalePostingAllowed(
        target.assetIdentity,
        actionFa: 'تحویل فروش',
      );
    }
    if (target.direction != ZarObligationDirection.receive &&
        target.direction != ZarObligationDirection.deliver) {
      throw const FormatException('جهت تعهد تحویل نامعتبر است.');
    }
    // B3-R2: manufactured custody receipt is out of scope.
    if (target.assetIdentity.isManufacturedGold && !transferControl) {
      throw const FormatException(
        'دریافت امانی طلای ساخته‌شده خارج از محدوده B3 است؛ انتقال کنترل الزامی است.',
      );
    }
    ZarAccountingFeatureFlags.assertJewelryFinancialPostingAllowed(
      target.assetIdentity,
      actionFa: 'تحویل جواهر',
    );
    // Purchase receive: no immediate settle in B3/B4. Sale deliver may settle
    // under B4 with full AR + cash-against-AR structure (not a net shortcut).
    if (target.assetIdentity.isManufacturedGold &&
        target.direction == ZarObligationDirection.receive &&
        command.payload['settleAmountToman'] != null) {
      throw const FormatException(
        'تسویه هم‌زمان روی دریافت خرید طلای ساخته‌شده پشتیبانی نمی‌شود.',
      );
    }
    final qty = ZarAssetPostingValidation.requireValidPostingQuantity(
      asset: target.assetIdentity,
      quantity: qtyRaw,
      unitLabel: (command.payload['unit'] as String?) ?? target.unitLabel,
      trustedCurrencyCodes: store.trustedCurrencyCodes,
    ).quantity;
    final rem = ZarExactDecimal.parse(target.remainingQuantity);
    final take = ZarExactDecimal.parse(qty);
    final headroom = rem.add(
      ZarExactDecimal.parseSigned('-${take.toString()}'),
    );
    if (headroom.unscaled < BigInt.zero || take.unscaled <= BigInt.zero) {
      throw const FormatException('مقدار تحویل از مانده تعهد بیشتر است.');
    }
    if (target.direction == ZarObligationDirection.receive ||
        target.direction == ZarObligationDirection.deliver) {
      ZarManufacturedPurchaseBinding.assertCompleteUniquePieceReceipt(
        asset: target.assetIdentity,
        deliveryQuantity: qty,
        remainingQuantity: target.remainingQuantity,
      );
      if (target.assetIdentity.isManufacturedPiece) {
        if (target.economicKind != ZarObligationEconomicKind.executoryTrade) {
          throw FormatException(
            target.direction == ZarObligationDirection.receive
                ? 'دریافت طلای ساخته‌شده فقط روی تعهد خرید اجرایی باز مجاز است.'
                : 'تحویل فروش طلای ساخته‌شده فقط روی تعهد فروش اجرایی باز مجاز است.',
          );
        }
        final intended = target.intendedCashboxId?.trim();
        if (intended == null || intended.isEmpty) {
          throw const FormatException('مکان مهرشده برای قطعه الزامی است.');
        }
        if (intended != cashboxId.trim()) {
          throw const FormatException(
            'مکان تحویل با صندوق مهرشده قطعه هم‌خوان نیست.',
          );
        }
      }
    }
    final updatedAsset = target.copyWithRemaining(
      headroom.toString(),
      closedAt: headroom.unscaled == BigInt.zero ? event.effectiveAt : null,
    );

    if (!transferControl) {
      if (target.assetIdentity.isJewelryPiece) {
        return _jewelryCustodyDelivery(
          event: event,
          command: command,
          target: target,
          updatedAsset: updatedAsset,
          qty: qty,
          cashboxId: cashboxId,
        );
      }
      // Custody movement only — ownership not claimed (legacy non-manufactured).
      final signedQty = target.direction == ZarObligationDirection.receive
          ? qty
          : '-$qty';
      return _BuiltEffects(
        journals: const [],
        movements: [
          ZarPhysicalAssetMovement(
            movementId: zarNewId('pam'),
            workspaceId: event.workspaceId,
            eventId: event.eventId,
            cashboxId: cashboxId,
            assetIdentity: target.assetIdentity,
            quantityDelta: signedQty,
            ownership: ZarOwnershipKind.consignment,
            effectiveAt: event.effectiveAt,
          ),
        ],
        obligationsCreated: const [],
        obligationsUpdated: [updatedAsset],
      );
    }

    if (target.direction == ZarObligationDirection.receive) {
      return _deliveryPurchaseRecognition(
        event: event,
        command: command,
        assetObl: target,
        updatedAsset: updatedAsset,
        qty: qty,
        cashboxId: cashboxId,
      );
    }
    return _deliverySaleRecognition(
      event: event,
      command: command,
      assetObl: target,
      updatedAsset: updatedAsset,
      qty: qty,
      cashboxId: cashboxId,
    );
  }

  _BuiltEffects _deliveryPurchaseRecognition({
    required ZarAccountingEvent event,
    required ZarPostAccountingCommand command,
    required ZarTradeObligation assetObl,
    required ZarTradeObligation updatedAsset,
    required String qty,
    required String cashboxId,
  }) {
    _assertNewCoinInventoryAllowed(assetObl.assetIdentity);
    final totalQty = assetObl.totalAssetQuantity ?? assetObl.originalQuantity;
    final totalMoney = BigInt.parse(
      assetObl.totalConsiderationToman ??
          (throw const FormatException(
            'مبلغ معامله برای شناسایی موجودی موجود نیست.',
          )),
    );
    final already = BigInt.parse(assetObl.allocatedConsiderationToman ?? '0');
    final portion = zarProportionalConsideration(
      totalQuantity: totalQty,
      portionQuantity: qty,
      totalConsiderationToman: totalMoney,
      alreadyAllocated: already,
      remainingQuantityAfterPortion: updatedAsset.remainingQuantity,
    );
    final assetWithAlloc = updatedAsset.copyWithRemaining(
      updatedAsset.remainingQuantity,
      closedAt: updatedAsset.closedAt,
      allocatedConsiderationToman: (already + portion).toString(),
    );
    if (ZarManufacturedTx14Posting.enabled &&
        assetObl.assetIdentity.isManufacturedPiece) {
      final snapshotId = (assetObl.pricingSnapshotId ?? '').trim();
      if (snapshotId.isEmpty) {
        throw const FormatException(
          'تبار اسنپ‌شات خرید مصنوعات برای بهای تحصیل خالص موجود نیست.',
        );
      }
      final snapshot = ZarManufacturedTx14Posting.requireAuthoritativeSnapshot(
        store: store,
        workspaceId: event.workspaceId,
        identityKey: assetObl.assetIdentity.key,
        pricingSnapshotId: snapshotId,
        actorId: event.actorId,
      );
      ZarManufacturedTx14Posting.assertAgreedEqualsSealed(
        snapshot: snapshot,
        postedAmountToman: totalMoney,
        sale: false,
      );
    }
    final invRole = ZarInventoryAccounting.inventoryRoleForAsset(
      assetObl.assetIdentity,
    );
    final inv = store.requireRole(invRole);
    final ap = store.requireRole(ZarAccountSystemRole.apControl);
    final lines = <ZarJournalLine>[
      _debit(inv.accountId, portion),
      _credit(ap.accountId, portion, personId: assetObl.personId),
    ];

    // Apply supplier prepayment advances against recognized AP (same person/trade).
    final advances = store.obligations.values
        .where(
          (o) =>
              o.linkedTradeId == assetObl.linkedTradeId &&
              o.personId == assetObl.personId &&
              o.workspaceId == event.workspaceId &&
              o.economicKind == ZarObligationEconomicKind.supplierPrepayment &&
              o.isOpen,
        )
        .toList();
    final obligationsUpdated = <ZarTradeObligation>[assetWithAlloc];
    final obligationsCreated = <ZarTradeObligation>[];
    final movements = <ZarPhysicalAssetMovement>[
      ZarPhysicalAssetMovement(
        movementId: zarNewId('pam'),
        workspaceId: event.workspaceId,
        eventId: event.eventId,
        cashboxId: cashboxId,
        assetIdentity: assetObl.assetIdentity,
        quantityDelta: qty,
        ownership: ZarOwnershipKind.owned,
        effectiveAt: event.effectiveAt,
      ),
    ];
    var apRemaining = portion;
    final advanceAcct = store.requireRole(
      ZarAccountSystemRole.supplierAdvances,
    );
    for (final adv in advances) {
      if (apRemaining <= BigInt.zero) break;
      final avail = BigInt.parse(adv.remainingQuantity);
      final apply = avail < apRemaining ? avail : apRemaining;
      lines.add(_debit(ap.accountId, apply, personId: assetObl.personId));
      lines.add(
        _credit(advanceAcct.accountId, apply, personId: assetObl.personId),
      );
      final nextAdv = avail - apply;
      obligationsUpdated.add(
        adv.copyWithRemaining(
          nextAdv.toString(),
          closedAt: nextAdv == BigInt.zero ? event.effectiveAt : null,
        ),
      );
      apRemaining -= apply;
    }

    // Reduce executory monetary deliver leg by recognized portion only.
    ZarTradeObligation? moneyLeg;
    if (assetObl.counterpartObligationId != null) {
      moneyLeg = store.obligations[assetObl.counterpartObligationId!];
    }
    if (moneyLeg == null) {
      for (final o in store.obligations.values) {
        if (o.linkedTradeId == assetObl.linkedTradeId &&
            o.direction == ZarObligationDirection.deliver &&
            o.assetIdentity.key == 'currency:TOMAN' &&
            o.economicKind == ZarObligationEconomicKind.executoryTrade &&
            o.isOpen) {
          moneyLeg = o;
          break;
        }
      }
    }
    if (moneyLeg != null) {
      final remMoney = BigInt.parse(moneyLeg.remainingQuantity);
      final cut = portion < remMoney ? portion : remMoney;
      final nextMoney = remMoney - cut;
      obligationsUpdated.add(
        moneyLeg.copyWithRemaining(
          nextMoney.toString(),
          closedAt: nextMoney == BigInt.zero ? event.effectiveAt : null,
        ),
      );
    }

    if (apRemaining > BigInt.zero) {
      obligationsCreated.add(
        ZarTradeObligation(
          obligationId: zarNewId('tob'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          personId: assetObl.personId,
          direction: ZarObligationDirection.deliver,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: apRemaining.toString(),
          remainingQuantity: apRemaining.toString(),
          unitLabel: 'TOMAN',
          openedAt: event.effectiveAt,
          economicKind: ZarObligationEconomicKind.recognizedPayable,
          linkedTradeId: assetObl.linkedTradeId,
          sourceDealId: assetObl.sourceDealId,
        ),
      );
    }

    // Simultaneous cash: prior open AP + newly recognized AP + remaining
    // executory; excess → supplier advance against undelivered consideration.
    final settleNow = command.payload['settleAmountToman'];
    final settleCashbox =
        command.payload['settleCashboxId'] as String? ?? cashboxId;
    if (settleNow != null) {
      final pay = _requirePositiveToman(settleNow);
      ZarTradeObligation? execMoney;
      for (final o in obligationsUpdated) {
        if (o.linkedTradeId == assetObl.linkedTradeId &&
            o.direction == ZarObligationDirection.deliver &&
            o.assetIdentity.key == 'currency:TOMAN' &&
            o.economicKind == ZarObligationEconomicKind.executoryTrade &&
            o.isOpen) {
          execMoney = o;
          break;
        }
      }
      final execRem = execMoney == null
          ? BigInt.zero
          : BigInt.parse(execMoney.remainingQuantity);
      final priorAp = store.obligations.values
          .where(
            (o) =>
                o.linkedTradeId == assetObl.linkedTradeId &&
                o.personId == assetObl.personId &&
                o.economicKind == ZarObligationEconomicKind.recognizedPayable &&
                o.assetIdentity.key == 'currency:TOMAN' &&
                o.isOpen,
          )
          .toList();
      var priorApSum = BigInt.zero;
      for (final o in priorAp) {
        priorApSum += BigInt.parse(o.remainingQuantity);
      }
      final maxPayable = priorApSum + apRemaining + execRem;
      if (pay > maxPayable) {
        throw FormatException(
          'مبلغ تسویه از مانده قراردادی معامله بیشتر است (حداکثر $maxPayable).',
        );
      }
      final cash = store.requireRole(
        ZarAccountSystemRole.cashbox(settleCashbox),
      );
      var payLeft = pay;
      for (final o in priorAp) {
        if (payLeft <= BigInt.zero) break;
        final rem = BigInt.parse(o.remainingQuantity);
        final take = rem < payLeft ? rem : payLeft;
        lines.add(_debit(ap.accountId, take, personId: assetObl.personId));
        lines.add(_credit(cash.accountId, take, cashboxId: settleCashbox));
        final next = rem - take;
        obligationsUpdated.add(
          o.copyWithRemaining(
            next.toString(),
            closedAt: next == BigInt.zero ? event.effectiveAt : null,
          ),
        );
        payLeft -= take;
      }
      final againstAp = payLeft < apRemaining ? payLeft : apRemaining;
      final excess = payLeft - againstAp;
      if (againstAp > BigInt.zero) {
        lines.add(_debit(ap.accountId, againstAp, personId: assetObl.personId));
        lines.add(_credit(cash.accountId, againstAp, cashboxId: settleCashbox));
        final lastAp = obligationsCreated.isEmpty
            ? null
            : obligationsCreated.last;
        if (lastAp != null &&
            lastAp.economicKind ==
                ZarObligationEconomicKind.recognizedPayable) {
          final nextAp = BigInt.parse(lastAp.remainingQuantity) - againstAp;
          obligationsCreated[obligationsCreated.length - 1] = lastAp
              .copyWithRemaining(
                nextAp.toString(),
                closedAt: nextAp == BigInt.zero ? event.effectiveAt : null,
              );
        }
        apRemaining -= againstAp;
        payLeft -= againstAp;
      }
      if (excess > BigInt.zero) {
        final advAcct = store.requireRole(
          ZarAccountSystemRole.supplierAdvances,
        );
        lines.add(
          _debit(advAcct.accountId, excess, personId: assetObl.personId),
        );
        lines.add(_credit(cash.accountId, excess, cashboxId: settleCashbox));
        obligationsCreated.add(
          ZarTradeObligation(
            obligationId: zarNewId('tob'),
            workspaceId: event.workspaceId,
            eventId: event.eventId,
            personId: assetObl.personId,
            direction: ZarObligationDirection.receive,
            assetIdentity: ZarAssetIdentity.currency('TOMAN'),
            originalQuantity: excess.toString(),
            remainingQuantity: excess.toString(),
            unitLabel: 'TOMAN',
            openedAt: event.effectiveAt,
            economicKind: ZarObligationEconomicKind.supplierPrepayment,
            linkedTradeId: assetObl.linkedTradeId,
            sourceDealId: assetObl.sourceDealId,
          ),
        );
      }
      movements.add(
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: settleCashbox,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          quantityDelta: '-$pay',
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
      );
    }

    final existingLayer = store.costLayerForAsset(assetObl.assetIdentity.key);
    if ((assetObl.assetIdentity.isManufacturedPiece ||
            assetObl.assetIdentity.isJewelryPiece) &&
        existingLayer != null) {
      throw const FormatException(
        'تحصیل تکراری قطعه یکتا رد شد؛ لایه بهای موجود است.',
      );
    }
    // Unique manufactured / jewelry pieces — specific identification only.
    final String method;
    if (assetObl.assetIdentity.isManufacturedPiece ||
        assetObl.assetIdentity.isJewelryPiece) {
      if (store.policy.jewelryCostMethod != 'specific_identification') {
        throw const FormatException(
          'سیاست بهای تمام‌شده غیر از شناسایی ویژه برای قطعه یکتا رد شد.',
        );
      }
      if (assetObl.assetIdentity.isJewelryPiece && portion <= BigInt.zero) {
        throw const FormatException(
          'بهای تحصیل قطعه جواهر باید مثبت و مستند باشد.',
        );
      }
      method = 'specific_identification';
    } else {
      method = store.policy.meltedGoldCostMethod;
    }
    final layer = ZarMovingWeightedAverage.acquireOnto(
      existing:
          (assetObl.assetIdentity.isManufacturedPiece ||
              assetObl.assetIdentity.isJewelryPiece)
          ? null
          : existingLayer,
      workspaceId: event.workspaceId,
      asset: assetObl.assetIdentity,
      acquiredQuantity: qty,
      acquisitionCostToman: portion,
      acquisitionEventId: event.eventId,
      effectiveAt: event.effectiveAt,
      policy: store.policy,
      method: method,
    );

    if (assetObl.assetIdentity.isJewelryPiece) {
      _activateJewelryPhysical(
        asset: assetObl.assetIdentity,
        cashboxId: cashboxId,
        ownership: ZarOwnershipKind.owned,
      );
    }

    return _BuiltEffects(
      journals: [
        _journal(
          event: event,
          documentNumber: 'DLV-BUY-${event.eventId}',
          lines: lines,
          memo: 'تحویل خرید و انتقال کنترل',
        ),
      ],
      movements: movements,
      obligationsCreated: obligationsCreated,
      obligationsUpdated: obligationsUpdated,
      costLayersUpserted: [layer],
    );
  }

  _BuiltEffects _deliverySaleRecognition({
    required ZarAccountingEvent event,
    required ZarPostAccountingCommand command,
    required ZarTradeObligation assetObl,
    required ZarTradeObligation updatedAsset,
    required String qty,
    required String cashboxId,
  }) {
    _assertNewCoinInventoryAllowed(assetObl.assetIdentity);
    final layer = store.costLayerForAsset(assetObl.assetIdentity.key);
    if (layer == null) {
      throw const FormatException(
        'فروش بدون بهای تمام‌شده معتبر مسدود شد (COGS ساختگی مجاز نیست).',
      );
    }
    if (layer.assetIdentityKey != assetObl.assetIdentity.key) {
      throw const FormatException(
        'لایه بهای تمام‌شده با هویت دارایی معامله هم‌خوان نیست.',
      );
    }
    final available = store.cashboxQuantity(
      cashboxId: cashboxId,
      identity: assetObl.assetIdentity,
      ownershipFilter: ZarOwnershipKind.owned,
    );
    final saleHeadroom = ZarExactDecimal.parse(
      available,
    ).add(ZarExactDecimal.parseSigned('-$qty'));
    if (saleHeadroom.unscaled < BigInt.zero) {
      throw FormatException(
        'فروش از صندوق بدون موجودی فیزیکی کافی مسدود شد (موجود: $available).',
      );
    }
    // B4-R2: unique-piece SID must remain reliable at financial delivery.
    if (assetObl.assetIdentity.isJewelryPiece) {
      final catalog = store.jewelryCatalog.lookup(
        assetObl.assetIdentity.jewelryPieceId ?? '',
      );
      if (catalog == null || !catalog.active) {
        throw const FormatException(
          'فروش قطعه جواهر بدون نمونه فیزیکی فعال مسدود شد.',
        );
      }
      if (catalog.ownership != ZarOwnershipKind.owned) {
        throw const FormatException('فروش قطعه جواهر امانی مسدود است.');
      }
      if (catalog.cashboxId.trim() != cashboxId.trim()) {
        throw const FormatException(
          'فروش قطعه جواهر از صندوق بدون موجودی فیزیکی کافی مسدود شد.',
        );
      }
    }
    if (assetObl.assetIdentity.isManufacturedPiece ||
        assetObl.assetIdentity.isJewelryPiece) {
      if (layer.method != 'specific_identification') {
        throw const FormatException(
          'تحویل فروش قطعه یکتا فقط با لایه شناسایی ویژه مجاز است.',
        );
      }
      if (layer.carryingCostToman <= BigInt.zero) {
        throw const FormatException(
          'بهای حمل SID برای تحویل فروش قطعه قابل اتکا نیست.',
        );
      }
      if (ZarExactDecimal.parse(layer.remainingQuantity).toString() !=
          ZarExactDecimal.parse(qty).toString()) {
        throw const FormatException(
          'مقدار لایه SID با تحویل کامل قطعه یکتا هم‌خوان نیست.',
        );
      }
      final intended = assetObl.intendedCashboxId?.trim();
      if (intended != null &&
          intended.isNotEmpty &&
          intended != cashboxId.trim()) {
        throw const FormatException(
          'مکان تحویل فروش با مکان مهرشده قطعه هم‌خوان نیست.',
        );
      }
    }
    // Full operational reconciliation — equal quantity is not enough.
    // Contaminated, mismatched, or unavailable carrying blocks COGS.
    // Provisional evidence may sell only when this contract still discloses carrying.
    final reconciled = ZarCostLayerReconciliation.reconcile(
      store: store,
      asset: assetObl.assetIdentity,
      scope: ZarAccountingEffectScope.operational,
    );
    if (reconciled.contaminated ||
        !reconciled.quantityMatched ||
        reconciled.carryingCostToman == null) {
      throw FormatException(
        'بهای تمام‌شده عملیاتی برای فروش قابل اتکا نیست '
        '(مقدار: ${reconciled.scopedQuantity}، '
        'لایه: ${layer.remainingQuantity}).',
      );
    }

    final cogsAmount = ZarMovingWeightedAverage.allocateCogs(
      layer: layer,
      soldQuantity: qty,
    );
    final totalQty = assetObl.totalAssetQuantity ?? assetObl.originalQuantity;
    final totalMoney = BigInt.parse(
      assetObl.totalConsiderationToman ??
          (throw const FormatException(
            'مبلغ فروش برای شناسایی درآمد موجود نیست.',
          )),
    );
    final already = BigInt.parse(assetObl.allocatedConsiderationToman ?? '0');
    final revenue = zarProportionalConsideration(
      totalQuantity: totalQty,
      portionQuantity: qty,
      totalConsiderationToman: totalMoney,
      alreadyAllocated: already,
      remainingQuantityAfterPortion: updatedAsset.remainingQuantity,
    );
    final assetWithAlloc = updatedAsset.copyWithRemaining(
      updatedAsset.remainingQuantity,
      closedAt: updatedAsset.closedAt,
      allocatedConsiderationToman: (already + revenue).toString(),
    );

    final invRole = ZarInventoryAccounting.inventoryRoleForAsset(
      assetObl.assetIdentity,
    );
    final inv = store.requireRole(invRole);
    final cogsAcct = store.requireRole(ZarAccountSystemRole.cogs);
    final revenueAcct = _revenueAccountForAsset(assetObl.assetIdentity);
    final ar = store.requireRole(ZarAccountSystemRole.arControl);
    final advancesAcct = store.requireRole(
      ZarAccountSystemRole.customerAdvances,
    );

    if (assetObl.assetIdentity.isManufacturedPiece) {
      final marked = (assetObl.tx14Version ?? '').trim();
      if (marked.isNotEmpty && marked != ZarManufacturedTx14Booking.version) {
        throw const FormatException(
          'نسخه تبار TX-14 روی تعهد نامعتبر است؛ ثبت متوقف شد.',
        );
      }
      final tx14Marked = marked == ZarManufacturedTx14Booking.version;
      if (tx14Marked != ZarManufacturedTx14Posting.enabled) {
        throw const FormatException(
          'تبار TX-14 تعهد با وضعیت قابلیت هم‌خوان نیست؛ ثبت متوقف شد.',
        );
      }
    }

    ZarManufacturedTx14Components? tx14;
    if (ZarManufacturedTx14Posting.enabled &&
        assetObl.assetIdentity.isManufacturedPiece) {
      tx14 = ZarManufacturedTx14Posting.requireSaleDeliveryComponents(
        store: store,
        assetObl: assetObl,
        actorId: event.actorId,
      );
      if (revenue != tx14.agreedConsiderationToman) {
        throw const FormatException(
          'شناسایی درآمد TX-14 باید کل مبلغ توافقی مهرشده باشد.',
        );
      }
    }

    // Zero allocated COGS from rounding is valid — omit zero journal lines.
    final lines = <ZarJournalLine>[
      if (cogsAmount > BigInt.zero) ...[
        _debit(cogsAcct.accountId, cogsAmount),
        _credit(inv.accountId, cogsAmount),
      ],
      _debit(ar.accountId, revenue, personId: assetObl.personId),
      if (tx14 == null)
        _credit(revenueAcct.accountId, revenue)
      else ...[
        if (tx14.goodsNetToman > BigInt.zero)
          _credit(revenueAcct.accountId, tx14.goodsNetToman),
        if (tx14.labourToman > BigInt.zero)
          _credit(
            store.requireManufacturedWageRevenueAccount().accountId,
            tx14.labourToman,
          ),
      ],
    ];

    final obligationsUpdated = <ZarTradeObligation>[assetWithAlloc];
    final obligationsCreated = <ZarTradeObligation>[];

    // Apply customer advances against recognized AR.
    var arRemaining = revenue;
    final advances = store.obligations.values
        .where(
          (o) =>
              o.linkedTradeId == assetObl.linkedTradeId &&
              o.personId == assetObl.personId &&
              o.workspaceId == event.workspaceId &&
              o.economicKind == ZarObligationEconomicKind.customerAdvance &&
              o.isOpen,
        )
        .toList();
    for (final adv in advances) {
      if (arRemaining <= BigInt.zero) break;
      final avail = BigInt.parse(adv.remainingQuantity);
      final apply = avail < arRemaining ? avail : arRemaining;
      lines.add(
        _debit(advancesAcct.accountId, apply, personId: assetObl.personId),
      );
      lines.add(_credit(ar.accountId, apply, personId: assetObl.personId));
      final nextAdv = avail - apply;
      obligationsUpdated.add(
        adv.copyWithRemaining(
          nextAdv.toString(),
          closedAt: nextAdv == BigInt.zero ? event.effectiveAt : null,
        ),
      );
      arRemaining -= apply;
    }

    // Reduce executory monetary receive leg.
    ZarTradeObligation? moneyLeg;
    if (assetObl.counterpartObligationId != null) {
      moneyLeg = store.obligations[assetObl.counterpartObligationId!];
    }
    if (moneyLeg == null) {
      for (final o in store.obligations.values) {
        if (o.linkedTradeId == assetObl.linkedTradeId &&
            o.direction == ZarObligationDirection.receive &&
            o.assetIdentity.key == 'currency:TOMAN' &&
            o.economicKind == ZarObligationEconomicKind.executoryTrade &&
            o.isOpen) {
          moneyLeg = o;
          break;
        }
      }
    }
    if (moneyLeg != null) {
      final remMoney = BigInt.parse(moneyLeg.remainingQuantity);
      final cut = revenue < remMoney ? revenue : remMoney;
      final nextMoney = remMoney - cut;
      obligationsUpdated.add(
        moneyLeg.copyWithRemaining(
          nextMoney.toString(),
          closedAt: nextMoney == BigInt.zero ? event.effectiveAt : null,
        ),
      );
    }

    if (arRemaining > BigInt.zero) {
      obligationsCreated.add(
        ZarTradeObligation(
          obligationId: zarNewId('tob'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          personId: assetObl.personId,
          direction: ZarObligationDirection.receive,
          assetIdentity: ZarAssetIdentity.currency('TOMAN'),
          originalQuantity: arRemaining.toString(),
          remainingQuantity: arRemaining.toString(),
          unitLabel: 'TOMAN',
          openedAt: event.effectiveAt,
          economicKind: ZarObligationEconomicKind.recognizedReceivable,
          linkedTradeId: assetObl.linkedTradeId,
          sourceDealId: assetObl.sourceDealId,
        ),
      );
    }

    // Immediate cash: collect AR; excess becomes customer advance (undelivered).
    // Cash movement is created only when matching journal cash lines are posted.
    final settleNow = command.payload['settleAmountToman'];
    final settleCashbox =
        command.payload['settleCashboxId'] as String? ?? cashboxId;
    BigInt? cashInMovement;
    if (settleNow != null) {
      final pay = _requirePositiveToman(settleNow);
      ZarTradeObligation? execMoney;
      for (final o in obligationsUpdated) {
        if (o.linkedTradeId == assetObl.linkedTradeId &&
            o.direction == ZarObligationDirection.receive &&
            o.assetIdentity.key == 'currency:TOMAN' &&
            o.economicKind == ZarObligationEconomicKind.executoryTrade &&
            o.isOpen) {
          execMoney = o;
          break;
        }
      }
      final execRem = execMoney == null
          ? BigInt.zero
          : BigInt.parse(execMoney.remainingQuantity);
      final maxCollectable = arRemaining + execRem;
      if (pay > maxCollectable) {
        throw FormatException(
          'مبلغ دریافت از مانده قراردادی معامله بیشتر است (حداکثر $maxCollectable).',
        );
      }
      final cash = store.requireRole(
        ZarAccountSystemRole.cashbox(settleCashbox),
      );
      final againstAr = pay < arRemaining ? pay : arRemaining;
      final excess = pay - againstAr;
      if (againstAr > BigInt.zero) {
        lines.add(_debit(cash.accountId, againstAr, cashboxId: settleCashbox));
        lines.add(
          _credit(ar.accountId, againstAr, personId: assetObl.personId),
        );
        final lastAr = obligationsCreated.isEmpty
            ? null
            : obligationsCreated.last;
        if (lastAr != null &&
            lastAr.economicKind ==
                ZarObligationEconomicKind.recognizedReceivable) {
          final nextAr = BigInt.parse(lastAr.remainingQuantity) - againstAr;
          obligationsCreated[obligationsCreated.length - 1] = lastAr
              .copyWithRemaining(
                nextAr.toString(),
                closedAt: nextAr == BigInt.zero ? event.effectiveAt : null,
              );
        }
        arRemaining -= againstAr;
      }
      if (excess > BigInt.zero) {
        lines.add(_debit(cash.accountId, excess, cashboxId: settleCashbox));
        lines.add(
          _credit(advancesAcct.accountId, excess, personId: assetObl.personId),
        );
        obligationsCreated.add(
          ZarTradeObligation(
            obligationId: zarNewId('tob'),
            workspaceId: event.workspaceId,
            eventId: event.eventId,
            personId: assetObl.personId,
            direction: ZarObligationDirection.deliver,
            assetIdentity: ZarAssetIdentity.currency('TOMAN'),
            originalQuantity: excess.toString(),
            remainingQuantity: excess.toString(),
            unitLabel: 'TOMAN',
            openedAt: event.effectiveAt,
            economicKind: ZarObligationEconomicKind.customerAdvance,
            linkedTradeId: assetObl.linkedTradeId,
            sourceDealId: assetObl.sourceDealId,
          ),
        );
      }
      if (againstAr > BigInt.zero || excess > BigInt.zero) {
        cashInMovement = pay;
      }
    }

    final saleMemoBase = cogsAmount == BigInt.zero
        ? 'تحویل فروش، درآمد و بهای تمام‌شده;cogs:validZero'
        : 'تحویل فروش، درآمد و بهای تمام‌شده';
    final saleMemo = tx14 == null
        ? saleMemoBase
        : '$saleMemoBase;${tx14.lineageMemo()}';
    if (assetObl.assetIdentity.isJewelryPiece) {
      final catalog = store.jewelryCatalog.require(
        assetObl.assetIdentity.jewelryPieceId ?? '',
      );
      store.jewelryCatalog.upsert(catalog.copyWith(active: false));
    }
    return _BuiltEffects(
      journals: [
        _journal(
          event: event,
          documentNumber: 'DLV-SELL-${event.eventId}',
          lines: lines,
          memo: saleMemo,
        ),
      ],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: assetObl.assetIdentity,
          quantityDelta: '-$qty',
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
        if (cashInMovement != null)
          ZarPhysicalAssetMovement(
            movementId: zarNewId('pam'),
            workspaceId: event.workspaceId,
            eventId: event.eventId,
            cashboxId: settleCashbox,
            assetIdentity: ZarAssetIdentity.currency('TOMAN'),
            quantityDelta: '$cashInMovement',
            ownership: ZarOwnershipKind.owned,
            effectiveAt: event.effectiveAt,
          ),
      ],
      obligationsCreated: obligationsCreated,
      obligationsUpdated: obligationsUpdated,
      costLayersUpserted: [layer],
    );
  }

  /// Multi-asset trade agreement: obligations only until control transfers.
  _BuiltEffects _tradeAgreement(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final personId = command.payload['personId']! as String;
    final side = (command.payload['side'] as String?) ?? 'buy';
    if (side != 'buy' && side != 'sell') {
      throw const FormatException('سمت معامله باید buy یا sell باشد.');
    }
    final asset = _resolveAssetIdentity(command.payload);
    ZarAccountingFeatureFlags.assertJewelryFinancialPostingAllowed(
      asset,
      actionFa: 'توافق جواهر',
    );
    if (asset.isJewelryPiece) {
      _bindJewelryAgreement(
        event: event,
        command: command,
        asset: asset,
        side: side,
      );
    }
    if (asset.isManufacturedGold) {
      if (side == 'sell') {
        ZarAccountingFeatureFlags.assertManufacturedSalePostingAllowed(
          asset,
          actionFa: 'توافق فروش',
        );
      } else {
        ZarAccountingFeatureFlags.assertManufacturedPurchaseReceiveAllowed(
          asset,
          actionFa: 'توافق خرید',
        );
      }
    }
    final quantityRaw =
        (command.payload['quantity'] as String?) ??
        (command.payload['goldGrams'] as String?);
    if (quantityRaw == null) {
      throw const FormatException('مقدار دارایی معامله الزامی است.');
    }
    final unit =
        (command.payload['unit'] as String?) ??
        (asset.assetType == ZarAssetType.currency
            ? asset.key.split(':').last
            : (asset.assetType == ZarAssetType.coin ||
                  asset.assetType == ZarAssetType.jewelry)
            ? 'piece'
            : 'gram');
    final canonical = ZarAssetPostingValidation.requireValidPostingQuantity(
      asset: asset,
      quantity: quantityRaw,
      unitLabel: unit,
      trustedCurrencyCodes: store.trustedCurrencyCodes,
    );
    final quantity = canonical.quantity;
    final toman = _requirePositiveToman(command.payload['amountToman']);
    final explicitTradeId =
        (command.payload['tradeId'] as String?)?.trim() ??
        (command.payload['dealId'] as String?)?.trim();
    // Manufactured purchase/sale lines require an explicit stable tradeId.
    final manufacturedLine =
        asset.isManufacturedGold && (side == 'buy' || side == 'sell');
    final tradeId = manufacturedLine
        ? (explicitTradeId == null || explicitTradeId.isEmpty
              ? (throw FormatException(
                  side == 'buy'
                      ? 'شناسه پایدار خط خرید طلای ساخته‌شده الزامی است.'
                      : 'شناسه پایدار خط فروش طلای ساخته‌شده الزامی است.',
                ))
              : explicitTradeId)
        : (explicitTradeId == null || explicitTradeId.isEmpty
              ? zarNewId('trd')
              : explicitTradeId);

    // B3-F1: reserve manufactured purchase trade identities in BOTH directions
    // at the canonical tradeAgreement boundary (open + closed/cancelled history).
    // Legacy-only reuse of a never-manufactured tradeId remains unchanged.
    final priorWithTradeId = store.obligations.values.where(
      (o) => o.workspaceId == event.workspaceId && o.linkedTradeId == tradeId,
    );
    final priorManufacturedAsset = priorWithTradeId.any(
      (o) => o.assetIdentity.isManufacturedGold,
    );
    if (priorManufacturedAsset) {
      throw const FormatException(
        'شناسه معامله طلای ساخته‌شده قابل استفاده مجدد نیست.',
      );
    }
    if (manufacturedLine && priorWithTradeId.isNotEmpty) {
      throw const FormatException(
        'شناسه معامله طلای ساخته‌شده تکراری یا مبهم است.',
      );
    }

    String? pricingSnapshotId;
    String? intendedCashboxId;
    if (asset.isJewelryPiece) {
      intendedCashboxId = (command.payload['cashboxId'] as String?)?.trim();
      if (intendedCashboxId == null || intendedCashboxId.isEmpty) {
        intendedCashboxId = store.jewelryCatalog
            .lookup(asset.jewelryPieceId ?? '')
            ?.cashboxId;
      }
    }
    if (asset.isManufacturedGold && side == 'buy') {
      final bound = _bindManufacturedPurchaseAgreement(
        event: event,
        command: command,
        asset: asset,
        quantity: quantity,
        acquisitionConsiderationToman: toman,
        tradeId: tradeId,
      );
      pricingSnapshotId = bound.snapshotId;
      intendedCashboxId = bound.intendedCashboxId;
    } else if (asset.isManufacturedGold && side == 'sell') {
      final bound = _bindManufacturedSaleAgreement(
        event: event,
        command: command,
        asset: asset,
        quantity: quantity,
        saleConsiderationToman: toman,
      );
      pricingSnapshotId = bound.snapshotId;
      intendedCashboxId = bound.intendedCashboxId;
    }

    final assetDirection = side == 'buy'
        ? ZarObligationDirection.receive
        : ZarObligationDirection.deliver;
    final moneyDirection = side == 'buy'
        ? ZarObligationDirection.deliver
        : ZarObligationDirection.receive;

    final assetOblId = zarNewId('tob');
    final moneyOblId = zarNewId('tob');
    final assetObl = ZarTradeObligation(
      obligationId: assetOblId,
      workspaceId: event.workspaceId,
      eventId: event.eventId,
      personId: personId,
      direction: assetDirection,
      assetIdentity: asset,
      originalQuantity: quantity,
      remainingQuantity: quantity,
      unitLabel: canonical.unitLabel,
      openedAt: event.effectiveAt,
      sourceDealId: command.payload['dealId'] as String?,
      economicKind: ZarObligationEconomicKind.executoryTrade,
      linkedTradeId: tradeId,
      counterpartObligationId: moneyOblId,
      totalConsiderationToman: toman.toString(),
      totalAssetQuantity: quantity,
      pricingSnapshotId: pricingSnapshotId,
      intendedCashboxId: intendedCashboxId,
      tx14Version:
          asset.isManufacturedGold &&
              side == 'sell' &&
              ZarManufacturedTx14Posting.enabled
          ? ZarManufacturedTx14Booking.version
          : null,
    );
    final moneyObl = ZarTradeObligation(
      obligationId: moneyOblId,
      workspaceId: event.workspaceId,
      eventId: event.eventId,
      personId: personId,
      direction: moneyDirection,
      assetIdentity: ZarAssetIdentity.currency('TOMAN'),
      originalQuantity: toman.toString(),
      remainingQuantity: toman.toString(),
      unitLabel: 'TOMAN',
      openedAt: event.effectiveAt,
      sourceDealId: command.payload['dealId'] as String?,
      economicKind: ZarObligationEconomicKind.executoryTrade,
      linkedTradeId: tradeId,
      counterpartObligationId: assetOblId,
      totalConsiderationToman: toman.toString(),
      totalAssetQuantity: quantity,
      pricingSnapshotId: pricingSnapshotId,
      intendedCashboxId: intendedCashboxId,
    );
    return _BuiltEffects(
      journals: const [],
      movements: const [],
      obligationsCreated: [assetObl, moneyObl],
      obligationsUpdated: const [],
    );
  }

  /// Authoritative catalog + B2 snapshot binding + purchase-line identity guards.
  ({String snapshotId, String intendedCashboxId})
  _bindManufacturedPurchaseAgreement({
    required ZarAccountingEvent event,
    required ZarPostAccountingCommand command,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt acquisitionConsiderationToman,
    required String tradeId,
  }) {
    final snapshotId = (command.payload['pricingSnapshotId'] as String?)
        ?.trim();
    if (snapshotId == null || snapshotId.isEmpty) {
      throw const FormatException(
        'اسنپ‌شات قیمت مهرشده برای توافق خرید طلای ساخته‌شده الزامی است.',
      );
    }
    final authority = store.manufacturedPurchaseAuthority;
    final session = store.manufacturedAuthSession;
    if (authority == null || session == null) {
      throw const FormatException(
        'مرجع معتبر کاتالوگ/اسنپ‌شات برای توافق خرید طلای ساخته‌شده پیکربندی نشده است.',
      );
    }
    final pieceMap = command.payload['catalogPiece'];
    final snapMap = command.payload['pricingSnapshot'];
    final resolved = authority.resolveAuthoritativeBinding(
      workspaceId: event.workspaceId,
      identityKey: asset.key,
      pricingSnapshotId: snapshotId,
      actorId: command.actorId,
      trustedPermissions: session,
      callerCatalogPiece: pieceMap is Map
          ? Map<String, Object?>.from(pieceMap)
          : null,
      callerPricingSnapshot: snapMap is Map
          ? Map<String, Object?>.from(snapMap)
          : null,
    );
    final piece = resolved.catalogPiece;
    final snapshot = resolved.pricingSnapshot;
    if (piece.ownership != ZarOwnershipKind.owned) {
      throw const FormatException(
        'مالکیت مقصد تحصیل باید owned باشد؛ custody inventory موکول است.',
      );
    }
    ZarManufacturedPurchaseBinding.validatePurchaseAgreement(
      workspaceId: event.workspaceId,
      asset: asset,
      quantity: quantity,
      acquisitionConsiderationToman: acquisitionConsiderationToman,
      catalogPiece: piece,
      pricingSnapshot: snapshot,
    );
    // tradeId uniqueness vs legacy/manufactured history is enforced in
    // _tradeAgreement (B3-F1). Bind focuses on catalog/snapshot/piece guards.

    // Reject duplicate active acquisition or owned inventory of same piece.
    for (final o in store.obligations.values) {
      if (o.workspaceId != event.workspaceId) continue;
      if (!o.isOpen) continue;
      if (o.assetIdentity.key != asset.key) continue;
      if (o.economicKind == ZarObligationEconomicKind.executoryTrade &&
          o.direction == ZarObligationDirection.receive) {
        throw const FormatException(
          'توافق خرید فعال برای این قطعه یکتا از قبل وجود دارد.',
        );
      }
    }
    var netOwned = ZarExactDecimal.parse('0');
    for (final m in store.movements.values) {
      if (m.workspaceId != event.workspaceId) continue;
      if (m.assetIdentity.key != asset.key) continue;
      if (m.ownership != ZarOwnershipKind.owned) continue;
      netOwned = netOwned.add(ZarExactDecimal.parseSigned(m.quantityDelta));
    }
    if (netOwned.unscaled > BigInt.zero ||
        store.costLayerForAsset(asset.key) != null) {
      throw const FormatException('تحصیل تکراری قطعه یکتای مالک‌شده رد شد.');
    }
    return (snapshotId: snapshotId, intendedCashboxId: piece.cashboxId);
  }

  /// Authoritative catalog + B2 snapshot + owned SID inventory for sale.
  ({String snapshotId, String intendedCashboxId})
  _bindManufacturedSaleAgreement({
    required ZarAccountingEvent event,
    required ZarPostAccountingCommand command,
    required ZarAssetIdentity asset,
    required String quantity,
    required BigInt saleConsiderationToman,
  }) {
    final snapshotId = (command.payload['pricingSnapshotId'] as String?)
        ?.trim();
    if (snapshotId == null || snapshotId.isEmpty) {
      throw const FormatException(
        'اسنپ‌شات قیمت مهرشده برای توافق فروش طلای ساخته‌شده الزامی است.',
      );
    }
    final authority = store.manufacturedPurchaseAuthority;
    final session = store.manufacturedAuthSession;
    if (authority == null || session == null) {
      throw const FormatException(
        'مرجع معتبر کاتالوگ/اسنپ‌شات برای توافق فروش طلای ساخته‌شده پیکربندی نشده است.',
      );
    }
    final pieceMap = command.payload['catalogPiece'];
    final snapMap = command.payload['pricingSnapshot'];
    final resolved = authority.resolveAuthoritativeBinding(
      workspaceId: event.workspaceId,
      identityKey: asset.key,
      pricingSnapshotId: snapshotId,
      actorId: command.actorId,
      trustedPermissions: session,
      callerCatalogPiece: pieceMap is Map
          ? Map<String, Object?>.from(pieceMap)
          : null,
      callerPricingSnapshot: snapMap is Map
          ? Map<String, Object?>.from(snapMap)
          : null,
    );
    ZarManufacturedSaleBinding.validateSaleAgreement(
      workspaceId: event.workspaceId,
      asset: asset,
      quantity: quantity,
      saleConsiderationToman: saleConsiderationToman,
      catalogPiece: resolved.catalogPiece,
      pricingSnapshot: resolved.pricingSnapshot,
      store: store,
    );
    return (
      snapshotId: snapshotId,
      intendedCashboxId: resolved.catalogPiece.cashboxId,
    );
  }

  ZarCostBasisLayer? _c4LayerIncludingZero(String key) {
    for (final layer in store.costLayers.values) {
      if (layer.assetIdentityKey == key) return layer;
    }
    return null;
  }

  _BuiltEffects _physicalTransformation(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    ZarC4NoLossPolicy.assertLabAuthorized(store);
    ZarC4NoLossPolicy.assertExactPolicy(
      policyId: command.payload['policyId'] as String?,
      policyVersion: command.payload['policyVersion'] as String?,
    );
    final sourceF = ZarC4NoLossPolicy.parseFineness(
      (command.payload['sourceFineness'] as String?) ?? '',
    );
    final destF = ZarC4NoLossPolicy.parseFineness(
      (command.payload['destFineness'] as String?) ?? '',
    );
    final sourceQty = ZarC4NoLossPolicy.parsePhysicalGrams(
      (command.payload['sourceAlloyGrams'] as String?) ?? '',
    );
    final destQty = ZarC4NoLossPolicy.parsePhysicalGrams(
      (command.payload['destAlloyGrams'] as String?) ?? '',
    );
    if (sourceF == destF) {
      throw const FormatException('بازذوب هم‌کلید در این برش مجاز نیست.');
    }
    if (!ZarC4NoLossPolicy.destAlloyIsRepresentable(
          sourceAlloy: sourceQty,
          sourceFineness: sourceF,
          destFineness: destF,
        ) ||
        !ZarC4NoLossPolicy.exactNoLossMatch(
          sourceAlloy: sourceQty,
          sourceFineness: sourceF,
          destAlloy: destQty,
          destFineness: destF,
        )) {
      throw const FormatException(
        'مقدار مقصد با بقای دقیق طلای خالص هم‌خوان نیست.',
      );
    }
    final sourceAsset = ZarAssetIdentity.parse(
      ZarC4NoLossPolicy.canonicalGoldKey(sourceF),
    );
    final destAsset = ZarAssetIdentity.parse(
      ZarC4NoLossPolicy.canonicalGoldKey(destF),
    );
    final cashboxId = (command.payload['cashboxId'] as String?)?.trim() ?? '';
    if (cashboxId.isEmpty) {
      throw const FormatException('شناسه صندوق/مکان الزامی است.');
    }
    final sourceLayer = store.costLayerForAsset(sourceAsset.key);
    if (sourceLayer == null || sourceLayer.carryingCostToman <= BigInt.zero) {
      throw const FormatException(
        'تبدیل بدون بهای تمام‌شده معتبر مبدأ مسدود شد.',
      );
    }
    final allocated = ZarMovingWeightedAverage.allocateCogs(
      layer: sourceLayer,
      soldQuantity: sourceQty.toString(),
    );
    if (allocated < BigInt.zero) {
      throw const FormatException(
        'تخصیص بهای تمام‌شده منفی برای تبدیل بدون زیان رد شد.',
      );
    }
    // Floor-zero partial allocation is policy-conformant (§4.3): residual
    // carrying stays on the source; dest acquires zero Toman. Zero journal
    // lines are illegal, so emit movements/provenance with no journal.
    // Do not widen acquireOnto's positive-cost rule — handle zero locally.
    final ZarCostBasisLayer destLayer;
    if (allocated == BigInt.zero) {
      final existing = store.costLayerForAsset(destAsset.key);
      if (existing == null) {
        destLayer = ZarCostBasisLayer(
          layerId: zarNewId('cbl'),
          workspaceId: event.workspaceId,
          assetIdentityKey: destAsset.key,
          originalQuantity: destQty.toString(),
          remainingQuantity: destQty.toString(),
          carryingCostToman: BigInt.zero,
          method: store.policy.meltedGoldCostMethod,
          policyVersion: store.policy.version,
          acquisitionEventId: event.eventId,
          effectiveAt: event.effectiveAt,
        );
      } else {
        final next = ZarExactDecimal.parse(
          existing.remainingQuantity,
        ).add(destQty);
        existing.remainingQuantity = next.toString();
        destLayer = existing;
      }
    } else {
      destLayer = ZarMovingWeightedAverage.acquireOnto(
        existing: store.costLayerForAsset(destAsset.key),
        workspaceId: event.workspaceId,
        asset: destAsset,
        acquiredQuantity: destQty.toString(),
        acquisitionCostToman: allocated,
        acquisitionEventId: event.eventId,
        effectiveAt: event.effectiveAt,
        policy: store.policy,
        method: store.policy.meltedGoldCostMethod,
      );
    }
    final inv = store.requireRole(ZarAccountSystemRole.inventoryGold);
    final journals = allocated == BigInt.zero
        ? const <ZarJournalEntry>[]
        : [
            _journal(
              event: event,
              documentNumber: 'C4-NL-${event.eventId}',
              lines: [
                _debit(inv.accountId, allocated),
                _credit(inv.accountId, allocated),
              ],
              memo:
                  'تبدیل بدون زیان ${sourceAsset.key}→${destAsset.key} policy=${ZarC4NoLossPolicy.policyKey}',
            ),
          ];
    return _BuiltEffects(
      journals: journals,
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: sourceAsset,
          quantityDelta: '-${sourceQty.toString()}',
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: destAsset,
          quantityDelta: destQty.toString(),
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
      ],
      obligationsCreated: const [],
      obligationsUpdated: const [],
      costLayersUpserted: [sourceLayer, destLayer],
    );
  }

  _BuiltEffects _physicalTransformationReversal(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    ZarC4NoLossPolicy.assertLabAuthorized(store);
    ZarC4NoLossPolicy.assertExactPolicy(
      policyId: command.payload['policyId'] as String?,
      policyVersion: command.payload['policyVersion'] as String?,
    );
    final originalId =
        (command.payload['originalEventId'] as String?)?.trim() ?? '';
    final original = store.c4Provenance[originalId];
    if (original == null) {
      throw const FormatException('سابقه سیاست C4 برای برگشت یافت نشد.');
    }
    if ((original.reversedByEventId ?? '').trim().isNotEmpty) {
      throw const FormatException('این تبدیل قبلاً برگشت خورده است.');
    }
    if (original.policyId != (command.payload['policyId'] as String?) ||
        original.policyVersion !=
            (command.payload['policyVersion'] as String?)) {
      throw const FormatException(
        'برگشت باید از سیاست ثبت‌شده روی رویداد اصلی استفاده کند.',
      );
    }
    final allocated = BigInt.parse(original.allocatedCarryingToman);
    if (allocated < BigInt.zero) {
      throw const FormatException('بهای ثبت‌شده تبدیل برای برگشت نامعتبر است.');
    }
    final sourceLayer = _c4LayerIncludingZero(original.sourceAssetKey);
    final destLayer = _c4LayerIncludingZero(original.destAssetKey);
    if (sourceLayer == null || destLayer == null) {
      throw const FormatException('لایه بهای تبدیل برای برگشت موجود نیست.');
    }
    if (destLayer.remainingQuantity != original.destQtyAfter ||
        destLayer.carryingCostToman.toString() != original.destCarryingAfter ||
        sourceLayer.remainingQuantity != original.sourceQtyAfter ||
        sourceLayer.carryingCostToman.toString() !=
            original.sourceCarryingAfter) {
      throw const FormatException(
        'برگشت پس از اثر هزینه‌ای بعدی روی استخر مبدأ یا مقصد مجاز نیست.',
      );
    }
    if (destLayer.carryingCostToman < allocated) {
      throw const FormatException('بهای مقصد برای برگشت دقیق کافی نیست.');
    }
    final destQty = ZarExactDecimal.parse(original.destAlloyGrams);
    final sourceQty = ZarExactDecimal.parse(original.sourceAlloyGrams);
    final destNext = ZarExactDecimal.parse(
      destLayer.remainingQuantity,
    ).add(ZarExactDecimal.parseSigned('-${destQty.toString()}'));
    if (destNext.unscaled < BigInt.zero) {
      throw const FormatException('مانده مقصد برای برگشت کافی نیست.');
    }
    destLayer.remainingQuantity = destNext.toString();
    destLayer.carryingCostToman -= allocated;
    if (destNext.unscaled == BigInt.zero &&
        destLayer.carryingCostToman != BigInt.zero) {
      throw const FormatException(
        'برگشت نمی‌تواند مقدار صفر با بهای غیرصفر باقی بگذارد.',
      );
    }
    final sourceNext = ZarExactDecimal.parse(
      sourceLayer.remainingQuantity,
    ).add(sourceQty);
    sourceLayer.remainingQuantity = sourceNext.toString();
    sourceLayer.carryingCostToman += allocated;
    final cashboxId = (command.payload['cashboxId'] as String?)?.trim() ?? '';
    if (cashboxId.isEmpty) {
      throw const FormatException('شناسه صندوق/مکان الزامی است.');
    }
    final inv = store.requireRole(ZarAccountSystemRole.inventoryGold);
    final journals = allocated == BigInt.zero
        ? const <ZarJournalEntry>[]
        : [
            _journal(
              event: event,
              documentNumber: 'C4-NLR-${event.eventId}',
              lines: [
                _debit(inv.accountId, allocated),
                _credit(inv.accountId, allocated),
              ],
              memo:
                  'برگشت تبدیل بدون زیان ${original.sourceAssetKey}←${original.destAssetKey}',
            ),
          ];
    return _BuiltEffects(
      journals: journals,
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: ZarAssetIdentity.parse(original.destAssetKey),
          quantityDelta: '-${destQty.toString()}',
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: ZarAssetIdentity.parse(original.sourceAssetKey),
          quantityDelta: sourceQty.toString(),
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
      ],
      obligationsCreated: const [],
      obligationsUpdated: const [],
      costLayersUpserted: [sourceLayer, destLayer],
    );
  }
}

ZarAssetIdentity _resolveAssetIdentity(Map<String, Object?> payload) {
  final type = (payload['assetType'] as String?)?.toLowerCase();
  final jewelryIntent =
      '${payload['assetType'] ?? ''}'.trim().toLowerCase() == 'jewelry';
  final manufacturedIntent =
      type == 'manufactured' || type == 'manufacturedgold' || type == 'mgold';
  final key = payload['assetIdentityKey'] as String?;
  if (key != null && key.isNotEmpty) {
    final parsed = ZarAssetIdentity.parse(key);
    if (manufacturedIntent && !parsed.isManufacturedGold) {
      throw const FormatException(
        'نیت طلای ساخته‌شده با هویت آب‌شده/غیر mgold هم‌خوان نیست.',
      );
    }
    if (!manufacturedIntent &&
        type != null &&
        type.isNotEmpty &&
        type != 'gold' &&
        parsed.isManufacturedGold) {
      throw const FormatException(
        'هویت mgold با نوع دارایی غیرساخته‌شده هم‌خوان نیست.',
      );
    }
    if (jewelryIntent && !parsed.isJewelryPiece) {
      throw const FormatException(
        'نیت جواهر با هویت صریح خانواده دیگر هم‌خوان نیست.',
      );
    }
    if (parsed.isJewelryPiece &&
        '${payload['assetType'] ?? ''}'.trim().isNotEmpty &&
        !jewelryIntent) {
      throw const FormatException(
        'هویت جواهر با نوع دارایی غیرجواهر هم‌خوان نیست.',
      );
    }
    ZarAccountingFeatureFlags.assertManufacturedPurchaseReceiveAllowed(
      parsed,
      actionFa: 'شناسه دارایی',
    );
    return parsed;
  }
  if (type == 'currency' || type == 'usd' || type == 'fx') {
    final code = (payload['currencyCode'] as String?) ?? 'USD';
    return ZarAssetIdentity.currency(code);
  }
  if (type == 'silver') {
    final fineness = (payload['fineness'] as String?)?.trim();
    ZarSilverIdentityGate.requireExplicitFinenessInput(fineness);
    return ZarAssetIdentity.silver(fineness: fineness);
  }
  if (jewelryIntent) {
    final pieceId =
        (payload['jewelryPieceId'] as String?)?.trim() ??
        (payload['pieceId'] as String?)?.trim();
    if (pieceId == null || pieceId.isEmpty) {
      throw const FormatException('شناسه قطعه جواهر الزامی است.');
    }
    return ZarAssetIdentity.jewelryPiece(pieceId);
  }
  if (manufacturedIntent) {
    if (!ZarAccountingFeatureFlags.anyManufacturedEconomicEnabled) {
      throw const FormatException(
        'ثبت مالی طلای ساخته‌شده تا پذیرش بستهٔ مالی بعدی مجاز نیست.',
      );
    }
    throw const FormatException(
      'هویت mgold بدون assetIdentityKey صریح مجاز نیست.',
    );
  }
  // Default / melted gold path (also accepts legacy goldGrams+fineness payloads).
  // Never silently coerce manufactured → gold:<fineness>.
  final fineness = (payload['fineness'] as String?) ?? '750';
  if (fineness.startsWith('mgold:')) {
    throw const FormatException(
      'نیت طلای ساخته‌شده نمی‌تواند به مسیر آب‌شده سقوط کند.',
    );
  }
  return ZarAssetIdentity.gold(fineness: fineness);
}

extension ZarPostAccountingEventOpeningAr on ZarPostAccountingEvent {
  ZarPostingReceipt postCustomerOpeningReceivable({
    required String personId,
    required BigInt amountToman,
    required String idempotencyKey,
    required String actorId,
    DateTime? effectiveAt,
  }) {
    final at = (effectiveAt ?? DateTime.now()).toUtc();
    store.assertWorkspace(store.workspaceId);
    store.assertFinancialPoster(actorId);

    final fingerprint = 'opening_ar:$personId:$amountToman';
    final existing = store.idempotencyToEventId[idempotencyKey];
    if (existing != null) {
      if (store.idempotencyFingerprint[idempotencyKey] != fingerprint) {
        throw const FormatException('کلید تکرار با محتوای متفاوت رد شد.');
      }
      final event = store.events[existing]!;
      return ZarPostingReceipt(
        event: event,
        journals: store.journals.values
            .where((j) => j.eventId == existing)
            .toList(),
        movements: const [],
        obligationsCreated: store.obligations.values
            .where((o) => o.eventId == existing)
            .toList(),
        obligationsUpdated: const [],
        replayed: true,
        postedAt: event.createdAt,
      );
    }

    store.assertPeriodOpen(at);

    final now = DateTime.now().toUtc();
    final event = ZarAccountingEvent(
      eventId: zarNewId('aev'),
      workspaceId: store.workspaceId,
      idempotencyKey: idempotencyKey,
      economicType: ZarSettlementEconomicType.opening,
      effectiveAt: at,
      createdAt: now,
      actorId: actorId,
      payloadFingerprint: fingerprint,
      memo: 'افتتاحیه طلب اشخاص',
    );
    final ar = store.requireRole(ZarAccountSystemRole.arControl);
    final opening = store.requireRole(ZarAccountSystemRole.openingEquity);
    final journal = ZarJournalEntry(
      journalId: zarNewId('jrn'),
      workspaceId: store.workspaceId,
      eventId: event.eventId,
      documentNumber: 'OAR-${event.eventId}',
      effectiveAt: at,
      createdAt: now,
      periodId: store.openPeriod!.periodId,
      status: ZarJournalStatus.posted,
      policyVersion: store.policy.version,
      actorId: actorId,
      lines: [
        ZarJournalLine(
          lineId: zarNewId('jln'),
          accountId: ar.accountId,
          debitToman: amountToman,
          creditToman: BigInt.zero,
          personId: personId,
        ),
        ZarJournalLine(
          lineId: zarNewId('jln'),
          accountId: opening.accountId,
          debitToman: BigInt.zero,
          creditToman: amountToman,
        ),
      ],
      memo: 'افتتاحیه طلب',
    );
    final obligation = ZarTradeObligation(
      obligationId: zarNewId('tob'),
      workspaceId: store.workspaceId,
      eventId: event.eventId,
      personId: personId,
      direction: ZarObligationDirection.receive,
      assetIdentity: ZarAssetIdentity.currency('TOMAN'),
      originalQuantity: amountToman.toString(),
      remainingQuantity: amountToman.toString(),
      unitLabel: 'TOMAN',
      openedAt: at,
      economicKind: ZarObligationEconomicKind.recognizedReceivable,
    );

    store.events[event.eventId] = event;
    store.idempotencyToEventId[idempotencyKey] = event.eventId;
    store.idempotencyFingerprint[idempotencyKey] = fingerprint;
    store.journals[journal.journalId] = journal;
    store.obligations[obligation.obligationId] = obligation;
    store.audits.add(
      ZarAuditEvent(
        auditId: zarNewId('aud'),
        workspaceId: store.workspaceId,
        eventId: event.eventId,
        actorId: actorId,
        action: 'post',
        at: now,
        detail: 'opening_receivable',
      ),
    );
    return ZarPostingReceipt(
      event: event,
      journals: [journal],
      movements: const [],
      obligationsCreated: [obligation],
      obligationsUpdated: const [],
      replayed: false,
      postedAt: now,
    );
  }

  /// Opening AP (recognized) — not revenue/expense; creates deliver-TOMAN obligation.
  ZarPostingReceipt postCustomerOpeningPayable({
    required String personId,
    required BigInt amountToman,
    required String idempotencyKey,
    required String actorId,
    DateTime? effectiveAt,
  }) {
    final at = (effectiveAt ?? DateTime.now()).toUtc();
    store.assertWorkspace(store.workspaceId);
    store.assertFinancialPoster(actorId);
    ZarCanonicalAccountingCommand.assertSafeTomanInteger(amountToman);

    final fingerprint = 'opening_ap:$personId:$amountToman';
    final existing = store.idempotencyToEventId[idempotencyKey];
    if (existing != null) {
      if (store.idempotencyFingerprint[idempotencyKey] != fingerprint) {
        throw const FormatException('کلید تکرار با محتوای متفاوت رد شد.');
      }
      final event = store.events[existing]!;
      return ZarPostingReceipt(
        event: event,
        journals: store.journals.values
            .where((j) => j.eventId == existing)
            .toList(),
        movements: const [],
        obligationsCreated: store.obligations.values
            .where((o) => o.eventId == existing)
            .toList(),
        obligationsUpdated: const [],
        replayed: true,
        postedAt: event.createdAt,
      );
    }
    store.assertPeriodOpen(at);
    final now = DateTime.now().toUtc();
    final event = ZarAccountingEvent(
      eventId: zarNewId('aev'),
      workspaceId: store.workspaceId,
      idempotencyKey: idempotencyKey,
      economicType: ZarSettlementEconomicType.opening,
      effectiveAt: at,
      createdAt: now,
      actorId: actorId,
      payloadFingerprint: fingerprint,
      memo: 'افتتاحیه بدهی اشخاص',
    );
    final ap = store.requireRole(ZarAccountSystemRole.apControl);
    final opening = store.requireRole(ZarAccountSystemRole.openingEquity);
    final journal = ZarJournalEntry(
      journalId: zarNewId('jrn'),
      workspaceId: store.workspaceId,
      eventId: event.eventId,
      documentNumber: 'OAP-${event.eventId}',
      effectiveAt: at,
      createdAt: now,
      periodId: store.openPeriod!.periodId,
      status: ZarJournalStatus.posted,
      policyVersion: store.policy.version,
      actorId: actorId,
      lines: [
        ZarJournalLine(
          lineId: zarNewId('jln'),
          accountId: opening.accountId,
          debitToman: amountToman,
          creditToman: BigInt.zero,
        ),
        ZarJournalLine(
          lineId: zarNewId('jln'),
          accountId: ap.accountId,
          debitToman: BigInt.zero,
          creditToman: amountToman,
          personId: personId,
        ),
      ],
      memo: 'افتتاحیه بدهی',
    );
    final obligation = ZarTradeObligation(
      obligationId: zarNewId('tob'),
      workspaceId: store.workspaceId,
      eventId: event.eventId,
      personId: personId,
      direction: ZarObligationDirection.deliver,
      assetIdentity: ZarAssetIdentity.currency('TOMAN'),
      originalQuantity: amountToman.toString(),
      remainingQuantity: amountToman.toString(),
      unitLabel: 'TOMAN',
      openedAt: at,
      economicKind: ZarObligationEconomicKind.recognizedPayable,
    );
    store.events[event.eventId] = event;
    store.idempotencyToEventId[idempotencyKey] = event.eventId;
    store.idempotencyFingerprint[idempotencyKey] = fingerprint;
    store.journals[journal.journalId] = journal;
    store.obligations[obligation.obligationId] = obligation;
    return ZarPostingReceipt(
      event: event,
      journals: [journal],
      movements: const [],
      obligationsCreated: [obligation],
      obligationsUpdated: const [],
      replayed: false,
      postedAt: now,
    );
  }

  void _bindJewelryAgreement({
    required ZarAccountingEvent event,
    required ZarPostAccountingCommand command,
    required ZarAssetIdentity asset,
    required String side,
  }) {
    final pieceId = asset.jewelryPieceId ?? '';
    final existing = store.jewelryCatalog.lookup(pieceId);
    final cashboxId = (command.payload['cashboxId'] as String?)?.trim() ?? '';
    if (side == 'buy') {
      if (store.historicalJewelryCarryingOnGoldUnproven()) {
        throw const FormatException(
          'بهای تاریخی جواهر روی حساب ۱۴۰۰ قابل اثبات نیست؛ ثبت موجودی جواهر جدید مسدود است.',
        );
      }
      if (existing != null && existing.active) {
        throw const FormatException('تحصیل متعارض قطعه جواهر فعال رد شد.');
      }
      if (existing != null && !existing.active) {
        throw const FormatException(
          'تحصیل مجدد قطعه جواهر پس از بستن چرخه اصلی در این بسته موکول است.',
        );
      }
      final metal = (command.payload['metalNetGrams'] as String?)?.trim() ?? '';
      final stone = (command.payload['stoneCarats'] as String?)?.trim() ?? '';
      final fineness =
          (command.payload['metalFineness'] as String?)?.trim() ??
          (command.payload['fineness'] as String?)?.trim() ??
          '';
      if (metal.isEmpty || stone.isEmpty || fineness.isEmpty) {
        throw const FormatException(
          'ویژگی فلز و سنگ قطعه جواهر برای تحصیل الزامی است.',
        );
      }
      if (cashboxId.isEmpty) {
        throw const FormatException('مکان قطعه جواهر الزامی است.');
      }
      store.jewelryCatalog.upsert(
        ZarJewelryPieceRecord(
          workspaceId: event.workspaceId,
          pieceId: pieceId,
          metalNetGrams: metal,
          stoneCarats: stone,
          metalFineness: fineness,
          ownership: ZarOwnershipKind.owned,
          cashboxId: cashboxId,
          serial: command.payload['serial'] as String?,
          certificate: command.payload['certificate'] as String?,
          sku: command.payload['sku'] as String?,
          active: false,
        ),
      );
      return;
    }
    if (existing == null || !existing.active) {
      throw const FormatException(
        'فروش قطعه جواهر بدون نمونه فیزیکی فعال مسدود شد.',
      );
    }
    if (existing.ownership != ZarOwnershipKind.owned) {
      throw const FormatException('فروش قطعه جواهر امانی مسدود است.');
    }
    if (cashboxId.isNotEmpty && existing.cashboxId.trim() != cashboxId) {
      throw const FormatException(
        'فروش قطعه جواهر از صندوق بدون موجودی فیزیکی کافی مسدود شد.',
      );
    }
  }

  void _activateJewelryPhysical({
    required ZarAssetIdentity asset,
    required String cashboxId,
    required ZarOwnershipKind ownership,
  }) {
    final pieceId = asset.jewelryPieceId ?? '';
    final existing = store.jewelryCatalog.require(pieceId);
    if (existing.active) {
      throw const FormatException(
        'نمونه فیزیکی فعال دوم برای قطعه جواهر رد شد.',
      );
    }
    store.jewelryCatalog.upsert(
      existing.copyWith(
        ownership: ownership,
        cashboxId: cashboxId,
        active: true,
      ),
    );
  }

  _BuiltEffects _jewelryCustodyDelivery({
    required ZarAccountingEvent event,
    required ZarPostAccountingCommand command,
    required ZarTradeObligation target,
    required ZarTradeObligation updatedAsset,
    required String qty,
    required String cashboxId,
  }) {
    if (ZarExactDecimal.parse(qty).toString() != '1') {
      throw const FormatException(
        'جابجایی امانی جواهر فقط با تعداد دقیقاً ۱ مجاز است.',
      );
    }
    final pieceId = target.assetIdentity.jewelryPieceId ?? '';
    if (target.direction == ZarObligationDirection.receive) {
      final existing = store.jewelryCatalog.lookup(pieceId);
      if (existing != null && existing.active) {
        throw const FormatException(
          'نمونه فیزیکی فعال دوم برای قطعه جواهر رد شد.',
        );
      }
      final hadPhysical = store.movements.values.any(
        (m) => m.assetIdentity.key == target.assetIdentity.key,
      );
      if (existing != null && !existing.active && hadPhysical) {
        throw const FormatException(
          'تحصیل مجدد قطعه جواهر پس از بستن چرخه اصلی در این بسته موکول است.',
        );
      }
      if (existing == null) {
        final metal =
            (command.payload['metalNetGrams'] as String?)?.trim() ?? '';
        final stone = (command.payload['stoneCarats'] as String?)?.trim() ?? '';
        final fineness =
            (command.payload['metalFineness'] as String?)?.trim() ?? '';
        if (metal.isEmpty || stone.isEmpty || fineness.isEmpty) {
          throw const FormatException(
            'ویژگی فلز و سنگ قطعه جواهر امانی الزامی است.',
          );
        }
        store.jewelryCatalog.upsert(
          ZarJewelryPieceRecord(
            workspaceId: event.workspaceId,
            pieceId: pieceId,
            metalNetGrams: metal,
            stoneCarats: stone,
            metalFineness: fineness,
            ownership: ZarOwnershipKind.consignment,
            cashboxId: cashboxId,
            serial: command.payload['serial'] as String?,
            certificate: command.payload['certificate'] as String?,
            sku: command.payload['sku'] as String?,
            active: true,
          ),
        );
      } else {
        store.jewelryCatalog.upsert(
          existing.copyWith(
            ownership: ZarOwnershipKind.consignment,
            cashboxId: cashboxId,
            active: true,
          ),
        );
      }
      final custody = ZarTradeObligation(
        obligationId: zarNewId('tob'),
        workspaceId: event.workspaceId,
        eventId: event.eventId,
        personId: target.personId,
        direction: ZarObligationDirection.deliver,
        assetIdentity: target.assetIdentity,
        originalQuantity: '1',
        remainingQuantity: '1',
        unitLabel: 'piece',
        openedAt: event.effectiveAt,
        economicKind: ZarObligationEconomicKind.custody,
        linkedTradeId: target.linkedTradeId,
        sourceDealId: target.sourceDealId,
      );
      return _BuiltEffects(
        journals: const [],
        movements: [
          ZarPhysicalAssetMovement(
            movementId: zarNewId('pam'),
            workspaceId: event.workspaceId,
            eventId: event.eventId,
            cashboxId: cashboxId,
            assetIdentity: target.assetIdentity,
            quantityDelta: '1',
            ownership: ZarOwnershipKind.consignment,
            effectiveAt: event.effectiveAt,
          ),
        ],
        obligationsCreated: [custody],
        obligationsUpdated: [updatedAsset],
      );
    }
    final catalog = store.jewelryCatalog.require(pieceId);
    if (!catalog.active || catalog.ownership != ZarOwnershipKind.consignment) {
      throw const FormatException(
        'بازگشت امانی فقط برای قطعه جواهر امانی فعال مجاز است.',
      );
    }
    if (catalog.cashboxId.trim() != cashboxId.trim()) {
      throw const FormatException(
        'صندوق بازگشت امانی با مکان فعلی قطعه هم‌خوان نیست.',
      );
    }
    if (target.economicKind != ZarObligationEconomicKind.custody) {
      throw const FormatException(
        'بازگشت امانی باید به تعهد امانی اصلی همان قطعه وصل شود.',
      );
    }
    final claimedPerson = '${command.payload['personId'] ?? ''}'.trim();
    if (claimedPerson.isNotEmpty && claimedPerson != target.personId) {
      throw const FormatException('بازگشت امانی برای مالک اصلی دیگری رد شد.');
    }
    store.jewelryCatalog.upsert(catalog.copyWith(active: false));
    final updated = <ZarTradeObligation>[
      updatedAsset,
      if (target.isOpen)
        target.copyWithRemaining('0', closedAt: event.effectiveAt),
    ];
    return _BuiltEffects(
      journals: const [],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: target.assetIdentity,
          quantityDelta: '-1',
          ownership: ZarOwnershipKind.consignment,
          effectiveAt: event.effectiveAt,
        ),
      ],
      obligationsCreated: const [],
      obligationsUpdated: updated,
    );
  }
}

void _assertCollectionTarget({
  required ZarTradeObligation target,
  required String workspaceId,
  required String personId,
  required DateTime effectiveAt,
}) {
  if (target.workspaceId != workspaceId) {
    throw const FormatException('تعهد متعلق به فضای کاری دیگری است.');
  }
  if (target.personId != personId) {
    throw const FormatException('تعهد متعلق به شخص دیگری است.');
  }
  if (target.direction != ZarObligationDirection.receive) {
    throw const FormatException('فقط تعهد دریافتنی قابل وصول است.');
  }
  if (target.assetIdentity.key != 'currency:TOMAN') {
    throw const FormatException('هویت دارایی تعهد با وصول تومان سازگار نیست.');
  }
  if (!target.isRecognizedReceivable) {
    throw const FormatException(
      'وصول فقط روی حساب دریافتنی شناسایی‌شده مجاز است.',
    );
  }
  if (!target.isOpen) {
    throw const FormatException('تعهد بسته‌شده قابل وصول نیست.');
  }
  if (effectiveAt.toUtc().isBefore(target.openedAt.toUtc())) {
    throw const FormatException('تاریخ وصول قبل از ایجاد تعهد است.');
  }
}

class _BuiltEffects {
  const _BuiltEffects({
    required this.journals,
    required this.movements,
    required this.obligationsCreated,
    required this.obligationsUpdated,
    this.costLayersUpserted = const [],
  });

  final List<ZarJournalEntry> journals;
  final List<ZarPhysicalAssetMovement> movements;
  final List<ZarTradeObligation> obligationsCreated;
  final List<ZarTradeObligation> obligationsUpdated;
  final List<ZarCostBasisLayer> costLayersUpserted;
}

BigInt _requirePositiveToman(Object? raw) {
  final v = raw is int
      ? BigInt.from(raw)
      : raw is BigInt
      ? raw
      : BigInt.parse('$raw');
  if (v <= BigInt.zero) {
    throw const FormatException('مبلغ تومان باید مثبت باشد.');
  }
  return v;
}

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

extension on ZarPostAccountingEvent {
  ZarJournalEntry _journal({
    required ZarAccountingEvent event,
    required String documentNumber,
    required List<ZarJournalLine> lines,
    String? memo,
    String? reversesJournalId,
  }) => ZarJournalEntry(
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
    reversesJournalId: reversesJournalId,
    memo: memo,
  );
}
