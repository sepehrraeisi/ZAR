import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/zar_domain_models.dart';
import 'zar_financial_permission_gate.dart';

/// Canonical FX five-path read model (E2-D).
///
/// Reads the one ledger, cost layers, obligations, and [ZarReportingEngine].
/// Display quotes and rounded rates post nothing and never rewrite agreed
/// consideration.
class ZarFxFivePathQueries {
  const ZarFxFivePathQueries();

  ZarFxFivePathSnapshot project({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    String? personId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    DateTime? asOf,
    List<ZarMarketRateQuote> quotes = const [],
    bool usdOnlyWorkspace = false,
    bool mixedIndustryWorkspace = false,
    DateTime? now,
  }) {
    final deny = ZarFinancialPermissionGate.requireAccess(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      repositoryWorkspaceId: accountingRepo.workspaceId,
    );
    if (!deny.allowed) {
      return ZarFxFivePathSnapshot.unavailable(
        deny.denialFa ?? 'دسترسی مجاز نیست.',
      );
    }
    if (!accountingRepo.isReady) {
      return ZarFxFivePathSnapshot.unavailable('دفتر حسابداری آماده نیست.');
    }

    final store = accountingRepo.memoryStore;
    final engine = ZarReportingEngine(store, scope: scope);
    final clock = (now ?? DateTime.now()).toUtc();
    final cashboxFilter = (cashboxId ?? '').trim();
    final locationFiltered = cashboxFilter.isNotEmpty;
    final canSensitive = permissions.canViewSensitiveFinancial;
    final asOfUtc = asOf?.toUtc() ?? clock;
    final personFilter = (personId ?? '').trim();

    bool eventVisible(String eventId) {
      if (!store.includesEvent(eventId, scope)) return false;
      final event = store.events[eventId];
      if (event == null) return false;
      if (asOf != null && event.effectiveAt.toUtc().isAfter(asOfUtc)) {
        return false;
      }
      return true;
    }

    final marketPrices = <String, BigInt>{};
    final directional = <ZarFxDirectionalQuoteRow>[];
    final keys = <String>{};
    for (final m in store.movements.values) {
      if (!_isFx(m.assetIdentity)) continue;
      if (!eventVisible(m.eventId)) continue;
      keys.add(m.assetIdentity.key);
    }
    for (final layer in store.costLayers.values) {
      if (!layer.assetIdentityKey.startsWith('currency:') ||
          layer.assetIdentityKey == 'currency:TOMAN') {
        continue;
      }
      if (asOf != null && layer.effectiveAt.toUtc().isAfter(asOfUtc)) continue;
      if (!eventVisible(layer.acquisitionEventId)) continue;
      keys.add(layer.assetIdentityKey);
    }
    for (final o in store.obligations.values) {
      if (!_isFx(o.assetIdentity)) continue;
      if (!eventVisible(o.eventId)) continue;
      if (personFilter.isNotEmpty && o.personId != personFilter) continue;
      keys.add(o.assetIdentity.key);
    }

    for (final key in keys) {
      final buy = ZarMarketQuoteSelection.selectFxDirectional(
        quotes: quotes,
        assetKey: key,
        direction: 'buy',
        asOf: asOfUtc,
        workspaceId: workspaceId,
      );
      final sell = ZarMarketQuoteSelection.selectFxDirectional(
        quotes: quotes,
        assetKey: key,
        direction: 'sell',
        asOf: asOfUtc,
        workspaceId: workspaceId,
      );
      directional.add(
        ZarFxDirectionalQuoteRow(
          assetIdentityKey: key,
          buyAvailable: buy.isSelected,
          sellAvailable: sell.isSelected,
          buyUnitPriceToman: canSensitive ? buy.unitPriceToman : null,
          sellUnitPriceToman: canSensitive ? sell.unitPriceToman : null,
          buyQuotedAt: buy.quote?.quotedAt,
          sellQuotedAt: sell.quote?.quotedAt,
          buySource: buy.quote?.sourceLabel ?? buy.quote?.sourceKind.name,
          sellSource: sell.quote?.sourceLabel ?? sell.quote?.sourceKind.name,
        ),
      );
      final board = sell.unitPriceToman ?? buy.unitPriceToman;
      if (board != null) marketPrices[key] = board;
    }

    final valuation = engine.inventoryValuation(
      asOf: asOf,
      marketUnitPriceByAssetKey: marketPrices.isEmpty ? null : marketPrices,
    );
    final valByKey = {
      for (final row in valuation.rows)
        if (_isFx(row.asset)) row.asset.key: row,
    };

    var incomplete = store.hasUnconfirmedOrDegradedEvents;
    final nativePools = <ZarFxNativePoolRow>[];
    var carryingSumAvailable = true;
    var fxCarryingSum = BigInt.zero;
    for (final key in (keys.toList()..sort())) {
      final identity = ZarAssetIdentity.parse(key);
      final workspaceQty = _ownedAcrossCashboxes(
        store: store,
        identity: identity,
        scope: scope,
        asOf: asOf,
      );
      final locationQty = locationFiltered
          ? store.cashboxQuantity(
              cashboxId: cashboxFilter,
              identity: identity,
              ownershipFilter: ZarOwnershipKind.owned,
              asOf: asOf,
              scope: scope,
            )
          : workspaceQty;
      final val = valByKey[key];
      final ownedNonZero =
          ZarExactDecimal.parseSigned(workspaceQty).unscaled != BigInt.zero;
      final carryingAvailable = val?.carryingAvailable ?? !ownedNonZero;
      if (ownedNonZero && !carryingAvailable) {
        incomplete = true;
        carryingSumAvailable = false;
      }
      final workspaceCarrying = carryingAvailable ? val?.carryingCostToman : null;
      if (canSensitive && carryingAvailable && workspaceCarrying != null) {
        fxCarryingSum += workspaceCarrying;
      } else if (canSensitive && ownedNonZero && workspaceCarrying == null) {
        carryingSumAvailable = false;
      }
      nativePools.add(
        ZarFxNativePoolRow(
          assetIdentityKey: key,
          currencyCode: key.substring('currency:'.length),
          ownedQuantity: locationFiltered ? locationQty : workspaceQty,
          workspaceOwnedQuantity: workspaceQty,
          locationOwnedQuantity: locationQty,
          carryingToman: canSensitive && !locationFiltered && carryingAvailable
              ? workspaceCarrying
              : null,
          carryingAvailable: carryingAvailable,
          wacToman: canSensitive && !locationFiltered && carryingAvailable
              ? val?.weightedAverageUnitCost
              : null,
          marketValueToman: canSensitive && !locationFiltered
              ? val?.marketValueToman
              : null,
          unrealizedDifferenceToman:
              !canSensitive || locationFiltered || val == null
              ? null
              : val.unrealizedDifferenceToman,
          workspaceCarryingToman: canSensitive ? workspaceCarrying : null,
          workspaceMarketValueToman: canSensitive ? val?.marketValueToman : null,
          locationCarryingLabel: locationFiltered
              ? 'ناموجود'
              : (carryingAvailable ? 'فضای کاری' : 'ناموجود'),
          locationMarketLabel: locationFiltered
              ? 'ارزش بازار محل ناموجود؛ ارزش بازار فضای کاری جدا است'
              : 'ارزش بازار فضای کاری',
        ),
      );
    }

    final nativeObligations = <ZarFxPersonObligationRow>[];
    final tomanObligations = <ZarFxPersonObligationRow>[];
    final groupQty = <String, ZarExactDecimal>{};
    var recognizedAr = BigInt.zero;
    var recognizedAp = BigInt.zero;

    for (final o in store.obligations.values) {
      if (personFilter.isNotEmpty && o.personId != personFilter) continue;
      if (!eventVisible(o.eventId)) continue;
      final scoped = ZarObligationScope.remaining(
        store: store,
        obligation: o,
        scope: scope,
        asOf: asOf,
      );
      if (scoped.isUnsafe) incomplete = true;
      if (!scoped.isOpenForScope) continue;
      final row = ZarFxPersonObligationRow(
        personId: o.personId,
        assetIdentityKey: o.assetIdentity.key,
        remainingQuantity: scoped.remainingQuantity,
        direction: o.direction,
        economicKind: o.economicKind,
        obligationId: o.obligationId,
        eventId: o.eventId,
      );
      if (_isFx(o.assetIdentity)) {
        nativeObligations.add(row);
        final groupKey =
            '${o.assetIdentity.key}|${o.direction.name}|${o.economicKind.name}';
        groupQty[groupKey] = (groupQty[groupKey] ?? ZarExactDecimal.parse('0'))
            .add(ZarExactDecimal.parseSigned(scoped.remainingQuantity));
      } else if (o.assetIdentity.key == 'currency:TOMAN') {
        if (canSensitive) {
          tomanObligations.add(row);
        }
        if (o.economicKind == ZarObligationEconomicKind.recognizedReceivable) {
          recognizedAr += BigInt.parse(scoped.remainingQuantity);
        } else if (o.economicKind ==
            ZarObligationEconomicKind.recognizedPayable) {
          recognizedAp += BigInt.parse(scoped.remainingQuantity);
        }
      }
    }

    final nativeGroups = <ZarFxNativeObligationGroup>[
      for (final entry in (groupQty.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key))))
        ZarFxNativeObligationGroup(
          assetIdentityKey: entry.key.split('|')[0],
          direction: ZarObligationDirection.values.byName(
            entry.key.split('|')[1],
          ),
          economicKind: ZarObligationEconomicKind.values.byName(
            entry.key.split('|')[2],
          ),
          remainingQuantity: entry.value.toString(),
        ),
    ];

    final agreedRates = <ZarFxAgreedRateRatio>[];
    if (canSensitive) {
      for (final o in store.obligations.values) {
        if (!_isFx(o.assetIdentity)) continue;
        if (personFilter.isNotEmpty && o.personId != personFilter) continue;
        if (!eventVisible(o.eventId)) continue;
        if (o.economicKind != ZarObligationEconomicKind.executoryTrade &&
            o.totalConsiderationToman == null) {
          continue;
        }
        final consideration = BigInt.tryParse(o.totalConsiderationToman ?? '');
        final qty = (o.totalAssetQuantity ?? o.originalQuantity).trim();
        if (consideration == null || consideration <= BigInt.zero) continue;
        if (qty.isEmpty) continue;
        final event = store.events[o.eventId];
        try {
          agreedRates.add(
            ZarFxAgreedRateRatio(
              numeratorToman: consideration,
              quantity: qty,
              direction: o.direction == ZarObligationDirection.receive
                  ? 'buy'
                  : 'sell',
              source: 'trade:${o.eventId}',
              timestamp: (event?.effectiveAt ?? o.openedAt).toUtc(),
              assetIdentityKey: o.assetIdentity.key,
            ),
          );
        } on FormatException {
          incomplete = true;
        }
      }
    }

    final spreads = canSensitive
        ? _managerialSpreads(agreedRates)
        : const <ZarFxManagerialSpreadRow>[];

    final cashConfirmed = _workspaceCash(
      store: store,
      scope: ZarAccountingEffectScope.confirmed,
      asOf: asOf,
      cashboxId: locationFiltered ? cashboxFilter : null,
    );
    final cashOperational = _workspaceCash(
      store: store,
      scope: ZarAccountingEffectScope.operational,
      asOf: asOf,
      cashboxId: locationFiltered ? cashboxFilter : null,
    );

    final margin = canSensitive
        ? _fxManagerialMargin(store: store, scope: scope, asOf: asOf)
        : const _FxMarginProjection.hidden();
    if (canSensitive && !margin.available) incomplete = true;

    final recon = engine.controlReconciliation(asOf: asOf);
    ZarControlReconciliationPair? fxPair;
    for (final pair in recon.pairs) {
      if (pair.name.contains('acct-1300') || pair.name.contains('1300')) {
        fxPair = pair;
        break;
      }
    }
    final invFx = store.findRole(ZarAccountSystemRole.inventoryFx);
    final fxGl = invFx == null
        ? null
        : store.accountBalanceToman(invFx.accountId, asOf: asOf, scope: scope);
    final glAvailable = canSensitive && fxGl != null && carryingSumAvailable;
    final glMatched =
        glAvailable &&
        nativePools.every((p) => p.carryingAvailable) &&
        fxGl == fxCarryingSum;
    if (canSensitive && (!glAvailable || !glMatched)) {
      incomplete = true;
    }
    if (recon.completeness != ZarReportCompleteness.complete) {
      incomplete = true;
    }
    if (valuation.completeness != ZarReportCompleteness.complete) {
      incomplete = true;
    }
    if (fxPair != null && (!fxPair.available || !fxPair.matched)) {
      incomplete = true;
    }

    final cashLabel = mixedIndustryWorkspace
        ? (locationFiltered
              ? 'نقد محل فضای کاری'
              : 'نقد فضای کاری همه اصناف')
        : (locationFiltered ? 'نقد محل' : 'نقد فضای کاری');
    final tomanLabel = mixedIndustryWorkspace
        ? 'تعهد تومانی فضای کاری همه اصناف'
        : 'تعهد تومانی فضای کاری';

    final dashboardFa = _dashboardFa(
      usdOnly: usdOnlyWorkspace,
      mixed: mixedIndustryWorkspace,
      pools: nativePools,
      groups: nativeGroups,
      recognizedAr: canSensitive ? recognizedAr : null,
      recognizedAp: canSensitive ? recognizedAp : null,
      directional: directional,
      managerial: margin.margin,
      capitalVisible: canSensitive,
      cashConfirmed: canSensitive ? cashConfirmed : null,
      cashOperational: canSensitive ? cashOperational : null,
      cashLabel: cashLabel,
      tomanLabel: tomanLabel,
      locationFiltered: locationFiltered,
      incomplete: incomplete,
    );
    final inventoryFa = _inventoryFa(
      pools: nativePools,
      capitalVisible: canSensitive,
      locationFiltered: locationFiltered,
    );
    final reportsFa = _reportsFa(
      pools: nativePools,
      nativeObligations: nativeObligations,
      tomanObligations: tomanObligations,
      managerial: margin.margin,
      fxRevenue: margin.revenue,
      fxCogs: margin.cogs,
      agreedRates: agreedRates,
      spreads: spreads,
      directional: directional,
      capitalVisible: canSensitive,
      glAvailable: glAvailable,
      glMatched: glMatched,
      fxGl: canSensitive ? fxGl : null,
      fxCarrying: canSensitive && carryingSumAvailable ? fxCarryingSum : null,
      incomplete: incomplete,
      scope: scope,
      tomanLabel: tomanLabel,
    );
    final personFa = _personFa(
      nativeObligations: nativeObligations,
      tomanObligations: tomanObligations,
      capitalVisible: canSensitive,
      tomanLabel: tomanLabel,
    );

    String receiveOpen = '0';
    String deliverOpen = '0';
    if (keys.length == 1) {
      var recv = ZarExactDecimal.parse('0');
      var del = ZarExactDecimal.parse('0');
      for (final g in nativeGroups) {
        final qty = ZarExactDecimal.parseSigned(g.remainingQuantity);
        if (g.direction == ZarObligationDirection.receive) {
          recv = recv.add(qty);
        } else {
          del = del.add(qty);
        }
      }
      receiveOpen = recv.toString();
      deliverOpen = del.toString();
    } else if (keys.length > 1) {
      receiveOpen = 'ناموجود';
      deliverOpen = 'ناموجود';
    }

    return ZarFxFivePathSnapshot(
      available: true,
      reasonFa: null,
      usdOnlyWorkspace: usdOnlyWorkspace,
      mixedIndustryWorkspace: mixedIndustryWorkspace,
      nativePools: nativePools,
      nativeObligations: nativeObligations,
      nativeObligationGroups: nativeGroups,
      tomanObligations: tomanObligations,
      directionalQuotes: directional,
      agreedRates: agreedRates,
      managerialSpreads: spreads,
      receiveNativeOpenQuantity: receiveOpen,
      deliverNativeOpenQuantity: deliverOpen,
      recognizedArToman: canSensitive ? recognizedAr : null,
      recognizedApToman: canSensitive ? recognizedAp : null,
      fxRevenueToman: margin.revenue,
      fxAllocatedCogsToman: margin.cogs,
      managerialMarginToman: margin.margin,
      managerialFiguresAvailable: canSensitive && margin.available,
      officialFxProfitAvailable: false,
      officialFxProfitNoteFa:
          'سود رسمی ارز نیازمند سیاست FX-04 است و اعلام نمی‌شود.',
      capitalVisible: canSensitive,
      inventoryFxGlToman: canSensitive ? fxGl : null,
      fxCarryingToman: canSensitive && carryingSumAvailable
          ? fxCarryingSum
          : null,
      glMatched: glMatched,
      glAvailable: glAvailable,
      confirmedCashToman: canSensitive ? cashConfirmed : null,
      operationalCashToman: canSensitive ? cashOperational : null,
      cashScopeLabelFa: cashLabel,
      tomanObligationScopeLabelFa: tomanLabel,
      incomplete: incomplete,
      scope: scope,
      dashboardFa: dashboardFa,
      inventoryFa: inventoryFa,
      reportsFa: reportsFa,
      personFa: personFa,
      inventoryFxControlMatched: fxPair?.matched ?? glMatched,
    );
  }

  static bool _isFx(ZarAssetIdentity identity) =>
      identity.assetType == ZarAssetType.currency &&
      identity.key != 'currency:TOMAN';

  static String _ownedAcrossCashboxes({
    required ZarAccountingLedgerStore store,
    required ZarAssetIdentity identity,
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
  }) {
    final boxes = <String>{
      for (final m in store.movements.values)
        if (m.assetIdentity.key == identity.key) m.cashboxId,
    };
    var sum = ZarExactDecimal.parse('0');
    for (final box in boxes) {
      sum = sum.add(
        ZarExactDecimal.parseSigned(
          store.cashboxQuantity(
            cashboxId: box,
            identity: identity,
            ownershipFilter: ZarOwnershipKind.owned,
            asOf: asOf,
            scope: scope,
          ),
        ),
      );
    }
    return sum.toString();
  }

  static BigInt _workspaceCash({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
    String? cashboxId,
  }) {
    final identity = ZarAssetIdentity.currency('TOMAN');
    final boxes = cashboxId != null && cashboxId.isNotEmpty
        ? {cashboxId}
        : {
            for (final m in store.movements.values)
              if (m.assetIdentity.key == 'currency:TOMAN') m.cashboxId,
          };
    var sum = BigInt.zero;
    for (final box in boxes) {
      sum += BigInt.from(
        ZarExactDecimal.parseSigned(
          store.cashboxQuantity(
            cashboxId: box,
            identity: identity,
            ownershipFilter: ZarOwnershipKind.owned,
            asOf: asOf,
            scope: scope,
          ),
        ).roundToWhole(),
      );
    }
    return sum;
  }

  static List<ZarFxManagerialSpreadRow> _managerialSpreads(
    List<ZarFxAgreedRateRatio> rates,
  ) {
    final byAsset = <String, List<ZarFxAgreedRateRatio>>{};
    for (final r in rates) {
      byAsset.putIfAbsent(r.assetIdentityKey, () => []).add(r);
    }
    final out = <ZarFxManagerialSpreadRow>[];
    for (final key in (byAsset.keys.toList()..sort())) {
      ZarFxAgreedRateRatio? buy;
      ZarFxAgreedRateRatio? sell;
      for (final r in byAsset[key]!) {
        if (r.direction == 'buy' &&
            (buy == null || r.timestamp.isAfter(buy.timestamp))) {
          buy = r;
        }
        if (r.direction == 'sell' &&
            (sell == null || r.timestamp.isAfter(sell.timestamp))) {
          sell = r;
        }
      }
      if (buy == null || sell == null) continue;
      out.add(
        ZarFxManagerialSpreadRow(
          assetIdentityKey: key,
          buyRatio: buy,
          sellRatio: sell,
        ),
      );
    }
    return out;
  }

  static _FxMarginProjection _fxManagerialMargin({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
  }) {
    final inv = store.findRole(ZarAccountSystemRole.inventoryFx)?.accountId;
    final salesReturns =
        store.findRole(ZarAccountSystemRole.salesReturns)?.accountId;
    if (inv == null) {
      return const _FxMarginProjection.unavailable();
    }
    var revenue = BigInt.zero;
    var cogs = BigInt.zero;
    var sawFxSale = false;
    for (final j in store.journals.values) {
      if (j.workspaceId != store.workspaceId) continue;
      if (j.status != ZarJournalStatus.posted) continue;
      if (!store.includesEvent(j.eventId, scope)) continue;
      if (asOf != null && j.effectiveAt.toUtc().isAfter(asOf.toUtc())) continue;
      final event = store.events[j.eventId];
      if (event == null) {
        return const _FxMarginProjection.unavailable();
      }
      if (j.reversesJournalId != null) {
        final original = store.journals[j.reversesJournalId!];
        if (original == null) {
          return const _FxMarginProjection.unavailable();
        }
        final originalEvent = store.events[original.eventId];
        if (originalEvent != null && _isFxSaleOrReturn(store, originalEvent)) {
          final reversed = _journalFxSaleEffect(
            store: store,
            journal: original,
            inventoryAccountId: inv,
            salesReturnsAccountId: salesReturns,
          );
          if (!reversed.available) {
            return const _FxMarginProjection.unavailable();
          }
          revenue -= reversed.revenue;
          cogs -= reversed.cogs;
        }
        continue;
      }
      if (event.economicType == ZarSettlementEconomicType.saleReturn ||
          event.economicType == ZarSettlementEconomicType.purchaseReturn) {
        if (!_returnIsFx(store, event, j)) {
          continue;
        }
        if (event.economicType == ZarSettlementEconomicType.purchaseReturn) {
          continue;
        }
        final originalId = _returnOf(j.memo ?? event.memo ?? '');
        if (originalId == null) {
          return const _FxMarginProjection.unavailable();
        }
        final originalEvent = store.events[originalId];
        if (originalEvent == null ||
            !_isFxDelivery(store, originalEvent, sell: true)) {
          return const _FxMarginProjection.unavailable();
        }
        final effect = _journalFxSaleEffect(
          store: store,
          journal: j,
          inventoryAccountId: inv,
          salesReturnsAccountId: salesReturns,
          saleReturn: true,
        );
        if (!effect.available) {
          return const _FxMarginProjection.unavailable();
        }
        revenue -= effect.revenue;
        cogs -= effect.cogs;
        continue;
      }
      if (!_isFxDelivery(store, event, sell: true)) continue;
      sawFxSale = true;
      final effect = _journalFxSaleEffect(
        store: store,
        journal: j,
        inventoryAccountId: inv,
        salesReturnsAccountId: salesReturns,
      );
      if (!effect.available) {
        return const _FxMarginProjection.unavailable();
      }
      revenue += effect.revenue;
      cogs += effect.cogs;
    }
    if (!sawFxSale && revenue == BigInt.zero && cogs == BigInt.zero) {
      return _FxMarginProjection(
        available: true,
        revenue: BigInt.zero,
        cogs: BigInt.zero,
        margin: BigInt.zero,
      );
    }
    return _FxMarginProjection(
      available: true,
      revenue: revenue,
      cogs: cogs,
      margin: revenue - cogs,
    );
  }

  static bool _isFxSaleOrReturn(
    ZarAccountingLedgerStore store,
    ZarAccountingEvent event,
  ) {
    if (_isFxDelivery(store, event, sell: true)) return true;
    if (event.economicType == ZarSettlementEconomicType.saleReturn) {
      return _eventTouchesFx(store, event.eventId);
    }
    return false;
  }

  static bool _isFxDelivery(
    ZarAccountingLedgerStore store,
    ZarAccountingEvent event, {
    required bool sell,
  }) {
    if (event.economicType != ZarSettlementEconomicType.delivery) return false;
    var fx = false;
    var goldOrOther = false;
    for (final m in store.movements.values) {
      if (m.eventId != event.eventId) continue;
      if (_isFx(m.assetIdentity)) {
        fx = true;
        final delta = ZarExactDecimal.parseSigned(m.quantityDelta);
        if (sell && delta.unscaled >= BigInt.zero) return false;
        if (!sell && delta.unscaled <= BigInt.zero) return false;
      } else if (m.assetIdentity.key != 'currency:TOMAN') {
        goldOrOther = true;
      }
    }
    return fx && !goldOrOther;
  }

  static bool _eventTouchesFx(ZarAccountingLedgerStore store, String eventId) {
    for (final m in store.movements.values) {
      if (m.eventId == eventId && _isFx(m.assetIdentity)) return true;
    }
    return false;
  }

  static bool _returnIsFx(
    ZarAccountingLedgerStore store,
    ZarAccountingEvent event,
    ZarJournalEntry journal,
  ) {
    if (_eventTouchesFx(store, event.eventId)) return true;
    final originalId = _returnOf(journal.memo ?? event.memo ?? '');
    if (originalId == null) return false;
    return _eventTouchesFx(store, originalId);
  }

  static String? _returnOf(String memo) {
    final match = RegExp(r'returnOf=([^;]+)').firstMatch(memo);
    final id = match?.group(1)?.trim() ?? '';
    return id.isEmpty ? null : id;
  }

  static _FxSaleEffect _journalFxSaleEffect({
    required ZarAccountingLedgerStore store,
    required ZarJournalEntry journal,
    required String inventoryAccountId,
    required String? salesReturnsAccountId,
    bool saleReturn = false,
  }) {
    var revenue = BigInt.zero;
    var cogs = BigInt.zero;
    var sawRevenue = false;
    var sawCogs = false;
    for (final line in journal.lines) {
      if (!saleReturn &&
          line.accountId == 'acct-4400' &&
          line.creditToman > BigInt.zero) {
        revenue += line.creditToman;
        sawRevenue = true;
      }
      if (saleReturn &&
          salesReturnsAccountId != null &&
          line.accountId == salesReturnsAccountId &&
          line.debitToman > BigInt.zero) {
        revenue += line.debitToman;
        sawRevenue = true;
      }
      if (!saleReturn &&
          line.accountId == inventoryAccountId &&
          line.creditToman > BigInt.zero) {
        cogs += line.creditToman;
        sawCogs = true;
      }
      if (saleReturn &&
          line.accountId == inventoryAccountId &&
          line.debitToman > BigInt.zero) {
        cogs += line.debitToman;
        sawCogs = true;
      }
    }
    if (!sawRevenue || !sawCogs) {
      return _FxSaleEffect.unavailable();
    }
    return _FxSaleEffect(available: true, revenue: revenue, cogs: cogs);
  }

  static String _dashboardFa({
    required bool usdOnly,
    required bool mixed,
    required List<ZarFxNativePoolRow> pools,
    required List<ZarFxNativeObligationGroup> groups,
    required BigInt? recognizedAr,
    required BigInt? recognizedAp,
    required List<ZarFxDirectionalQuoteRow> directional,
    required BigInt? managerial,
    required bool capitalVisible,
    required BigInt? cashConfirmed,
    required BigInt? cashOperational,
    required String cashLabel,
    required String tomanLabel,
    required bool locationFiltered,
    required bool incomplete,
  }) {
    if (pools.isEmpty && recognizedAr == null) return 'ناموجود';
    final parts = <String>[
      usdOnly
          ? 'پروفایل فقط دلار'
          : (mixed ? 'پروفایل ترکیبی ارز' : 'پروفایل چندارزی'),
      for (final p in pools)
        locationFiltered
            ? '${p.currencyCode} ${p.workspaceOwnedQuantity} · محل ${p.locationOwnedQuantity}'
                '${capitalVisible ? ' · بهای محل ${p.locationCarryingLabel}' : ''}'
                '${capitalVisible ? ' · بهای فضای کاری ${p.workspaceCarryingToman ?? 'ناموجود'}' : ''}'
                '${capitalVisible ? ' · ${p.locationMarketLabel} ${p.workspaceMarketValueToman ?? 'ناموجود'}' : ''}'
            : '${p.currencyCode} ${p.ownedQuantity}'
                '${capitalVisible ? ' · بهای تاریخی ${p.carryingToman ?? 'ناموجود'}' : ''}'
                '${capitalVisible ? ' · ارزش بازار ${p.marketValueToman ?? 'ناموجود'}' : ''}',
      for (final g in groups)
        'تعهد ${g.assetIdentityKey} ${g.direction.name} ${g.economicKind.name} ${g.remainingQuantity}',
    ];
    if (capitalVisible) {
      parts.add('$tomanLabel دریافتنی ${recognizedAr ?? 'ناموجود'}');
      parts.add('$tomanLabel پرداختنی ${recognizedAp ?? 'ناموجود'}');
      parts.add('سود مدیریتی تحقق‌یافته ارز ${managerial ?? 'ناموجود'}');
      parts.add('سود رسمی ارز: ناموجود');
      parts.add('$cashLabel قطعی ${cashConfirmed ?? 'ناموجود'}');
      parts.add('$cashLabel عملیاتی ${cashOperational ?? 'ناموجود'}');
    }
    for (final q in directional) {
      parts.add(
        q.buyAvailable || q.sellAvailable
            ? 'نقل‌قول ${q.assetIdentityKey} خرید ${q.buyUnitPriceToman ?? 'ناموجود'}'
                ' منبع ${q.buySource ?? 'ناموجود'} زمان ${q.buyQuotedAt?.toIso8601String() ?? 'ناموجود'}'
                ' فروش ${q.sellUnitPriceToman ?? 'ناموجود'}'
                ' منبع ${q.sellSource ?? 'ناموجود'} زمان ${q.sellQuotedAt?.toIso8601String() ?? 'ناموجود'}'
            : 'نقل‌قول ${q.assetIdentityKey}: ناموجود',
      );
    }
    if (incomplete) parts.add('وضعیت: ناقص');
    return parts.join(' · ');
  }

  static String _inventoryFa({
    required List<ZarFxNativePoolRow> pools,
    required bool capitalVisible,
    required bool locationFiltered,
  }) {
    if (pools.isEmpty) return 'ناموجود';
    return [
      for (final p in pools)
        locationFiltered
            ? '${p.currencyCode} ${p.workspaceOwnedQuantity} · محل ${p.locationOwnedQuantity}'
                '${capitalVisible ? ' · بهای محل ${p.locationCarryingLabel}' : ''}'
                '${capitalVisible ? ' · بهای فضای کاری ${p.workspaceCarryingToman ?? 'ناموجود'}' : ''}'
                '${capitalVisible ? ' · ${p.locationMarketLabel} ${p.workspaceMarketValueToman ?? 'ناموجود'}' : ''}'
            : '${p.currencyCode} ${p.ownedQuantity}'
                '${capitalVisible ? ' · بهای محل ${p.locationCarryingLabel}' : ''}'
                '${capitalVisible ? ' · بهای فضای کاری ${p.workspaceCarryingToman ?? 'ناموجود'}' : ''}'
                '${capitalVisible ? ' · ارزش بازار فضای کاری ${p.workspaceMarketValueToman ?? 'ناموجود'}' : ''}',
    ].join(' · ');
  }

  static String _reportsFa({
    required List<ZarFxNativePoolRow> pools,
    required List<ZarFxPersonObligationRow> nativeObligations,
    required List<ZarFxPersonObligationRow> tomanObligations,
    required BigInt? managerial,
    required BigInt? fxRevenue,
    required BigInt? fxCogs,
    required List<ZarFxAgreedRateRatio> agreedRates,
    required List<ZarFxManagerialSpreadRow> spreads,
    required List<ZarFxDirectionalQuoteRow> directional,
    required bool capitalVisible,
    required bool glAvailable,
    required bool glMatched,
    required BigInt? fxGl,
    required BigInt? fxCarrying,
    required bool incomplete,
    required ZarAccountingEffectScope scope,
    required String tomanLabel,
  }) {
    final parts = <String>[
      scope == ZarAccountingEffectScope.confirmed ? 'دامنه قطعی' : 'دامنه عملیاتی',
      for (final p in pools)
        'مانده ${p.currencyCode} ${p.workspaceOwnedQuantity}'
            '${capitalVisible ? ' · بهای تاریخی ${p.workspaceCarryingToman ?? 'ناموجود'}' : ''}'
            '${capitalVisible ? ' · ارزش بازار ${p.workspaceMarketValueToman ?? 'ناموجود'}' : ''}',
      for (final o in nativeObligations)
        'مانده ارز ${o.personId} ${o.assetIdentityKey} ${o.remainingQuantity} ${o.direction.name} ${o.economicKind.name}',
      if (capitalVisible)
        for (final o in tomanObligations)
          '$tomanLabel ${o.personId} ${o.remainingQuantity} ${o.direction.name} ${o.economicKind.name}',
    ];
    if (capitalVisible) {
      parts.add('فروش خالص ارز ${fxRevenue ?? 'ناموجود'}');
      parts.add('بهای تخصیص‌یافته ارز ${fxCogs ?? 'ناموجود'}');
      parts.add('سود مدیریتی تحقق‌یافته ارز ${managerial ?? 'ناموجود'}');
      parts.add('سود رسمی ارز: ناموجود');
      for (final r in agreedRates) {
        parts.add(
          'نرخ توافقی ${r.assetIdentityKey} ${r.direction} ${r.exactRatioLabel} · نمایش گرد ${r.displayRoundedTomanPerUnit} · منبع ${r.source} · زمان ${r.timestamp.toIso8601String()}',
        );
      }
      for (final s in spreads) {
        parts.add(
          'اسپرد مدیریتی ${s.assetIdentityKey} خرید ${s.buyRatio.exactRatioLabel} فروش ${s.sellRatio.exactRatioLabel} · ${s.spreadLabel}',
        );
      }
    }
    for (final q in directional) {
      if (q.buyAvailable || q.sellAvailable) {
        parts.add(
          'نقل‌قول ${q.assetIdentityKey} خرید منبع ${q.buySource ?? 'ناموجود'} زمان ${q.buyQuotedAt?.toIso8601String() ?? 'ناموجود'} فروش منبع ${q.sellSource ?? 'ناموجود'} زمان ${q.sellQuotedAt?.toIso8601String() ?? 'ناموجود'}',
        );
      }
    }
    if (capitalVisible && glAvailable) {
      parts.add(
        'دفترکل ارز ${fxGl ?? 'ناموجود'} · بهای ارز ${fxCarrying ?? 'ناموجود'}'
        '${glMatched ? ' · تطبیق' : ' · مغایرت'}',
      );
    } else if (capitalVisible) {
      parts.add('تطبیق دفترکل: ناموجود');
    }
    if (incomplete) parts.add('گزارش ناقص است و نتیجه قطعی اعلام نمی‌شود.');
    return parts.join(' · ');
  }

  static String _personFa({
    required List<ZarFxPersonObligationRow> nativeObligations,
    required List<ZarFxPersonObligationRow> tomanObligations,
    required bool capitalVisible,
    required String tomanLabel,
  }) {
    final parts = <String>[
      for (final o in nativeObligations)
        'مانده ارز ${o.assetIdentityKey} ${o.remainingQuantity} ${o.direction.name} ${o.economicKind.name}',
      if (capitalVisible)
        for (final o in tomanObligations)
          '$tomanLabel ${o.remainingQuantity} ${o.direction.name} ${o.economicKind.name}',
    ];
    return parts.isEmpty ? 'ناموجود' : parts.join(' · ');
  }
}

