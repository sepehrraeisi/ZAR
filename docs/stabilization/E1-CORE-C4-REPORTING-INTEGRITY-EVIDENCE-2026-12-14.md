# E1-C4 — Financial reporting and capital integrity

**Status:** **NOT ACCEPTED.** Dev implementation only. Not product acceptance and not production authorization. RPT-01 through RPT-14, CAP-01 through CAP-06, and ACC-24 stay unclosed. RPT-14 stays `DESIGN`.  
**Branch:** `feature/e1-core-c4-reporting-integrity`  
**Base:** `feature/e1-core-c3-corrections-integrity` after E1-C3 **ACCEPTED — DEV SCOPE ONLY** @ `edc2847749ea2166c29b5dd35675b7def3196d25`. C3 is not reopened.  
**First implementation SHA:** `baca7694fefd1b56752e976ff275ef5a34c65e8e` (local 766 PASS / 2 SKIP). Superseded for the three reporting-integrity gaps below. Not accepted.  
**Bounded-gate implementation SHA:** `339f5dc6f57261a51bc44399beff2752e12a8553`  
**Local verification of that SHA:** `flutter analyze --no-fatal-infos` exit 0 (25 pre-existing infos). `flutter test` **773 PASS / 2 SKIP**.  
**First evidence SHA:** `3abeecf275d913a1ef4c8064cbf6f3d6e7b51337`  
**CI on that first evidence SHA:** five SUCCESS — flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian Security Checks. Public check-run conclusions only. Actions job logs were not read, so the 766/2 count stays the local `flutter test` result and is not a CI log quote. That HEAD `a5327ae0a97c860356d156ca8c08861452b21835` was not accepted.  
**Gate evidence SHA:** `43a0bef78d4e13fc194914d54b02b85133fa7b2d`  
**CI on the gate evidence SHA:** five SUCCESS — flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian Security Checks. Public check-run conclusions only. Actions job logs were not read, so 773/2 stays the local `flutter test` of `339f5dc` and is not a CI log quote. Tests are unchanged from the implementation SHA. This registration does not claim CI on itself.  
**Primary IDs (remain unclosed):** RPT-01, RPT-02, RPT-03, RPT-04, RPT-05, RPT-06, RPT-07, RPT-08, RPT-09, RPT-10, RPT-11, RPT-12, RPT-13, RPT-14, CAP-01, CAP-02, CAP-03, CAP-04, CAP-05, CAP-06, ACC-24 (historical honesty only)  
**Open policy:** ACC-20, ACC-21. No formal FX, inflation, NRV, or historical WAC policy.  
**ECC:** FALLBACK — `docs/stabilization/E1-CORE-C4-ECC-FALLBACK-REVIEW-2026-12-14.md`

## 0. Path that was audited

`AccountingEvent` → `ZarPostAccountingEvent` journal, movement, obligation, and cost layer → persisted SQLite → `ZarReportingEngine` behind `ZarAccountingReports` → `ZarFinancialQueries` / hub / CSV export of an already-built report.

No second reporting engine was added. `ZarCapitalReports` and `ZarMarketQuoteSelection` were reused. Functioning P5 report components were not rewritten.

## 1. Gaps closed on the existing engine

| Gap | Disposition |
|-----|-------------|
| No explicit GL-to-subledger reconciliation | `controlReconciliation` on `ZarReportingEngine`. A balanced trial balance does not set `subledgersReconciled` |
| As-of inventory copied current unit cost, and a pooled inventory account could be assigned to one asset | As-of carrying comes from the inventory GL only for a single asset on that account. A pooled gold or non-TOMAN currency family is `carryingAvailable: false`. Current WAC is not copied onto the historical row |
| Current inventory disclosed a raw layer when reconciliation withholds carrying | Current carrying is disclosed only from `ZarCostLayerReconciliation` |
| TOMAN cash movements looked like missing inventory cost | `currency:TOMAN` is excluded from inventory valuation |
| Journal report omitted creation time, actor, person, and reversal link | Those fields are read from the existing journal and line |
| Non-posting parents had no total, or would have been added into the trial balance | Parent rows are `isRollup` and are excluded from trial-balance footings |
| Hub cash summed balance-sheet rows by code prefix `11` | Hub uses `cashOnHandToman` (cashbox role). A missing role is null, shown as نامشخص, not zero |
| Cash purchase stored a recognized payable already reduced, with no fulfilment | The same fulfilment contract used for updates is written in memory and in SQLite when original remaining exceeds stored remaining. Amounts do not change. Obligation scope is not forked |

