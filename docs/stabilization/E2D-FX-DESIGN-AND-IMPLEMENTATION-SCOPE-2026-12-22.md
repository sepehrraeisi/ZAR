# E2-D — Foreign Exchange Design and Implementation Scope

**Package status:** **E2-D — DESIGN/SCOPE PREPARATION — IMPLEMENTATION NOT AUTHORIZED**  
**Date:** 2026-12-22  
**This document:** one consolidated proposed design and implementation scope for independent review and separate owner authorization. It is **not** implementation, **not** acceptance, and **not** a merge/production authorization.  
**Dependencies now closed at DEV scope:** E1-A…E1-C5, E2-A, E2-B1…B5, E2-C1…C3 **ACCEPTED — DEV SCOPE ONLY**; E2-C4 **ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY**; E2-C5 **ACCEPTED — BOUNDED DEV SCOPE ONLY** (engineering `90d969819c337b46c73c089e4b69aecdf557d84b`; review `6464261629`; evidence `bce3da6f3ffb5b37876ac82cc201e38ab651087c`; pointer `15a6cbf77641e700711b97d5e6598153c09d4080`; closure recording `973dcfb37cdbbeddd230c01f3fff24634bb46541`).  
**Authoritative FX contracts:** `docs/product/TITAN-GOLD-REQUIREMENTS.csv` FX-01…FX-04; `docs/product/TITAN-GOLD-MASTER-HANDOFF.md` §§2.1, 2.2, T01, T05, T06, T08, T09; E2 proposal E2-D row.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **FX-01**, **FX-02**, **FX-03**.  
**Policy / decision (not closed by E2-D):** **FX-04**, **ACC-20**, **ACC-21**.  
**Coordination / preservation:** **ACC-03/12/13/15/16/17**, **ACC-22/23/24**, **TX-01…09**, **RPT-09**, **CAP-05**, **PRD-04/07/09**, **MIX-01**.  
**Remain product-incomplete / open:** **FX-01/02/03** remain **PARTIAL** until a later authorized package is independently accepted; **TX-16** remains **PLANNED**; **RPT-14**, **GATE-05** product, **GATE-06**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

---

## 1. Original requirement definitions

| ID | Original requirement | Original acceptance criteria | InitialStatus |
| --- | --- | --- | --- |
| **FX-01** | ارز مستقل، فقط USD یا چند ارز | ۵ مسیر؛ dashboard و فرم USD-only بدون طلا؛ EUR/AED/TRY/GBP/CAD/custom | PARTIAL |
| **FX-02** | هویت و دقت مستقل هر ارز | T05؛ نرخ و scale، خرید/فروش، هر ارز cost pool جدا؛ ارز مفقود رد | PARTIAL |
| **FX-03** | نرخ دوطرفه، spread، کارمزد، تبدیل | تعریف margin مدیریتی، نرخ/زمان، تبدیل معتبر، لاگ رویداد | PARTIAL |
| **FX-04** | سیاست رسمی FX و تسعیر | IAS21 و سیاست محلی متخصص؛ margin مدیریتی با P&L رسمی اشتباه نشود | DECISION |

E2-D may contribute bounded DEV evidence to FX-01/02/03. It must not mark those IDs product-complete, and it must not close FX-04.

Master-handoff FX industry row (not a substitute for the register): cashboxes and balances per currency and Toman; buy/sell rates; FX obligations; USD/EUR/AED/TRY/GBP/CAD and custom currency; valid scale; buy/sell/convert with two real identities; receipt/payment; fee; per-currency performance, managerial spread/margin and historical trade cost; official translation/reporting separate and policy-gated.

---

## 2. Purpose and boundary

E2-D is the FX **engineering integration** of the five market paths on the **existing** canonical engine:

1. Dashboard  
2. Cashbox / inventory  
3. Purchase  
4. Sale  
5. Reports  

The old UI remains a **functional harness**. Presence of a card, button, widget, feature-registry `ready` flag, or green CI is not path completion. Final professional UI/UX stays in later page-by-page design (`GATE-06` open; P6.2 rejected).

E2-D does **not**:

- reopen accepted E1, E2-A, E2-B, E2-C1–C5 packages without a concrete regression;
- invent a second ledger, writer, reporting engine, or cost engine;
- invent IAS 21 / local official FX translation, period-end revaluation, inflation/NRV, or official FX P&L;
- treat managerial FX margin as official profit;
- migrate Toman to Rial;
- close RPT-14, E3, GATE-06, product GATE-05, TX-16, or product FX-01/02/03;
- authorize remittance/حواله as a new product instrument unless later separately scoped (Iran-market research hypothesis only);
- implement bank/POS/check (`TX-17` / `TX-18`).