class _FxMarginProjection {
  const _FxMarginProjection({
    required this.available,
    required this.revenue,
    required this.cogs,
    required this.margin,
  });

  const _FxMarginProjection.hidden()
    : available = false,
      revenue = null,
      cogs = null,
      margin = null;

  const _FxMarginProjection.unavailable()
    : available = false,
      revenue = null,
      cogs = null,
      margin = null;

  final bool available;
  final BigInt? revenue;
  final BigInt? cogs;
  final BigInt? margin;
}

class _FxSaleEffect {
  const _FxSaleEffect({
    required this.available,
    required this.revenue,
    required this.cogs,
  });

  factory _FxSaleEffect.unavailable() => _FxSaleEffect(
    available: false,
    revenue: BigInt.zero,
    cogs: BigInt.zero,
  );

  final bool available;
  final BigInt revenue;
  final BigInt cogs;
}

class ZarFxFivePathSnapshot {
  const ZarFxFivePathSnapshot({
    required this.available,
    required this.reasonFa,
    required this.usdOnlyWorkspace,
    required this.mixedIndustryWorkspace,
    required this.nativePools,
    required this.nativeObligations,
    required this.nativeObligationGroups,
    required this.tomanObligations,
    required this.directionalQuotes,
    required this.agreedRates,
    required this.managerialSpreads,
    required this.receiveNativeOpenQuantity,
    required this.deliverNativeOpenQuantity,
    required this.recognizedArToman,
    required this.recognizedApToman,
    required this.fxRevenueToman,
    required this.fxAllocatedCogsToman,
    required this.managerialMarginToman,
    required this.managerialFiguresAvailable,
    required this.officialFxProfitAvailable,
    required this.officialFxProfitNoteFa,
    required this.capitalVisible,
    required this.inventoryFxGlToman,
    required this.fxCarryingToman,
    required this.glMatched,
    required this.glAvailable,
    required this.confirmedCashToman,
    required this.operationalCashToman,
    required this.cashScopeLabelFa,
    required this.tomanObligationScopeLabelFa,
    required this.incomplete,
    required this.scope,
    required this.dashboardFa,
    required this.inventoryFa,
    required this.reportsFa,
    required this.personFa,
    required this.inventoryFxControlMatched,
  });

