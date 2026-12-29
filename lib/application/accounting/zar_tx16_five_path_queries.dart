import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/zar_domain_models.dart';
import 'zar_financial_permission_gate.dart';

/// Canonical TX-16 read model over the one ledger. Not a second engine.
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
    bool visible(String eventId) {
      final event = store.events[eventId];
      if (event == null) return false;
      if (asOfUtc != null && event.effectiveAt.toUtc().isAfter(asOfUtc)) {
        return false;
      }
      return store.includesEvent(
        eventId,
        ZarAccountingEffectScope.operational,
      );
    }

    final personFilter = (personId ?? '').trim();
    final boxFilter = (cashboxId ?? '').trim();
    final parts = <String>[];
    for (final event in store.events.values) {
      if (!ZarTx16Conversion.isType(event.economicType)) continue;
      if (!visible(event.eventId)) continue;
      final payload = store.eventCommandPayloads[event.eventId] ?? const {};
      if (personFilter.isNotEmpty &&
          '${payload['personId'] ?? ''}' != personFilter) {
        continue;
      }
      if (boxFilter.isNotEmpty &&
          '${payload['cashboxId'] ?? ''}' != boxFilter) {
        continue;
      }
      final pending =
          event.economicType ==
          ZarSettlementEconomicType.fxArConversionAgreement;
      final reversed = store.events.values.any(
        (e) =>
            e.economicType ==
                ZarSettlementEconomicType.fxArConversionReceiptReversal &&
            store.eventOriginalEventIds[e.eventId] == event.eventId,
      );
      final line = StringBuffer()
        ..write(pending ? 'توافق در انتظار' : 'دریافت تأییدشده')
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
      if (reversed) line.write(' · برگشت‌شده');
      parts.add(line.toString());
    }

    if (personFilter.isNotEmpty) {
      var original = BigInt.zero;
      var remaining = BigInt.zero;
      for (final o in store.obligations.values) {
        if (o.personId != personFilter) continue;
        if (o.assetIdentity.key != 'currency:TOMAN') continue;
        if (!o.isRecognizedReceivable) continue;
        if (asOfUtc != null && o.openedAt.toUtc().isAfter(asOfUtc)) continue;
        original += BigInt.parse(o.originalQuantity);
        if (asOfUtc == null) {
          remaining += BigInt.parse(o.remainingQuantity);
        } else {
          var rem = BigInt.parse(o.originalQuantity);
          for (final f in store.obligationFulfilments) {
            if (f.obligationId != o.obligationId) continue;
            if (f.at.toUtc().isAfter(asOfUtc)) continue;
            if (!visible(f.eventId)) continue;
            rem -= BigInt.parse(f.quantity);
          }
          remaining += rem;
        }
      }
      if (sensitive) {
        parts.insert(
          0,
          'طلب تومانی اصلی $original · تسویه‌شده ${original - remaining} · مانده $remaining',
        );
      } else {
        parts.insert(0, 'مانده طلب تومانی $remaining');
      }
    }

    for (final layer in store.costLayers.values) {
      if (!ZarTx16Conversion.isNativeFxKey(layer.assetIdentityKey)) continue;
      var qty = ZarExactDecimal.parse('0');
      for (final m in store.movements.values) {
        if (m.assetIdentity.key != layer.assetIdentityKey) continue;
        if (!visible(m.eventId)) continue;
        if (boxFilter.isNotEmpty && m.cashboxId != boxFilter) continue;
        qty = qty.add(ZarExactDecimal.parseSigned(m.quantityDelta));
      }
      final label = StringBuffer('${layer.assetIdentityKey} ${qty.toString()}');
      if (sensitive) {
        label.write(' · بهای تاریخی ${layer.carryingCostToman}');
        ZarMarketRateQuote? quote;
        for (final q in quotes) {
          if (q.assetIdentity.key == layer.assetIdentityKey) {
            quote = q;
            break;
          }
        }
        if (quote == null || qty.unscaled == BigInt.zero) {
          label.write(' · ارزش بازار ناموجود');
        } else {
          try {
            final market = ZarTx16Conversion.exactEquivalentToman(
              quantity: qty.toString(),
              agreedRateToman: quote.unitPriceToman.toString(),
            );
            label.write(' · ارزش بازار $market');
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
