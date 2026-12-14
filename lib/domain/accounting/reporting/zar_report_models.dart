import '../zar_accounting_types.dart';
import '../zar_asset_identity.dart';

enum ZarCogsSaleStatus { matched, validZero, missing }

enum ZarCashFlowSection {
  operating,
  investing,
  financing,
  eliminatedTransfer,
  /// Opening / opening-inventory cash that belongs in opening balance, not period activity.
  openingBalance,
}

class ZarCogsSaleLine {
  const ZarCogsSaleLine({
    required this.eventId,
    required this.revenueToman,
    required this.cogsToman,
    required this.status,
  });

  final String eventId;
  final BigInt revenueToman;
  final BigInt cogsToman;
  final ZarCogsSaleStatus status;
}

class ZarProfitAndLossReport {
  const ZarProfitAndLossReport({
    required this.revenue,
    required this.returns,
    required this.netSales,
    required this.cogs,
    required this.grossProfit,
    required this.grossMarginPercent,
    required this.operatingExpenses,
    required this.otherIncomeExpense,
    required this.netProfit,
    required this.cogsSales,
    required this.completeness,
    this.note,
  });

  final BigInt revenue;
  final BigInt returns;
  final BigInt netSales;
  final BigInt cogs;
  final BigInt grossProfit;
  final double? grossMarginPercent;
  final BigInt operatingExpenses;
  final BigInt otherIncomeExpense;
  final BigInt netProfit;
  final List<ZarCogsSaleLine> cogsSales;
  final ZarReportCompleteness completeness;
  final String? note;
}