  factory ZarFxFivePathSnapshot.unavailable(String reasonFa) =>
      ZarFxFivePathSnapshot(
        available: false,
        reasonFa: reasonFa,
        usdOnlyWorkspace: false,
        mixedIndustryWorkspace: false,
        nativePools: const [],
        nativeObligations: const [],
        nativeObligationGroups: const [],
        tomanObligations: const [],
        directionalQuotes: const [],
        agreedRates: const [],
        managerialSpreads: const [],
        receiveNativeOpenQuantity: '0',
        deliverNativeOpenQuantity: '0',
        recognizedArToman: null,
        recognizedApToman: null,
        fxRevenueToman: null,
        fxAllocatedCogsToman: null,
        managerialMarginToman: null,
        managerialFiguresAvailable: false,
        officialFxProfitAvailable: false,
        officialFxProfitNoteFa:
            'سود رسمی ارز نیازمند سیاست FX-04 است و اعلام نمی‌شود.',
        capitalVisible: false,
        inventoryFxGlToman: null,
        fxCarryingToman: null,
        glMatched: false,
        glAvailable: false,
        confirmedCashToman: null,
        operationalCashToman: null,
        cashScopeLabelFa: 'نقد',
        tomanObligationScopeLabelFa: 'تعهد تومانی',
        incomplete: true,
        scope: ZarAccountingEffectScope.operational,
        dashboardFa: 'ناموجود',
        inventoryFa: 'ناموجود',
        reportsFa: 'ناموجود',
        personFa: 'ناموجود',
        inventoryFxControlMatched: false,
      );