## 2. Independent P5 fixture (expected = actual)

Test: `authoritative reports match the independent P5 literals`.

| Item | Expected and actual |
|------|----------------------|
| Gold quantity / carrying | 120g / 1,280,000,000 |
| Cash | 570,000,000 |
| Recognized AR | 240,000,000 |
| Assets | 2,090,000,000 |
| Deposit liability | 50,000,000 |
| Revenue / returns / net sales | 390,000,000 / 0 / 390,000,000 |
| COGS / gross profit / operating expense / net profit | 320,000,000 / 70,000,000 / 20,000,000 / 50,000,000 |
| Owner capital (A) | 1,990,000,000 |
| Book equity (B) | 2,040,000,000 |
| Balance-sheet difference | 0 |
| Operating / financing / net cash flow | −420,000,000 / −10,000,000 / −430,000,000 |
| Internal transfer effect | 50,000,000 eliminated; entity cash unchanged by the transfer |
| Opening + net = closing | 1,000,000,000 + (−430,000,000) = 570,000,000 |
| Valid quote 12,000,000 TOMAN/g, fineness 750 | Market gold 1,440,000,000; unrealized 160,000,000; market net worth (C) 2,200,000,000 |
| Book equity after that quote | still 2,040,000,000 |
| Gold equivalent (D) | book equity 170g; market net worth starts with `183.333333` g |
| Rial display of book equity | `20400000000` |
| Net profit after the quote | still 50,000,000; journal count unchanged |
| P&L CSV | contains `390000000`, `320000000`, `50000000`, and the completeness name |
| Rehydration | `exportBackup` restored into a separate `openUnifiedMemory`; net profit, difference 0, book equity, and `subledgersReconciled` match |

Control pairs matched: cash 570,000,000, AR 240,000,000, deposits 50,000,000. Parent code `1000` is a rollup and is absent from trial-balance rows. Trial-balance closing debit equals closing credit.

## 3. Independent C3-to-report fixture (expected = actual)

Test: `return after collection keeps refund, cash, and cutoffs distinct`.

Opening 10g / carrying 50,000,000. Sell all 10g for 100,000,000 on credit. Collect 100,000,000. Return 4g after collection with no cash refund.

| Cutoff | Expected and actual |
|--------|----------------------|
| Before collection | revenue 100,000,000; returns 0; COGS 50,000,000; cash 0; subsidiary AR 100,000,000 |
| After collection, before return | cash 100,000,000; AR 0; returns 0 |
| After return | physical 4g; carrying 20,000,000; gross sales 100,000,000; sales returns 40,000,000; net sales 60,000,000; net COGS 30,000,000; gross profit 30,000,000; AR 0; refund payable 40,000,000; cash 100,000,000; assets 120,000,000; liabilities 40,000,000; equity 80,000,000; difference 0 |
| Cash flow from just before collection through the return | operating 100,000,000; net 100,000,000; opening + net = closing |
| Trial balance | account `4190` closing debit 40,000,000; closing totals equal; not an unusual balance |
| Restore | net profit still 30,000,000 |

Return journal lines keep actor and person `cust-r`. Reconciliation `subledgersReconciled` is true.

## 4. Other tests in `zar_e1_core_c4_reporting_integrity_test.dart`