Simple and Professional modes must use **identical** canonical accounting authority. Mode, profile, theme, or widget order posts zero financial events.

---

## 3. Existing implementation versus actual gaps

Audit of current source at accepted C5 engineering SHA `90d9698…`. This is **not** E2-D completion.

| Area | Reusable now | Actual gap for E2-D |
| --- | --- | --- |
| **Identity / scale** | `ZarAssetIdentity.currency`; `ZarAmountParser.currency`; USD `100.25` accepted, `100.251` rejected; missing/untrusted currency fail-closed in `zar_asset_posting_validation.dart` | Five-path FX fixtures must prove native scale on dashboard/cashbox/person/reports, not only parser tests |
| **Industry profile** | `ZarWorkspaceCapabilities.currencyUsdOnly()`; mixed USD+gold factories; E2-A disable-EUR-keep-history; adaptive USD-only form hides gold fields | Five FX paths not independently accepted; FX reports `fxPerformance` / `personFxBalances` remain **undeveloped** while `currencyFx` activity is marked **ready** — readiness flag is not capability completion |
| **Catalog** | `currency_catalog_screen.dart` + `zar_currency_catalog_test.dart`; custom currency types | Catalog presence ≠ five-path trading/reporting |
| **Canonical writer** | `ZarFinancialCommands` → `ZarCanonicalLiveWriter.postTradeAgreement` / `postDelivery` / Toman `postCollection` / `postPayablePayment`; FX inventory role `inventoryFx`; FX revenue `acct-4400` | Trade agreement is Toman-consideration. Native FX collection currently fail-closed in `_assertCollectionTarget` (`currency:TOMAN` only). T01 native `1000 USD → 400 → 600 → 0` is **not** fixture-proven on the live command path |
| **Cost basis** | Existing moving-weighted-average layer for homogeneous assets including USD; FX opening/delivery reuse `meltedGoldCostMethod` machinery; P3C T05 lab: USD **600**, cash **44M**, carrying **60M**, COGS **40M**, revenue **44M** on `acct-4400` | T05 is a lab writer fixture, not a five-path E2-D package. Managerial margin **4M** is commented, not asserted as a named managerial figure distinct from official P&L. No second cost engine is permitted |
| **Cashboxes** | Multi-asset physical transfer already special-cases non-Toman identities; T06 gold transfer oracle exists | USD/EUR cashbox transfer, oversell-from-empty-cashbox reject, and mixed gold+FX cashbox five-path readers are not an accepted E2-D package |
| **Person obligations** | `ZarCustomerCurrencyPosition`; E2-A EUR partial sale/delivery oracles | Native FX person balances are not the same as Toman AR/AP. Home/cash/person summary paths remain Toman-centric in several `ZarFinancialQueries` readers |
| **Rates** | `ZarMarketRateQuote` identity/source/timestamp; future quotes rejected; missing quote → unavailable, not book substitution; display conversion posts nothing | Quote selection is gold-750 specialized. Buy vs sell direction, quotation precision, and FX board source/timestamp are not a proven FX command/read contract. No freshness TTL is defined (do not invent one) |
| **Spread / fee / conversion** | Two-way rate **fields** exist on adaptive FX forms | No dedicated fee command/account path found. Currency-to-currency conversion is not a canonical event. **TX-16** remains PLANNED. E2-D must not invent conversion posting rules without explicit two-identity evidence and, where policy is required, owner/specialist approval |
| **Reports** | `ZarReportingEngine`; book vs market capital reports; confirmed/operational scopes; historical cutoff; CAP-05 missing quote honesty | FX performance and person-FX reports undeveloped. Book carrying must remain historical cost; market value is display-only |
| **Durability / sync** | SQLite accounting repo; PB CAS writes; E1-C5 Dart/PB parity; C5 F9 HTTP recovery pattern | No dedicated FX five-path recovery/parity suite. Shared PB industry config remains E3 |
| **Simple / Professional** | Mode toggle is preference-only | Must prove identical T05 / native FX figures in both modes |

`ZarFeatureRegistry.currencyFx = ready` is **not** E2-D or product completion.

---

## 4. Proposed engineering contract (when later authorized)