  final bool available;
  final String? reasonFa;
  final bool usdOnlyWorkspace;
  final bool mixedIndustryWorkspace;
  final List<ZarFxNativePoolRow> nativePools;
  final List<ZarFxPersonObligationRow> nativeObligations;
  final List<ZarFxNativeObligationGroup> nativeObligationGroups;
  final List<ZarFxPersonObligationRow> tomanObligations;
  final List<ZarFxDirectionalQuoteRow> directionalQuotes;
  final List<ZarFxAgreedRateRatio> agreedRates;
  final List<ZarFxManagerialSpreadRow> managerialSpreads;
  final String receiveNativeOpenQuantity;
  final String deliverNativeOpenQuantity;
  final BigInt? recognizedArToman;
  final BigInt? recognizedApToman;
  final BigInt? fxRevenueToman;
  final BigInt? fxAllocatedCogsToman;
  final BigInt? managerialMarginToman;
  final bool managerialFiguresAvailable;
  final bool officialFxProfitAvailable;
  final String officialFxProfitNoteFa;
  final bool capitalVisible;
  final BigInt? inventoryFxGlToman;
  final BigInt? fxCarryingToman;
  final bool glMatched;
  final bool glAvailable;
  final BigInt? confirmedCashToman;
  final BigInt? operationalCashToman;
  final String cashScopeLabelFa;
  final String tomanObligationScopeLabelFa;
  final bool incomplete;
  final ZarAccountingEffectScope scope;
  final String dashboardFa;
  final String inventoryFa;
  final String reportsFa;
  final String personFa;
  final bool inventoryFxControlMatched;

