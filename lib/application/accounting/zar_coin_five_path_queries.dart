import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_security_permissions.dart';
import '../../domain/zar_domain_models.dart';
import 'zar_financial_permission_gate.dart';

/// Canonical coin five-path read model (E2-E).
///
/// Reads the one ledger, cost layers, obligations, and [ZarReportingEngine].
/// Market quotes and bubble display post nothing and never rewrite carrying.
class ZarCoinFivePathQueries {
  const ZarCoinFivePathQueries();

  ZarCoinFivePathSnapshot project({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    String? personId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    DateTime? asOf,
    List<ZarMarketRateQuote> quotes = const [],
    bool coinOnlyWorkspace = false,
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
      return ZarCoinFivePathSnapshot.unavailable(
        deny.denialFa ?? 'دسترسی مجاز نیست.',
      );
    }
    if (!accountingRepo.isReady) {
      return ZarCoinFivePathSnapshot.unavailable('دفتر حسابداری آماده نیست.');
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

    final keys = <String>{};
    for (final m in store.movements.values) {
      if (!_isCoin(m.assetIdentity)) continue;
      if (!eventVisible(m.eventId)) continue;
      keys.add(m.assetIdentity.key);
    }
    for (final layer in store.costLayers.values) {
      if (!layer.assetIdentityKey.startsWith('coin:')) continue;
      if (asOf != null && layer.effectiveAt.toUtc().isAfter(asOfUtc)) continue;
      if (!eventVisible(layer.acquisitionEventId)) continue;
      keys.add(layer.assetIdentityKey);
    }
    for (final o in store.obligations.values) {
      if (!_isCoin(o.assetIdentity)) continue;
      if (!eventVisible(o.eventId)) continue;
      if (personFilter.isNotEmpty && o.personId != personFilter) continue;
      keys.add(o.assetIdentity.key);
    }

    final marketPrices = <String, BigInt>{};
    final directional = <ZarCoinDirectionalQuoteRow>[];
    for (final key in keys) {
      final buy = _selectCoinQuote(
        quotes: quotes,
        assetKey: key,
        direction: 'buy',
        asOf: asOfUtc,
        workspaceId: workspaceId,
      );
      final sell = _selectCoinQuote(
        quotes: quotes,
        assetKey: key,
        direction: 'sell',
        asOf: asOfUtc,
        workspaceId: workspaceId,
      );
      final undirected = _selectUndirectedCoinQuote(
        quotes: quotes,
        assetKey: key,
        asOf: asOfUtc,
        workspaceId: workspaceId,
      );
      directional.add(
        ZarCoinDirectionalQuoteRow(
          assetIdentityKey: key,
          buyAvailable: buy != null,
          sellAvailable: sell != null,
          buyUnitPriceToman: canSensitive ? buy : null,
          sellUnitPriceToman: canSensitive ? sell : null,
        ),
      );
      final board = sell ?? buy ?? undirected;
      if (board != null) marketPrices[key] = board;
    }

    final valuation = engine.inventoryValuation(
      asOf: asOf,
      marketUnitPriceByAssetKey: marketPrices.isEmpty ? null : marketPrices,
    );
    final valByKey = {
      for (final row in valuation.rows)
        if (_isCoin(row.asset)) row.asset.key: row,
    };

    var incomplete =
        store.hasUnconfirmedOrDegradedEvents ||
        store.historicalCoinCarryingOnGoldUnproven();
    final pools = <ZarCoinNativePoolRow>[];
    var carryingSumAvailable = true;
    var coinCarryingSum = BigInt.zero;
    // Confirmed readers must not treat missing provisional coin evidence as a
    // definitive zero carrying.
    if (scope == ZarAccountingEffectScope.confirmed &&
        store.hasUnconfirmedOrDegradedEvents &&
        keys.isEmpty) {
      carryingSumAvailable = false;
      incomplete = true;
    }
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
      final workspaceCarrying = carryingAvailable
          ? val?.carryingCostToman
          : null;
      if (canSensitive && carryingAvailable && workspaceCarrying != null) {
        coinCarryingSum += workspaceCarrying;
      }
      final market = val?.marketValueToman;
      pools.add(
        ZarCoinNativePoolRow(
          assetIdentityKey: key,
          catalogId: key.substring('coin:'.length),
          ownedQuantity: locationFiltered ? locationQty : workspaceQty,
          workspaceOwnedQuantity: workspaceQty,
          locationOwnedQuantity: locationQty,
          carryingToman: canSensitive
              ? (locationFiltered ? null : workspaceCarrying)
              : null,
          carryingAvailable: carryingAvailable,
          workspaceCarryingToman: canSensitive ? workspaceCarrying : null,
          marketValueToman: canSensitive ? market : null,
          bubbleAvailable: false,
          bubbleToman: null,
        ),
      );
    }

    final nativeObligations = <ZarCoinPersonObligationRow>[];
    final tomanObligations = <ZarCoinPersonObligationRow>[];
    var recognizedAr = BigInt.zero;
    var recognizedAp = BigInt.zero;
    var executoryToman = BigInt.zero;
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
      final row = ZarCoinPersonObligationRow(
        personId: o.personId,
        assetIdentityKey: o.assetIdentity.key,
        remainingQuantity: scoped.remainingQuantity,
        direction: o.direction,
        economicKind: o.economicKind,
        obligationId: o.obligationId,
        eventId: o.eventId,
      );
      if (_isCoin(o.assetIdentity)) {
        nativeObligations.add(row);
      } else if (o.assetIdentity.key == 'currency:TOMAN') {
        if (canSensitive) tomanObligations.add(row);
        final rem = BigInt.tryParse(scoped.remainingQuantity) ?? BigInt.zero;
        if (o.economicKind == ZarObligationEconomicKind.recognizedReceivable) {
          recognizedAr += rem;
        } else if (o.economicKind ==
            ZarObligationEconomicKind.recognizedPayable) {
          recognizedAp += rem;
        } else if (o.economicKind == ZarObligationEconomicKind.executoryTrade) {
          executoryToman += rem;
        }
      }
    }

