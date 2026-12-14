# E1-C5 — Dart ↔ PocketBase cross-engine parity

**Status: NOT ACCEPTED.** Pending independent review.  
**Not** product acceptance, production authorization, or activation of the canonical engine.  
**Requirement IDs in scope:** GATE-05, with parity evidence for ACC-01–ACC-19, ACC-22–ACC-24, RPT-01–RPT-13, CAP-01–CAP-06. InitialStatus values are unchanged. RPT-14 stays DESIGN. ACC-20 and ACC-21 stay open.

| | |
|---|---|
| Implementation SHA | `0b306d4b4501523e810c5e825bb5070cdddab1e2` |
| Base | `9f9ed4585721ec8cacd01af26f66de9c6833d81f` on `feature/e1-core-c4-reporting-integrity` |
| C4 accepted SHA (unchanged) | `ecca8618ebbda74f801200e620cd4edb5476e4e6` |
| Branch | `feature/e1-core-c5-cross-engine-parity` |
| Fixture | `test/fixtures/accounting_e1_c5_scenarios.json` (`e1-c5-scenarios-v1`) |
| PocketBase | 0.40.4. Local Windows zip SHA256 `81C30964508FA7DF15FE4571A6EE39E059859C566DAD03EBF181AEBE07366C3E`. CI Linux pin unchanged: `9042ec818570e79c3628dadcd0a756c1496d9e1173918ec409d133c02f82e5fa` |

The registration commit that adds this file does not change the engines. Local verification below was run on the implementation tree `0b306d4`.

## Counts (these are the parity counts)

| Measure | Count |
|---|---|
| Dart scenarios executed and matched | 32 |
| Dart steps | 100 |
| PocketBase scenarios executed and matched | 32 |
| PocketBase steps | 100 |
| Cross-engine projections matched | 32 |
| Authoritative snapshots hydrated into Dart reports | 32 |
| Live sync round trip | PASS (separate from the 32) |

The Flutter regression count is not the parity count. On this tree, `flutter test` with the synthetic E snapshot was **785 PASS / 1 SKIP**.

## What was compared

Each scenario has a hand-written expected projection. The Dart runner posts it through `ZarPostAccountingEvent` on disposable SQLite. The PocketBase runner posts the same commands to a disposable 0.40.4 server (real migrations, foundation marker, authenticated member, `/api/zar/accounting/post` and `/api/zar/accounting/snapshot`). A match requires the expected projection, the Dart projection, and the PocketBase projection to agree.

Normalized only: generated ids, row order, creation timestamps, and per-scenario cashbox/person id aliases on the server (`cbaN` / `p1N`), rewritten back to `cashbox-a` / `person-1` before comparison. Amounts are integer TOMAN strings. Quantities are exact decimal strings. No float tolerance. Fingerprints are not compared across engines because workspace ids differ. Idempotency is within one engine.

The server has no report engine. Report figures are checked by hydrating the persisted snapshot into the existing Dart `ZarReportingEngine`. Scenarios A–E report expectations were reproduced on all 32 snapshots (`reportsE1C5` returned no difference).

## Mandatory fixtures

### A. Partial purchase and advance

Agreement 100g / 1,000,000,000. Opening cash 300,000,000 funds the supplier advance (disclosed; it is not revenue). Receive 40g carrying 400,000,000.

Owned gold 40g. Carrying 400,000,000. Supplier advance consumed. Recognized AP 100,000,000. Remaining executory purchase 60g and executory TOMAN 600,000,000. Open deliver TOMAN 700,000,000. Profit 0. Cash 0. Assets 400,000,000. Liabilities 100,000,000. Equity 300,000,000. Events 4. Journals 3.

### B. WAC

Buy 100g / 1,000,000,000. Buy 50g / 600,000,000. Sell 30g / 390,000,000. Unpaid.

Remaining gold 120g. Carrying 1,280,000,000. COGS 320,000,000. Gross profit 70,000,000. AP 1,000,000,000 and 600,000,000. AR 390,000,000. Events 6. Journals 3.

### C. Return after collection

Opening inventory 10g / 50,000,000. Sell 10g / 100,000,000 on credit. Collect 100,000,000. Return 4g with no cash refund.

Owned inventory 4g / carrying 20,000,000. Cash 100,000,000. AR 0. Refund payable 40,000,000. Net sales 60,000,000. Net COGS 30,000,000. Gross profit 30,000,000. Assets 120,000,000. Liabilities 40,000,000. Equity 80,000,000.

### D. Two cashboxes

Opening 100,000,000 TOMAN and 10g / 50,000,000 on cashbox A. Transfer 40,000,000 and 4g to cashbox B.

A: 60,000,000 and 6g. B: 40,000,000 and 4g. Layer still 10g / 50,000,000. Profit 0. Assets 150,000,000. No person ledger. The gold transfer has no journal. Workspace totals unchanged.

