import '../../application/zar_cash_projector.dart';
import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/zar_cash_entry.dart';
import '../../domain/zar_domain_models.dart';
import '../../domain/zar_payment_allocation.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_financial_authority.dart';
import 'zar_financial_permission_gate.dart';
import 'zar_financial_presentation_adapters.dart';
import 'zar_financial_read_models.dart';

/// Application read ports for financial projections (E1-A / E1-B).
///
/// Applies financial **authority** here (not in presentation). Delegates
/// calculations to domain projectors / ledger — does not invent a second
/// accounting engine. Canonical results pass through
/// [ZarFinancialPresentationAdapters] so presentation never owns arithmetic.
class ZarFinancialQueries {
  const ZarFinancialQueries();

  String? _denyReason({
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    ZarPersistentAccountingRepository? accountingRepo,
    bool requireSensitiveView = false,
  }) {
    final gate = ZarFinancialPermissionGate.requireAccess(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      repositoryWorkspaceId: accountingRepo?.workspaceId,
      requireSensitiveView: requireSensitiveView,
    );
    if (!gate.allowed) return gate.denialFa;
    return null;
  }

  /// Owned quantity across all known cashboxes for [asset], scope-filtered.
  String _ownedWorkspaceQuantity({
    required ZarAccountingLedgerStore store,
    required ZarAssetIdentity asset,
    required ZarAccountingEffectScope scope,
    String? cashboxId,
  }) {
    if (cashboxId != null) {
      return store.cashboxQuantity(
        cashboxId: cashboxId,
        identity: asset,
        ownershipFilter: ZarOwnershipKind.owned,
        scope: scope,
      );
    }
    var sum = ZarExactDecimal.parse('0');
    final boxes = <String>{
      for (final m in store.movements.values)
        if (m.cashboxId.isNotEmpty) m.cashboxId,
    };
    for (final role in store.accounts.values) {
      final sr = role.systemRole;
      if (sr != null && sr.startsWith(ZarAccountSystemRole.cashboxPrefix)) {
        boxes.add(sr.substring(ZarAccountSystemRole.cashboxPrefix.length));
      }
    }
    for (final box in boxes) {
      final q = store.cashboxQuantity(
        cashboxId: box,
        identity: asset,
        ownershipFilter: ZarOwnershipKind.owned,
        scope: scope,
      );
      sum = sum.add(ZarExactDecimal.parseSigned(q));
    }
    return sum.toString();
  }

  /// True when any owned movement for [asset] is not acknowledged.
  ///
  /// Used to refuse labeling the mutable WAC layer as confirmed-complete.
  bool _assetHasUnconfirmedOwnedEffects({
    required ZarAccountingLedgerStore store,
    required String assetIdentityKey,
  }) {
    for (final m in store.movements.values) {
      if (m.workspaceId != store.workspaceId) continue;
      if (m.assetIdentity.key != assetIdentityKey) continue;
      if (m.ownership != ZarOwnershipKind.owned) continue;
      if (!store.isConfirmedEvent(m.eventId)) return true;
    }
    for (final layer in store.costLayers.values) {
      if (layer.assetIdentityKey != assetIdentityKey) continue;
      if (!store.isConfirmedEvent(layer.acquisitionEventId)) return true;
    }
    return false;
  }

  /// Cashbox balances under explicit authority rules.
  ZarCashboxRead projectCashbox({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String? cashboxId,
    required Iterable<ZarCashEntry> legacyEntries,
    required Iterable<ZarSettlement> legacySettlements,
    required Iterable<ZarPaymentAllocation> legacyAllocations,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    ZarOwnershipKind? ownershipFilter,
  }) {
    final denyFa = _denyReason(permissions: permissions, workspaceId: workspaceId, actorId: actorId, accountingRepo: accountingRepo); if (denyFa != null) { return ZarFinancialReadResult.unavailable(reasonFa: denyFa, scope: scope); }
    final ready = accountingRepo != null && accountingRepo.isReady;
    final authority = ZarFinancialAuthority.resolve(
      foundationEnabled: foundationEnabled,
      canonicalReady: ready,
    );
    switch (authority) {
      case ZarFinancialAuthorityKind.legacy:
        return ZarFinancialReadResult.legacy(
          const ZarCashProjector().project(
            entries: legacyEntries,
            settlements: legacySettlements,
            allocations: legacyAllocations,
            cashboxId: cashboxId,
          ),
          scope: scope,
        );
      case ZarFinancialAuthorityKind.unavailable:
        return ZarFinancialReadResult.unavailable(scope: scope);
      case ZarFinancialAuthorityKind.canonical:
        final domain = ZarCanonicalCashProjector().project(
          store: accountingRepo!.memoryStore,
          cashboxId: cashboxId,
          ownershipFilter: ownershipFilter,
          scope: scope,
        );
        return ZarFinancialReadResult.canonical(
          ZarFinancialPresentationAdapters.cashProjection(domain),
          scope: scope,
        );
    }
  }