class ZarBalanceSheetSectionRow {
  const ZarBalanceSheetSectionRow({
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

class ZarOffSheetItem {
  const ZarOffSheetItem({
    required this.kind,
    required this.personId,
    required this.assetKey,
    required this.quantity,
    required this.label,
  });

  final String kind;
  final String personId;
  final String assetKey;
  final String quantity;
  final String label;
}

class ZarBalanceSheetReport {
  const ZarBalanceSheetReport({
    required this.assets,
    required this.liabilities,
    required this.equity,
    required this.totalAssets,
    required this.totalLiabilities,
    required this.totalEquity,
    required this.difference,
    required this.offSheet,
    required this.completeness,
    this.note,
  });

  final List<ZarBalanceSheetSectionRow> assets;
  final List<ZarBalanceSheetSectionRow> liabilities;
  final List<ZarBalanceSheetSectionRow> equity;
  final BigInt totalAssets;
  final BigInt totalLiabilities;
  final BigInt totalEquity;
  final BigInt difference;
  final List<ZarOffSheetItem> offSheet;
  final ZarReportCompleteness completeness;
  final String? note;

  bool get isBalanced => difference == BigInt.zero;
}

class ZarTrialBalanceSixColumnRow {
  const ZarTrialBalanceSixColumnRow({
    required this.accountId,
    required this.code,
    required this.name,
    required this.openingDebit,
    required this.openingCredit,
    required this.periodDebit,
    required this.periodCredit,
    required this.closingDebit,
    required this.closingCredit,
    required this.unusualBalance,
  });

  final String accountId;
  final String code;
  final String name;
  final BigInt openingDebit;
  final BigInt openingCredit;
  final BigInt periodDebit;
  final BigInt periodCredit;
  final BigInt closingDebit;
  final BigInt closingCredit;
  final bool unusualBalance;
}

class ZarTrialBalanceSixColumnReport {
  const ZarTrialBalanceSixColumnReport({
    required this.rows,
    required this.totalOpeningDebit,
    required this.totalOpeningCredit,
    required this.totalPeriodDebit,
    required this.totalPeriodCredit,
    required this.totalClosingDebit,
    required this.totalClosingCredit,
    required this.completeness,
  });

  final List<ZarTrialBalanceSixColumnRow> rows;
  final BigInt totalOpeningDebit;
  final BigInt totalOpeningCredit;
  final BigInt totalPeriodDebit;
  final BigInt totalPeriodCredit;
  final BigInt totalClosingDebit;
  final BigInt totalClosingCredit;
  final ZarReportCompleteness completeness;

  bool get isBalanced =>
      totalClosingDebit == totalClosingCredit &&
      totalOpeningDebit == totalOpeningCredit;
}

class ZarGeneralJournalLine {
  const ZarGeneralJournalLine({
    required this.journalId,
    required this.documentNumber,
    required this.eventId,
    required this.effectiveAt,
    required this.accountId,
    required this.accountCode,
    required this.accountName,
    required this.debitToman,
    required this.creditToman,
    this.memo,
    this.createdAt,
    this.actorId,
    this.personId,
    this.reversesJournalId,
  });

  final String journalId;
  final String documentNumber;
  final String eventId;
  final DateTime effectiveAt;
  final String accountId;
  final String accountCode;
  final String accountName;
  final BigInt debitToman;
  final BigInt creditToman;
  final String? memo;
  final DateTime? createdAt;
  final String? actorId;
  final String? personId;
  final String? reversesJournalId;
}

class ZarGeneralJournalReport {
  const ZarGeneralJournalReport({
    required this.lines,
    required this.completeness,
  });

  final List<ZarGeneralJournalLine> lines;
  final ZarReportCompleteness completeness;
}

class ZarGeneralLedgerLine {
  const ZarGeneralLedgerLine({
    required this.journalId,
    required this.documentNumber,
    required this.eventId,
    required this.effectiveAt,
    required this.debitToman,
    required this.creditToman,
    required this.runningBalanceToman,
    this.memo,
  });

  final String journalId;
  final String documentNumber;
  final String eventId;
  final DateTime effectiveAt;
  final BigInt debitToman;
  final BigInt creditToman;
  final BigInt runningBalanceToman;
  final String? memo;
}

class ZarGeneralLedgerAccount {
  const ZarGeneralLedgerAccount({
    required this.accountId,
    required this.code,
    required this.name,
    required this.lines,
    required this.closingBalanceToman,
    this.isRollup = false,
  });

  final String accountId;
  final String code;
  final String name;
  final List<ZarGeneralLedgerLine> lines;
  final BigInt closingBalanceToman;

  /// Parent total of posting descendants. Not a second posting and not part of
  /// the trial-balance footings.
  final bool isRollup;
}

class ZarGeneralLedgerReport {
  const ZarGeneralLedgerReport({
    required this.accounts,
    required this.completeness,
  });

  final List<ZarGeneralLedgerAccount> accounts;
  final ZarReportCompleteness completeness;
}

class ZarSubsidiaryLedgerLine {
  const ZarSubsidiaryLedgerLine({
    required this.personId,
    required this.assetKey,
    required this.direction,
    required this.economicKind,
    required this.quantity,
    required this.obligationId,
  });

  final String personId;
  final String assetKey;
  final String direction;
  final String economicKind;
  final String quantity;
  final String obligationId;
}

class ZarSubsidiaryLedgerReport {
  const ZarSubsidiaryLedgerReport({
    required this.lines,
    required this.arControlToman,
    required this.apControlToman,
    required this.subsidiaryArToman,
    required this.subsidiaryApToman,
    required this.reconciled,
    required this.completeness,
  });

  final List<ZarSubsidiaryLedgerLine> lines;
  final BigInt arControlToman;
  final BigInt apControlToman;
  final BigInt subsidiaryArToman;
  final BigInt subsidiaryApToman;
  final bool reconciled;
  final ZarReportCompleteness completeness;
}

class ZarCashFlowLine {
  const ZarCashFlowLine({
    required this.eventId,
    required this.economicType,
    required this.section,
    required this.amountToman,
    required this.label,
  });

  final String eventId;
  final ZarSettlementEconomicType economicType;
  final ZarCashFlowSection section;
  final BigInt amountToman;
  final String label;
}

class ZarCashFlowReport {
  const ZarCashFlowReport({
    required this.operating,
    required this.investing,
    required this.financing,
    required this.netMovement,
    required this.openingCash,
    required this.closingCash,
    required this.transferEliminated,
    required this.lines,
    required this.completeness,
    this.note,
  });

  final BigInt operating;
  final BigInt investing;
  final BigInt financing;
  final BigInt netMovement;
  final BigInt openingCash;
  final BigInt closingCash;
  final BigInt transferEliminated;
  final List<ZarCashFlowLine> lines;
  final ZarReportCompleteness completeness;
  final String? note;
}

class ZarInventoryValuationRow {
  const ZarInventoryValuationRow({
    required this.asset,
    required this.ownedQuantity,
    required this.custodyQuantity,
    required this.carryingCostToman,
    required this.weightedAverageUnitCost,
    this.carryingAvailable = true,
    this.marketUnitPriceToman,
    this.marketValueToman,
    this.unrealizedDifferenceToman,
  });

  final ZarAssetIdentity asset;
  final String ownedQuantity;
  final String custodyQuantity;
  /// Null/zero with [carryingAvailable]=false means historical cost unavailable.
  final BigInt carryingCostToman;
  final bool carryingAvailable;
  final BigInt? weightedAverageUnitCost;
  final BigInt? marketUnitPriceToman;
  final BigInt? marketValueToman;
  final BigInt? unrealizedDifferenceToman;
}

class ZarInventoryValuationReport {
  const ZarInventoryValuationReport({
    required this.rows,
    required this.completeness,
    this.note,
  });

  final List<ZarInventoryValuationRow> rows;
  final ZarReportCompleteness completeness;
  final String? note;
}

/// One control-account comparison. [available] false means the figure is
/// unknown; a zero amount is not used in its place.
class ZarControlReconciliationPair {
  const ZarControlReconciliationPair({
    required this.name,
    required this.generalLedgerToman,
    required this.subledgerToman,
    required this.matched,
    required this.available,
    this.differenceToman,
    this.noteFa,
  });

  final String name;
  final BigInt? generalLedgerToman;
  final BigInt? subledgerToman;
  final bool matched;
  final bool available;

  /// General ledger minus subledger when both amounts are known.
  final BigInt? differenceToman;
  final String? noteFa;
}

class ZarInventoryReconciliationRow {
  const ZarInventoryReconciliationRow({
    required this.assetKey,
    required this.ownedQuantity,
    required this.quantityMatched,
    required this.carryingAvailable,
    required this.contaminated,
  });

  final String assetKey;
  final String ownedQuantity;
  final bool quantityMatched;
  final bool carryingAvailable;
  final bool contaminated;
}

/// Subledger integrity is separate from a balanced trial balance.
class ZarControlReconciliationReport {
  const ZarControlReconciliationReport({
    required this.pairs,
    required this.inventory,
    required this.trialBalanceBalanced,
    required this.subledgersReconciled,
    required this.completeness,
    this.note,
  });

  final List<ZarControlReconciliationPair> pairs;
  final List<ZarInventoryReconciliationRow> inventory;
  final bool trialBalanceBalanced;
  final bool subledgersReconciled;
  final ZarReportCompleteness completeness;
  final String? note;
}
