import '../zar_domain_models.dart';
import '../zar_id_generator.dart';
import 'zar_account.dart';
import 'zar_accounting_event.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_asset_posting_validation.dart';
import 'zar_cost_basis.dart';
import 'zar_journal.dart';
import 'zar_physical_movement.dart';
import 'zar_trade_obligation.dart';

/// Effects produced by a correction command. The posting engine applies them
/// atomically. This is not a second cost engine.
class ZarCorrectionEffects {
  const ZarCorrectionEffects({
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

/// Sale/purchase returns, agreement cancellation, and controlled manual journals.
///
/// Return cost comes only from the original transaction's journal evidence.
/// Current market price and a different pool's WAC are not substitutes.
abstract final class ZarCorrectionPosting {
  static ZarCorrectionEffects saleReturn({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
  }) {
    return _physicalReturn(
      store: store,
      event: event,
      payload: payload,
      sale: true,
    );
  }

  static ZarCorrectionEffects purchaseReturn({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
  }) {
    return _physicalReturn(
      store: store,
      event: event,
      payload: payload,
      sale: false,
    );
  }

  static ZarCorrectionEffects cancelAgreement({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
  }) {
    final tradeId = _requiredText(payload['tradeId'], 'شناسه معامله');
    _requiredReason(payload['reason']);
    final open = store.obligations.values
        .where(
          (o) =>
              o.workspaceId == store.workspaceId &&
              o.linkedTradeId == tradeId &&
              o.economicKind == ZarObligationEconomicKind.executoryTrade &&
              o.isOpen,
        )
        .toList();
    if (open.isEmpty) {
      throw const FormatException('توافق بازِ ایفانشده برای ابطال یافت نشد.');
    }
    for (final obl in store.obligations.values) {
      if (obl.linkedTradeId != tradeId) continue;
      final fulfilled = store.obligationFulfilments.any(
        (f) => f.obligationId == obl.obligationId,
      );
      if (fulfilled ||
          obl.economicKind == ZarObligationEconomicKind.recognizedReceivable ||
          obl.economicKind == ZarObligationEconomicKind.recognizedPayable) {
        throw const FormatException(
          'توافقی که تحویل یا شناسایی مالی دارد با ابطال ساده بسته نمی‌شود.',
        );
      }
    }
    return ZarCorrectionEffects(
      journals: const [],
      movements: const [],
      obligationsCreated: const [],
      obligationsUpdated: [
        for (final obl in open)
          obl.copyWithRemaining('0', closedAt: event.effectiveAt),
      ],
    );
  }

  static ZarCorrectionEffects manualJournal({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
  }) {
    _requiredReason(payload['reason']);
    final rawLines = payload['lines'];
    if (rawLines is! List || rawLines.length < 2) {
      throw const FormatException('سند دستی حداقل دو خط متوازن لازم دارد.');
    }
    final lines = <ZarJournalLine>[];
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    for (final raw in rawLines) {
      if (raw is! Map) {
        throw const FormatException('خط سند دستی نامعتبر است.');
      }
      final map = raw.cast<Object?, Object?>();
      if (map['personId'] != null || map['cashboxId'] != null) {
        throw const FormatException(
          'سند دستی نمی‌تواند دفتر شخص یا صندوق را دور بزند.',
        );
      }
      final account = _manualAccount(store, map);
      final role = account.systemRole ?? '';
      if (role.startsWith(ZarAccountSystemRole.cashboxPrefix) ||
          _blockedManualRoles.contains(role)) {
        throw const FormatException(
          'سند دستی نمی‌تواند موجودی، صندوق یا دفتر شخص را جابه‌جا کند.',
        );
      }
      final d = _optionalToman(map['debitToman']);
      final c = _optionalToman(map['creditToman']);
      if ((d > BigInt.zero) == (c > BigInt.zero)) {
        throw const FormatException('هر خط سند دستی فقط یک طرف دارد.');
      }
      debit += d;
      credit += c;
      lines.add(
        ZarJournalLine(
          lineId: zarNewId('jln'),
          accountId: account.accountId,
          debitToman: d,
          creditToman: c,
          memo: payload['reason'] as String?,
        ),
      );
    }
    if (debit != credit || debit <= BigInt.zero) {
      throw const FormatException('سند دستی نامتوازن رد شد.');
    }
    return ZarCorrectionEffects(
      journals: [
        _journal(
          store: store,
          event: event,
          documentNumber: 'MAN-${event.eventId}',
          lines: lines,
          memo: 'سند دستی;reason=${payload['reason']}',
        ),
      ],
      movements: const [],
      obligationsCreated: const [],
      obligationsUpdated: const [],
    );
  }

  static ZarCorrectionEffects _physicalReturn({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required Map<String, Object?> payload,
    required bool sale,
  }) {
    final reason = _requiredReason(payload['reason']);
    final personId = _requiredText(payload['personId'], 'شخص');
    final cashboxId = _requiredText(payload['cashboxId'], 'صندوق');
    final originalId = _requiredText(payload['originalEventId'], 'رویداد اصلی');
    final original = store.events[originalId];
    if (original == null || original.workspaceId != store.workspaceId) {
      throw const FormatException('رویداد اصلی برگشت در این فضای کاری نیست.');
    }
    if (original.economicType != ZarSettlementEconomicType.delivery) {
      throw const FormatException('برگشت فقط به تحویل شناسایی‌شده وصل می‌شود.');
    }
    if (!event.effectiveAt.isAfter(original.effectiveAt) &&
        event.effectiveAt != original.effectiveAt) {
      throw const FormatException(
        'برگشتِ قبل از تاریخ مؤثر اصلی نیاز به سیاست WAC گذشته دارد و رد شد.',
      );
    }
    final movement = _assetMovement(store, originalId, inbound: !sale);
    final asset = movement.assetIdentity;
    final claimed = payload['assetIdentityKey'] as String?;
    if (claimed != null && claimed != asset.key) {
      throw const FormatException('دارایی برگشت با معامله اصلی یکی نیست.');
    }
    final obligation = _fulfilledObligation(store, originalId, asset.key);
    if (obligation.personId != personId) {
      throw const FormatException('برگشت برای شخص دیگری از معامله اصلی رد شد.');
    }
    if (_journalReversed(store, originalId)) {
      throw const FormatException(
        'سند اصلی قبلاً ابطال شده؛ برگشت فیزیکی جداگانه رد شد.',
      );
    }
    final originalQty = _absQty(movement.quantityDelta);
    final journals = store.journals.values.where((j) => j.eventId == originalId);
    final cogsAccount = store.requireRole(ZarAccountSystemRole.cogs).accountId;
    final invAccount = store
        .requireRole(
          asset.assetType == ZarAssetType.currency
              ? ZarAccountSystemRole.inventoryFx
              : ZarAccountSystemRole.inventoryGold,
        )
        .accountId;
    var originalCost = BigInt.zero;
    var originalConsideration = BigInt.zero;
    var sawCostLine = false;
    for (final journal in journals) {
      for (final line in journal.lines) {
        if (line.accountId == cogsAccount && line.debitToman > BigInt.zero) {
          originalCost += line.debitToman;
          sawCostLine = true;
        }
        if (line.accountId == invAccount && line.debitToman > BigInt.zero) {
          originalCost += line.debitToman;
          sawCostLine = true;
        }
        if (line.accountId == cogsAccount && line.creditToman > BigInt.zero) {
          continue;
        }
        if (_isRevenueCredit(store, line)) {
          originalConsideration += line.creditToman;
        }
        if (!sale &&
            line.accountId ==
                store.requireRole(ZarAccountSystemRole.apControl).accountId &&
            line.creditToman > BigInt.zero) {
          originalConsideration += line.creditToman;
        }
      }
    }
    if (!sawCostLine || originalCost <= BigInt.zero) {
      throw const FormatException(
        'بهای اصلی این تحویل برای برگشت در دسترس نیست.',
      );
    }
    if (sale && originalConsideration <= BigInt.zero) {
      throw const FormatException('مبلغ فروش اصلی برای برگشت در دسترس نیست.');
    }
    if (!sale) {
      originalConsideration = originalCost;
    }
    final prior = _priorReturns(store, originalId, sale: sale);
    final takeRaw = payload['quantity']! as String;
    final take = ZarAssetPostingValidation.requireValidPostingQuantity(
      asset: asset,
      quantity: takeRaw,
      unitLabel: obligation.unitLabel,
      trustedCurrencyCodes: store.trustedCurrencyCodes,
    ).quantity;
    final alreadyQty = prior.qty;
    final remainingQty = ZarExactDecimal.parse(originalQty)
        .add(ZarExactDecimal.parseSigned('-$alreadyQty'));
    final after = remainingQty.add(ZarExactDecimal.parseSigned('-$take'));
    if (after.unscaled < BigInt.zero) {
      throw const FormatException(
        'مقدار برگشت از مانده معامله اصلی بیشتر است.',
      );
    }
    final costPortion = zarProportionalConsideration(
      totalQuantity: originalQty,
      portionQuantity: take,
      totalConsiderationToman: originalCost,
      alreadyAllocated: prior.cost,
      remainingQuantityAfterPortion: after.toString(),
    );
    final moneyPortion = zarProportionalConsideration(
      totalQuantity: originalQty,
      portionQuantity: take,
      totalConsiderationToman: originalConsideration,
      alreadyAllocated: prior.money,
      remainingQuantityAfterPortion: after.toString(),
    );
    if (prior.cost + costPortion > originalCost ||
        prior.money + moneyPortion > originalConsideration) {
      throw const FormatException(
        'جمع برگشت از بهای یا مبلغ اصلی بیشتر است.',
      );
    }
    final layer = _layer(store, asset.key);
    late final ZarCostBasisLayer nextLayer;
    if (sale) {
      nextLayer = ZarMovingWeightedAverage.acquireOnto(
        existing: layer,
        workspaceId: event.workspaceId,
        asset: asset,
        acquiredQuantity: take,
        acquisitionCostToman: costPortion,
        acquisitionEventId: layer?.acquisitionEventId ?? event.eventId,
        effectiveAt: event.effectiveAt,
        policy: store.policy,
        method: layer?.method ?? store.policy.meltedGoldCostMethod,
      );
    } else {
      if (layer == null) {
        throw const FormatException(
          'لایه بهای خرید اصلی برای برگشت در دسترس نیست.',
        );
      }
      final have = store.cashboxQuantity(
        cashboxId: cashboxId,
        identity: asset,
        ownershipFilter: ZarOwnershipKind.owned,
      );
      final headroom = ZarExactDecimal.parse(have)
          .add(ZarExactDecimal.parseSigned('-$take'));
      if (headroom.unscaled < BigInt.zero) {
        throw const FormatException('موجودی فیزیکی برای برگشت خرید کافی نیست.');
      }
      final layerQty = ZarExactDecimal.parse(layer.remainingQuantity)
          .add(ZarExactDecimal.parseSigned('-$take'));
      if (layerQty.unscaled < BigInt.zero ||
          layer.carryingCostToman < costPortion) {
        throw const FormatException(
          'بهای اصلی این خرید دیگر به‌صورت قابل‌تفکیک روی لایه نیست.',
        );
      }
      layer.remainingQuantity = layerQty.toString();
      layer.carryingCostToman -= costPortion;
      nextLayer = layer;
    }

    final lines = <ZarJournalLine>[];
    final created = <ZarTradeObligation>[];
    final updated = <ZarTradeObligation>[];
    if (sale) {
      final salesReturns =
          store.requireRole(ZarAccountSystemRole.salesReturns).accountId;
      lines.add(_line(invAccount, debit: costPortion));
      lines.add(_line(cogsAccount, credit: costPortion));
      lines.add(_line(salesReturns, debit: moneyPortion, personId: personId));
      _settleReturnMoney(
        store: store,
        event: event,
        personId: personId,
        tradeId: obligation.linkedTradeId,
        amount: moneyPortion,
        sale: true,
        lines: lines,
        created: created,
        updated: updated,
      );
    } else {
      lines.add(_line(invAccount, credit: costPortion));
      _settleReturnMoney(
        store: store,
        event: event,
        personId: personId,
        tradeId: obligation.linkedTradeId,
        amount: moneyPortion,
        sale: false,
        lines: lines,
        created: created,
        updated: updated,
      );
    }
    final memo =
        'returnOf=$originalId;qty=$take;cost=$costPortion;consideration=$moneyPortion;reason=$reason';
    return ZarCorrectionEffects(
      journals: [
        _journal(
          store: store,
          event: event,
          documentNumber: '${sale ? 'SRET' : 'PRET'}-${event.eventId}',
          lines: lines,
          memo: memo,
        ),
      ],
      movements: [
        ZarPhysicalAssetMovement(
          movementId: zarNewId('pam'),
          workspaceId: event.workspaceId,
          eventId: event.eventId,
          cashboxId: cashboxId,
          assetIdentity: asset,
          quantityDelta: sale ? take : '-$take',
          ownership: ZarOwnershipKind.owned,
          effectiveAt: event.effectiveAt,
        ),
      ],
      obligationsCreated: created,
      obligationsUpdated: updated,
      costLayersUpserted: [nextLayer],
    );
  }

  static void _settleReturnMoney({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required String personId,
    required String? tradeId,
    required BigInt amount,
    required bool sale,
    required List<ZarJournalLine> lines,
    required List<ZarTradeObligation> created,
    required List<ZarTradeObligation> updated,
  }) {
    final wantedKind = sale
        ? ZarObligationEconomicKind.recognizedReceivable
        : ZarObligationEconomicKind.recognizedPayable;
    final open = store.obligations.values.where(
      (o) =>
          o.workspaceId == store.workspaceId &&
          o.personId == personId &&
          o.linkedTradeId == tradeId &&
          o.economicKind == wantedKind &&
          o.isOpen &&
          o.assetIdentity.key == 'currency:TOMAN',
    );
    var left = amount;
    for (final obl in open) {
      if (left <= BigInt.zero) break;
      final rem = BigInt.parse(obl.remainingQuantity);
      final cut = rem < left ? rem : left;
      final next = rem - cut;
      updated.add(
        obl.copyWithRemaining(
          next.toString(),
          closedAt: next == BigInt.zero ? event.effectiveAt : null,
        ),
      );
      final account = store
          .requireRole(
            sale
                ? ZarAccountSystemRole.arControl
                : ZarAccountSystemRole.apControl,
          )
          .accountId;
      if (sale) {
        lines.add(_line(account, credit: cut, personId: personId));
      } else {
        lines.add(_line(account, debit: cut, personId: personId));
      }
      left -= cut;
    }
    if (left <= BigInt.zero) return;
    if (sale) {
      final ap = store.requireRole(ZarAccountSystemRole.apControl).accountId;
      lines.add(_line(ap, credit: left, personId: personId));
      created.add(
        _moneyObligation(
          event: event,
          personId: personId,
          tradeId: tradeId,
          amount: left,
          direction: ZarObligationDirection.deliver,
          kind: ZarObligationEconomicKind.recognizedPayable,
        ),
      );
    } else {
      final ar = store.requireRole(ZarAccountSystemRole.arControl).accountId;
      lines.add(_line(ar, debit: left, personId: personId));
      created.add(
        _moneyObligation(
          event: event,
          personId: personId,
          tradeId: tradeId,
          amount: left,
          direction: ZarObligationDirection.receive,
          kind: ZarObligationEconomicKind.recognizedReceivable,
        ),
      );
    }
  }

  static ZarTradeObligation _moneyObligation({
    required ZarAccountingEvent event,
    required String personId,
    required String? tradeId,
    required BigInt amount,
    required ZarObligationDirection direction,
    required ZarObligationEconomicKind kind,
  }) {
    return ZarTradeObligation(
      obligationId: zarNewId('tob'),
      workspaceId: event.workspaceId,
      eventId: event.eventId,
      personId: personId,
      direction: direction,
      assetIdentity: ZarAssetIdentity.currency('TOMAN'),
      originalQuantity: amount.toString(),
      remainingQuantity: amount.toString(),
      unitLabel: 'TOMAN',
      openedAt: event.effectiveAt,
      economicKind: kind,
      linkedTradeId: tradeId,
    );
  }

  static const _blockedManualRoles = {
    ZarAccountSystemRole.inventoryGold,
    ZarAccountSystemRole.inventoryFx,
    ZarAccountSystemRole.arControl,
    ZarAccountSystemRole.apControl,
    ZarAccountSystemRole.cogs,
    ZarAccountSystemRole.cashControl,
    ZarAccountSystemRole.customerDeposits,
    ZarAccountSystemRole.customerAdvances,
    ZarAccountSystemRole.supplierAdvances,
    ZarAccountSystemRole.salesReturns,
    ZarAccountSystemRole.revenueSales,
  };

  static ZarAccount _manualAccount(
    ZarAccountingLedgerStore store,
    Map<Object?, Object?> line,
  ) {
    final id = (line['accountId'] as String?)?.trim();
    if (id != null && id.isNotEmpty) {
      final account = store.accounts[id];
      if (account == null) {
        throw const FormatException('حساب سند دستی یافت نشد.');
      }
      store.assertAccountPostable(account.accountId);
      return account;
    }
    final role = line['accountRole'] as String?;
    if (role == null || role.trim().isEmpty) {
      throw const FormatException('حساب سند دستی مشخص نیست.');
    }
    final account = store.requireRole(role);
    store.assertAccountPostable(account.accountId);
    return account;
  }

  static ZarPhysicalAssetMovement _assetMovement(
    ZarAccountingLedgerStore store,
    String eventId, {
    required bool inbound,
  }) {
    final found = store.movements.values.where((m) {
      if (m.eventId != eventId || m.ownership != ZarOwnershipKind.owned) {
        return false;
      }
      if (m.assetIdentity.key == 'currency:TOMAN') return false;
      final signed = ZarExactDecimal.parseSigned(m.quantityDelta);
      return inbound ? signed.unscaled > BigInt.zero : signed.unscaled < BigInt.zero;
    }).toList();
    if (found.length != 1) {
      throw const FormatException('حرکت اصلی قابل‌شناسایی برای برگشت نیست.');
    }
    return found.single;
  }

  static ZarTradeObligation _fulfilledObligation(
    ZarAccountingLedgerStore store,
    String eventId,
    String assetKey,
  ) {
    for (final fulfilment in store.obligationFulfilments) {
      if (fulfilment.eventId != eventId) continue;
      final obl = store.obligations[fulfilment.obligationId];
      if (obl != null && obl.assetIdentity.key == assetKey) return obl;
    }
    throw const FormatException('تعهد اصلی برگشت یافت نشد.');
  }

  static bool _journalReversed(ZarAccountingLedgerStore store, String eventId) {
    final ids = store.journals.values
        .where((j) => j.eventId == eventId)
        .map((j) => j.journalId)
        .toSet();
    return store.journals.values.any(
      (j) =>
          j.reversesJournalId != null &&
          ids.contains(j.reversesJournalId) &&
          j.status == ZarJournalStatus.posted,
    );
  }

  static bool _isRevenueCredit(ZarAccountingLedgerStore store, ZarJournalLine line) {
    if (line.creditToman <= BigInt.zero) return false;
    return store.accounts[line.accountId]?.systemRole ==
        ZarAccountSystemRole.revenueSales;
  }

  static ({String qty, BigInt cost, BigInt money}) _priorReturns(
    ZarAccountingLedgerStore store,
    String originalId, {
    required bool sale,
  }) {
    final kind = sale
        ? ZarSettlementEconomicType.saleReturn
        : ZarSettlementEconomicType.purchaseReturn;
    var qty = ZarExactDecimal.parse('0');
    var cost = BigInt.zero;
    var money = BigInt.zero;
    for (final journal in store.journals.values) {
      final prior = store.events[journal.eventId];
      if (prior == null || prior.economicType != kind) continue;
      final fields = _memoFields(journal.memo ?? '');
      if (fields['returnOf'] != originalId) continue;
      qty = qty.add(ZarExactDecimal.parse(fields['qty'] ?? '0'));
      cost += BigInt.parse(fields['cost'] ?? '0');
      money += BigInt.parse(fields['consideration'] ?? '0');
    }
    return (qty: qty.toString(), cost: cost, money: money);
  }

  static Map<String, String> _memoFields(String memo) {
    final out = <String, String>{};
    for (final part in memo.split(';')) {
      final i = part.indexOf('=');
      if (i <= 0) continue;
      out[part.substring(0, i)] = part.substring(i + 1);
    }
    return out;
  }

  static String _absQty(String delta) {
    final signed = ZarExactDecimal.parseSigned(delta);
    final mag = signed.unscaled.abs();
    if (signed.scale == 0) return mag.toString();
    final digits = mag.toString().padLeft(signed.scale + 1, '0');
    final split = digits.length - signed.scale;
    return '${digits.substring(0, split)}.${digits.substring(split)}';
  }

  static ZarCostBasisLayer? _layer(ZarAccountingLedgerStore store, String key) {
    for (final layer in store.costLayers.values) {
      if (layer.assetIdentityKey == key) return layer;
    }
    return null;
  }

  static String _requiredReason(Object? raw) {
    final text = _requiredText(raw, 'دلیل');
    if (text.contains(';') || text.contains('=')) {
      throw const FormatException('دلیل نباید جداکنندهٔ ممیز را داشته باشد.');
    }
    return text;
  }

  static String _requiredText(Object? raw, String label) {
    final text = raw is String ? raw.trim() : '';
    if (text.isEmpty) {
      throw FormatException('$label الزامی است.');
    }
    return text;
  }

  static BigInt _optionalToman(Object? raw) {
    if (raw == null) return BigInt.zero;
    final v = raw is BigInt ? raw : BigInt.parse('$raw');
    if (v < BigInt.zero) {
      throw const FormatException('مبلغ سند دستی منفی است.');
    }
    return v;
  }

  static ZarJournalLine _line(
    String accountId, {
    BigInt? debit,
    BigInt? credit,
    String? personId,
  }) {
    return ZarJournalLine(
      lineId: zarNewId('jln'),
      accountId: accountId,
      debitToman: debit ?? BigInt.zero,
      creditToman: credit ?? BigInt.zero,
      personId: personId,
    );
  }

  static ZarJournalEntry _journal({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEvent event,
    required String documentNumber,
    required List<ZarJournalLine> lines,
    required String memo,
  }) {
    return ZarJournalEntry(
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
  }
}