| Test | What passed |
|------|-------------|
| `a balanced trial balance does not prove an unexplained subledger` | Injected AR remaining of `1` keeps the trial balance balanced and marks reconciliation incomplete. This is injected corruption, not a recovery workflow |
| `confirmed and operational packs differ when a post is provisional` | Confirmed operating expense 0; operational 20,000,000 and incomplete |
| `settlement after cutoff leaves both receivables open historically` | As-of subsidiary AR 20,000,000; current 10,000,000 |
| `contaminated or missing carrying is unavailable, not zero cost` | Rejected opening inventory: carrying unavailable, market value null, inventory incomplete |
| `two gold assets do not borrow one pooled historical carrying figure` | As-of carrying unavailable and unit cost null; current carrying stays 10,000,000 and 20,000,000 on the two assets |
| `missing, invalid, and future quotes leave book equity unchanged` | Missing, future, and mithqal quotes are unavailable; market net worth 0; book equity and journal count unchanged |
| `drawings beyond opening capital leave equity negative and the sheet balanced` | Equity −30,000,000; assets 20,000,000; liabilities 50,000,000; difference 0 |
| `a sale return is not a second equity plug` | Retained earnings stay 0; equity equals owner capital plus unclosed net profit |
| `manual-journal reversal stays in its own reporting period` | June expense 20,000,000; July reversal −20,000,000; combined net profit 0; reversal link kept |
| `internal transfer does not change entity cash` | Transfer 40,000,000 eliminated; opening and closing cash 100,000,000 |
| `custody is off the balance sheet and has no owned cost` | Owned 0; custody 8; carrying unavailable; inventory gold absent from balance-sheet assets |
| `sensitive profit stays withheld and mode or profile does not change it` | Owner confirmed summary profit 50,000,000. Member without `canViewSensitiveFinancial` gets null profit and null book equity. Simple/Professional and melted-gold/USD profiles do not change net profit or book equity 2,040,000,000 |
| `a disabled account keeps its historical ledger lines` | Inactive expense account still shows its 5,000,000 closing |

## 5. Requirement mapping

| ID | Verified here | Still open |
|----|----------------|------------|
| RPT-01 | Confirmed vs operational; unknown is not zero; workspace and as-of scope | Full export parity; product acceptance |
| RPT-02 | Gross sales, returns, net sales, COGS, gross profit, opex, other, net profit. Margin percent is display-only | Product acceptance |
| RPT-03 | Assets = liabilities + equity; current profit is not also retained earnings; custody off-sheet | Product acceptance |
| RPT-04 | Effective date, createdAt, actor, person, reversal link | Document drill-down UI (RPT-14) |
| RPT-05 | Opening, period, running, closing; parent rollup without trial-balance duplication; disabled history | Product acceptance |
| RPT-06 | AR/AP, advances, deposits, executory, custody, and native quantity stay separate | Product acceptance |
| RPT-07 | Six-column totals and unusual-balance flag on the engine | Professional table UI |
| RPT-08 | Opening + net = closing; operating/financing; transfer eliminated; opening is not a period inflow | Product acceptance |
| RPT-09 | Owned vs custody; historical carrying withheld when it cannot be attributed | Historical WAC policy |
| RPT-10 | Engine date range and as-of cutoffs | Jalali presets and branch UI |
| RPT-11 | Mode and industry profile do not change figures; sensitive profit withheld | Product acceptance |
| RPT-12 | Completed P&L CSV amounts, scope, and completeness match the engine | PDF and full multi-report export |
| RPT-13 | Cashbox, AR/AP, deposits/advances, and cost layers reconciled to GL | Bank feed; product acceptance |
| RPT-14 | Not implemented | Professional report pages remain DESIGN |
| CAP-01 | Owner capital = opening + contributions − drawings (1,990,000,000) | Product acceptance |
| CAP-02 | Book equity = assets − liabilities (2,040,000,000), separate from A and C | Product acceptance |
| CAP-03 | Market net worth only from a valid quote; no valuation journal | Product acceptance |
| CAP-04 | TOMAN preserved; rial = toman × 10; gold grams of the selected basis | Product acceptance |
| CAP-05 | Identity, fineness, unit, time; missing/invalid/future do not change books | Freshness policy (E1 Core / DECISION); no TTL invented |
| CAP-06 | Market change does not change net profit | Chart UI |
| ACC-24 | Settlement after cutoff; contaminated carrying is incomplete, not zero | Product acceptance; not a full snapshot product close |

InitialStatus values in `TITAN-GOLD-REQUIREMENTS.csv` are unchanged.

## 6. Local verification

