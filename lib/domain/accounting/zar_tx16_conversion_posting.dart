import '../zar_domain_models.dart';
import '../zar_id_generator.dart';
import 'zar_accounting_event.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_cost_basis.dart';
import 'zar_journal.dart';
import 'zar_physical_movement.dart';
import 'zar_post_accounting_event.dart';
import 'zar_trade_obligation.dart';
import 'zar_tx16_conversion.dart';

class ZarTx16BuiltEffects {
  const ZarTx16BuiltEffects({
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

/// Canonical TX-16 posting on the existing ledger. No second writer.
class ZarTx16ConversionPosting {
  ZarTx16ConversionPosting(this.store);

  final ZarAccountingLedgerStore store;

  ZarTx16BuiltEffects build(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    ZarTx16Conversion.assertEnabled(actionFa: command.economicType.name);
    switch (command.economicType) {
      case ZarSettlementEconomicType.fxArConversionAgreement:
        return _agreement(event, command);
      case ZarSettlementEconomicType.fxArConversionReceipt:
        return _receipt(event, command);
      case ZarSettlementEconomicType.fxArConversionReceiptReversal:
        return _reversal(event, command);
      default:
        throw FormatException(
          'نوع تبدیل پشتیبانی نمی‌شود: ${command.economicType.name}',
        );
    }
  }

  ZarTx16BuiltEffects _agreement(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    _validatedReceiptShape(event, command.payload, requireOpenCover: true);
    return const ZarTx16BuiltEffects(
      journals: [],
      movements: [],
      obligationsCreated: [],
      obligationsUpdated: [],
    );
  }

  ZarTx16BuiltEffects _receipt(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final payload = command.payload;
    ZarTx16Conversion.requireAffirmativeReceiptConfirmation(payload);
    final shape = _validatedReceiptShape(event, payload, requireOpenCover: true);
    final rateAt = ZarTx16Conversion.requireRateTime(payload['agreedRateAt']);
    ZarTx16Conversion.requireRateNotAfter(rateAt, event.effectiveAt);
    final agreementId = '${payload['agreementEventId'] ?? ''}'.trim();
    if (agreementId.isNotEmpty) {
      final agreement = store.events[agreementId];
      if (agreement == null ||
          agreement.workspaceId != event.workspaceId ||
          agreement.economicType !=
              ZarSettlementEconomicType.fxArConversionAgreement) {
        throw const FormatException('توافق اصلی تبدیل یافت نشد.');
      }
      if (event.effectiveAt.toUtc().isBefore(agreement.effectiveAt.toUtc())) {
        throw const FormatException('دریافت پیوندی قبل از توافق مجاز نیست.');
      }
      final sealed = store.eventCommandPayloads[agreementId];
      if (sealed == null) {
        throw const FormatException('محتوای توافق مهرشده موجود نیست.');
      }
      ZarTx16Conversion.assertSealedAgreementMatch(
        agreementPayload: sealed,
        receiptPayload: {
          ...payload,
          'equivalentToman': shape.equivalent.toString(),
        },
      );
      for (final existing in store.events.values) {
        if (existing.eventId == event.eventId) continue;
        if (existing.economicType !=
            ZarSettlementEconomicType.fxArConversionReceipt) {
          continue;
        }
        final prior = store.eventCommandPayloads[existing.eventId];
        if (prior != null &&
            '${prior['agreementEventId'] ?? ''}'.trim() == agreementId) {
          throw const FormatException(
            'توافق مهرشده قبلاً با دریافت دیگری مصرف شده است.',
          );
        }
      }
    }

    final fx = store.requireRole(ZarAccountSystemRole.inventoryFx);
    final ar = store.requireRole(ZarAccountSystemRole.arControl);
    final lines = <ZarJournalLine>[
      _debit(fx.accountId, shape.equivalent, personId: shape.personId),
      if (shape.cash > BigInt.zero)
        _debit(
          store.requireRole(ZarAccountSystemRole.cashbox(shape.cashboxId)).accountId,
          shape.cash,
          cashboxId: shape.cashboxId,
          personId: shape.personId,
        ),
      _credit(ar.accountId, shape.equivalent + shape.cash, personId: shape.personId),
    ];
    final remaining = BigInt.parse(shape.target.remainingQuantity) -
        (shape.equivalent + shape.cash);
    final updated = shape.target.copyWithRemaining(
      remaining.toString(),
      closedAt: remaining == BigInt.zero ? event.effectiveAt : null,
    );
    final layer = ZarMovingWeightedAverage.acquireOnto(
      existing: store.costLayerForAsset(shape.asset.key),
      workspaceId: event.workspaceId,
      asset: shape.asset,
      acquiredQuantity: shape.quantity,
      acquisitionCostToman: shape.equivalent,
      acquisitionEventId: event.eventId,
      effectiveAt: event.effectiveAt,
      policy: store.policy,
      method: store.policy.meltedGoldCostMethod,
    );
    return ZarTx16BuiltEffects(
      journals: [
        _journal(
          event: event,
          documentNumber: 'TX16-RCV-${event.eventId}',
          lines: lines,
          memo: 'دریافت ارز بابت طلب تومانی',
        ),
      ],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: shape.cashboxId,
          assetIdentity: shape.asset,
          quantityDelta: shape.quantity,
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
        if (shape.cash > BigInt.zero)
          ZarPhysicalAssetMovement(
            movementId: zarNewId('pam'),
            workspaceId: event.workspaceId,
            eventId: event.eventId,
            cashboxId: shape.cashboxId,
            assetIdentity: ZarAssetIdentity.currency('TOMAN'),
            quantityDelta: shape.cash.toString(),
            ownership: ZarOwnershipKind.owned,
            effectiveAt: event.effectiveAt,
          ),
      ],
      obligationsCreated: const [],
      obligationsUpdated: [updated],
      costLayersUpserted: [layer],
    );
  }

  ZarTx16BuiltEffects _reversal(
    ZarAccountingEvent event,
    ZarPostAccountingCommand command,
  ) {
    final originalId =
        '${command.payload['originalEventId'] ?? ''}'.trim();
    if (originalId.isEmpty) {
      throw const FormatException('برگشت تبدیل به رویداد اصلی نیاز دارد.');
    }
    final original = store.events[originalId];
    if (original == null || original.workspaceId != event.workspaceId) {
      throw const FormatException('رویداد اصلی تبدیل یافت نشد.');
    }
    if (original.economicType !=
        ZarSettlementEconomicType.fxArConversionReceipt) {
      throw const FormatException('فقط دریافت تأییدشده تبدیل قابل برگشت است.');
    }
    if (event.effectiveAt.toUtc().isBefore(original.effectiveAt.toUtc())) {
      throw const FormatException('برگشت قبل از دریافت اصلی مجاز نیست.');
    }
    for (final existing in store.events.values) {
      if (existing.economicType !=
          ZarSettlementEconomicType.fxArConversionReceiptReversal) {
        continue;
      }
      if (store.eventOriginalEventIds[existing.eventId] == originalId) {
        throw const FormatException('برگشت تکراری تبدیل رد شد.');
      }
    }
    final originalPayload = store.eventCommandPayloads[originalId];
    if (originalPayload == null) {
      throw const FormatException('محتوای رویداد اصلی تبدیل موجود نیست.');
    }
    ZarTx16Conversion.requirePersistedIntegrity(store, original);
    if (ZarTx16Conversion.optionalTomanCash(originalPayload['tomanCashAmount']) >
        BigInt.zero) {
      throw const FormatException(
        'برگشت دریافت ترکیبی بدون قرارداد دامنه مسدود است.',
      );
    }
    final qty = '${originalPayload['quantity'] ?? ''}'.trim();
    final rate = '${originalPayload['agreedRateToman'] ?? ''}'.trim();
    final equivalent = ZarTx16Conversion.requireMatchingEquivalent(
      quantity: qty,
      agreedRateToman: rate,
      claimedEquivalent: originalPayload['equivalentToman'],
    );
    ZarTx16Conversion.requireRateTime(originalPayload['agreedRateAt']);
    final asset = ZarTx16Conversion.requireEligibleFx(
      '${originalPayload['assetIdentityKey'] ?? ''}',
    );
    final cashboxId = '${originalPayload['cashboxId'] ?? ''}'.trim();
    final personId = '${originalPayload['personId'] ?? ''}'.trim();
    final obligationId = '${originalPayload['obligationId'] ?? ''}'.trim();
    final originalMove = ZarTx16Conversion.fxMovementForEvent(
      store,
      originalId,
      asset.key,
    );
    if (originalMove == null ||
        originalMove.cashboxId != cashboxId ||
        originalMove.ownership != ZarOwnershipKind.owned ||
        originalMove.quantityDelta != qty) {
      throw const FormatException(
        'صندوق، مالکیت یا مقدار اصلی دریافت برای برگشت قابل اثبات نیست.',
      );
    }
    final target = store.obligations[obligationId];
    if (target == null ||
        target.workspaceId != event.workspaceId ||
        target.personId != personId ||
        target.assetIdentity.key != 'currency:TOMAN' ||
        !target.isRecognizedReceivable) {
      throw const FormatException('تعهد اصلی طلب تومانی برای برگشت معتبر نیست.');
    }
    if (ZarTx16Conversion.hasLaterFxDisposition(
      store: store,
      assetIdentityKey: asset.key,
      originalEventId: originalId,
      originalEffectiveAt: original.effectiveAt,
    )) {
      throw const FormatException(
        'برگشت پس از خروج از استخر بهای موزون متوقف شد.',
      );
    }
    final layer = store.costLayerForAsset(asset.key);
    if (layer == null) {
      throw const FormatException(
        'مقدار یا بهای اصلی دریافت برای برگشت قابل اثبات نیست.',
      );
    }
    final remQty = ZarExactDecimal.parse(layer.remainingQuantity);
    final take = ZarExactDecimal.parse(qty);
    final nextQty = remQty.add(ZarExactDecimal.parseSigned('-${take.toString()}'));
    if (nextQty.unscaled < BigInt.zero) {
      throw const FormatException(
        'مقدار اصلی دریافت برای برگشت در استخر باقی نمانده است.',
      );
    }
    if (layer.carryingCostToman < equivalent) {
      throw const FormatException(
        'بهای اصلی دریافت برای برگشت قابل اثبات نیست.',
      );
    }
    layer.remainingQuantity = nextQty.toString();
    layer.carryingCostToman -= equivalent;
    if (nextQty.unscaled == BigInt.zero &&
        layer.carryingCostToman != BigInt.zero) {
      throw const FormatException(
        'برگشت نباید بهای باقی‌مانده بدون مقدار بسازد.',
      );
    }
    if (layer.carryingCostToman < BigInt.zero) {
      throw const FormatException('بهای منفی موجودی ارز مجاز نیست.');
    }
    ZarTx16Conversion.assertCurrentObligationState(
      store: store,
      obligationId: obligationId,
    );
    final remaining = BigInt.parse(target.remainingQuantity) + equivalent;
    if (remaining > BigInt.parse(target.originalQuantity)) {
      throw const FormatException('بازگشایی طلب از مقدار اصلی بیشتر است.');
    }
    final updated = target.copyWithRemaining(remaining.toString());
    final fx = store.requireRole(ZarAccountSystemRole.inventoryFx);
    final ar = store.requireRole(ZarAccountSystemRole.arControl);
    return ZarTx16BuiltEffects(
      journals: [
        _journal(
          event: event,
          documentNumber: 'TX16-REV-${event.eventId}',
          lines: [
            _debit(ar.accountId, equivalent, personId: personId),
            _credit(fx.accountId, equivalent, personId: personId),
          ],
          memo: 'برگشت دریافت ارز بابت طلب تومانی',
        ),
      ],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: asset,
          quantityDelta: '-$qty',
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
      ],
      obligationsCreated: const [],
      obligationsUpdated: [updated],
      costLayersUpserted: [layer],
    );
  }

  _ReceiptShape _validatedReceiptShape(
    ZarAccountingEvent event,
    Map<String, Object?> payload, {
    required bool requireOpenCover,
  }) {
    if ('${payload['direction'] ?? ''}'.trim() == 'pay' ||
        '${payload['side'] ?? ''}'.trim() == 'pay') {
      throw const FormatException(
        'پرداخت بدهی با ارز در این دامنه معوق است.',
      );
    }
    if ('${payload['bankAccountId'] ?? ''}'.trim().isNotEmpty) {
      throw const FormatException('بانک ارزی در این دامنه معوق است.');
    }
    ZarTx16Conversion.rejectAutoRate(payload);
    final rateAt = ZarTx16Conversion.requireRateTime(payload['agreedRateAt']);
    ZarTx16Conversion.requireRateNotAfter(rateAt, event.effectiveAt);
    final personId = '${payload['personId'] ?? ''}'.trim();
    final cashboxId = '${payload['cashboxId'] ?? ''}'.trim();
    final obligationId = '${payload['obligationId'] ?? ''}'.trim();
    if (personId.isEmpty || cashboxId.isEmpty || obligationId.isEmpty) {
      throw const FormatException(
        'شخص، صندوق و طلب تومانی برای تبدیل الزامی است.',
      );
    }
    store.requireRole(ZarAccountSystemRole.cashbox(cashboxId));
    final quantity = ZarTx16Conversion.requireCanonicalFxQuantity(
      assetIdentityKey: '${payload['assetIdentityKey'] ?? ''}',
      quantity: '${payload['quantity'] ?? ''}',
      unit: payload['unit'] ?? payload['quantityUnit'],
    );
    final asset = ZarTx16Conversion.requireEligibleFx(
      '${payload['assetIdentityKey'] ?? ''}',
    );
    final equivalent = ZarTx16Conversion.requireMatchingEquivalent(
      quantity: quantity,
      agreedRateToman: '${payload['agreedRateToman'] ?? ''}',
      claimedEquivalent: payload['equivalentToman'],
    );
    final cash = ZarTx16Conversion.optionalTomanCash(payload['tomanCashAmount']);
    final target = ZarTx16Conversion.requireTomanAr(
      store: store,
      workspaceId: event.workspaceId,
      personId: personId,
      obligationId: obligationId,
      effectiveAt: event.effectiveAt,
    );
    if (requireOpenCover) {
      final remaining = BigInt.parse(target.remainingQuantity);
      if (equivalent + cash > remaining) {
        throw const FormatException('مبلغ وصول از مانده طلب بیشتر است.');
      }
    }
    return _ReceiptShape(
      personId: personId,
      cashboxId: cashboxId,
      target: target,
      asset: asset,
      quantity: quantity,
      equivalent: equivalent,
      cash: cash,
    );
  }

  ZarJournalEntry _journal({
    required ZarAccountingEvent event,
    required String documentNumber,
    required List<ZarJournalLine> lines,
    String? memo,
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

class _ReceiptShape {
  const _ReceiptShape({
    required this.personId,
    required this.cashboxId,
    required this.target,
    required this.asset,
    required this.quantity,
    required this.equivalent,
    required this.cash,
  });

  final String personId;
  final String cashboxId;
  final ZarTradeObligation target;
  final ZarAssetIdentity asset;
  final String quantity;
  final BigInt equivalent;
  final BigInt cash;
}
