/// Industry-adaptive experience enums (independent of accounting policy).
library;

/// Axis B — business activity modules a shop may enable.
enum ZarBusinessActivity {
  currencyFx,
  meltedGold,
  manufacturedGold,
  jewelry,
  silver,
  coinsBars,
  mixed,
  custom,
}

/// Readiness of a product capability for UI exposure.
enum ZarCapabilityReadiness {
  /// Implemented enough for experimental / P1 paths.
  ready,

  /// Specced for roadmap; must not appear as a finished product surface.
  undeveloped,

  /// Planned jewelry module (and similar) — hidden from "ready" UX.
  roadmap,
}

/// Fields that adaptive trade forms may show or hide.
enum ZarTradeFormField {
  currencyCode,
  fxBuyRate,
  fxSellRate,
  goldFineness,
  goldWeight,
  goldQuote,
  pricePerGram,
  equivalent750,
  jewelryPieceId,
  jewelryGrossWeight,
  jewelryNetMetalWeight,
  jewelryStone,
  jewelryWage,
  silverFineness,
  silverWeight,
  coinType,
  coinCount,
  coinIdentity,
  unitPriceToman,
  cashToman,
  person,
  cashbox,
}

/// Specialized report kinds gated by readiness + profile.
enum ZarAdaptiveReportKind {
  fxPerformance,
  personFxBalances,
  goldInventoryByFineness,
  goldCapitalEquivalent,
  goldTradePerformance,
  jewelryPiecesInventory,
  silverTradePerformance,
  coinInventoryCost,
  trialBalance,
  incomeStatement,
  cashboxBalances,
  personReceivablePayable,
}