| Check | Result |
|-------|--------|
| `flutter analyze --no-fatal-infos` | exit 0; 25 pre-existing infos |
| `flutter test` on `baca7694fefd1b56752e976ff275ef5a34c65e8e` | **766 PASS / 2 SKIP** |
| `flutter test` on `339f5dc6f57261a51bc44399beff2752e12a8553` | **773 PASS / 2 SKIP** |
| Five CI on `3abeecf275d913a1ef4c8064cbf6f3d6e7b51337` | SUCCESS: flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian. Conclusions only; job logs not read |
| Five CI on gate evidence `43a0bef78d4e13fc194914d54b02b85133fa7b2d` | SUCCESS: flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian. Conclusions only; job logs not read |

## 8. Bounded reporting-integrity gate

Reviewed HEAD `a5327ae0a97c860356d156ca8c08861452b21835` stayed **NOT ACCEPTED**. The gate on `339f5dc6f57261a51bc44399beff2752e12a8553` closes three gaps on the same engine. Five CI SUCCESS was observed on gate evidence `43a0bef78d4e13fc194914d54b02b85133fa7b2d` (check-run conclusions only). E1-C4 stays **NOT ACCEPTED**.

| Gap | Disposition |
|-----|-------------|
| Inventory reconciliation ignored the carrying amount | One pair per inventory control account compares the sum of attributable carrying with that account once. Equal quantity and a 100,000,000 carrying gap fails. A shared account is not repeated per asset |
| Cash and person totals could cancel | Each cashbox is its own pair. Each person is compared with attributed GL lines and scoped obligations. AR, AP, advances, and deposits stay separate. A zero total difference does not mark the family matched |
| `asOf` used today's layer, and capital ignored the report scope | A later inventory event makes the historical carrying comparison unavailable. It is not filled with current WAC. Confirmed capital stays 1,000,000,000 when a 200,000,000 contribution is provisional. Operational capital and book equity are 1,200,000,000 and incomplete. Gold and silver on one inventory account do not borrow each other's carrying |
| Hub and CSV could bypass the scoped report | `ZarFinancialQueries.authoritativeReport` is the consumer contract. The hub and P&L CSV use that snapshot, including scope, range, TOMAN, completeness, reconciliation, and whether the result is definitive |

Gate tests in `test/accounting/zar_e1_core_c4_reporting_integrity_test.dart`, group `C4 bounded reporting integrity gate`:

- `equal inventory quantity with a smaller layer fails by 100M` — in-memory layer edit, not a recovery workflow
- `opposite cashbox gaps do not cancel into a matched total` — in-memory movements, not a recovery workflow
- `historical inventory cutoff does not use a later layer`
- `gold and silver share one inventory account without borrowing`
- `confirmed and operational capital stay on the requested scope`
- `person gaps that cancel in total still fail reconciliation` — in-memory person stamp, not a recovery workflow
- `incomplete reconciliation reaches the hub and the csv`

P5 literals and the C3 return fixture remain in the same file and passed in the 773 / 2 run.

## 7. Limitations kept open

- E1-C4 is **NOT ACCEPTED**. Product IDs stay unclosed.
- ACC-20 and ACC-21 stay open. No formal FX, inflation, NRV, or historical WAC policy was invented.
- Unsupported zero-COGS sale returns and ambiguous mixed-cost purchase returns stay rejected from C3.
- Backdated correction policy stays unresolved from C3.
- Custom currency catalog lifecycle, end-to-end hydration, Dart/PocketBase parity (C5), two snapshot-dependent SKIPs, and earlier security, biometric, hydration, and shell E2E blockers stay open.
- Pooled historical inventory cost is unavailable. It is not split by an invented method.
- PDF export and professional report pages (RPT-14) are not claimed.
- The unexplained-subledger test injects an in-memory AR remaining. It proves the report refuses to treat a balanced trial balance as subledger proof. It is not a corrupted-database recovery workflow.
- The inconsistent asset-fulfilment case from C3 remains an injected corruption proof, not a recovery workflow.
- No C5, no E2, no visual redesign, no production activation, no merge.
- Accepted P1–P5, E1-A, E1-B, C1, C2, and C3 are not reopened. C3 accepted SHA remains `edc2847749ea2166c29b5dd35675b7def3196d25`.