  ZarFxNativePoolRow? pool(String key) {
    for (final p in nativePools) {
      if (p.assetIdentityKey == key) return p;
    }
    return null;
  }
}

class ZarFxNativePoolRow {
  const ZarFxNativePoolRow({
    required this.assetIdentityKey,
    required this.currencyCode,
    required this.ownedQuantity,
    required this.workspaceOwnedQuantity,
    required this.locationOwnedQuantity,
    required this.carryingToman,
    required this.carryingAvailable,
    required this.wacToman,
    required this.marketValueToman,
    required this.unrealizedDifferenceToman,
    required this.workspaceCarryingToman,
    required this.workspaceMarketValueToman,
    required this.locationCarryingLabel,
    required this.locationMarketLabel,
  });

  final String assetIdentityKey;
  final String currencyCode;
  final String ownedQuantity;
  final String workspaceOwnedQuantity;
  final String locationOwnedQuantity;
  final BigInt? carryingToman;
  final bool carryingAvailable;
  final BigInt? wacToman;
  final BigInt? marketValueToman;
  final BigInt? unrealizedDifferenceToman;
  final BigInt? workspaceCarryingToman;
  final BigInt? workspaceMarketValueToman;
  final String locationCarryingLabel;
  final String locationMarketLabel;
}

class ZarFxPersonObligationRow {
  const ZarFxPersonObligationRow({
    required this.personId,
    required this.assetIdentityKey,
    required this.remainingQuantity,
    required this.direction,
    required this.economicKind,
    required this.obligationId,
    required this.eventId,
  });

