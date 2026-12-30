import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/zar_domain_models.dart';
import 'zar_financial_permission_gate.dart';

/// Canonical TX-16 read model over the one ledger and reporting engine.
class ZarTx16FivePathQueries {
  const ZarTx16FivePathQueries();

  ZarTx16FivePathSnapshot project({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? personId,
    String? cashboxId,
    DateTime? asOf,
    List<ZarMarketRateQuote> quotes = const [],
  }) {
    final deny = ZarFinancialPermissionGate.requireAccess(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      repositoryWorkspaceId: accountingRepo.workspaceId,
    );
    if (!deny.allowed) {
      return ZarTx16FivePathSnapshot.unavailable(
        deny.denialFa ?? 'دسترسی مجاز نیست.',
      );
    }
    if (!accountingRepo.isReady) {
      return ZarTx16FivePathSnapshot.unavailable('دفتر حسابداری آماده نیست.');
    }
    if (!ZarAccountingFeatureFlags.fxArConversionSettlementEnabled) {
      return ZarTx16FivePathSnapshot.unavailable('ناموجود');
    }
    final store = accountingRepo.memoryStore;
    final sensitive = permissions.canViewSensitiveFinancial;
    final asOfUtc = asOf?.toUtc();
    final confirmedEngine = ZarReportingEngine(
      store,
      scope: ZarAccountingEffectScope.confirmed,
    );
    final operationalEngine = ZarReportingEngine(
      store,
      scope: ZarAccountingEffectScope.operational,
    );

    bool inCutoff(ZarAccountingEvent event) {
      if (asOfUtc != null && event.effectiveAt.toUtc().isAfter(asOfUtc)) {
        return false;
      }
      return true;
    }

    Map<String, Object?> payloadOf(ZarAccountingEvent event) {
      if (event.economicType ==
          ZarSettlementEconomicType.fxArConversionReceiptReversal) {
        final originalId =
            '${store.eventCommandPayloads[event.eventId]?['originalEventId'] ?? store.eventOriginalEventIds[event.eventId] ?? ''}'
                .trim();
        return store.eventCommandPayloads[originalId] ?? const {};
      }
      return store.eventCommandPayloads[event.eventId] ?? const {};
    }

    bool reversedAsOf(
      String receiptEventId, {
      required ZarAccountingEffectScope scope,
    }) {
      for (final event in store.events.values) {
        if (event.economicType !=
            ZarSettlementEconomicType.fxArConversionReceiptReversal) {
          continue;
        }
        if (!inCutoff(event)) continue;
        if (!store.includesEvent(event.eventId, scope)) continue;
        final original =
            store.eventOriginalEventIds[event.eventId] ??
            '${store.eventCommandPayloads[event.eventId]?['originalEventId'] ?? ''}';
        if (original == receiptEventId) return true;
      }
      return false;
    }

    String? agreementReceiptIdAsOf(
      String agreementEventId, {
      required ZarAccountingEffectScope scope,
    }) {
      for (final event in store.events.values) {
        if (event.economicType !=
            ZarSettlementEconomicType.fxArConversionReceipt) {
          continue;
        }
        if (!inCutoff(event)) continue;
        if (!store.includesEvent(event.eventId, scope)) continue;
        final payload = store.eventCommandPayloads[event.eventId] ?? const {};
        if ('${payload['agreementEventId'] ?? ''}'.trim() != agreementEventId) {
          continue;
        }
        return event.eventId;
      }
      return null;
    }

    final personFilter = (personId ?? '').trim();
    final boxFilter = (cashboxId ?? '').trim();
    final parts = <String>[];
    for (final event in store.events.values) {
      if (!ZarTx16Conversion.isType(event.economicType)) continue;
      if (!inCutoff(event)) continue;
      final confirmed = store.includesEvent(
        event.eventId,
        ZarAccountingEffectScope.confirmed,
      );
      final operational = store.includesEvent(
        event.eventId,
        ZarAccountingEffectScope.operational,
      );
      if (!operational && !confirmed) continue;
      final payload = payloadOf(event);
      if (personFilter.isNotEmpty &&
          '${payload['personId'] ?? ''}' != personFilter) {
        continue;
      }
      if (boxFilter.isNotEmpty &&
          '${payload['cashboxId'] ?? ''}' != boxFilter) {
        continue;
      }
      final String kindFa;
      if (event.economicType ==
          ZarSettlementEconomicType.fxArConversionAgreement) {
        final confirmedReceipt = agreementReceiptIdAsOf(
          event.eventId,
          scope: ZarAccountingEffectScope.confirmed,
        );
        final operationalReceipt = agreementReceiptIdAsOf(
          event.eventId,
          scope: ZarAccountingEffectScope.operational,
        );
        if (confirmedReceipt != null &&
            reversedAsOf(
              confirmedReceipt,
              scope: ZarAccountingEffectScope.confirmed,
            )) {
          kindFa = 'توافق مصرف‌شده برگشت‌شده';
        } else if (confirmedReceipt != null) {
          kindFa = 'توافق دریافت‌شده';
        } else if (operationalReceipt != null &&
            reversedAsOf(
              operationalReceipt,
              scope: ZarAccountingEffectScope.operational,
            )) {
          kindFa = 'توافق مصرف‌شده برگشت‌شده';
        } else if (operationalReceipt != null) {
          kindFa = 'توافق دریافت‌شده';
        } else {
          kindFa = 'توافق در انتظار';
        }
      } else if (event.economicType ==
          ZarSettlementEconomicType.fxArConversionReceiptReversal) {
        kindFa = 'برگشت دریافت';
      } else if (reversedAsOf(
        event.eventId,
        scope: confirmed
            ? ZarAccountingEffectScope.confirmed
            : ZarAccountingEffectScope.operational,
      )) {
        kindFa = 'دریافت تأییدشده برگشت‌شده';
      } else {
        kindFa = 'دریافت تأییدشده';
      }
      final line = StringBuffer()
        ..write(kindFa)
        ..write(confirmed ? ' · قطعی' : ' · عملیاتی')
        ..write(' · شخص ${payload['personId'] ?? 'ناموجود'}')
        ..write(' · طلب ${payload['obligationId'] ?? 'ناموجود'}')
        ..write(' · ${payload['assetIdentityKey'] ?? 'ناموجود'}')
        ..write(' ${payload['quantity'] ?? 'ناموجود'}');
      if (sensitive) {
        line
          ..write(' · نرخ ${payload['agreedRateToman'] ?? 'ناموجود'}')
          ..write(' · زمان نرخ ${payload['agreedRateAt'] ?? 'ناموجود'}')
          ..write(' · معادل ${payload['equivalentToman'] ?? 'ناموجود'}');
        final cash = '${payload['tomanCashAmount'] ?? '0'}';
        if (cash != '0' && cash.isNotEmpty) {
          line.write(' · نقد $cash');
        }
      }
      parts.add(line.toString());
    }

    BigInt remainingAsOf(ZarAccountingEffectScope scope) {
      var remaining = BigInt.zero;
      for (final o in store.obligations.values) {
        if (o.personId != personFilter) continue;
        if (o.assetIdentity.key != 'currency:TOMAN') continue;
        if (!o.isRecognizedReceivable) continue;
        if (asOfUtc != null && o.openedAt.toUtc().isAfter(asOfUtc)) continue;
        var rem = BigInt.parse(o.originalQuantity);
        for (final f in store.obligationFulfilments) {
          if (f.obligationId != o.obligationId) continue;
          if (asOfUtc != null && f.at.toUtc().isAfter(asOfUtc)) continue;
          if (!store.includesEvent(f.eventId, scope)) continue;
          final fulfilmentEvent = store.events[f.eventId];
          if (fulfilmentEvent?.economicType ==
              ZarSettlementEconomicType.fxArConversionReceiptReversal) {
            rem += BigInt.parse(f.quantity);
          } else {
            rem -= BigInt.parse(f.quantity);
          }
        }
        for (final event in store.events.values) {
          if (event.economicType !=
              ZarSettlementEconomicType.fxArConversionReceiptReversal) {
            continue;
          }
          if (!inCutoff(event)) continue;
          if (!store.includesEvent(event.eventId, scope)) continue;
          final hasRestoreRow = store.obligationFulfilments.any(
            (f) => f.eventId == event.eventId && f.obligationId == o.obligationId,
          );
          if (hasRestoreRow) continue;
          final originalId =
              store.eventOriginalEventIds[event.eventId] ??
              '${store.eventCommandPayloads[event.eventId]?['originalEventId'] ?? ''}';
          final originalPayload = store.eventCommandPayloads[originalId];
          if (originalPayload == null) continue;
          if ('${originalPayload['obligationId'] ?? ''}' != o.obligationId) {
            continue;
          }
          rem += BigInt.parse('${originalPayload['equivalentToman'] ?? 0}') +
              ZarTx16Conversion.optionalTomanCash(
                originalPayload['tomanCashAmount'],
              );
        }
        remaining += rem;
      }
      return remaining;
    }

    if (personFilter.isNotEmpty) {
      var original = BigInt.zero;
      for (final o in store.obligations.values) {
        if (o.personId != personFilter) continue;
        if (o.assetIdentity.key != 'currency:TOMAN') continue;
        if (!o.isRecognizedReceivable) continue;
        if (asOfUtc != null && o.openedAt.toUtc().isAfter(asOfUtc)) continue;
        original += BigInt.parse(o.originalQuantity);
      }
      final confirmedRemaining = remainingAsOf(ZarAccountingEffectScope.confirmed);
      final operationalRemaining = remainingAsOf(
        ZarAccountingEffectScope.operational,
      );
      if (sensitive) {
        final line = StringBuffer(
          'طلب تومانی اصلی $original · تسویه‌شده ${original - confirmedRemaining} · مانده قطعی $confirmedRemaining',
        );
        if (operationalRemaining != confirmedRemaining) {
          line.write(' · مانده عملیاتی $operationalRemaining');
        }
        parts.insert(0, line.toString());
      } else {
        parts.insert(0, 'مانده طلب تومانی $confirmedRemaining');
      }
    }

    final marketPrices = <String, BigInt>{
      for (final q in quotes) q.assetIdentity.key: q.unitPriceToman,
    };
    final confirmedValuation = confirmedEngine.inventoryValuation(
      asOf: asOfUtc,
      marketUnitPriceByAssetKey: sensitive ? marketPrices : null,
    );
    final operationalValuation = operationalEngine.inventoryValuation(
      asOf: asOfUtc,
    );
    for (final row in confirmedValuation.rows) {
      if (!ZarTx16Conversion.isNativeFxKey(row.asset.key)) continue;
      var qty = row.ownedQuantity;
      var custody = row.custodyQuantity;
      if (boxFilter.isNotEmpty) {
        qty = store.cashboxQuantity(
          cashboxId: boxFilter,
          identity: row.asset,
          ownershipFilter: ZarOwnershipKind.owned,
          asOf: asOfUtc,
          scope: ZarAccountingEffectScope.confirmed,
        );
        custody = store.cashboxQuantity(
          cashboxId: boxFilter,
          identity: row.asset,
          ownershipFilter: ZarOwnershipKind.consignment,
          asOf: asOfUtc,
          scope: ZarAccountingEffectScope.confirmed,
        );
      }
      String operationalQty = qty;
      for (final op in operationalValuation.rows) {
        if (op.asset.key == row.asset.key) {
          operationalQty = boxFilter.isEmpty
              ? op.ownedQuantity
              : store.cashboxQuantity(
                  cashboxId: boxFilter,
                  identity: row.asset,
                  ownershipFilter: ZarOwnershipKind.owned,
                  asOf: asOfUtc,
                  scope: ZarAccountingEffectScope.operational,
                );
          break;
        }
      }
      final label = StringBuffer('${row.asset.key} $qty');
      if (operationalQty != qty) {
        label.write(' · عملیاتی $operationalQty');
      } else {
        label.write(' · قطعی $qty');
      }
      if (ZarExactDecimal.parse(custody).unscaled != BigInt.zero) {
        label.write(' · امانی $custody');
      }
      if (sensitive) {
        if (row.carryingAvailable) {
          label.write(' · بهای تاریخی ${row.carryingCostToman}');
        } else {
          label.write(' · بهای تاریخی ناموجود');
        }
        if (boxFilter.isNotEmpty) {
          label.write(' · بهای فضای کاری');
        }
        ZarMarketRateQuote? quote;
        for (final q in quotes) {
          if (q.assetIdentity.key == row.asset.key) {
            quote = q;
            break;
          }
        }
        if (quote == null ||
            ZarExactDecimal.parse(qty).unscaled == BigInt.zero) {
          label.write(' · ارزش بازار ناموجود');
        } else if (boxFilter.isNotEmpty) {
          try {
            final market = ZarTx16Conversion.exactEquivalentToman(
              quantity: qty,
              agreedRateToman: quote.unitPriceToman.toString(),
            );
            label.write(' · ارزش بازار صندوق $market');
          } on FormatException {
            label.write(' · ارزش بازار ناموجود');
          }
          if (row.marketValueToman != null) {
            label.write(' · ارزش بازار فضای کاری ${row.marketValueToman}');
          }
        } else if (row.marketValueToman != null) {
          label.write(' · ارزش بازار فضای کاری ${row.marketValueToman}');
        } else {
          try {
            final market = ZarTx16Conversion.exactEquivalentToman(
              quantity: qty,
              agreedRateToman: quote.unitPriceToman.toString(),
            );
            label.write(' · ارزش بازار فضای کاری $market');
          } on FormatException {
            label.write(' · ارزش بازار ناموجود');
          }
        }
      }
      parts.add(label.toString());
    }

    final text = parts.isEmpty ? 'ناموجود' : parts.join(' · ');
    return ZarTx16FivePathSnapshot(available: true, textFa: text);
  }
}

