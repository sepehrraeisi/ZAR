import '../../application/zar_cash_projector.dart';
import '../../application/zar_financial_report_export.dart';
import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/industry/zar_business_profile.dart';
import '../../domain/zar_cash_entry.dart';
import '../../domain/zar_domain_models.dart';
import '../../domain/zar_payment_allocation.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_authoritative_report.dart';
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
    ZarAccountingUiMode? uiMode,
    ZarBusinessProfile? profile,
  }) {
    final gate = ZarFinancialPermissionGate.requireAccess(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      repositoryWorkspaceId: accountingRepo?.workspaceId,
      requireSensitiveView: requireSensitiveView,
      uiMode: uiMode,
      profile: profile,
    );
    if (!gate.allowed) return gate.denialFa;
    return null;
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
    final mayDiscloseSensitive = permissions.canViewSensitiveFinancial;
    // Authoritative carrying via cost-honesty (workspace-wide). Sensitive
    // permission is required before any carrying or profit figure is returned.
    final ZarCostBasisHonesty? honesty = mayDiscloseSensitive
        ? projectCostBasisHonesty(
            foundationEnabled: foundationEnabled,
            accountingRepo: accountingRepo,
            asset: asset,
            permissions: permissions,
            workspaceId: workspaceId,
            actorId: actorId,
            cashboxId: null,
            scope: scope,
          ).value
        : null;
    final BigInt? carrying = honesty?.carryingCostToman;

    var recognizedAp = BigInt.zero;
    var executory = BigInt.zero;
    var supplierAdvance = BigInt.zero;
    var completeness = ZarReportCompleteness.complete;
    String? noteFa = honesty?.noteFa ??
        'هزینه حمل لایهٔ جاری WAC (workspace-wide) است، نه بهای تاریخی تأییدشدهٔ صندوق.';
    if (!mayDiscloseSensitive) {
      completeness = ZarReportCompleteness.incomplete;
      noteFa = 'افشای بهای تمام‌شده و سود دوره برای این مجوز مجاز نیست.';
    } else if (honesty?.completeness == ZarReportCompleteness.incomplete ||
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

    // Definitive period profit only from confirmed-scope P&L, and only for
    // callers allowed to view sensitive financial figures.
    BigInt? profit;
    if (mayDiscloseSensitive) {
      final plConfirmed = ZarAccountingReports(
        store,
        scope: ZarAccountingEffectScope.confirmed,
      ).profitAndLoss();
      profit = plConfirmed.completeness == ZarReportCompleteness.complete
          ? plConfirmed.netProfit
          : null;
      if (plConfirmed.completeness != ZarReportCompleteness.complete) {
        completeness = ZarReportCompleteness.incomplete;
        noteFa ??=
            plConfirmed.note ?? 'سود دوره ناقص است و صفر اعلام نمی‌شود.';
      }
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
    final reconciled = ZarCostLayerReconciliation.reconcile(
      store: store,
      asset: asset,
      scope: scope,
      cashboxId: cashboxId,
    );
    final layer = store.costLayerForAsset(asset.key);

    if (cashboxId != null) {
      return ZarFinancialReadResult.canonical(
        ZarCostBasisHonesty(
          assetIdentityKey: asset.key,
          remainingQuantity: reconciled.scopedQuantity,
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
          ZarExactDecimal.parse(reconciled.scopedQuantity).unscaled >
              BigInt.zero;
      return ZarFinancialReadResult.canonical(
        ZarCostBasisHonesty(
          assetIdentityKey: asset.key,
          remainingQuantity: ownedPositive ? reconciled.scopedQuantity : null,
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

    if (reconciled.carryingCostToman == null) {
      return ZarFinancialReadResult.canonical(
        ZarCostBasisHonesty(
          assetIdentityKey: asset.key,
          remainingQuantity: reconciled.scopedQuantity,
          carryingCostToman: null,
          isWorkspaceWideCurrentLayer: true,
          cashboxSpecificHistoricalAvailable: false,
          labelsCurrentLayerAsConfirmedComplete: false,
          completeness: ZarReportCompleteness.incomplete,
          noteFa: reconciled.contaminated
              ? 'اثر ردشده، تعارض یا بدون وضعیت، بهای لایه را قطعی نمی‌کند.'
              : 'مقدار این دامنه با لایهٔ بها یکی نیست؛ بهای لایه به مقدار دیگر نسبت داده نمی‌شود.',
        ),
        scope: scope,
      );
    }

    final operationalIncomplete = scope == ZarAccountingEffectScope.operational &&
        reconciled.hasProvisional;
    return ZarFinancialReadResult.canonical(
      ZarCostBasisHonesty(
        assetIdentityKey: asset.key,
        remainingQuantity: reconciled.scopedQuantity,
        carryingCostToman: reconciled.carryingCostToman,
        isWorkspaceWideCurrentLayer: true,
        cashboxSpecificHistoricalAvailable: false,
        labelsCurrentLayerAsConfirmedComplete: reconciled.confirmedComplete,
        completeness: operationalIncomplete
            ? ZarReportCompleteness.incomplete
            : ZarReportCompleteness.complete,
        noteFa: reconciled.confirmedComplete
            ? 'بهای حمل تأییدشده با موجودی acknowledged و لایهٔ جاری سازگار است (workspace-wide).'
            : 'لایهٔ جاری WAC عملیاتی (workspace-wide)؛ جایگزین بهای تاریخی تأییدشده نیست.',
      ),
      scope: scope,
    );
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

  /// Manufactured piece inventory summary — never copies melted gold rows.
  ///
  /// Uses [ZarManufacturedReports] over the one ledger. Unavailable when
  /// catalog/cost evidence is incomplete (does not invent zero).
  ZarFinancialReadResult<String> projectCanonicalManufacturedInventorySummary({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    String? cashboxId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    int take = 2,
  }) {
    final denyFa = _denyReason(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      accountingRepo: accountingRepo,
    );
    if (denyFa != null) {
      return ZarFinancialReadResult.unavailable(reasonFa: denyFa, scope: scope);
    }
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
          reasonFa: 'موجودی مصنوعات فقط از Accounting Core.',
          scope: scope,
        );
      case ZarFinancialAuthorityKind.canonical:
        Map<String, ZarManufacturedPieceRecord>? catalog;
        try {
          catalog = accountingRepo!.db.loadAuthorizedManufacturedCatalog(
            boundWorkspaceId: workspaceId,
            actorId: actorId,
            trustedPermissions: permissions,
          );
        } on FormatException {
          catalog = null;
        }
        final report = ZarManufacturedReports.inventory(
          store: accountingRepo!.memoryStore,
          scope: scope,
          catalogByIdentityKey: catalog,
        );
        if (report.completeness != ZarReportCompleteness.complete &&
            report.rows.isEmpty) {
          return ZarFinancialReadResult.unavailable(
            reasonFa: report.note ?? 'شواهد موجودی مصنوعات ناموجود است.',
            scope: scope,
          );
        }
        final owned = report.rows.where((r) => r.isOwned).toList();
        if (owned.isEmpty) {
          return ZarFinancialReadResult.canonical('—', scope: scope);
        }
        final parts = <String>[];
        for (final row in owned.take(take)) {
          final piece = row.asset.manufacturedId ?? row.asset.key;
          final qty = row.ownedQuantity;
          parts.add('$qty $piece');
        }
        final suffix = report.completeness != ZarReportCompleteness.complete
            ? ' (ناقص)'
            : '';
        return ZarFinancialReadResult.canonical(
          '${parts.join(' · ')}$suffix',
          scope: scope,
        );
    }
  }

  /// Authorized manufactured dashboard / inventory / profitability adapters.
  ZarFinancialReadResult<ZarManufacturedDashboardReport>
      projectManufacturedDashboard({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.confirmed,
    DateTime? asOf,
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
    if (!accountingRepo.isReady) {
      return ZarFinancialReadResult.unavailable(scope: scope);
    }
    Map<String, ZarManufacturedPieceRecord>? catalog;
    try {
      catalog = accountingRepo.db.loadAuthorizedManufacturedCatalog(
        boundWorkspaceId: workspaceId,
        actorId: actorId,
        trustedPermissions: permissions,
      );
    } on FormatException {
      catalog = null;
    }
    return ZarFinancialReadResult.canonical(
      ZarManufacturedReports.dashboard(
        store: accountingRepo.memoryStore,
        scope: scope,
        catalogByIdentityKey: catalog,
        asOf: asOf,
      ),
      scope: scope,
    );
  }

  ZarFinancialReadResult<ZarManufacturedInventoryReport>
      projectManufacturedInventory({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    DateTime? asOf,
  }) {
    final denyFa = _denyReason(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      accountingRepo: accountingRepo,
    );
    if (denyFa != null) {
      return ZarFinancialReadResult.unavailable(reasonFa: denyFa, scope: scope);
    }
    if (!accountingRepo.isReady) {
      return ZarFinancialReadResult.unavailable(scope: scope);
    }
    Map<String, ZarManufacturedPieceRecord>? catalog;
    try {
      catalog = accountingRepo.db.loadAuthorizedManufacturedCatalog(
        boundWorkspaceId: workspaceId,
        actorId: actorId,
        trustedPermissions: permissions,
      );
    } on FormatException {
      catalog = null;
    }
    return ZarFinancialReadResult.canonical(
      ZarManufacturedReports.inventory(
        store: accountingRepo.memoryStore,
        scope: scope,
        catalogByIdentityKey: catalog,
        asOf: asOf,
      ),
      scope: scope,
    );
  }

  ZarFinancialReadResult<ZarManufacturedProfitabilityReport>
      projectManufacturedProfitability({
    required ZarPersistentAccountingRepository accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.confirmed,
    ZarReportPeriod? period,
    DateTime? asOf,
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
    if (!accountingRepo.isReady) {
      return ZarFinancialReadResult.unavailable(scope: scope);
    }
    return ZarFinancialReadResult.canonical(
      ZarManufacturedReports.pieceProfitability(
        store: accountingRepo.memoryStore,
        scope: scope,
        period: period,
        asOf: asOf,
      ),
      scope: scope,
    );
  }

  /// Authorized snapshot of the existing reporting engine.
  ///
  /// [uiMode] and [profile] are accepted and ignored. They do not change
  /// amounts, scope, or completeness.
  ZarFinancialReadResult<ZarAuthoritativeFinancialReport> authoritativeReport({
    required ZarAccountingLedgerStore store,
    required ZarUserPermissionSnapshot permissions,
    required String workspaceId,
    required String actorId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.confirmed,
    DateTime? asOf,
    ZarReportPeriod? period,
    List<ZarMarketRateQuote> marketQuotes = const [],
    ZarAccountingUiMode? uiMode,
    ZarBusinessProfile? profile,
  }) {
    final denyFa = _denyReason(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
      requireSensitiveView: true,
      uiMode: uiMode,
      profile: profile,
    );
    if (denyFa != null) {
      return ZarFinancialReadResult.unavailable(reasonFa: denyFa, scope: scope);
    }
    if (store.workspaceId != workspaceId) {
      return ZarFinancialReadResult.unavailable(
        reasonFa: 'workspace مخزن با درخواست هم‌خوان نیست.',
        scope: scope,
      );
    }

    final window = _resolveAuthoritativeReportingWindow(
      asOf: asOf,
      period: period,
    );
    if (window == null) {
      return ZarFinancialReadResult.unavailable(
        reasonFa:
            'بازه و مقطع گزارش با هم سازگار نیستند؛ '
            'تاریخ پایان جریان نقد و تاریخ تراز باید یکی باشند.',
        scope: scope,
      );
    }
    final effectiveAsOf = window.asOf;
    final effectivePeriod = window.period;

    final reports = ZarAccountingReports(store, scope: scope);
    final profit = reports.profitAndLoss(
      period: effectivePeriod,
      asOf: effectiveAsOf,
    );
    final sheet = reports.balanceSheet(asOf: effectiveAsOf);
    final book = reports.bookEquity(asOf: effectiveAsOf);
    final capital = reports.ownerCapitalStatement(asOf: effectiveAsOf);
    final cash = reports.cashOnHandToman(asOf: effectiveAsOf);
    final reconciliation = reports.controlReconciliation(asOf: effectiveAsOf);
    final cashFlow = reports.cashFlow(period: effectivePeriod);
    final market = reports.marketNetWorth(
      asOf: effectiveAsOf,
      quotes: marketQuotes,
    );
    final goldSel = ZarMarketQuoteSelection.selectGold750PerGram(
      quotes: marketQuotes,
      asOf: effectiveAsOf,
      workspaceId: workspaceId,
    );
    final gold = reports.goldEquivalentCapital(
      book: book,
      market: market,
      registered: capital,
      quotes: ZarCapitalConversionQuotes(
        gold750TomanPerGram:
            goldSel.isSelected ? goldSel.unitPriceToman : null,
      ),
    );
    // Book reports do not require market quotes. Market incompleteness stays
    // on the market / gold fields and does not invent a book total.
    final definitive = profit.completeness == ZarReportCompleteness.complete &&
        sheet.completeness == ZarReportCompleteness.complete &&
        cashFlow.completeness == ZarReportCompleteness.complete &&
        reconciliation.completeness == ZarReportCompleteness.complete &&
        reconciliation.subledgersReconciled &&
        sheet.isBalanced;
    final note = definitive
        ? null
        : reconciliation.note ??
            cashFlow.note ??
            profit.note ??
            'گزارش ناقص است و نتیجه قطعی اعلام نمی‌شود.';
    const export = ZarFinancialReportExport();
    final csv = export.profitAndLossCsv(
      profit,
      scope: scope,
      period: effectivePeriod,
      asOf: effectiveAsOf,
      reconciliationCompleteness: reconciliation.completeness,
      definitive: definitive,
    );
    return ZarFinancialReadResult.canonical(
      ZarAuthoritativeFinancialReport(
        workspaceId: workspaceId,
        actorId: actorId,
        scope: scope,
        period: effectivePeriod,
        asOf: effectiveAsOf,
        cashFlowPeriod: effectivePeriod,
        profitAndLoss: profit,
        balanceSheet: sheet,
        bookEquity: book,
        ownerCapital: capital,
        cashOnHandToman: cash,
        reconciliation: reconciliation,
        cashFlow: cashFlow,
        marketNetWorth: market,
        goldEquivalent: gold,
        definitive: definitive,
        profitAndLossCsv: csv,
        balanceSheetCsv: export.balanceSheetCsv(
          sheet,
          scope: scope,
          period: effectivePeriod,
          asOf: effectiveAsOf,
          reconciliationCompleteness: reconciliation.completeness,
          definitive: definitive,
        ),
        cashFlowCsv: export.cashFlowCsv(
          cashFlow,
          scope: scope,
          period: effectivePeriod,
          asOf: effectiveAsOf,
          definitive: definitive,
        ),
        noteFa: note,
      ),
      scope: scope,
    );
  }

  /// One effective cutoff for the whole snapshot. Conflicting [asOf] and
  /// [period] ends are rejected instead of mixing different closing dates.
  ({DateTime asOf, ZarReportPeriod period})? _resolveAuthoritativeReportingWindow({
    DateTime? asOf,
    ZarReportPeriod? period,
    DateTime? now,
  }) {
    final reference = (now ?? DateTime.now()).toUtc();
    if (period != null && asOf != null) {
      final cutoff = asOf.toUtc();
      final end = period.toInclusive.toUtc();
      if (cutoff != end) return null;
      return (asOf: cutoff, period: period);
    }
    if (period != null) {
      final cutoff = period.toInclusive.toUtc();
      return (asOf: cutoff, period: period);
    }
    if (asOf != null) {
      final cutoff = asOf.toUtc();
      return (
        asOf: cutoff,
        period: ZarReportPeriod.custom(
          fromInclusive: DateTime.utc(1970, 1, 1),
          toInclusive: cutoff,
          label: 'تا مقطع',
        ),
      );
    }
    return (
      asOf: reference,
      period: ZarReportPeriod.custom(
        fromInclusive: DateTime.utc(1970, 1, 1),
        toInclusive: reference,
        label: 'جاری',
      ),
    );
  }
}