  final String personId;
  final String assetIdentityKey;
  final String remainingQuantity;
  final ZarObligationDirection direction;
  final ZarObligationEconomicKind economicKind;
  final String obligationId;
  final String eventId;
}

class ZarFxNativeObligationGroup {
  const ZarFxNativeObligationGroup({
    required this.assetIdentityKey,
    required this.direction,
    required this.economicKind,
    required this.remainingQuantity,
  });

  final String assetIdentityKey;
  final ZarObligationDirection direction;
  final ZarObligationEconomicKind economicKind;
  final String remainingQuantity;
}

class ZarFxManagerialSpreadRow {
  const ZarFxManagerialSpreadRow({
    required this.assetIdentityKey,
    required this.buyRatio,
    required this.sellRatio,
  });

  final String assetIdentityKey;
  final ZarFxAgreedRateRatio buyRatio;
  final ZarFxAgreedRateRatio sellRatio;

  String get spreadLabel {
    final buy = buyRatio.reduced;
    final sell = sellRatio.reduced;
    final num =
        sell.numerator * buy.denominator - buy.numerator * sell.denominator;
    final den = sell.denominator * buy.denominator;
    if (den == BigInt.zero) return 'ناموجود';
    var n = num;
    var d = den;
    final g = n.gcd(d);
    if (g > BigInt.one) {
      n = n ~/ g;
      d = d ~/ g;
    }
    return '$n/$d';
  }
}

class ZarFxDirectionalQuoteRow {
  const ZarFxDirectionalQuoteRow({
    required this.assetIdentityKey,
    required this.buyAvailable,
    required this.sellAvailable,
    required this.buyUnitPriceToman,
    required this.sellUnitPriceToman,
    required this.buyQuotedAt,
    required this.sellQuotedAt,
    required this.buySource,
    required this.sellSource,
  });

  final String assetIdentityKey;
  final bool buyAvailable;
  final bool sellAvailable;
  final BigInt? buyUnitPriceToman;
  final BigInt? sellUnitPriceToman;
  final DateTime? buyQuotedAt;
  final DateTime? sellQuotedAt;
  final String? buySource;
  final String? sellSource;
}
