# E0 Architecture deep-dive (post-matrix evidence)

**Source:** independent explore pass after initial E0 publish — evidence only, **NOT ACCEPTED**  
**Related:** `E0-ENGINEERING-AUDIT-2026-12-10.md` §2 · Engineering-First ADR §3  
**Explore agent:** [Architecture audit](1e7c180d-04c5-4b84-9a97-b7b84707dbfc)

## Flag reality

Default `ZarAccountingFeatureFlags`: `foundationEnabled = false`, `legacyTradeWritersActive = true` → dual-path risk is **live**, not historical-only.

## Layer inversion (domain → application)

| Path | Issue |
| --- | --- |
| `lib/domain/accounting/zar_canonical_customer_balance.dart` | Domain imports application DTO / `customer_operational_balance_projector` |
| `lib/domain/accounting/zar_canonical_cash_projector.dart` | Domain builds `ZarCashProjection` from application module |

## Presentation / shell financial semantics

| Path | Issue |
| --- | --- |
| `repository_phase_a2_app_v2.dart` (~3k LOC) | Dual balance/cash projector switch; hard-coded account codes `1500`/`2100`; constructs `ZarAccountingReports` for home KPI |
| `financial_reports_hub_screen.dart` | UI owns report façade; ad-hoc cash approx (`code.startsWith('11')`) |
| `person_list_card.dart` / `operational_people_screen.dart` | UI nets receivable−payable for status/sort |
| `payment_allocation_sheet.dart` | Allocation sum vs source validated in sheet (business rule in UI) |
| `zar_quick_add_canonical_bridge.dart` | Persian UI op strings + heuristics inside domain bridge |

## Parallel engines

| Client | Server |
| --- | --- |
| `zar_post_accounting_event.dart` (~2100 LOC) | `server/pb_hooks/zar_accounting.js` (+ math/routes) |

PB strips client journals / fingerprints — intentional boundary — but **fixture lockstep Dart↔PB** not evidenced as continuous gate.

## Exact-arithmetic slip

`zar_reporting_engine.dart` P&L `grossMarginPercent` uses `toDouble()` ratio — display-only today; must not feed decisions/exports.

## Good contrasts (retain)

- Screens generally do **not** construct `ZarJournalEntry` / lines directly.
- `ZarCanonicalLiveWriter` + `runAtomic` ops+accounting+outbox.
- `assertWriterConfigurationLegal` dual-write guard.
- Exact money types / Persian formatters document no float conversion for amounts.

## Suggested E1 sub-packages (proposal only)

| ID | Focus |
| --- | --- |
| E1-A | Typed use-case contracts out of shell/bridge |
| E1-B | Fix domain←application DTO ownership |
| E1-C | Single reader path when foundation on |
| E1-D | Report façade: UI consumes read models only |
| E1-E | Shared economic-command Dart↔PB parity harness |
| E1-F | Remove float from money-derived metrics |

Owner approval required before any package starts.