  /// Person balance under explicit authority rules.
  ///
  /// Unavailable/denied returns [ZarFinancialReadResult.unavailable] with null
  /// value — never an empty balance that can be mistaken for settled/zero.
  ZarPersonBalanceRead projectPersonBalance({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required String personId,
    required ZarCustomerOperationalBalance Function(String personId)
        legacyBalanceFor,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    final denyFa = _denyReason(permissions: permissions, workspaceId: workspaceId, actorId: actorId, accountingRepo: accountingRepo); if (denyFa != null) { return ZarFinancialReadResult.unavailable(reasonFa: denyFa, scope: scope); }
    final ready = accountingRepo != null && accountingRepo.isReady;
    final authority = ZarFinancialAuthority.resolve(
      foundationEnabled: foundationEnabled,
      canonicalReady: ready,
    );
    switch (authority) {
      case ZarFinancialAuthorityKind.legacy:
        return ZarFinancialReadResult.legacy(
          legacyBalanceFor(personId),
          scope: scope,
        );
      case ZarFinancialAuthorityKind.unavailable:
        return ZarFinancialReadResult.unavailable(scope: scope);
      case ZarFinancialAuthorityKind.canonical:
        final domain = ZarCanonicalCustomerBalance().project(
          store: accountingRepo!.memoryStore,
          personId: personId,
          scope: scope,
        );
        return ZarFinancialReadResult.canonical(
          ZarFinancialPresentationAdapters.personBalance(domain),
          scope: scope,
        );
    }
  }

  /// Financial summary for Home / reports — AR/AP via system roles, not codes.
  ZarFinancialReadResult<ZarFinancialSummary> getFinancialSummary({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String? cashboxId,
    required Iterable<ZarCashEntry> legacyEntries,
    required Iterable<ZarSettlement> legacySettlements,
    required Iterable<ZarPaymentAllocation> legacyAllocations,
    List<ZarMarketRateQuote> marketQuotes = const [],
    required String actorId,
    DateTime? valuationAsOf,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    final denyFa = _denyReason(permissions: permissions, workspaceId: workspaceId, actorId: actorId, accountingRepo: accountingRepo); if (denyFa != null) { return ZarFinancialReadResult.unavailable(reasonFa: denyFa, scope: scope); }
    final ready = accountingRepo != null && accountingRepo.isReady;
    final authority = ZarFinancialAuthority.resolve(
      foundationEnabled: foundationEnabled,
      canonicalReady: ready,
    );
    switch (authority) {
      case ZarFinancialAuthorityKind.unavailable:
        return ZarFinancialReadResult.unavailable(scope: scope);
      case ZarFinancialAuthorityKind.legacy:
        final cash = const ZarCashProjector().project(
          entries: legacyEntries,
          settlements: legacySettlements,
          allocations: legacyAllocations,
          cashboxId: cashboxId,
        );
        BigInt? cashToman;
        for (final b in cash.balances) {
          if (b.key == 'currency:TOMAN') {
            cashToman = BigInt.tryParse(b.quantity.replaceAll(',', '')) ??
                BigInt.tryParse(b.quantity);
            break;
          }
        }
        return ZarFinancialReadResult.legacy(
          ZarFinancialSummary(
            cashToman: cashToman,
            receivablesToman: null,
            payablesToman: null,
            noteFa: 'خلاصه کامل فقط در Accounting Core در دسترس است.',
            completeness: ZarReportCompleteness.incomplete,
          ),
          scope: scope,
        );
      case ZarFinancialAuthorityKind.canonical:
        final store = accountingRepo!.memoryStore;
        final cashProj = ZarCanonicalCashProjector().project(
          store: store,
          cashboxId: cashboxId,
          scope: scope,
        );
        BigInt? cashToman;
        for (final b in cashProj.balances) {
          if (b.key == 'currency:TOMAN') {
            cashToman = BigInt.tryParse(b.quantity.replaceAll(',', '')) ??
                BigInt.tryParse(b.quantity);
            break;
          }
        }
        final ar = store.findRole(ZarAccountSystemRole.arControl);
        final ap = store.findRole(ZarAccountSystemRole.apControl);
        // Missing system roles are unavailable — not silent zero.
        final BigInt? receivables = ar == null
            ? null
            : store.accountBalanceToman(ar.accountId, scope: scope);
        final BigInt? payables = ap == null
            ? null
            : store.accountBalanceToman(ap.accountId, scope: scope);
        var completeness = (ar == null || ap == null)
            ? ZarReportCompleteness.incomplete
            : ZarReportCompleteness.complete;
        String? noteFa;
        if (ar == null || ap == null) {
          noteFa = 'نقش سیستم طلب/بدهی در دفتر موجود نیست.';
        }

        BigInt? bookEquity;
        BigInt? periodProfit;
        BigInt? marketNetWorth;
        var marketAvailable = false;
        String? goldEqBook;
        String? goldEqMarket;

        if (permissions.canViewSensitiveFinancial) {
          final reports = ZarAccountingReports(store, scope: scope);
          final book = reports.bookEquity();
          bookEquity = book.bookEquityToman;
          final pl = reports.profitAndLoss();
          // Incomplete profit is not definitive for consumers.
          if (pl.completeness == ZarReportCompleteness.complete) {
            periodProfit = pl.netProfit;
          } else {
            periodProfit = null;
            completeness = ZarReportCompleteness.incomplete;
            noteFa = pl.note ?? 'سود دوره ناقص است و قطعی اعلام نمی‌شود.';
          }
          if (pl.completeness != ZarReportCompleteness.complete) {
            completeness = ZarReportCompleteness.incomplete;
          }
          final asOf = valuationAsOf ?? DateTime.now().toUtc();
          final market = reports.marketNetWorth(
            asOf: valuationAsOf,
            quotes: marketQuotes,
          );
          marketAvailable = market.status == ZarMarketValuationStatus.complete;
          marketNetWorth = marketAvailable ? market.marketNetWorthToman : null;
          final goldSel = ZarMarketQuoteSelection.selectGold750PerGram(
            quotes: marketQuotes,
            asOf: asOf,
            workspaceId: workspaceId,
          );
          final gold750 = goldSel.unitPriceToman;
          if (!goldSel.isSelected) {
            completeness = ZarReportCompleteness.incomplete;
            noteFa ??= goldSel.noteFa;
          }
          final registered = reports.ownerCapitalStatement();
          final gold = reports.goldEquivalentCapital(
            book: book,
            market: market,
            registered: registered,
            quotes: ZarCapitalConversionQuotes(gold750TomanPerGram: gold750),
          );
          goldEqBook = gold750 == null ? null : gold.bookEquityGrams;
          goldEqMarket = gold750 != null && gold.marketAvailable
              ? gold.marketNetWorthGrams
              : null;
        }

        return ZarFinancialReadResult.canonical(
          ZarFinancialSummary(
            cashToman: cashToman,
            receivablesToman: receivables,
            payablesToman: payables,
            bookEquityToman: bookEquity,
            periodProfitToman: periodProfit,
            marketNetWorthToman: marketNetWorth,
            marketAvailable: marketAvailable,
            goldEquivalentBookFa: goldEqBook,
            goldEquivalentMarketFa: goldEqMarket,
            completeness: completeness,
            noteFa: noteFa,
          ),
          scope: scope,
        );
    }
  }

  /// Confirmed vs operational AR control balances (fixture B).
  ZarFinancialReadResult<ZarReceivableScopeBalances> projectReceivableScopes({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required String personId,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
  }) {
    final denyFa = _denyReason(permissions: permissions, workspaceId: workspaceId, actorId: actorId, accountingRepo: accountingRepo); if (denyFa != null) { return ZarFinancialReadResult.unavailable(reasonFa: denyFa); }
    final ready = accountingRepo != null && accountingRepo.isReady;
    final authority = ZarFinancialAuthority.resolve(
      foundationEnabled: foundationEnabled,
      canonicalReady: ready,
    );
    if (authority == ZarFinancialAuthorityKind.unavailable) {
      return ZarFinancialReadResult.unavailable();
    }
    if (authority == ZarFinancialAuthorityKind.legacy) {
      return ZarFinancialReadResult.unavailable(
        reasonFa: 'دامنه confirmed/operational فقط در Accounting Core است.',
      );
    }
    final store = accountingRepo!.memoryStore;
    final ar = store.findRole(ZarAccountSystemRole.arControl);
    if (ar == null) {
      return ZarFinancialReadResult.unavailable(
        reasonFa: 'نقش سیستم طلب (ar_control) موجود نیست.',
      );
    }
    BigInt personScoped(ZarAccountingEffectScope effectScope) {
      var debit = BigInt.zero;
      var credit = BigInt.zero;
      for (final j in store.journals.values) {
        if (j.workspaceId != store.workspaceId) continue;
        if (j.status != ZarJournalStatus.posted) continue;
        if (!store.includesEvent(j.eventId, effectScope)) continue;
        for (final line in j.lines) {
          if (line.accountId != ar.accountId) continue;
          if (line.personId != personId) continue;
          debit += line.debitToman;
          credit += line.creditToman;
        }
      }
      return debit - credit;
    }

    return ZarFinancialReadResult.canonical(
      ZarReceivableScopeBalances(
        personId: personId,
        confirmedToman: personScoped(ZarAccountingEffectScope.confirmed),
        operationalToman: personScoped(ZarAccountingEffectScope.operational),
      ),
    );
  }

  /// Purchase position after partial delivery + partial payment (fixture A).
  ZarFinancialReadResult<ZarPurchasePosition> projectPurchasePosition({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required String personId,
    required String tradeId,
    required ZarAssetIdentity asset,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    final denyFa = _denyReason(permissions: permissions, workspaceId: workspaceId, actorId: actorId, accountingRepo: accountingRepo); if (denyFa != null) { return ZarFinancialReadResult.unavailable(reasonFa: denyFa, scope: scope); }
    final ready = accountingRepo != null && accountingRepo.isReady;
    final authority = ZarFinancialAuthority.resolve(
      foundationEnabled: foundationEnabled,
      canonicalReady: ready,
    );
    if (authority != ZarFinancialAuthorityKind.canonical) {
      return ZarFinancialReadResult.unavailable(
        reasonFa: authority == ZarFinancialAuthorityKind.legacy
            ? 'موقعیت خرید جزئی فقط از Accounting Core خوانده می‌شود.'
            : null,
        scope: scope,
      );
    }
    final store = accountingRepo!.memoryStore;
    final box = cashboxId ?? 'main';
    final invQty = store.cashboxQuantity(
      cashboxId: box,
      identity: asset,
      ownershipFilter: ZarOwnershipKind.owned,
      scope: scope,
    );
    // Authoritative carrying via cost-honesty (workspace-wide; cashbox id
    // scopes inventory qty only — not a cashbox-partitioned cost claim).
    final honesty = projectCostBasisHonesty(
      foundationEnabled: foundationEnabled,
      accountingRepo: accountingRepo,
      asset: asset,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      cashboxId: null,
      scope: scope,
    );
    final BigInt? carrying = honesty.value?.carryingCostToman;

    var recognizedAp = BigInt.zero;
    var executory = BigInt.zero;
    var supplierAdvance = BigInt.zero;
    var completeness = ZarReportCompleteness.complete;
    String? noteFa = honesty.value?.noteFa ??
        'هزینه حمل لایهٔ جاری WAC (workspace-wide) است، نه بهای تاریخی تأییدشدهٔ صندوق.';
    if (honesty.value?.completeness == ZarReportCompleteness.incomplete ||
        carrying == null) {
      completeness = ZarReportCompleteness.incomplete;
    }
    for (final o in store.obligations.values) {
      if (o.personId != personId) continue;
      if (o.linkedTradeId != tradeId && o.obligationId != tradeId) continue;
      final scoped = ZarObligationScope.remaining(
        store: store,
        obligation: o,
        scope: scope,
      );
      if (scoped.isUnsafe) {
        completeness = ZarReportCompleteness.incomplete;
        noteFa = scoped.noteFa;
      }
      if (!scoped.isOpenForScope) continue;
      final rem = scoped.remainingUnscaled;
      switch (o.economicKind) {
        case ZarObligationEconomicKind.recognizedPayable:
          if (o.assetIdentity.key == 'currency:TOMAN') {
            recognizedAp += rem;
          }
        case ZarObligationEconomicKind.executoryTrade:
          if (o.assetIdentity.key == 'currency:TOMAN' &&
              o.direction == ZarObligationDirection.deliver) {
            executory += rem;
          }
        case ZarObligationEconomicKind.supplierPrepayment:
          if (o.assetIdentity.key == 'currency:TOMAN') {
            supplierAdvance += rem;
          }
        default:
          break;
      }
    }
    // ACC-07: remaining contractual payment nets open supplier advances;
    // advances are not recognized payables and must not be double-counted.
    final remainingPayment = recognizedAp + executory - supplierAdvance;
    final totalRemaining =
        remainingPayment < BigInt.zero ? BigInt.zero : remainingPayment;

    // Definitive period profit only from confirmed-scope P&L. Operational
    // ledger completeness is always incomplete by design when provisional
    // packs exist — never substitute BigInt.zero for that case.
    final plConfirmed = ZarAccountingReports(
      store,
      scope: ZarAccountingEffectScope.confirmed,
    ).profitAndLoss();
    final BigInt? profit =
        plConfirmed.completeness == ZarReportCompleteness.complete
            ? plConfirmed.netProfit
            : null;
    if (plConfirmed.completeness != ZarReportCompleteness.complete) {
      completeness = ZarReportCompleteness.incomplete;
      noteFa ??=
          plConfirmed.note ?? 'سود دوره ناقص است و صفر اعلام نمی‌شود.';
    }
    if (scope == ZarAccountingEffectScope.operational &&
        store.hasProvisionalEvents) {
      completeness = ZarReportCompleteness.incomplete;
    }

    return ZarFinancialReadResult.canonical(
      ZarPurchasePosition(
        inventoryQuantity: invQty,
        carryingCostToman: carrying,
        recognizedPayableToman: recognizedAp,
        unexecutedContractualToman: executory,
        totalRemainingPaymentToman: totalRemaining,
        periodProfitToman: profit,
        assetIdentityKey: asset.key,
        carryingCostIsCurrentLayer: true,
        carryingCostIsWorkspaceWide: true,
        completeness: completeness,
        noteFa: noteFa,
      ),
      scope: scope,
    );
  }

  /// Scope-aware workspace-wide WAC honesty (not cashbox-historical cost).
  ///
  /// Requires sensitive-financial view. Does **not** label the mutable current
  /// layer as confirmed-complete when provisional/rejected/conflict/missing
  /// owned effects exist for the asset.
  ZarFinancialReadResult<ZarCostBasisHonesty> projectCostBasisHonesty({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required ZarAssetIdentity asset,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    final denyFa = _denyReason(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      accountingRepo: accountingRepo,
      requireSensitiveView: true,
    );
    if (denyFa != null) {
      return ZarFinancialReadResult.unavailable(reasonFa: denyFa, scope: scope);
    }
    final ready = accountingRepo != null && accountingRepo.isReady;
    final authority = ZarFinancialAuthority.resolve(
      foundationEnabled: foundationEnabled,
      canonicalReady: ready,
    );
    if (authority != ZarFinancialAuthorityKind.canonical) {
      return ZarFinancialReadResult.unavailable(
        reasonFa: 'بهای تمام‌شده فقط از Accounting Core خوانده می‌شود.',
        scope: scope,
      );
    }
    final store = accountingRepo!.memoryStore;
    final layer = store.costLayerForAsset(asset.key);
    final scopedQty = _ownedWorkspaceQuantity(
      store: store,
      asset: asset,
      scope: scope,
      cashboxId: cashboxId,
    );
    final mixedUnconfirmed = _assetHasUnconfirmedOwnedEffects(
      store: store,
      assetIdentityKey: asset.key,
    );

    // Cashbox-partitioned historical carrying is not reconstructed.
    if (cashboxId != null) {
      return ZarFinancialReadResult.canonical(
        ZarCostBasisHonesty(
          assetIdentityKey: asset.key,
          remainingQuantity: scopedQty,
          carryingCostToman: null,
          isWorkspaceWideCurrentLayer: true,
          cashboxSpecificHistoricalAvailable: false,
          labelsCurrentLayerAsConfirmedComplete: false,
          completeness: ZarReportCompleteness.incomplete,
          noteFa:
              'هزینه حمل لایهٔ جاری workspace-wide است؛ بهای تاریخی/صندوقی بازسازی نشده و قطعی اعلام نمی‌شود.',
        ),
        scope: scope,
      );
    }

    if (layer == null) {
      final ownedPositive =
          ZarExactDecimal.parse(scopedQty).unscaled > BigInt.zero;
      return ZarFinancialReadResult.canonical(
        ZarCostBasisHonesty(
          assetIdentityKey: asset.key,
          remainingQuantity: ownedPositive ? scopedQty : null,
          carryingCostToman: null,
          isWorkspaceWideCurrentLayer: true,
          cashboxSpecificHistoricalAvailable: false,
          labelsCurrentLayerAsConfirmedComplete: false,
          completeness: ZarReportCompleteness.incomplete,
          noteFa: ownedPositive
              ? 'موجودی مالکیتی هست ولی شواهد بهای تمام‌شده موجود نیست.'
              : 'لایه بهای تمام‌شده برای این دارایی موجود نیست.',
        ),
        scope: scope,
      );
    }

    switch (scope) {
      case ZarAccountingEffectScope.operational:
        // Current mutable layer is operational carrying when operational
        // effects support it. Never label as confirmed-complete.
        final completeness = mixedUnconfirmed || store.hasProvisionalEvents
            ? ZarReportCompleteness.incomplete
            : ZarReportCompleteness.complete;
        return ZarFinancialReadResult.canonical(
          ZarCostBasisHonesty(
            assetIdentityKey: asset.key,
            remainingQuantity: scopedQty,
            carryingCostToman: layer.carryingCostToman,
            isWorkspaceWideCurrentLayer: true,
            cashboxSpecificHistoricalAvailable: false,
            labelsCurrentLayerAsConfirmedComplete: false,
            completeness: completeness,
            noteFa: completeness == ZarReportCompleteness.incomplete
                ? 'هزینه حمل عملیاتی لایهٔ جاری WAC؛ شامل اثر موقت/تأییدنشده است و قطعی نیست.'
                : 'لایهٔ جاری WAC عملیاتی (workspace-wide)؛ جایگزین بهای تاریخی تأییدشده نیست.',
          ),
          scope: scope,
        );
      case ZarAccountingEffectScope.confirmed:
        // Only return confirmed carrying when every owned/cost effect for this
        // asset is acknowledged. Otherwise unavailable — do not invent WAC.
        if (mixedUnconfirmed ||
            store.hasUnconfirmedOrDegradedEvents ||
            store.hasMissingSyncStatusEvents) {
          return ZarFinancialReadResult.canonical(
            ZarCostBasisHonesty(
              assetIdentityKey: asset.key,
              remainingQuantity: scopedQty,
              carryingCostToman: null,
              isWorkspaceWideCurrentLayer: true,
              cashboxSpecificHistoricalAvailable: false,
              labelsCurrentLayerAsConfirmedComplete: false,
              completeness: ZarReportCompleteness.incomplete,
              noteFa:
                  'بهای تأییدشده قابل بازسازی مطمئن از لایهٔ جاری مخلوط نیست؛ اعلام قطعی نمی‌شود.',
            ),
            scope: scope,
          );
        }
        return ZarFinancialReadResult.canonical(
          ZarCostBasisHonesty(
            assetIdentityKey: asset.key,
            remainingQuantity: scopedQty,
            carryingCostToman: layer.carryingCostToman,
            isWorkspaceWideCurrentLayer: true,
            cashboxSpecificHistoricalAvailable: false,
            labelsCurrentLayerAsConfirmedComplete: true,
            completeness: ZarReportCompleteness.complete,
            noteFa:
                'بهای حمل تأییدشده از لایهٔ جاری با رویدادهای acknowledged سازگار است (workspace-wide).',
          ),
          scope: scope,
        );
    }
  }

  /// Canonical FX (currency) inventory from owned movements — not operational.
  ZarFinancialReadResult<String> projectCanonicalFxInventorySummary({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    int take = 2,
  }) {
    return _canonicalOwnedAssetSummary(
      foundationEnabled: foundationEnabled,
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      cashboxId: cashboxId,
      scope: scope,
      take: take,
      type: ZarAssetType.currency,
      format: (r) {
        final code = r.assetIdentity.key.startsWith('currency:')
            ? r.assetIdentity.key.substring('currency:'.length)
            : r.assetIdentity.key;
        if (code == 'TOMAN') return null;
        return '$code ${r.ownedQuantity}';
      },
    );
  }

  /// Canonical silver inventory from owned movements.
  ZarFinancialReadResult<String> projectCanonicalSilverInventorySummary({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    int take = 2,
  }) {
    return _canonicalOwnedAssetSummary(
      foundationEnabled: foundationEnabled,
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      cashboxId: cashboxId,
      scope: scope,
      take: take,
      type: ZarAssetType.silver,
      format: (r) {
        final fineness = r.assetIdentity.key.startsWith('silver:')
            ? r.assetIdentity.key.substring('silver:'.length)
            : r.assetIdentity.key;
        return '${r.ownedQuantity}g $fineness'.trim();
      },
    );
  }

  ZarFinancialReadResult<String> _canonicalOwnedAssetSummary({
    required bool foundationEnabled,
    required ZarPersistentAccountingRepository? accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    required String? cashboxId,
    required ZarAccountingEffectScope scope,
    required int take,
    required ZarAssetType type,
    required String? Function(ZarCanonicalCashBreakdownRow r) format,
  }) {
    final denyFa = _denyReason(permissions: permissions, workspaceId: workspaceId, actorId: actorId, accountingRepo: accountingRepo); if (denyFa != null) { return ZarFinancialReadResult.unavailable(reasonFa: denyFa, scope: scope); }
    final ready = accountingRepo != null && accountingRepo.isReady;
    final authority = ZarFinancialAuthority.resolve(
      foundationEnabled: foundationEnabled,
      canonicalReady: ready,
    );
    switch (authority) {
      case ZarFinancialAuthorityKind.unavailable:
        return ZarFinancialReadResult.unavailable(scope: scope);
      case ZarFinancialAuthorityKind.legacy:
        return ZarFinancialReadResult.unavailable(
          reasonFa: 'خلاصه موجودی مالی فقط از Accounting Core.',
          scope: scope,
        );
      case ZarFinancialAuthorityKind.canonical:
        final breakdown = ZarCanonicalCashProjector().projectBreakdown(
          store: accountingRepo!.memoryStore,
          cashboxId: cashboxId,
          scope: scope,
        );
        final rows = breakdown.rows
            .where((r) => r.assetIdentity.assetType == type)
            .where(
              (r) => ZarExactDecimal.parseSigned(r.ownedQuantity).unscaled !=
                  BigInt.zero,
            )
            .map(format)
            .whereType<String>()
            .take(take)
            .toList();
        return ZarFinancialReadResult.canonical(
          rows.isEmpty ? '—' : rows.join(' · '),
          scope: scope,
        );
    }
  }

  /// Canonical gold inventory summary by exact asset identity (not operational).
  ZarFinancialReadResult<String> projectCanonicalGoldInventorySummary({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    int take = 2,
  }) {
    return _canonicalOwnedAssetSummary(
      foundationEnabled: foundationEnabled,
      accountingRepo: accountingRepo,
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      cashboxId: cashboxId,
      scope: scope,
      take: take,
      type: ZarAssetType.gold,
      format: (r) {
        final fineness = r.assetIdentity.key.startsWith('gold:')
            ? r.assetIdentity.key.substring('gold:'.length)
            : r.assetIdentity.key;
        return '${r.ownedQuantity}g $fineness'.trim();
      },
    );
  }
}