Reuse `ZarFinancialCommands`, canonical writer, SQLite/PB adapters, `ZarReportingEngine`, existing MWA cost layers, E2-A eligibility, and existing reversal/period-lock/idempotency. Do not add a second engine.

### A. Native identities and quantities (FX-01 / FX-02 / ACC-03 / ACC-13)

- Every foreign-currency quantity is an exact decimal string on `currency:<ISO>`, with that currency’s configured scale.
- `currency:TOMAN` remains integer scale 0 and the permanent monetary authority.
- USD `100.25` is exact. Extra scale, zero, negative, unknown, missing, or unconfigured currency is rejected with zero durable delta.
- USD and EUR (and any other enabled currency) keep **independent** cost pools. No silent merge into gold, silver, or another currency.
- Disabled currency with remaining inventory preserves records, inventory, obligations, and reports (T05 profile-change witness).

### B. Five paths (FX-01)

**Dashboard.** Per-currency owned quantity, Toman cash, native FX person obligations, unfulfilled trade obligations, buy/sell rate with source/timestamp when shown. USD-only workspace shows no gold fineness/quote/wage fields. Missing quantity/cost/rate is unavailable, not zero.

**Cashbox / inventory.** Multi-currency cashboxes; physical/owned/custody distinction where the existing engine already records it; transfer of USD/EUR/Toman without P&L; sale from a cashbox that lacks owned quantity rejected.

**Purchase.** Agreement creates native FX receive obligation and Toman pay obligation; no inventory/P&L JE until control transfer. Partial receipt and partial Toman payment follow existing T02-style independence. Payment before receipt remains supplier advance.

**Sale.** Delivery of native FX allocates that currency’s historical WAC/COGS; Toman collection reduces recognized AR without second revenue. Partial delivery and partial collection stay independent.

**Reports.** One engine: per-currency inventory, historical carrying, WAC, realized managerial margin, person native balances, confirmed vs operational, historical cutoff, completeness. RPT-14 professional pages remain out of scope.

### C. Rates, spread, fees, conversion (FX-03)

Implementable without inventing FX-04:

- Persist agreed trade rate as exact Toman consideration ÷ exact native quantity, with direction (buy vs sell), source, and timestamp of the **trade**, distinct from later market quotes.
- Two-way board quotes are managerial display; they never auto-post journals, COGS, or profit.
- Managerial margin for T05 = sale proceeds − allocated historical cost = **4,000,000** Toman, labeled managerial, never official FX P&L.
- Spread is the difference between recorded buy-side and sell-side agreed rates on identified trades; it is not a silent equity plug.

Requires owner/specialist decision before official recognition (see §6):

- Fee/commission classification (reduce consideration vs separate expense vs other).
- Currency-to-currency conversion accounting beyond two explicit identities and a logged agreed rate. Bounded DEV conversion, if later authorized, must use two real identities, no implicit netting, and a logged event. Gold↔FX conversion remains **TX-16**.
- Official translation, closing rate, and statutory FX gain/loss (**FX-04 / ACC-21**).

### D. Book versus market; confirmed versus operational; cutoff

- Book value = historical carrying from cost layers / journals.
- Market value requires a compatible quote for the exact identity, `quotedAt` ≤ as-of, and never replaces missing carrying.
- Confirmed vs operational scopes follow ACC-23. Pending FX collection does not enter confirmed cash/obligation figures.
- Settlement after cutoff leaves historical native or Toman obligations open (ACC-24). Degraded/unknown is not a complete confirmed report.

### E. Reversals, period lock, idempotency, audit

Reuse E1-C3: linked reversals, original-cost returns, period lock, immutable events, audit actor/time. Duplicate idempotency key with identical payload → +0 events. Period-locked FX posting rejected with zero durable delta.

### F. SQLite, PocketBase, recovery

Local-first SQLite durability; one outbox row per fresh accepted event; workspace isolation; exact hydration; interrupted POST / remap / reopen recovery patterned on accepted C5 F9, without claiming F16. Shared PB industry-profile CAS remains E3 and is not an E2-D claim.

### G. Mixed workspaces and modes

USD + melted gold keep independent identities, quantities, and cost pools. Simple and Professional show the same T05 and native-obligation figures. Profile disable of EUR with remaining EUR inventory preserves history.

---

## 5. Numerical witnesses (independent oracles; preserve literals)

Do not rewrite T05, T01, T06, T08, USD `100.25`, or E2-A EUR partial literals.