    final margin = canSensitive
        ? _coinManagerialMargin(store: store, scope: scope, asOf: asOf)
        : const _CoinMargin.hidden();
    if (canSensitive && !margin.available) incomplete = true;

    final invCoin = store.findRole(ZarAccountSystemRole.inventoryCoin);
    final coinGl = invCoin == null
        ? null
        : store.accountBalanceToman(
            invCoin.accountId,
            asOf: asOf,
            scope: scope,
          );
    final glAvailable = canSensitive && coinGl != null && carryingSumAvailable;
    final glMatched =
        glAvailable &&
        pools.every((p) => p.carryingAvailable) &&
        coinGl == coinCarryingSum;
    if (canSensitive && keys.isNotEmpty && (!glAvailable || !glMatched)) {
      incomplete = true;
    }
    if (valuation.completeness != ZarReportCompleteness.complete &&
        keys.isNotEmpty) {
      incomplete = true;
    }

    final tomanScopeLabel = personFilter.isEmpty
        ? 'تومانی فضای کاری همه اصناف'
        : 'تومانی شخص همه اصناف';
    final dashboardFa = _dashboardFa(
      coinOnly: coinOnlyWorkspace,
      mixed: mixedIndustryWorkspace,
      pools: pools,
      obligations: nativeObligations,
      recognizedAr: canSensitive ? recognizedAr : null,
      recognizedAp: canSensitive ? recognizedAp : null,
      executoryToman: canSensitive ? executoryToman : null,
      directional: directional,
      managerial: margin.margin,
      capitalVisible: canSensitive,
      locationFiltered: locationFiltered,
      incomplete: incomplete,
      tomanScopeLabel: tomanScopeLabel,
    );
    final inventoryFa = _inventoryFa(
      pools: pools,
      capitalVisible: canSensitive,
      locationFiltered: locationFiltered,
      incomplete: incomplete,
    );
    final reportsFa = _reportsFa(
      pools: pools,
      recognizedAr: canSensitive ? recognizedAr : null,
      recognizedAp: canSensitive ? recognizedAp : null,
      executoryToman: canSensitive ? executoryToman : null,
      managerial: margin.margin,
      capitalVisible: canSensitive,
      incomplete: incomplete,
      tomanScopeLabel: tomanScopeLabel,
    );
    final personFa = _personFa(
      obligations: nativeObligations,
      recognizedAr: canSensitive ? recognizedAr : null,
      recognizedAp: canSensitive ? recognizedAp : null,
      executoryToman: canSensitive ? executoryToman : null,
      capitalVisible: canSensitive,
      tomanScopeLabel: tomanScopeLabel,
    );

