import '../../application/customer_operational_balance_projector.dart';
import '../../application/zar_cash_projector.dart';
import '../../data/local/zar_persistent_accounting_repository.dart';
import '../../domain/accounting/zar_accounting.dart';
import '../../domain/zar_cash_entry.dart';
import '../../domain/zar_domain_models.dart';
import '../../domain/zar_payment_allocation.dart';
import '../../domain/industry/zar_security_permissions.dart';
import 'zar_financial_authority.dart';
import 'zar_financial_permission_gate.dart';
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
  ///
  /// Unavailable returns [ZarFinancialReadResult.unavailable] with null value —
  /// never an empty balance that can be mistaken for settled/zero.
  ZarPersonBalanceRead projectPersonBalance({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    required String personId,
    required ZarCustomerOperationalBalance Function(String personId)
        legacyBalanceFor,
    ZarUserPermissionSnapshot? permissions,
    String? workspaceId,
    String? actorId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    if (permissions != null && workspaceId != null) {
      final gate = ZarFinancialPermissionGate.requireAccess(
        permissions: permissions,
        workspaceId: workspaceId,
        actorId: actorId,
      );
      if (!gate.allowed) {
        return ZarFinancialReadResult.unavailable(
          reasonFa: gate.denialFa,
          scope: scope,
        );
      }
    }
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
    required String workspaceId,
    required String? cashboxId,
    required Iterable<ZarCashEntry> legacyEntries,
    required Iterable<ZarSettlement> legacySettlements,
    required Iterable<ZarPaymentAllocation> legacyAllocations,
    List<ZarMarketRateQuote> marketQuotes = const [],
    String? actorId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
  }) {
    final gate = ZarFinancialPermissionGate.requireAccess(
      permissions: permissions,
      workspaceId: workspaceId,
      actorId: actorId,
    );
    if (!gate.allowed) {
      return ZarFinancialReadResult.unavailable(
        reasonFa: gate.denialFa,
        scope: scope,
      );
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
          final market = reports.marketNetWorth(quotes: marketQuotes);
          marketAvailable = market.status == ZarMarketValuationStatus.complete;
          marketNetWorth = marketAvailable ? market.marketNetWorthToman : null;
          final gold750 = _validGold750Quote(marketQuotes);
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
            noteFa: noteFa,
          ),
          scope: scope,
        );
    }
  }

  /// Quote must match exact identity, fineness, unit, source and timestamp.
  static BigInt? _validGold750Quote(Iterable<ZarMarketRateQuote> quotes) {
    ZarMarketRateQuote? best;
    for (final q in quotes) {
      if (q.assetIdentity.key != 'gold:750') continue;
      if (q.fineness != null && q.fineness != '750') continue;
      if (q.unitLabel.trim().isEmpty) continue;
      if (q.unitPriceToman <= BigInt.zero) continue;
      if (best == null || q.quotedAt.isAfter(best.quotedAt)) {
        best = q;
      }
    }
    return best?.unitPriceToman;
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
    final box = cashboxId ?? 'main';
    final invQty = store.cashboxQuantity(
      cashboxId: box,
      identity: asset,
      ownershipFilter: ZarOwnershipKind.owned,
      scope: scope,
    );
    // Current cost layers — not confirmed/historical evidence.
    // Layers are workspace-wide (not cashbox-partitioned). E1 Core must not
    // present them as confirmed historical cost for an arbitrary till.
    var carrying = BigInt.zero;
    for (final layer in store.costLayers.values) {
      if (layer.assetIdentityKey != asset.key) continue;
      carrying += layer.carryingCostToman;
    }

    var recognizedAp = BigInt.zero;
    var executory = BigInt.zero;
    var completeness = ZarReportCompleteness.complete;
    String? noteFa =
        'هزینه حمل لایهٔ جاری WAC (workspace-wide) است، نه بهای تاریخی تأییدشدهٔ صندوق.';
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
        default:
          break;
      }
    }

    final reports = ZarAccountingReports(store, scope: scope);
    final pl = reports.profitAndLoss();
    final profit = pl.completeness == ZarReportCompleteness.complete
        ? pl.netProfit
        : BigInt.zero;
    if (pl.completeness != ZarReportCompleteness.complete) {
      completeness = ZarReportCompleteness.incomplete;
      noteFa ??= pl.note;
    }

    return ZarFinancialReadResult.canonical(
      ZarPurchasePosition(
        inventoryQuantity: invQty,
        carryingCostToman: carrying,
        recognizedPayableToman: recognizedAp,
        unexecutedContractualToman: executory,
        totalRemainingPaymentToman: recognizedAp + executory,
        periodProfitToman: profit,
        assetIdentityKey: asset.key,
        carryingCostIsCurrentLayer: true,
        completeness: completeness,
        noteFa: noteFa,
      ),
      scope: scope,
    );
  }

  /// Canonical FX (currency) inventory from owned movements — not operational.
  ZarFinancialReadResult<String> projectCanonicalFxInventorySummary({
    required bool foundationEnabled,
    ZarPersistentAccountingRepository? accountingRepo,
    String? cashboxId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    int take = 2,
  }) {
    return _canonicalOwnedAssetSummary(
      foundationEnabled: foundationEnabled,
      accountingRepo: accountingRepo,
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
    String? cashboxId,
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.operational,
    int take = 2,
  }) {
    return _canonicalOwnedAssetSummary(
      foundationEnabled: foundationEnabled,
      accountingRepo: accountingRepo,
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
    required String? cashboxId,
    required ZarAccountingEffectScope scope,
    required int take,
    required ZarAssetType type,
    required String? Function(ZarCanonicalCashBreakdownRow r) format,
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
