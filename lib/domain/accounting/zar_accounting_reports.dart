import 'zar_accounting_ledger_store.dart';
import 'zar_accounting_types.dart';
import 'zar_asset_identity.dart';
import 'zar_journal.dart';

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

class ZarAccountingReports {
  ZarAccountingReports(this.store);

  final ZarAccountingLedgerStore store;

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

  ZarReportCompleteness get _ledgerCompleteness => store.hasProvisionalEvents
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
          balanceToman: a.normalBalance == ZarNormalBalance.debit ? d - c : c - d,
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
    var revenue = BigInt.zero;
    var expenses = BigInt.zero;
    var cogs = BigInt.zero;
    for (final a in store.accounts.values) {
      final bal = store.accountBalanceToman(a.accountId, asOf: asOf);
      if (a.accountType == ZarAccountType.revenue) {
        revenue += bal;
      } else if (a.accountType == ZarAccountType.cogs) {
        cogs += bal;
      } else if (a.accountType == ZarAccountType.expense) {
        expenses += bal;
      }
    }
    final hasSales = revenue > BigInt.zero;
    final hasCogsRole = store.findRole(ZarAccountSystemRole.cogs) != null;
    final cogsPosted = cogs > BigInt.zero;
    // Sales without any COGS posting → incomplete (do not invent profit).
    final complete =
        (!hasSales || (hasCogsRole && cogsPosted)) && !store.hasProvisionalEvents;
    return ZarIncomeStatementSlice(
      revenue: revenue,
      expenses: expenses + cogs,
      netIncome: revenue - expenses - cogs,
      completeness: complete
          ? ZarReportCompleteness.complete
          : ZarReportCompleteness.incomplete,
      note: complete
          ? null
          : store.hasProvisionalEvents
          ? 'آثار موقت همگام‌نشده از گزارش قطعی جدا شده‌اند.'
          : 'فروش بدون بهای تمام‌شده معتبر؛ سود ناخالص قطعی نیست.',
    );
  }

  /// Gross trading profit when both revenue and COGS are posted.
  ({BigInt revenue, BigInt cogs, BigInt gross, ZarReportCompleteness completeness})
      grossTradingProfit({DateTime? asOf}) {
    final rev = store.findRole(ZarAccountSystemRole.revenueSales);
    final cogsAcct = store.findRole(ZarAccountSystemRole.cogs);
    final revenue =
        rev == null ? BigInt.zero : store.accountBalanceToman(rev.accountId, asOf: asOf);
    final cogs = cogsAcct == null
        ? BigInt.zero
        : store.accountBalanceToman(cogsAcct.accountId, asOf: asOf);
    if (revenue > BigInt.zero && cogs == BigInt.zero) {
      return (
        revenue: revenue,
        cogs: cogs,
        gross: BigInt.zero,
        completeness: ZarReportCompleteness.incomplete,
      );
    }
    return (
      revenue: revenue,
      cogs: cogs,
      gross: revenue - cogs,
      completeness: _ledgerCompleteness,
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
