# Titan Gold — P5 Financial Reporting End Report

**Date:** 2026-12-08  
**Branch:** `feature/p5-financial-reporting`  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/187  
**Base:** `feature/unified-accounting-foundation` (PR #186 left untouched)  
**Baseline SHA:** `de83806cfa562537fcf538e68ea476c6258cfbf4`  
**Head tip:** updated on each docs/CI commit on this branch  
**No merge / no force push / no production deploy / no PocketBase prod migration.**

## Verdict

P5 reporting & capital management implemented on the **existing** accounting engine (no parallel ledger). Mandatory numerical Expected Values pass in `zar_accounting_p5_acceptance_scenario_test.dart`. Draft PR opened for CI review.

## Architectural locks observed

1. Single engine: `ZarAccountingReports` / `ZarReportingEngine` over `ZarAccountingLedgerStore`.
2. Definitive reports use posted + `isDefinitiveEvent` only; provisional incompleteness is labeled.
3. Owner contribution → capital; withdrawal → drawings (never revenue/expense); Dart + PB parity.
4. Delivery revenue routed by asset (4100 gold / 4200 silver / 4300 coin / 4400 FX).
5. Market rates: local DDL schema **4** `zar_acct_market_rates`; quote changes never post journals.
6. Four capital concepts kept independent: registered capital, book equity, market net worth, gold-equivalent.
7. COGS completeness checked **per sale event**, not only totals.
8. Simple Mode cards use the same report objects; Professional requires `canViewProfessionalReports` **and** `professionalUiSurfacesEnabled` — mode is not a permission substitute; Simple does not depend on Pro UI flag.
9. Dual ops/accounting period locks remain documented; reports do not silently rewrite history.

## Numerical acceptance matrix (Expected = Actual)

| Metric | Expected | Actual |
| --- | ---: | ---: |
| Gold qty | 120g | 120 |
| Gold carrying | 1,280,000,000 | 1,280,000,000 |
| Cash | 570,000,000 | 570,000,000 |
| AR | 240,000,000 | 240,000,000 |
| Total assets | 2,090,000,000 | 2,090,000,000 |
| Customer deposit liability | 50,000,000 | 50,000,000 |
| Revenue | 390,000,000 | 390,000,000 |
| COGS | 320,000,000 | 320,000,000 |
| Gross profit | 70,000,000 | 70,000,000 |
| Operating expenses | 20,000,000 | 20,000,000 |
| Net profit | 50,000,000 | 50,000,000 |
| Closing equity | 2,040,000,000 | 2,040,000,000 |
| BS difference | 0 | 0 |
| Operating CF (deposit=ops) | -420,000,000 | -420,000,000 |
| Financing CF | -10,000,000 | -10,000,000 |
| Net cash movement | -430,000,000 | -430,000,000 |
| Transfer impact | 0 (elim 50M) | 0 / elim 50M |
| Gold market value @12M/g | 1,440,000,000 | 1,440,000,000 |
| Unrealized gap | 160,000,000 | 160,000,000 |
| Market net worth | 2,200,000,000 | 2,200,000,000 |
| Book equity gold-eq | 170g | 170 |
| Market NW gold-eq | ~183.333g | starts with 183.333 |
| Journals after rate quote | unchanged | unchanged |

## Commits (P5 delta)

1. `a672ca9` — contribution/withdrawal + asset-aware revenue (Dart/PB)
2. `dfd49cb` — reporting engine + acceptance scenario
3. `2fff330` — capital concepts + market-rate DDL schema 4
4. `12f40e7` — Simple/Pro hub, CSV/PDF, permission gates
5. `d485eef` — edge-case tests

## Limitations (not asserted)

- Iranian tax / regulatory compliance
- FX revaluation journals / inflation accounting
- Automatic mark-to-market P&L
- Full P6 visual redesign (blueprint only)
- Production server migration for market rates (local-only by design)

## Period-lock note

Ops `zar_periods` and accounting `zar_acct_periods` remain dual. P5 reports respect accounting definitive filters; they do not accept unauthorized posts into a locked accounting period and do not silently rewrite historical report numbers when locks diverge — operators must treat dual locks as an explicit ops concern.

## Test evidence (local)

- `flutter test test/accounting/zar_accounting_p5_acceptance_scenario_test.dart`
- `flutter test test/accounting/zar_accounting_p5_capital_revenue_test.dart`
- `flutter test test/accounting/zar_accounting_p5_edge_cases_test.dart`
- `flutter test test/features/financial_reports_hub_screen_test.dart`
- Full `flutter analyze --no-fatal-infos` + `flutter test` recorded on tip after docs/CI pass

## Out of scope (honored)

No ZIP pack, no merge to foundation/master, no force push, no production deployment, no P6 implementation.