    return ZarCoinFivePathSnapshot(
      available: true,
      coinOnlyWorkspace: coinOnlyWorkspace,
      mixedIndustryWorkspace: mixedIndustryWorkspace,
      nativePools: pools,
      nativeObligations: nativeObligations,
      tomanObligations: tomanObligations,
      directionalQuotes: directional,
      recognizedArToman: canSensitive ? recognizedAr : null,
      recognizedApToman: canSensitive ? recognizedAp : null,
      executoryToman: canSensitive ? executoryToman : null,
      coinRevenueToman: margin.revenue,
      coinAllocatedCogsToman: margin.cogs,
      managerialMarginToman: margin.margin,
      managerialFiguresAvailable: margin.available && canSensitive,
      capitalVisible: canSensitive,
      inventoryCoinGlToman: canSensitive ? coinGl : null,
      coinCarryingToman: canSensitive && carryingSumAvailable
          ? coinCarryingSum
          : null,
      glMatched: glMatched,
      incomplete: incomplete,
      scope: scope,
      dashboardFa: dashboardFa,
      inventoryFa: inventoryFa,
      reportsFa: reportsFa,
      personFa: personFa,
    );
  }

  static bool _isCoin(ZarAssetIdentity identity) =>
      identity.assetType == ZarAssetType.coin;

  static BigInt? _selectCoinQuote({
    required Iterable<ZarMarketRateQuote> quotes,
    required String assetKey,
    required String direction,
    required DateTime asOf,
    required String workspaceId,
  }) {
    ZarMarketRateQuote? best;
    for (final q in quotes) {
      if (q.workspaceId != workspaceId) continue;
      if (q.assetIdentity.key != assetKey) continue;
      final quoteDir = ZarMarketRateQuote.resolvePersistedDirection(
        explicitDirection: q.direction,
        sourceLabel: q.sourceLabel,
      );
      if (quoteDir != direction) continue;
      if (q.quotedAt.toUtc().isAfter(asOf.toUtc())) continue;
      if (best == null || q.quotedAt.toUtc().isAfter(best.quotedAt.toUtc())) {
        best = q;
      }
    }
    return best?.unitPriceToman;
  }

  static BigInt? _selectUndirectedCoinQuote({
    required Iterable<ZarMarketRateQuote> quotes,
    required String assetKey,
    required DateTime asOf,
    required String workspaceId,
  }) {
    ZarMarketRateQuote? best;
    for (final q in quotes) {
      if (q.workspaceId != workspaceId) continue;
      if (q.assetIdentity.key != assetKey) continue;
      final quoteDir = ZarMarketRateQuote.resolvePersistedDirection(
        explicitDirection: q.direction,
        sourceLabel: q.sourceLabel,
      );
      if (quoteDir != null) continue;
      if (q.quotedAt.toUtc().isAfter(asOf.toUtc())) continue;
      if (best == null || q.quotedAt.toUtc().isAfter(best.quotedAt.toUtc())) {
        best = q;
      }
    }
    return best?.unitPriceToman;
  }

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

  static _CoinMargin _coinManagerialMargin({
    required ZarAccountingLedgerStore store,
    required ZarAccountingEffectScope scope,
    DateTime? asOf,
  }) {
    final inv = store.findRole(ZarAccountSystemRole.inventoryCoin)?.accountId;
    final salesReturns = store
        .findRole(ZarAccountSystemRole.salesReturns)
        ?.accountId;
    if (inv == null) {
      return const _CoinMargin.unavailable();
    }
    var revenue = BigInt.zero;
    var cogs = BigInt.zero;
    var sawCoinSale = false;
    for (final j in store.journals.values) {
      if (j.workspaceId != store.workspaceId) continue;
      if (j.status != ZarJournalStatus.posted) continue;
      if (!store.includesEvent(j.eventId, scope)) continue;
      if (asOf != null && j.effectiveAt.toUtc().isAfter(asOf.toUtc())) continue;
      final event = store.events[j.eventId];
      if (event == null) {
        return const _CoinMargin.unavailable();
      }
      if (j.reversesJournalId != null) {
        final original = store.journals[j.reversesJournalId!];
        if (original == null) {
          return const _CoinMargin.unavailable();
        }
        final originalEvent = store.events[original.eventId];
        if (originalEvent == null) {
          return const _CoinMargin.unavailable();
        }
        if (originalEvent.economicType == ZarSettlementEconomicType.saleReturn &&
            (_isCoinSaleOrReturn(store, originalEvent) ||
                _journalLooksLikeCoinSaleReturn(
                  store: store,
                  journal: original,
                  inventoryAccountId: inv,
                  salesReturnsAccountId: salesReturns,
                ))) {
          // Journal-only reversal of a coin sale return is not a supported
          // canonical correction. Fail closed rather than expanding policy.
          return const _CoinMargin.unavailable();
        }
        if (_isCoinSaleOrReturn(store, originalEvent) ||
            _journalLooksLikeCoinSale(original)) {
          final reversed = _journalCoinSaleEffect(
            store: store,
            journal: original,
            inventoryAccountId: inv,
            salesReturnsAccountId: salesReturns,
          );
          if (!reversed.available) {
            return const _CoinMargin.unavailable();
          }
          revenue -= reversed.revenue;
          cogs -= reversed.cogs;
        }
        continue;
      }
      if (event.economicType == ZarSettlementEconomicType.saleReturn ||
          event.economicType == ZarSettlementEconomicType.purchaseReturn) {
        if (!_returnIsCoin(store, event, j)) {
          if (_journalLooksLikeCoinSaleReturn(
            store: store,
            journal: j,
            inventoryAccountId: inv,
            salesReturnsAccountId: salesReturns,
          )) {
            return const _CoinMargin.unavailable();
          }
          continue;
        }
        if (event.economicType == ZarSettlementEconomicType.purchaseReturn) {
          continue;
        }
        final originalId = _returnOf(j.memo ?? event.memo ?? '');
        if (originalId == null) {
          return const _CoinMargin.unavailable();
        }
        final originalEvent = store.events[originalId];
        if (originalEvent == null ||
            !_isCoinDelivery(store, originalEvent, sell: true)) {
          return const _CoinMargin.unavailable();
        }
        final effect = _journalCoinSaleEffect(
          store: store,
          journal: j,
          inventoryAccountId: inv,
          salesReturnsAccountId: salesReturns,
          saleReturn: true,
        );
        if (!effect.available) {
          return const _CoinMargin.unavailable();
        }
        revenue -= effect.revenue;
        cogs -= effect.cogs;
        continue;
      }
      if (!_isCoinDelivery(store, event, sell: true)) {
        if (_journalLooksLikeCoinSale(j)) {
          return const _CoinMargin.unavailable();
        }
        continue;
      }
      sawCoinSale = true;
      final effect = _journalCoinSaleEffect(
        store: store,
        journal: j,
        inventoryAccountId: inv,
        salesReturnsAccountId: salesReturns,
      );
      if (!effect.available) {
        return const _CoinMargin.unavailable();
      }
      revenue += effect.revenue;
      cogs += effect.cogs;
    }
    if (!_coinSaleMovementsHaveJournals(store, scope, asOf)) {
      return const _CoinMargin.unavailable();
    }
    if (!sawCoinSale && revenue == BigInt.zero && cogs == BigInt.zero) {
      return const _CoinMargin(
        available: true,
        revenue: null,
        cogs: null,
        margin: null,
      );
    }
    return _CoinMargin(
      available: true,
      revenue: revenue,
      cogs: cogs,
      margin: revenue - cogs,
    );
  }

  static bool _isCoinSaleOrReturn(
    ZarAccountingLedgerStore store,
    ZarAccountingEvent event,
  ) {
    if (_isCoinDelivery(store, event, sell: true)) return true;
    if (event.economicType == ZarSettlementEconomicType.saleReturn) {
      return _eventTouchesCoin(store, event.eventId);
    }
    return false;
  }

  static bool _journalLooksLikeCoinSale(ZarJournalEntry journal) {
    for (final line in journal.lines) {
      if (line.accountId == 'acct-4300' && line.creditToman > BigInt.zero) {
        return true;
      }
    }
    return false;
  }

  static bool _journalLooksLikeCoinSaleReturn({
    required ZarAccountingLedgerStore store,
    required ZarJournalEntry journal,
    required String inventoryAccountId,
    required String? salesReturnsAccountId,
  }) {
    var inventoryDebit = false;
    var salesReturnDebit = false;
    for (final line in journal.lines) {
      if (line.accountId == inventoryAccountId &&
          line.debitToman > BigInt.zero) {
        inventoryDebit = true;
      }
      if (salesReturnsAccountId != null &&
          line.accountId == salesReturnsAccountId &&
          line.debitToman > BigInt.zero) {
        salesReturnDebit = true;
      }
    }
    return inventoryDebit && salesReturnDebit;
  }

  static bool _coinSaleMovementsHaveJournals(
    ZarAccountingLedgerStore store,
    ZarAccountingEffectScope scope,
    DateTime? asOf,
  ) {
    final journalsByEvent = <String, ZarJournalEntry>{};
    for (final journal in store.journals.values) {
      if (journal.workspaceId != store.workspaceId) continue;
      if (journal.status != ZarJournalStatus.posted) continue;
      journalsByEvent.putIfAbsent(journal.eventId, () => journal);
    }
    for (final movement in store.movements.values) {
      if (!_isCoin(movement.assetIdentity)) continue;
      final event = store.events[movement.eventId];
      if (event == null) return false;
      if (event.workspaceId != store.workspaceId) continue;
      if (!store.includesEvent(event.eventId, scope)) continue;
      if (asOf != null && event.effectiveAt.toUtc().isAfter(asOf.toUtc())) {
        continue;
      }
      if (!_isCoinDelivery(store, event, sell: true)) continue;
      if (!journalsByEvent.containsKey(event.eventId)) return false;
    }
    return true;
  }

  static bool _isCoinDelivery(
    ZarAccountingLedgerStore store,
    ZarAccountingEvent event, {
    required bool sell,
  }) {
    if (event.economicType != ZarSettlementEconomicType.delivery) return false;
    var coin = false;
    var otherNative = false;
    for (final m in store.movements.values) {
      if (m.eventId != event.eventId) continue;
      if (_isCoin(m.assetIdentity)) {
        coin = true;
        final delta = ZarExactDecimal.parseSigned(m.quantityDelta);
        if (sell && delta.unscaled >= BigInt.zero) return false;
        if (!sell && delta.unscaled <= BigInt.zero) return false;
      } else if (m.assetIdentity.key != 'currency:TOMAN') {
        otherNative = true;
      }
    }
    return coin && !otherNative;
  }

  static bool _eventTouchesCoin(
    ZarAccountingLedgerStore store,
    String eventId,
  ) {
    for (final m in store.movements.values) {
      if (m.eventId == eventId && _isCoin(m.assetIdentity)) return true;
    }
    return false;
  }

  static bool _returnIsCoin(
    ZarAccountingLedgerStore store,
    ZarAccountingEvent event,
    ZarJournalEntry journal,
  ) {
    if (_eventTouchesCoin(store, event.eventId)) return true;
    final originalId = _returnOf(journal.memo ?? event.memo ?? '');
    if (originalId == null) return false;
    return _eventTouchesCoin(store, originalId);
  }

  static String? _returnOf(String memo) {
    final match = RegExp(r'returnOf=([^;]+)').firstMatch(memo);
    final id = match?.group(1)?.trim() ?? '';
    return id.isEmpty ? null : id;
  }

  static _CoinSaleEffect _journalCoinSaleEffect({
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
          line.accountId == 'acct-4300' &&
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
    if (!saleReturn &&
        !sawCogs &&
        (journal.memo ?? '').contains('cogs:validZero')) {
      sawCogs = true;
      cogs = BigInt.zero;
    }
    if (!sawRevenue || !sawCogs) {
      return _CoinSaleEffect.unavailable();
    }
    return _CoinSaleEffect(available: true, revenue: revenue, cogs: cogs);
  }

  static String _dashboardFa({
    required bool coinOnly,
    required bool mixed,
    required List<ZarCoinNativePoolRow> pools,
    required List<ZarCoinPersonObligationRow> obligations,
    required BigInt? recognizedAr,
    required BigInt? recognizedAp,
    required BigInt? executoryToman,
    required List<ZarCoinDirectionalQuoteRow> directional,
    required BigInt? managerial,
    required bool capitalVisible,
    required bool locationFiltered,
    required bool incomplete,
    required String tomanScopeLabel,
  }) {
    if (pools.isEmpty && recognizedAr == null && obligations.isEmpty) {
      return 'ناموجود';
    }
    final parts = <String>[
      coinOnly
          ? 'پروفایل فقط سکه'
          : (mixed ? 'پروفایل ترکیبی سکه' : 'پروفایل سکه'),
      for (final p in pools)
        locationFiltered
            ? '${p.catalogId} ${p.workspaceOwnedQuantity} · محل ${p.locationOwnedQuantity}'
                  '${capitalVisible ? ' · بهای فضای کاری ${p.workspaceCarryingToman ?? 'ناموجود'}' : ''}'
            : '${p.catalogId} ${p.ownedQuantity}'
                  '${capitalVisible ? ' · بهای تاریخی ${p.carryingToman ?? 'ناموجود'}' : ''}'
                  '${capitalVisible ? ' · ارزش بازار ${p.marketValueToman ?? 'ناموجود'}' : ''}'
                  ' · حباب ناموجود',
      for (final o in obligations)
        'تعهد ${o.assetIdentityKey} ${o.direction.name} ${o.economicKind.name} ${o.remainingQuantity}',
    ];
    if (capitalVisible) {
      parts.add('اجرایی $tomanScopeLabel ${executoryToman ?? 'ناموجود'}');
      parts.add('دریافتنی $tomanScopeLabel ${recognizedAr ?? 'ناموجود'}');
      parts.add('پرداختنی $tomanScopeLabel ${recognizedAp ?? 'ناموجود'}');
      parts.add('سود مدیریتی تحقق‌یافته سکه ${managerial ?? 'ناموجود'}');
      parts.add('ارزش‌گذاری رسمی سکه: ناموجود');
    }
    for (final q in directional) {
      parts.add(
        q.buyAvailable || q.sellAvailable
            ? 'نقل‌قول ${q.assetIdentityKey} خرید ${q.buyUnitPriceToman ?? 'ناموجود'} فروش ${q.sellUnitPriceToman ?? 'ناموجود'}'
            : 'نقل‌قول ${q.assetIdentityKey}: ناموجود',
      );
    }
    if (incomplete) parts.add('وضعیت: ناقص');
    return parts.join(' · ');
  }

  static String _inventoryFa({
    required List<ZarCoinNativePoolRow> pools,
    required bool capitalVisible,
    required bool locationFiltered,
    required bool incomplete,
  }) {
    if (pools.isEmpty) return 'ناموجود';
    final parts = [
      for (final p in pools)
        locationFiltered
            ? '${p.catalogId} محل ${p.locationOwnedQuantity} · فضای کاری ${p.workspaceOwnedQuantity}'
                  '${capitalVisible ? ' · بهای فضای کاری ${p.workspaceCarryingToman ?? 'ناموجود'}' : ''}'
            : '${p.catalogId} ${p.ownedQuantity}'
                  '${capitalVisible ? ' · بهای تاریخی ${p.carryingToman ?? 'ناموجود'}' : ''}',
    ];
    if (incomplete) parts.add('وضعیت: ناقص');
    return parts.join(' · ');
  }

  static String _reportsFa({
    required List<ZarCoinNativePoolRow> pools,
    required BigInt? recognizedAr,
    required BigInt? recognizedAp,
    required BigInt? executoryToman,
    required BigInt? managerial,
    required bool capitalVisible,
    required bool incomplete,
    required String tomanScopeLabel,
  }) {
    if (pools.isEmpty && recognizedAr == null) return 'ناموجود';
    final parts = <String>[
      for (final p in pools)
        '${p.catalogId} ${p.workspaceOwnedQuantity}'
            '${capitalVisible ? ' · بهای ${p.workspaceCarryingToman ?? 'ناموجود'}' : ''}',
    ];
    if (capitalVisible) {
      parts.add('اجرایی $tomanScopeLabel ${executoryToman ?? 'ناموجود'}');
      parts.add('دریافتنی $tomanScopeLabel ${recognizedAr ?? 'ناموجود'}');
      parts.add('پرداختنی $tomanScopeLabel ${recognizedAp ?? 'ناموجود'}');
      parts.add('سود مدیریتی سکه ${managerial ?? 'ناموجود'}');
    }
    if (incomplete) parts.add('وضعیت: ناقص');
    return parts.join(' · ');
  }

  static String _personFa({
    required List<ZarCoinPersonObligationRow> obligations,
    required BigInt? recognizedAr,
    required BigInt? recognizedAp,
    required BigInt? executoryToman,
    required bool capitalVisible,
    required String tomanScopeLabel,
  }) {
    if (obligations.isEmpty && recognizedAr == null) return 'ناموجود';
    final parts = <String>[
      for (final o in obligations)
        '${o.assetIdentityKey} ${o.direction.name} ${o.economicKind.name} ${o.remainingQuantity}',
    ];
    if (capitalVisible) {
      parts.add('اجرایی $tomanScopeLabel ${executoryToman ?? 'ناموجود'}');
      parts.add('دریافتنی $tomanScopeLabel ${recognizedAr ?? 'ناموجود'}');
      parts.add('پرداختنی $tomanScopeLabel ${recognizedAp ?? 'ناموجود'}');
    }
    return parts.join(' · ');
  }
}

