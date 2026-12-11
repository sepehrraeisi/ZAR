import '../../application/customer_operational_balance_projector.dart';
import '../../application/zar_cash_projector.dart';
import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/zar_cash_entry.dart';
import '../../domain/zar_domain_models.dart';
import '../../domain/zar_payment_allocation.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_financial_authority.dart';
import 'zar_financial_read_models.dart';

/// Application read ports for financial projections (E1-A).
///
/// Delegates to existing domain projectors / ledger — does not invent a
/// second accounting engine. Presentation must consume these results rather
/// than choosing legacy vs canonical itself.
class ZarFinancialQueries {
  const ZarFinancialQueries();

  /// Cashbox balances under explicit authority rules.
  ZarCashboxRead projectCashbox({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required String? cashboxId,
    required Iterable<ZarCashEntry> legacyEntries,
    required Iterable<ZarSettlement> legacySettlements,
    required Iterable<ZarPaymentAllocation> legacyAllocations,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    ZarOwnershipKind? ownershipFilter,
  }) {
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
        return ZarFinancialReadResult.canonical(
          ZarCanonicalCashProjector().project(
            store: accountingRepo!.memoryStore,
            cashboxId: cashboxId,
            ownershipFilter: ownershipFilter,
            scope: scope,
          ),
          scope: scope,
        );
    }
  }

  /// Person balance under explicit authority rules.
  ZarPersonBalanceRead projectPersonBalance({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required String personId,
    required ZarCustomerOperationalBalance Function(String personId)
        legacyBalanceFor,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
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
        return ZarFinancialReadResult.canonical(
          ZarCanonicalCustomerBalance().project(
            store: accountingRepo!.memoryStore,
            personId: personId,
            scope: scope,
          ),
          scope: scope,
        );
    }
  }

  /// Financial summary for Home / reports — AR/AP via system roles, not codes.
  ZarFinancialReadResult<ZarFinancialSummary> getFinancialSummary({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required ZarUserPermissionSnapshot permissions,
    required String? cashboxId,
    required Iterable<ZarCashEntry> legacyEntries,
    required Iterable<ZarSettlement> legacySettlements,
    required Iterable<ZarPaymentAllocation> legacyAllocations,
    List<ZarMarketRateQuote> marketQuotes = const [],
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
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
        final receivables = ar == null
            ? BigInt.zero
            : store.accountBalanceToman(ar.accountId, scope: scope);
        final payables = ap == null
            ? BigInt.zero
            : store.accountBalanceToman(ap.accountId, scope: scope);

        BigInt? bookEquity;
        BigInt? periodProfit;
        BigInt? marketNetWorth;
        var marketAvailable = false;
        String? goldEqBook;
        String? goldEqMarket;
        var completeness = ZarReportCompleteness.complete;

        if (permissions.canViewSensitiveFinancial) {
          final reports = ZarAccountingReports(store, scope: scope);
          final book = reports.bookEquity();
          bookEquity = book.bookEquityToman;
          final pl = reports.profitAndLoss();
          periodProfit = pl.netProfit;
          completeness = pl.completeness;
          final market = reports.marketNetWorth(quotes: marketQuotes);
          marketAvailable = market.status == ZarMarketValuationStatus.complete;
          marketNetWorth = marketAvailable ? market.marketNetWorthToman : null;
          // Exact asset identity — no substring / incomplete fineness match.
          BigInt? gold750;
          for (final q in marketQuotes) {
            if (q.assetIdentity.key == 'gold:750') {
              gold750 = q.unitPriceToman;
              break;
            }
          }
          final registered = reports.ownerCapitalStatement();
          final gold = reports.goldEquivalentCapital(
            book: book,
            market: market,
            registered: registered,
            quotes: ZarCapitalConversionQuotes(gold750TomanPerGram: gold750),
          );
          goldEqBook = gold.bookEquityGrams;
          goldEqMarket =
              gold.marketAvailable ? gold.marketNetWorthGrams : null;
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
  }) {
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
      return ZarFinancialReadResult.canonical(
        ZarReceivableScopeBalances(
          personId: personId,
          confirmedToman: BigInt.zero,
          operationalToman: BigInt.zero,
        ),
      );
    }
    BigInt personScoped(ZarAccountingEffectScope scope) {
      var debit = BigInt.zero;
      var credit = BigInt.zero;
      for (final j in store.journals.values) {
        if (j.workspaceId != store.workspaceId) continue;
        if (j.status != ZarJournalStatus.posted) continue;
        if (!store.includesEvent(j.eventId, scope)) continue;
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
    String? cashboxId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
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
    final invQty = store.cashboxQuantity(
      cashboxId: cashboxId ?? 'main',
      identity: asset,
      ownershipFilter: ZarOwnershipKind.owned,
      scope: scope,
    );
    var carrying = BigInt.zero;
    for (final layer in store.costLayers.values) {
      if (layer.assetIdentityKey != asset.key) continue;
      carrying += layer.carryingCostToman;
    }

    var recognizedAp = BigInt.zero;
    var executory = BigInt.zero;
    for (final o in store.obligations.values) {
      if (o.personId != personId) continue;
      if (o.linkedTradeId != tradeId && o.obligationId != tradeId) continue;
      if (!o.isOpen) continue;
      if (!store.includesEvent(o.eventId, scope)) continue;
      final rem = BigInt.parse(o.remainingQuantity);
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
        default:
          break;
      }
    }

    final reports = ZarAccountingReports(store, scope: scope);
    final profit = reports.profitAndLoss().netProfit;

    return ZarFinancialReadResult.canonical(
      ZarPurchasePosition(
        inventoryQuantity: invQty,
        carryingCostToman: carrying,
        recognizedPayableToman: recognizedAp,
        unexecutedContractualToman: executory,
        totalRemainingPaymentToman: recognizedAp + executory,
        periodProfitToman: profit,
        assetIdentityKey: asset.key,
      ),
      scope: scope,
    );
  }

  /// Canonical gold inventory summary by exact asset identity (not operational).
  ZarFinancialReadResult<String> projectCanonicalGoldInventorySummary({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    String? cashboxId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    int take = 2,
  }) {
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
          reasonFa: 'خلاصه موجودی طلای مالی فقط از Accounting Core.',
          scope: scope,
        );
      case ZarFinancialAuthorityKind.canonical:
        final breakdown = ZarCanonicalCashProjector().projectBreakdown(
          store: accountingRepo!.memoryStore,
          cashboxId: cashboxId,
          scope: scope,
        );
        final goldRows = breakdown.rows
            .where((r) => r.assetIdentity.assetType == ZarAssetType.gold)
            .where(
              (r) => ZarExactDecimal.parseSigned(r.ownedQuantity).unscaled !=
                  BigInt.zero,
            )
            .take(take)
            .map((r) {
              final fineness = r.assetIdentity.key.startsWith('gold:')
                  ? r.assetIdentity.key.substring('gold:'.length)
                  : r.assetIdentity.key;
              return '${r.ownedQuantity}g $fineness'.trim();
            })
            .toList();
        final summary = goldRows.isEmpty ? '—' : goldRows.join(' · ');
        return ZarFinancialReadResult.canonical(summary, scope: scope);
    }
  }
}