| ID | Witness | Independent expected |
| --- | --- | --- |
| **T05** | USD-only; cash opening **100,000,000**; buy **1000 USD** @ **100,000** Toman and full delivery/payment; sell **400** @ **110,000** and full receipt | USD **600**; cash **44,000,000**; historical carrying **60,000,000**; allocated cost **40,000,000**; managerial margin **4,000,000**. Official FX profit requires policy and is **not** claimed |
| **T05 scale** | USD `100.25` | Exact quantity preserved. `100.251` rejected |
| **T05 pools** | EUR pool independent of USD | EUR quantity/carrying unchanged by USD trades |
| **T05 missing** | Missing/unconfigured currency | Reject; durable state unchanged |
| **T05 profile** | USD-only form | No gold fineness/quote/wage fields |
| **T05 disable** | Disable EUR with remaining **EUR 1000** | Records/inventory/obligations preserved; new EUR trading denied |
| **T01 native FX** | Native obligation **1000 USD** → receive **400** → remaining **600** → receive **600** | Remaining **0**. Toman collection against USD obligation rejected unless a later authorized native path records the USD receipt itself |
| **T05 partial delivery** | After buy **1000** / **100,000,000**, receive **400** only | Owned USD **400**; remaining receive obligation **600**; carrying **40,000,000** if full agreed consideration is allocated proportionally under existing ACC-17 rules; unpaid remainder stays independent of unreceived quantity |
| **T05 partial collection** | After T05 sale delivery of **400** for **44,000,000**, collect **20,000,000** | AR **24,000,000**; revenue/COGS unchanged on collection; USD still **600** |
| **E2-A EUR partial** | Opening EUR **500** / **30,000,000**; sell **50** @ **3,500,000**; deliver **20** | Remaining delivery **30**; owned EUR **450**; carrying **27,000,000**; COGS **3,000,000**; managerial GP **500,000** |
| **T06 FX transfer** | Transfer USD between cashboxes | Entity USD total, carrying, person balances, and profit unchanged |
| **ACC-22** | Same scope on Home/Cashbox/Person/Report | Identical native FX and Toman figures |
| **ACC-23** | Confirmed vs pending FX collection | Pending does not change confirmed figures; missing status fail-closed |
| **ACC-24** | Native or Toman settlement after cutoff | Historical obligation remains open at cutoff; degraded report not definitive |
| **Book vs market** | T05 remaining USD **600** / carrying **60,000,000**; board quote **110,000** | Book **60,000,000**; market display **66,000,000**; journals/COGS/profit unchanged. Missing quote → market unavailable, book remains |
| **T08 historical UAT** | Mixed gold + USD UAT literals in master handoff | Re-verify on the authorized package; do not alter recorded expected cash **57,774,000**, gold **33g**, USD **100**, USD carrying **30,033,334**, COGS USD **15,016,666**, GP USD **483,334** unless a concrete engine defect is independently proven |

### Negative cases

- Over-delivery, over-collection, over-payment, wrong person/workspace/cashbox/currency.
- Cross-pool delivery (USD obligation fulfilled from EUR stock).
- Implicit USD→Toman or USD→EUR netting.
- Missing cost on sale → incomplete/reject; **not** GP 0.
- Future-dated or identity-mismatched quote used as market value.
- Disabled currency new trade.
- Period-locked FX post.
- Duplicate idempotency key with a **different** payload.
- Simple/Pro mode switch that changes any T05 figure.

### Recovery cases

- Crash after commit before ack; identical replay → +0 events / +0 outbox.
- SQLite reopen after T05: USD **600**, cash **44,000,000**, carrying **60,000,000**.
- HTTP pending outbox drain + identity remap; duplicate effects **0**.
- Malformed snapshot → degraded, valid data preserved.
- Live backup drain SKIP is **not PASS**.

---

## 6. Policy decisions versus implementable engineering

**Implementable engineering (no new accounting policy):** native identities and scale; five harness paths; independent cost pools on the existing MWA machinery; Toman consideration trades; partial delivery/payment/collection on existing obligation lifecycle; managerial margin labeled distinct from official P&L; book vs market display; confirmed/operational/cutoff honesty; reversals/period lock/idempotency/audit; SQLite/PB recovery; Simple/Pro identical figures; mixed gold+FX identity isolation.

**Requires owner and/or specialist accountant approval; E2-D must not invent:**