class ZarCoinFivePathSnapshot {
  const ZarCoinFivePathSnapshot({
    required this.available,
    this.reasonFa,
    required this.coinOnlyWorkspace,
    required this.mixedIndustryWorkspace,
    required this.nativePools,
    required this.nativeObligations,
    required this.tomanObligations,
    required this.directionalQuotes,
    required this.recognizedArToman,
    required this.recognizedApToman,
    required this.executoryToman,
    required this.coinRevenueToman,
    required this.coinAllocatedCogsToman,
    required this.managerialMarginToman,
    required this.managerialFiguresAvailable,
    required this.capitalVisible,
    required this.inventoryCoinGlToman,
    required this.coinCarryingToman,
    required this.glMatched,
    required this.incomplete,
    required this.scope,
    required this.dashboardFa,
    required this.inventoryFa,
    required this.reportsFa,
    required this.personFa,
  });

  factory ZarCoinFivePathSnapshot.unavailable(String reasonFa) =>
      ZarCoinFivePathSnapshot(
        available: false,
        reasonFa: reasonFa,
        coinOnlyWorkspace: false,
        mixedIndustryWorkspace: false,
        nativePools: const [],
        nativeObligations: const [],
        tomanObligations: const [],
        directionalQuotes: const [],
        recognizedArToman: null,
        recognizedApToman: null,
        executoryToman: null,
        coinRevenueToman: null,
        coinAllocatedCogsToman: null,
        managerialMarginToman: null,
        managerialFiguresAvailable: false,
        capitalVisible: false,
        inventoryCoinGlToman: null,
        coinCarryingToman: null,
        glMatched: false,
        incomplete: true,
        scope: ZarAccountingEffectScope.operational,
        dashboardFa: 'ناموجود',
        inventoryFa: 'ناموجود',
        reportsFa: 'ناموجود',
        personFa: 'ناموجود',
      );