### E. P5 report, after server hydration

Gold 120g / carrying 1,280,000,000. Cashbox A 520,000,000 and B 50,000,000 (cash 570,000,000). AR 240,000,000. Customer deposit liability 50,000,000. Net profit 50,000,000. Owner capital 1,990,000,000. Book equity 2,040,000,000. Balance-sheet difference 0. Cash-flow window `2026-08-01T10:00:00.000Z` to `2026-08-02T10:00:00.000Z`: operating −420,000,000, financing −10,000,000, net −430,000,000, transfer eliminated 50,000,000. Quote 12,000,000 TOMAN/g: market net worth 2,200,000,000, unrealized 160,000,000, official net profit still 50,000,000. Events 11. Journals 9.

## Parity matrix

| Command or invariant | Class | Evidence |
|---|---|---|
| Opening cash | Matched | A, D, E |
| Opening inventory | Matched | C, D, E, mithqal |
| Opening receivable and payable | Matched | opening-receivable-collection, opening-payable-payment |
| Owner contribution and withdrawal | Matched | contribution-withdrawal, E |
| Expense | Matched | E |
| Internal TOMAN and metal transfer | Matched | D, E; insufficient-transfer-rejected |
| Trade agreement without recognition | Matched | A, B, E; journal stays 0 until delivery |
| Partial and full delivery | Matched | A, B, C, E |
| Supplier prepayment | Matched | A; unsafe-collection-target-rejected |
| Customer advance | Matched | customer-advance |
| Refundable deposit | Matched | deposit-and-refund, E |
| Collection and payment | Matched | C, E, opening receivable/payable |
| Explicit settlement on delivery | Matched | E `settleAmountToman` 600,000,000 |
| Custody without ownership | Matched | custody-without-ownership |
| Purchase and sale recognition, WAC, COGS | Matched | B, E |
| Canonical mithqal grams (`4.6083`) | Matched | mithqal-canonical |
| Trusted USD scale; unknown currency rejected | Matched | usd-scale, unsupported-currency-rejected |
| Fractional TOMAN rejected | Matched | fractional-toman-rejected |
| Rounding residual 33+33+34 | Matched | rounding-residual (three payables, AP net −100) |
| Sale return after collection | Matched | C |
| Separable purchase return | Matched | purchase-return-separable |
| Agreement cancellation; cancel after delivery rejected | Matched | agreement-cancellation, agreement-cancel-after-delivery-rejected |
| Controlled manual journal and eligible reversal | Matched | manual-reversal-and-period-lock |
| Manual journal cannot touch controlled accounts | Matched | manual-controlled-account-rejected |
| Period lock; replay after lock stays idempotent; new posting rejected | Matched | manual-reversal-and-period-lock; sync round trip |
| Operational journal-only reversal rejected | Matched | operational-reversal-rejected |
| Sale without cost evidence rejected | Matched | sale-without-cost-rejected |
| Excessive return rejected | Matched | excessive-return-rejected |
| Idempotent replay; conflicting key rejected | Matched | replay checks; idempotency-conflict |
| Caller `canPost: false` ignored; server uses the member | Matched | permission-flag-ignored |
| Cross-workspace and non-member rejected | Matched | cross-workspace-rejected, non-member-rejected |
| Rejected command leaves the prior projection unchanged | Matched | every `expectRejected` step |
| Confirmed vs rejected/conflict | Matched on the sync path | sync round trip: confirmed cash stays 1,000,000; completeness incomplete; conflicting replay is not confirmed |
| Historical report cutoff | Dart report filter, not a server report | C4 temporal tests re-ran in this Flutter regression. Server stores `effectiveAt`. E's cash-flow window is applied after hydration. No server report engine was added. |
| Server report engine | Not invented | policyBlocked `server-report-engine` |

Missing coverage is not recorded as PASS. The nine policy rows are printed `BLOCKED`, not matched.

## Differences found and how they were closed

1. Rounding residual recognizes three payables of 33, 33 and 34, not one payable of 100. Both engines already did this. The fixture follows that proportional rule. The AP role net remains −100.
2. A supplier prepayment that names a trade requires an open obligation for that person. Dart already rejected a missing trade. PocketBase now does the same. The unsafe-collection fixture posts the agreement first, then rejects collecting the prepayment as if it were a receivable.
3. Scenario A discloses opening cash of 300,000,000 so the advance is funded. Profit stays 0.
4. Hydration seeded cashbox `main` with a chart code already used by an existing cashbox account. New accounts now take a free code. Existing account ids and roles are unchanged.
5. A PocketBase reversal journal can appear before the journal it reverses. Restore inserts the target first. Amounts are unchanged.
6. Disposable lab signup hit PocketBase's guest rate limit. The lab test creates users with the superuser API and disables rate limits on that disposable server only. Production settings are not touched.
7. Cross-engine payload fingerprints differ because workspace ids differ. The gate compares economic state.

