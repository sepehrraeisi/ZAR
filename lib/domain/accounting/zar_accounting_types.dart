/// Foundation enums for the unified accounting engine (P1).
library;

/// Double-entry account classification.
enum ZarAccountType {
  asset,
  liability,
  equity,
  revenue,
  cogs,
  expense,
  otherGainLoss,
}

enum ZarNormalBalance { debit, credit }

enum ZarJournalStatus { draft, posted, reversed }

/// Explicit economics of a settlement / cash movement — never inferred from
/// open→completed alone.
enum ZarSettlementEconomicType {
  collection,
  deposit,
  /// Pay down a recognized payable / deliver-TOMAN obligation (not a deposit).
  payablePayment,
  delivery,
  tradeAgreement,
  /// Customer pays before control transfer on a sell (not revenue).
  customerAdvance,
  /// Shop pays before control transfer on a buy (not AP).
  supplierPrepayment,
  /// Refund of customer deposit liability.
  depositRefund,
  /// Lab/fixture: seed owned inventory with known historical cost.
  openingInventory,
  expense,
  transfer,
  opening,
  contribution,
  withdrawal,
  adjustment,
  /// Physical return of a prior sale, valued from that sale's own cost evidence.
  saleReturn,
  /// Physical return of a prior purchase, valued from that purchase's own cost.
  purchaseReturn,
  /// Close a completely unfulfilled executory agreement. No inventory or P&L.
  agreementCancellation,
  /// Authorized non-subledger journal. Cannot move inventory, cash, or persons.
  manualJournal,
  other,
  /// Opening recognized receivable. Not revenue.
  openingReceivable,
  /// Opening recognized payable. Not expense.
  openingPayable,
  /// E2-C4 isolated DEV/LAB no-loss physical fineness transformation.
  physicalTransformation,
  /// E2-C4 isolated DEV/LAB reversal of an eligible no-loss transformation.
  physicalTransformationReversal,
  /// E2-H bounded DEV: register a Toman bank account identity.
  bankAccountRegister,
  /// E2-H bounded DEV: seed confirmed bank funds against opening equity.
  bankOpening,
  /// E2-H bounded DEV: debit source and credit funds-in-transit.
  bankTransferInitiate,
  /// E2-H bounded DEV: confirm destination settlement from transit.
  bankTransferConfirm,
  /// E2-H bounded DEV: verified source return or post-confirm reversal.
  bankTransferReturn,
  /// E2-H bounded DEV: accepted POS capture reclassifies allocated AR.
  posCapture,
  /// E2-H bounded DEV: confirmed POS bank settlement with separate fee.
  posSettlement,
  /// E2-H bounded DEV: linked cancellation of an accepted unsettled capture.
  posCancel,
  /// E2-H bounded DEV: receive a whole check against recognized AR.
  checkReceive,
  /// E2-H bounded DEV: issue a whole check against recognized AP.
  checkIssue,
  /// E2-H bounded DEV: informational presentation; no financial posting.
  checkPresent,
  /// E2-H bounded DEV: confirmed bank collection of a received check.
  checkCollect,
  /// E2-H bounded DEV: confirmed bank payment of an issued check.
  checkPay,
  /// E2-H bounded DEV: cancel/return before clearance.
  checkCancel,
  /// E2-H bounded DEV: return after clearance with verified bank evidence.
  checkReturn,
  /// E2-TX-16 bounded DEV: sealed FX-vs-Toman-AR agreement; no journal.
  fxArConversionAgreement,
  /// E2-TX-16 bounded DEV: confirmed FX receipt (optional mixed Toman cash).
  fxArConversionReceipt,
  /// E2-TX-16 bounded DEV: linked original-cost reverse of an FX receipt.
  fxArConversionReceiptReversal,
}

/// Economic origin of an obligation — drives offset accounts (never client bool).
enum ZarObligationEconomicKind {
  /// Executory trade commitment (no GL AR/AP yet).
  executoryTrade,
  /// Recognized accounts receivable.
  recognizedReceivable,
  /// Recognized accounts payable.
  recognizedPayable,
  /// Cash received before revenue recognition.
  customerAdvance,
  /// Cash paid before inventory recognition.
  supplierPrepayment,
  /// Customer deposit liability.
  customerDeposit,
  /// Custody/consignment (non-owned).
  custody,
}

enum ZarOwnershipKind { owned, consignment }

enum ZarObligationDirection {
  /// Counterparty owes the shop (receivable).
  receive,

  /// Shop owes the counterparty (payable).
  deliver,
}

enum ZarAccountingUiMode { simple, professional }

enum ZarReportCompleteness { complete, incomplete, notApplicable }

/// Which ledger effects a report or balance query may include.
///
/// [confirmed] — server-acknowledged only (definitive financial reports).
/// [operational] — confirmed + provisional offline posts (day-to-day balances).
/// Rejected/conflict/missing sync status are never included in either scope.
enum ZarAccountingEffectScope { confirmed, operational }

/// Stable system roles — posting logic binds to these, not editable names/codes.
abstract final class ZarAccountSystemRole {
  static const cashControl = 'cash_control';
  static const cashboxPrefix = 'cashbox:';
  static const capital = 'capital';
  static const drawings = 'drawings';
  static const retainedEarnings = 'retained_earnings';
  static const arControl = 'ar_control';
  static const apControl = 'ap_control';
  static const customerDeposits = 'customer_deposits';
  /// Advances received before sale recognition (unearned).
  static const customerAdvances = 'customer_advances';
  /// Advances paid on unfulfilled purchases (not recognized AP).
  static const supplierAdvances = 'supplier_advances';
  static const openingEquity = 'opening_equity';
  static const expenseOperating = 'expense_operating';
  static const revenueSales = 'revenue_sales';
  /// Contra-revenue for a linked sale return. Not a manual-journal bypass.
  static const salesReturns = 'sales_returns';
  static const cogs = 'cogs';
  static const inventoryGold = 'inventory_gold';
  /// Homogeneous FX inventory / trade position (managerial historical cost).
  static const inventoryFx = 'inventory_fx';
  /// Catalogued coin-piece inventory. Mapped to CoA 1420, never 1400.
  static const inventoryCoin = 'inventory_coin';
  /// Weight-metal silver inventory. Mapped to CoA 1410, never 1400.
  static const inventorySilver = 'inventory_silver';
  /// Unique jewelry-piece inventory. Mapped to CoA 1430, never 1400/1410/1420.
  static const inventoryJewelry = 'inventory_jewelry';
  /// Dedicated jewelry sales revenue. Mapped to CoA 4600, never 4100/4400/4500.
  static const revenueJewelry = 'revenue_jewelry';
  /// Manufactured wage income. Mapped to CoA 4500 only after workspace-safe validation.
  static const revenueWage = 'revenue_wage';
  /// E2-H bank control. Mapped to CoA 1200 only when compatible.
  static const bankControl = 'bank_control';
  static const bankPrefix = 'bank:';
  static const fundsInTransit = 'funds_in_transit';
  static const posClearing = 'pos_clearing';
  static const notesReceivable = 'notes_receivable';
  static const notesPayable = 'notes_payable';
  static const merchantFeeExpense = 'merchant_fee_expense';

  static String cashbox(String cashboxId) => '$cashboxPrefix$cashboxId';
  static String bank(String bankAccountId) => '$bankPrefix$bankAccountId';
}