| Decision | IDs | Why blocked |
| --- | --- | --- |
| Official FX translation / IAS 21 / local closing-rate policy | FX-04, ACC-21 | Register DECISION; managerial margin ≠ official P&L |
| Versioned cost / recognition / valuation policy changes | ACC-20 | Silent historical rewrite forbidden |
| FX cash vs receivable classification; saraf activity classification | ACC-21 | Specialist + legal documentation before commercial claim |
| Official period-end revaluation journals | FX-04, ACC-21 | Quote change must not auto-post under current capital rules |
| Fee / commission P&L classification | FX-03 + ACC-20 area | No existing fee command; classification is policy |
| Currency-to-currency conversion consideration model, if it cannot be expressed as two explicit Toman-legged trades without netting | FX-03, TX-16 | Two real identities required; gold↔FX remains TX-16 |
| Remittance/حواله as a distinct instrument | market research only | Not an original FX-01…04 acceptance criterion |
| Inflation / NRV / legal currency unit / Rial migration | ACC-21 | Permanently out of this package; Rial migration rejected |

Until those decisions exist, E2-D implementation — if later authorized — must label official FX reports unavailable and keep managerial figures distinct.

---

## 7. Smallest coherent implementation sequence

Avoid micro-phases. After independent review of **this** scope and **separate owner authorization**, one E2-D DEV package:

1. **Contracts and fixtures first.** Lock T05 / T01 native FX / partial / negative / recovery expected values. No production code until oracles exist.
2. **One writer, five paths.** Close native FX obligation settlement, per-currency cashbox/person/report readers, USD-only/multi-currency/mixed harness paths, rate provenance on trades, and managerial-margin labeling — all through existing commands, ledger, cost layers, and `ZarReportingEngine`.
3. **Durability and parity.** SQLite reopen, outbox/idempotency, HTTP remap/recovery, Dart/PB semantic parity for the new FX scenarios; existing E1-C5 34/34 and C5 suites remain green.
4. **Independent DEV review.** Bounded DEV acceptance only if §8 is evidenced. FX-01/02/03 stay PARTIAL at product level. FX-04 stays DECISION.

Do not split D1/D2/D3 unless a later independent review finds a concrete integrity boundary that cannot be reviewed as one package.

---

## 8. Proposed acceptance criteria (future authorized package only)

E2-D may be independently reviewed for bounded DEV acceptance only if all of the following are evidenced on an exact engineering SHA:

1. Each of the five FX paths executes a real workflow against the canonical engine; widget presence or `currencyFx=ready` is insufficient.
2. T05 / T01 native FX / partial / E2-A EUR / scale / missing-currency literals match independent expected values.
3. USD and EUR cost pools remain independent; mixed gold+USD workspaces do not merge identities.
4. Managerial margin is labeled managerial; official FX P&L / translation is not claimed.
5. Native FX obligations are not silently collected as Toman and are not netted across assets.
6. ACC-22/23/24 same-scope figures match across dashboard, cashbox, person, and reports.
7. SQLite reopen and PB recovery preserve T05 figures; duplicates = 0.
8. Simple and Professional modes show identical canonical figures.
9. Existing accepted E1/E2 packages remain green; no accepted package reopened without a concrete regression.
10. Mandatory local suites, `flutter analyze --no-fatal-infos`, full Flutter, web release, and five CI checks on the exact engineering SHA.
11. FX-01/02/03 remain honestly PARTIAL unless later product evidence closes them; FX-04 / ACC-20/21 / TX-16 / RPT-14 / GATE-06 / E3 preserved.
12. Integer Toman, 153 IDs/InitialStatus, no Rial migration, no production claim.

This preparation document does **not** satisfy those criteria.

---

## 9. Out of scope / blocked

- E2-D implementation, merge, force-push, production, workflow modification, Rial migration.
- Official FX translation, revaluation journals, statutory FX P&L, inflation/NRV.
- TX-16 product completion; TX-17/TX-18; remittance instrument design.
- Professional report pages (`RPT-14`) and final visual design (`GATE-06`).
- Shared PB industry config (E3).
- C4 commercial activation; D6/D7/D8; F16.
- Reopening E2-C5 without a concrete regression.

---

## 10. Authorization gate

**E2-D — DESIGN/SCOPE PREPARATION — IMPLEMENTATION NOT AUTHORIZED.**

Next authorized action: independent review of this proposed scope, then **separate owner authorization** before any E2-D implementation. C5 bounded DEV acceptance does not authorize E2-D implementation.

**STOP: E2-C5 — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-D — DESIGN/SCOPE PREPARATION — IMPLEMENTATION NOT AUTHORIZED.**