## Sync and rehydration

Disposable unified SQLite enqueued an opening of 1,000,000 on `cashbox-a` (`sync-open`, `2026-08-01T08:00:00.000Z`). `ZarCloudOfflineRepository.drainOutbox` posted it. The snapshot was applied and rehydrated: one event, cash 1,000,000, completeness complete. A second drain did not duplicate. Direct replay returned `replayed: true`. After the server period was locked, a local expense drained as rejected: confirmed cash stayed 1,000,000, operating expenses 0, completeness incomplete. A second database reused `sync-open` with amount 2,000,000. Confirmed cash was not promoted. The server snapshot still has one event of 1,000,000. Marker: `build/e1-c5/sync-result.json` (local, not committed).

## Local verification on `0b306d4`

- `flutter analyze --no-fatal-infos`: exit 0. 25 pre-existing infos after removing one unused import from the new sync test. The earlier analyze of the same tree reported 26, including that import.
- `flutter test` with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` and `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE=build/e1-c5/snapshots/E-p5-report.json`: **785 PASS / 1 SKIP**.
- The former snapshot-file skip in `zar_accounting_sync_acceptance_test.dart` executed and passed on the synthetic E snapshot.
- The remaining skip is `test/zar_backup_v11_live_drain_test.dart`: `Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain.` It also expects a pre-seeded lab person and writes review-pack files. It was not enabled. It is not a parity PASS.
- Dart parity print: `E1-C5 dartScenarios=32 dartSteps=100 dartMatched=32`.
- Hydration print: `E1-C5 hydratedSnapshots=32`.
- PocketBase print: `E1-C5 pbScenarios=32 pbSteps=100 pbMatched=32 crossMatched=32 sync=PASS`.
- `pocketbase_accounting_p2_1_test.py`: PASS, including opening receivable collection and locked-period rejection.
- `pocketbase_migration_lineage_test.py`: PASS.
- `pocketbase_authz_test.py`: PASS.
- Gitleaks was not run locally. On Draft PR #196, HEAD `4e9e8d8bc268fba021129b7c506897f892e8e8b7`, all five checks passed:
  - `flutter-checks` (run 49281373061): analyze 25 infos; `E1-C5 dartScenarios=32 dartSteps=100 dartMatched=32`; `pbScenarios=32 pbSteps=100 pbMatched=32 crossMatched=32 sync=PASS`; `hydratedSnapshots=32`; **785 tests passed, 1 skipped**. The skip is `zar_backup_v11_live_drain_test.dart`.
  - `pocketbase-authorization` (same run): existing auth and migration tests, then parity `pbMatched=32`. `crossMatched=None` and `sync=NOT EXECUTED` on this job because it does not have the Dart result file or the live sync flag. That is not a parity PASS for the cross-engine or sync gates. Those gates passed in `flutter-checks`.
  - `secrets-scan`, `dependency-sbom`, and GitGuardian Security Checks passed.

## CI wiring

`phase_a2_ci.yml` pull_request branches include `feature/e1-core-c4-reporting-integrity`. The authorization job (timeout 20 minutes) runs the PocketBase parity test after the existing auth and migration tests. The Flutter job runs the Dart fixtures, then PocketBase parity with `ZAR_C5_REQUIRE_DART_RESULTS=1` and `ZAR_C5_RUN_DART_SYNC=1`, then the full Flutter suite with the synthetic E snapshot required. A mismatch or a missing mandatory file fails the job. Policy-blocked rows are not counted as matches.

## Requirement mapping

Product InitialStatus is not changed to ACCEPTED.

| ID | This package |
|---|---|
| GATE-05 | Cross-engine evidence only. PARTIAL. Not production activation. |
| ACC-01–ACC-08, ACC-22, ACC-23 | Commands in the matrix matched on both engines. Product status unchanged. |
| ACC-09–ACC-11, ACC-18, ACC-19 | Reversal, manual journal, and period-lock boundaries matched. C3 dev-scope acceptance is not reopened. |
| ACC-12–ACC-17 | Exact TOMAN, mithqal, USD scale, WAC, COGS, and 33+33+34 matched. C2 acceptance is not reopened. |
| ACC-20, ACC-21 | Open. Printed BLOCKED. |
| ACC-24, RPT-01–RPT-13, CAP-01–CAP-06 | Report numbers reproduced by hydrating server evidence into the existing Dart engine. C4 dev-scope acceptance is not reopened. RPT-14 stays DESIGN. |
| Historical WAC, mixed-cost return, zero-COGS return, formal FX, inflation, NRV | Blocked. Not accepted by matching a rejection or by omission. |

## Still out of scope

No E2 expansion, visual redesign, professional report pages, production activation, legacy deletion, destructive migration, production database access, merge, force-push, or deploy. No automatic historical cost repair.