  final bool available;
  final String? reasonFa;
  final bool coinOnlyWorkspace;
  final bool mixedIndustryWorkspace;
  final List<ZarCoinNativePoolRow> nativePools;
  final List<ZarCoinPersonObligationRow> nativeObligations;
  final List<ZarCoinPersonObligationRow> tomanObligations;
  final List<ZarCoinDirectionalQuoteRow> directionalQuotes;
  final BigInt? recognizedArToman;
  final BigInt? recognizedApToman;
  final BigInt? executoryToman;
  final BigInt? coinRevenueToman;
  final BigInt? coinAllocatedCogsToman;
  final BigInt? managerialMarginToman;
  final bool managerialFiguresAvailable;
  final bool capitalVisible;
  final BigInt? inventoryCoinGlToman;
  final BigInt? coinCarryingToman;
  final bool glMatched;
  final bool incomplete;
  final ZarAccountingEffectScope scope;
  final String dashboardFa;
  final String inventoryFa;
  final String reportsFa;
  final String personFa;

  ZarCoinNativePoolRow? pool(String key) {
    for (final p in nativePools) {
      if (p.assetIdentityKey == key) return p;
    }
    return null;
  }
}

class ZarCoinNativePoolRow {
  const ZarCoinNativePoolRow({
    required this.assetIdentityKey,
    required this.catalogId,
    required this.ownedQuantity,
    required this.workspaceOwnedQuantity,
    required this.locationOwnedQuantity,
    required this.carryingToman,
    required this.carryingAvailable,
    required this.workspaceCarryingToman,
    required this.marketValueToman,
    required this.bubbleAvailable,
    required this.bubbleToman,
  });

