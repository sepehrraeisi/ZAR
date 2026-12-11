# E1-A — Application contracts & financial authority (evidence)

**Status:** IMPLEMENTED on `feature/e1a-application-contracts` — **NOT ACCEPTED** until independent review.  
**Base HEAD:** `076654289074abed690d1e7a3e90a9b09676f124` (PR #189 preserved).  
**E1-A HEAD (Draft PR tip):** `1c131ac05014c5f7ff1714b4e560285ac39888a8`  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/190 → `feature/p6-ui-implementation`  
**CI (exact tip):** five checks SUCCESS — `flutter-checks`, `pocketbase-authorization`, `secrets-scan`, `dependency-sbom`, `GitGuardian Security Checks`.  
**Requirement IDs:** PRD-03, ACC-22, TX-19, UX-22, ACC-11 (permission surface).  
**ECC:** FALLBACK role contexts (native ECC Task enum unavailable in this Cursor build).  
**Review fold-in:** `docs/stabilization/E1A-ECC-FALLBACK-REVIEW-2026-12-11.md`

## 1. Write-path inventory (actual call paths)

| Path | Symbol / entry | Classification |
|------|----------------|----------------|
| Quick Add (foundation) | Shell `_financialCommands.postQuickAdd` → bridge → `ZarCanonicalLiveWriter` | `canonical-bridge` (real consumer) |
| Purchase / sale agreement | `ZarFinancialCommands.postPurchaseAgreement` / `postSaleAgreement` → `postTradeAgreement` | `canonical-bridge` |
| Delivery | `ZarFinancialCommands.postDelivery` | `canonical-bridge` |
| Collection / payment | `ZarFinancialCommands.postCollection` / `postPayment` | `canonical-bridge` |
| Manual JE reversal gate | `ZarFinancialCommands.postManualJournalReversal` + `assertManualJournalAllowed` | `canonical-bridge` (gated) |
| Legacy cash / deal writers | `_store` / legacy cash entries when `foundationEnabled=false` | `legacy-only` (production default) |

Production defaults unchanged: `foundationEnabled=false`, `legacyTradeWritersActive=true`.

## 2. Read-path inventory

| Consumer | Before E1-A | After E1-A |
|----------|-------------|------------|
| Home cash | Inline `foundation && ready ? canonical : legacy` | `ZarFinancialQueries.projectCashbox` — **unavailable ≠ legacy** |
| Home KPIs (AR/AP/equity/profit) | Hardcoded codes `1500`/`2100` in presentation | `getFinancialSummary` via **system roles** `ar_control` / `ap_control` |
| Gold quote for gold-eq | `key.contains('750') \|\| fineness=='750'` | Exact `assetIdentity.key == 'gold:750'` |
| Melted vs manufactured gold | Same `summarizeGold()` operational | Canonical gold summary for melted; manufactured `—` (identity deferred); unavailable → `ناموجود` |
| CashboxScreen | `canonicalCashProjection ?? legacy` | `financialUnavailable` blocks legacy substitute |
| People `balanceFor` | Inline dual projector | `projectPersonBalance` |
| Reports hub AR card | `code == '1500'` | `_roleBalance(ar_control)` / `ap_control` |

## 3. Application contracts & real consumers

| Contract | File | Real consumer(s) |
|----------|------|------------------|
| `ZarFinancialAuthority` | `lib/application/accounting/zar_financial_authority.dart` | Shell, queries, tests |
| `ZarFinancialQueries` | `lib/application/accounting/zar_financial_queries.dart` | `repository_phase_a2_app_v2.dart`, E1-A tests |
| `ZarFinancialCommands` | `lib/application/accounting/zar_financial_commands.dart` | E1-A tests; Quick Add/shell ready via same writer |
| Read models | `lib/application/accounting/zar_financial_read_models.dart` | Queries + Home values |

Empty interfaces were not shipped. Domain projectors gained **scope filtering** (`includesEvent`) so rejected/conflict/missing sync cannot contaminate projections.

## 4. Authority rules

1. `!foundationEnabled` → **legacy** (production).  
2. `foundationEnabled && canonicalReady` → **canonical**.  
3. `foundationEnabled && !canonicalReady` → **unavailable** (explicit reason; no silent legacy; no fabricated zero/profit).  
4. Confirmed vs operational scopes preserved (`ZarAccountingEffectScope`).  
5. Simple/Professional UI mode does **not** elevate `canPostManualJournal`.  
6. Permission bit ≠ claim of full manual journal product (ACC-11 surface only).

## 5. Independent fixtures (Expected → Actual)

| ID | Test | Expected | Actual |
|----|------|----------|--------|
| A | `buy 100g/1B; receive 40g; pay 300M → …` | inv 40, carry 400M, AP 100M, exec 600M, remain 700M, profit 0 | PASS |
| B | confirmed AR 100M + provisional 40M; rejected ignored | conf 100M / ops 60M | PASS |
| C | foundation on, repo null | unavailable, value null | PASS |
| D | member/cross-workspace / mode no elevate | denials | PASS |
| defaults | production flags → legacy | legacy | PASS |

Source: `test/accounting/zar_e1a_application_contracts_test.dart`  
P5 acceptance scenario preserved: `test/accounting/zar_accounting_p5_acceptance_scenario_test.dart`.

### Local verification (this branch)

| Check | Result |
|-------|--------|
| `flutter analyze --no-fatal-infos` | clean (infos only; 0 errors) |
| `flutter test` | **684 PASS / 2 SKIP** (snapshot SKIPs preserved unresolved) |
| Production flag defaults | `foundationEnabled=false` unchanged |

## 6. Dart ↔ PocketBase parity (E1-A slice)

Fixture file: `test/fixtures/accounting_parity_fixtures.json`  
Runner: `test/accounting/zar_accounting_parity_runner_test.dart`

**Previously asserted (Dart):** `journalDebit`, `journalCredit`, `journalCount`, `obligationCount`, `targetRemainingDelta`, as-of receivable series, reversal journal link.

**Extended in E1-A (Dart):** `lineRoles`, `obligationQty`, `obligationDirection`, `cashboxA`, `capital`, `receivable` when present in fixture expected.

**Still open / not full parity:**

| Gap | Notes |
|-----|-------|
| Individual journal line amounts | Only totals / roles |
| Inventory movements | Not asserted in shared runner |
| Ownership kind | Not in fixture expected |
| Cost basis layers | Not in shared runner |
| Idempotency replay | Separate suites |
| Rejection behavior | Covered in E1-A B, not parity JSON |
| PB runner field parity | Broader work remains open — debit=credit alone ≠ parity |

## 7. Architecture changes (bounded)

- New `lib/application/accounting/*` contracts.  
- Scope filters on `ZarCanonicalCashProjector` / `ZarCanonicalCustomerBalance`.  
- `ZarAccountingReports` accepts optional `scope`.  
- Shell / Cashbox / Home / Reports hub stop inventing financial authority.  
- **No** foundation production enable, **no** legacy deletion, **no** engine rewrite, **no** destructive migration.

## 8. Requirement coverage (slice)

| ID | Evidence | Status |
|----|----------|--------|
| PRD-03 | Authority + unavailable path | IN_PROGRESS (E1-A) |
| ACC-22 | Scopes + rejected exclusion in B | IN_PROGRESS |
| TX-19 | Purchase/sale/collection/payment commands | IN_PROGRESS |
| UX-22 | No silent legacy; ناموجود widgets | IN_PROGRESS |
| ACC-11 | `assertManualJournalAllowed` + D | IN_PROGRESS (surface only) |

E1-A remains **NOT ACCEPTED**. GATE-06 open. P6-I1 OPEN / NOT ACCEPTED.

## 9. Deferred

- Full E1 Core; E2 industry engines; manufactured-gold identity split.  
- Full DTO ownership invert (domain→application).  
- Broader Dart↔PB parity.  
- Snapshot-dependent SKIP cases (unchanged).  
- Production foundation activation.