class ZarTx16FivePathSnapshot {
  const ZarTx16FivePathSnapshot({
    required this.available,
    required this.textFa,
  });

  factory ZarTx16FivePathSnapshot.unavailable(String reason) =>
      ZarTx16FivePathSnapshot(available: false, textFa: reason);

  final bool available;
  final String textFa;
}

abstract final class ZarTx16ProductionConsumers {
  static ZarTx16FivePathSnapshot home({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    DateTime? asOf,
    List<ZarMarketRateQuote> quotes = const [],
  }) => const ZarTx16FivePathQueries().project(
    accountingRepo: accountingRepo,
    permissions: permissions,
    workspaceId: workspaceId,
    actorId: actorId,
    cashboxId: cashboxId,
    asOf: asOf,
    quotes: quotes,
  );

  static ZarTx16FivePathSnapshot cashbox({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String cashboxId,
    DateTime? asOf,
  }) => const ZarTx16FivePathQueries().project(
    accountingRepo: accountingRepo,
    permissions: permissions,
    workspaceId: workspaceId,
    actorId: actorId,
    cashboxId: cashboxId,
    asOf: asOf,
  );

  static ZarTx16FivePathSnapshot person({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String personId,
    DateTime? asOf,
  }) => const ZarTx16FivePathQueries().project(
    accountingRepo: accountingRepo,
    permissions: permissions,
    workspaceId: workspaceId,
    actorId: actorId,
    personId: personId,
    asOf: asOf,
  );

  static ZarTx16FivePathSnapshot reports({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    DateTime? asOf,
    List<ZarMarketRateQuote> quotes = const [],
  }) => const ZarTx16FivePathQueries().project(
    accountingRepo: accountingRepo,
    permissions: permissions,
    workspaceId: workspaceId,
    actorId: actorId,
    asOf: asOf,
    quotes: quotes,
  );
}