  final String assetIdentityKey;
  final String catalogId;
  final String ownedQuantity;
  final String workspaceOwnedQuantity;
  final String locationOwnedQuantity;
  final BigInt? carryingToman;
  final bool carryingAvailable;
  final BigInt? workspaceCarryingToman;
  final BigInt? marketValueToman;
  final bool bubbleAvailable;
  final BigInt? bubbleToman;
}

class ZarCoinPersonObligationRow {
  const ZarCoinPersonObligationRow({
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

class ZarCoinDirectionalQuoteRow {
  const ZarCoinDirectionalQuoteRow({
    required this.assetIdentityKey,
    required this.buyAvailable,
    required this.sellAvailable,
    required this.buyUnitPriceToman,
    required this.sellUnitPriceToman,
  });

  final String assetIdentityKey;
  final bool buyAvailable;
  final bool sellAvailable;
  final BigInt? buyUnitPriceToman;
  final BigInt? sellUnitPriceToman;
}

class _CoinSaleEffect {
  const _CoinSaleEffect({
    required this.available,
    required this.revenue,
    required this.cogs,
  });

  factory _CoinSaleEffect.unavailable() => _CoinSaleEffect(
    available: false,
    revenue: BigInt.zero,
    cogs: BigInt.zero,
  );

  final bool available;
  final BigInt revenue;
  final BigInt cogs;
}

class _CoinMargin {
  const _CoinMargin({
    required this.available,
    required this.revenue,
    required this.cogs,
    required this.margin,
  });

  const _CoinMargin.hidden()
    : available = true,
      revenue = null,
      cogs = null,
      margin = null;

  const _CoinMargin.unavailable()
    : available = false,
      revenue = null,
      cogs = null,
      margin = null;

  final bool available;
  final BigInt? revenue;
  final BigInt? cogs;
  final BigInt? margin;
}
