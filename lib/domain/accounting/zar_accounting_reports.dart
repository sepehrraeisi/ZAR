import 'reporting/zar_capital_reports.dart';
import 'reporting/zar_manufactured_reports.dart';
import 'reporting/zar_market_rate_quote.dart';
import 'reporting/zar_report_models.dart';
import 'reporting/zar_report_period.dart';
import 'reporting/zar_reporting_engine.dart';
import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_journal.dart';
import 'zar_manufactured_piece.dart';

export 'reporting/zar_capital_reports.dart';
export 'reporting/zar_manufactured_reports.dart';
export 'reporting/zar_market_rate_quote.dart';
export 'reporting/zar_report_models.dart';
export 'reporting/zar_report_period.dart';
export 'reporting/zar_reporting_engine.dart';

class ZarAccountBalanceRow {
  const ZarAccountBalanceRow({
    required this.accountId,
    required this.code,
    required this.name,
    required this.balanceToman,
  });

  final String accountId;
  final String code;
  final String name;
  final BigInt balanceToman;
}

class ZarTrialBalanceReport {
  const ZarTrialBalanceReport({
    required this.rows,
    required this.totalDebit,
    required this.totalCredit,
    required this.completeness,
  });

  final List<ZarAccountBalanceRow> rows;
  final BigInt totalDebit;
  final BigInt totalCredit;
  final ZarReportCompleteness completeness;

  bool get isBalanced => totalDebit == totalCredit;
}

class ZarIncomeStatementSlice {
  const ZarIncomeStatementSlice({
    required this.revenue,
    required this.expenses,
    required this.netIncome,
    required this.completeness,
    this.note,
  });

  final BigInt revenue;
  final BigInt expenses;
  final BigInt netIncome;
  final ZarReportCompleteness completeness;
  final String? note;
}

/// Facade over the P5 [ZarReportingEngine] plus legacy helper slices.
class ZarAccountingReports {
  ZarAccountingReports(
    this.store, {
    ZarAccountingEffectScope scope = ZarAccountingEffectScope.confirmed,
  }) : engine = ZarReportingEngine(store, scope: scope);

  final ZarAccountingLedgerStore store;
  final ZarReportingEngine engine;

  List<ZarJournalEntry> journals() =>
      store.journals.values.toList(growable: false)
        ..sort((a, b) => a.effectiveAt.compareTo(b.effectiveAt));

  List<ZarAccountBalanceRow> accountBalances({DateTime? asOf}) {
    final rows = <ZarAccountBalanceRow>[];
    for (final a in store.accounts.values) {
      if (!a.postingAllowed) continue;
      final bal = store.accountBalanceToman(a.accountId, asOf: asOf);
      if (bal == BigInt.zero) continue;
      rows.add(
        ZarAccountBalanceRow(
          accountId: a.accountId,
          code: a.code,
          name: a.name,
          balanceToman: bal,
        ),
      );
    }
    rows.sort((a, b) => a.code.compareTo(b.code));
    return rows;
  }

  ZarReportCompleteness get _ledgerCompleteness =>
      (store.hasProvisionalEvents ||
              store.hasUnconfirmedOrDegradedEvents ||
              store.hasMissingSyncStatusEvents)
          ? ZarReportCompleteness.incomplete
          : ZarReportCompleteness.complete;

  ZarTrialBalanceReport trialBalance({DateTime? asOf}) {
    var debit = BigInt.zero;
    var credit = BigInt.zero;
    final rows = <ZarAccountBalanceRow>[];
    for (final a in store.accounts.values) {
      if (!a.postingAllowed) continue;
      var d = BigInt.zero;
      var c = BigInt.zero;
      for (final j in store.journals.values) {
        if (j.status != ZarJournalStatus.posted) continue;
        if (!store.isDefinitiveEvent(j.eventId)) continue;
        if (asOf != null && j.effectiveAt.isAfter(asOf)) continue;
        for (final line in j.lines) {
          if (line.accountId != a.accountId) continue;
          d += line.debitToman;
          c += line.creditToman;
        }
      }
      if (d == BigInt.zero && c == BigInt.zero) continue;
      debit += d;
      credit += c;
      rows.add(
        ZarAccountBalanceRow(
          accountId: a.accountId,
          code: a.code,
          name: a.name,
          balanceToman:
              a.normalBalance == ZarNormalBalance.debit ? d - c : c - d,
        ),
      );
    }
    return ZarTrialBalanceReport(
      rows: rows,
      totalDebit: debit,
      totalCredit: credit,
      completeness: _ledgerCompleteness,
    );
  }

  Map<String, String> cashboxTomanBalances({
    required Iterable<String> cashboxIds,
  }) {
    final identity = ZarAssetIdentity.currency('TOMAN');
    return {
      for (final id in cashboxIds)
        id: store.cashboxQuantity(cashboxId: id, identity: identity),
    };
  }

  ZarIncomeStatementSlice basicIncomeStatement({DateTime? asOf}) {
    final pl = engine.profitAndLoss(asOf: asOf);
    return ZarIncomeStatementSlice(
      revenue: pl.netSales,
      expenses: pl.cogs + pl.operatingExpenses,
      netIncome: pl.netProfit,
      completeness: pl.completeness,
      note: pl.note,
    );
  }

  ZarProfitAndLossReport profitAndLoss({
    ZarReportPeriod? period,
    DateTime? asOf,
  }) =>
      engine.profitAndLoss(period: period, asOf: asOf);

  ZarBalanceSheetReport balanceSheet({DateTime? asOf}) =>
      engine.balanceSheet(asOf: asOf);

  ZarTrialBalanceSixColumnReport trialBalanceSixColumn({
    required ZarReportPeriod period,
  }) =>
      engine.trialBalanceSixColumn(period: period);

  ZarGeneralJournalReport generalJournal({ZarReportPeriod? period}) =>
      engine.generalJournal(period: period);

  ZarGeneralLedgerReport generalLedger({ZarReportPeriod? period}) =>
      engine.generalLedger(period: period);

  ZarSubsidiaryLedgerReport subsidiaryLedger({DateTime? asOf}) =>
      engine.subsidiaryLedger(asOf: asOf);

  ZarControlReconciliationReport controlReconciliation({DateTime? asOf}) =>
      engine.controlReconciliation(asOf: asOf);

  BigInt? cashOnHandToman({DateTime? asOf}) =>
      engine.cashOnHandToman(asOf: asOf);

  ZarCashFlowReport cashFlow({required ZarReportPeriod period}) =>
      engine.cashFlow(period: period);

  ZarInventoryValuationReport inventoryValuation({
    DateTime? asOf,
    Map<String, BigInt>? marketUnitPriceByAssetKey,
  }) =>
      engine.inventoryValuation(
        asOf: asOf,
        marketUnitPriceByAssetKey: marketUnitPriceByAssetKey,
      );

  /// B5.1 manufactured dashboard / inventory / profitability / GL split.
  ZarManufacturedDashboardReport manufacturedDashboard({
    Map<String, ZarManufacturedPieceRecord>? catalogByIdentityKey,
    DateTime? asOf,
  }) =>
      ZarManufacturedReports.dashboard(
        store: store,
        scope: engine.scope,
        catalogByIdentityKey: catalogByIdentityKey,
        asOf: asOf,
      );

  ZarManufacturedInventoryReport manufacturedInventory({
    Map<String, ZarManufacturedPieceRecord>? catalogByIdentityKey,
    DateTime? asOf,
  }) =>
      ZarManufacturedReports.inventory(
        store: store,
        scope: engine.scope,
        catalogByIdentityKey: catalogByIdentityKey,
        asOf: asOf,
      );

  ZarManufacturedProfitabilityReport manufacturedProfitability({
    ZarReportPeriod? period,
    DateTime? asOf,
  }) =>
      ZarManufacturedReports.pieceProfitability(
        store: store,
        scope: engine.scope,
        period: period,
        asOf: asOf,
      );

  ZarManufacturedGlReconciliationReport manufacturedGoldGlReconciliation() =>
      ZarManufacturedReports.goldInventoryGlReconciliation(
        store: store,
        scope: engine.scope,
      );

  ZarCapitalReporting get capital =>
      ZarCapitalReporting(store, scope: engine.scope);

  ZarOwnerCapitalStatement ownerCapitalStatement({DateTime? asOf}) =>
      capital.ownerCapitalStatement(asOf: asOf);

  ZarBookEquity bookEquity({DateTime? asOf}) => capital.bookEquity(asOf: asOf);

  ZarMarketNetWorth marketNetWorth({
    DateTime? asOf,
    required Iterable<ZarMarketRateQuote> quotes,
  }) =>
      capital.marketNetWorth(asOf: asOf, quotes: quotes);

  ZarGoldEquivalentCapital goldEquivalentCapital({
    required ZarBookEquity book,
    required ZarMarketNetWorth market,
    required ZarOwnerCapitalStatement registered,
    BigInt? referenceRateTomanPerGram,
    ZarCapitalConversionQuotes? quotes,
  }) =>
      capital.goldEquivalent(
        book: book,
        market: market,
        registered: registered,
        referenceRateTomanPerGram: referenceRateTomanPerGram,
        quotes: quotes,
      );

  /// Gross trading profit when both revenue and COGS are posted.
  ({BigInt revenue, BigInt cogs, BigInt gross, ZarReportCompleteness completeness})
      grossTradingProfit({DateTime? asOf}) {
    final pl = profitAndLoss(asOf: asOf);
    if (pl.revenue > BigInt.zero && pl.cogs == BigInt.zero) {
      final missing =
          pl.cogsSales.any((s) => s.status == ZarCogsSaleStatus.missing);
      if (missing || pl.cogsSales.isEmpty) {
        return (
          revenue: pl.revenue,
          cogs: pl.cogs,
          gross: BigInt.zero,
          completeness: ZarReportCompleteness.incomplete,
        );
      }
    }
    return (
      revenue: pl.revenue,
      cogs: pl.cogs,
      gross: pl.grossProfit,
      completeness: pl.completeness,
    );
  }

  Map<String, BigInt> historicalCarryingCostByAsset() {
    final out = <String, BigInt>{};
    for (final layer in store.costLayers.values) {
      out.update(
        layer.assetIdentityKey,
        (v) => v + layer.carryingCostToman,
        ifAbsent: () => layer.carryingCostToman,
      );
    }
    return out;
  }
}
