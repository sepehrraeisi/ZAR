# E1-C2 — Exact arithmetic & cost integrity (evidence)

**Status:** **ACCEPTED — DEV SCOPE ONLY** at `34acf6c2f28c2dd6d20b3d36fe6037abd67bd015`. Independent review verified five CI SUCCESS, GitHub Actions **724 PASS / 2 SKIP**, fixtures A–I, full operational reconciliation before COGS, and the equal-quantity contaminated-cost regression. This is not product acceptance or production authorization.
**Branch:** `feature/e1-core-c2-cost-integrity`  
**Residual implementation SHA:** `99c3b70c9a14ba49056ef4c031e55d08ce8ce4b7`  
**CI-observed tip:** `39f125c2fdedcd1ba66c8f8ae284867c406a6240` — five CI SUCCESS. Local count on that tip: **724 PASS / 2 SKIP**. This registration commit does not change tests.  
**Prior integrity tip:** `122d5f8a177e5f94cccc83129515790b262ed372` (five CI SUCCESS, 723 PASS / 2 SKIP; code gate `5a3da11219a626dfa5dcfb32b82a121679f3809d`)  
**Prior reviewed tip:** `9fe0a02bd332eb645a1a098b6dce8fee1ccad777` (five CI SUCCESS, 719 PASS / 2 SKIP)  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/193 → `feature/e1-core-c1-integrity`  
**Base:** `feature/e1-core-c1-integrity` @ `dfbdf1562c5459f6cb9ed5ba008968c944d29541`  
**Prior tip (pre-correction):** `95103a3b411f07995649579d837d7b29f28760b8`  
**Prior accepted:** E1-C1 @ `7f7fd1b357cf59a44180708d5226fa5daba23ce0`; E1-B @ `7b33d05…`; E1-A @ `d70521f…`  
**Primary IDs (remain PARTIAL):** ACC-12, ACC-13, ACC-14, ACC-15, ACC-16, ACC-17  
**Supporting:** ACC-03, ACC-04, ACC-05  
**Open policy:** ACC-20, ACC-21  
**ECC:** FALLBACK — `docs/stabilization/E1-CORE-C2-ECC-FALLBACK-REVIEW-2026-12-12.md`

## 0. Scope

Preserve ExactDecimal / WAC / proportional consideration / COGS algorithms. Bounded corrections after independent review of tip `95103a3`:

1. Asset precision at real posting boundaries (shared domain contract).
2. Scope-aware cost-basis honesty (confirmed ≠ operational WAC label).
3. Real posting COGS honesty scenarios.
4. Independent fineness expected + residual via posts.
5. Backup → restore round-trip into disposable SQLite.
6. Residual sale gate on `99c3b70`: full operational reconciliation before COGS. Equal quantity does not authorize contaminated carrying (`1,066,666,667` after rejected provisional buy and sell).

No second engine. No C3–C5 / E2 / FX-NRV policy invention. No merge/prod. No historical WAC repair.

## 1. Paths

| Item | Path |
|------|------|
| Exact money/metal | `lib/domain/accounting/zar_exact_money_and_metal.dart` |
| Posting precision contract | `lib/domain/accounting/zar_asset_posting_validation.dart` |
| Wired boundaries | `zar_post_accounting_event.dart` (`_tradeAgreement`, `_openingInventory`, `_physicalDelivery`, sale gate uses full operational `reconcile` before COGS) |
| WAC / residual | `lib/domain/accounting/zar_cost_basis.dart` (preserved) |
| Cost reconciliation (shared) | `lib/domain/accounting/zar_cost_layer_reconciliation.dart` |
| Cost honesty + purchase consumer | `zar_financial_queries.projectCostBasisHonesty` / `projectPurchasePosition` |
| Trusted currency catalog | ledger `trustedCurrencyCodes` + hydrate from `zar_currency_types` |
| Read models | `zar_financial_read_models.dart` (`ZarCostBasisHonesty`, nullable purchase carrying) |
| Fixtures | `test/accounting/zar_e1_core_c2_cost_integrity_test.dart` |

## 2. Fixtures (expected = actual)

| Fixture | Test name | Expected | Actual |
|---------|-----------|----------|--------|
| A precision @ post | `TOMAN/IRR helpers; USD posting accepts 100.25 rejects…` | USD 100.25 ok; 100.251/0/frac-coin/bad-fineness denied; durable maps unchanged for denies | PASS |
| B independent fineness | `mithqal 4.6083g; independent 98.666… @750 under half-up scale 12` | math 98.666…; half-up₁₂ → `98.666666666667` literal | PASS |
| C WAC | `100g/1B + 50g/600M − sell30g…` | rem120; carry1.28B; COGS320M; GP70M | PASS |
| D residual posts | `33+33+34 via deliveries; sell depletion…` | inv debits 33+33+34; 740 pool sell 40+60 → qty0 cost0 | PASS |
| E isolation | `740≠750 pools; custody…` | pools separate; custody no owned cost; transfer no P&L | PASS |
| F COGS + scope | `positive COGS; rounding-zero…; scope honesty` | +COGS100M; zero-COGS omit lines; missing/mismatch block; ops 150/1.6B incomplete; conf 100 / carrying null; sensitive deny | PASS |
| G restore | `restore into disposable DB; qty/cost/journals/COGS…` | restoreBackup round-trip; sale COGS100M; idempotent replay | PASS |
| H1 canonical unit | `mithqal posts as grams; gram input is not converted again` | 1 mithqal → 4.6083g; 10 mithqal → 46.083g; gram 4.6083 same qty/cost | PASS |
| H2 trusted scale | `caller scale cannot widen USD…` | USD 100.251 + payload scale 5 rejected; ZZZ/CHF fail closed; trusted CHF 10.25 accepted, 10.251 rejected | PASS |
| H3 reconciliation | `mismatched, rejected, conflict and missing…` | owned 100 vs layer 150 → carrying null; ack-only 100/1B disclosed; provisional ops 150/1.6B; rejected/conflict/missing carrying null | PASS |
| H4 sensitive profit | `member without sensitive view…` | owner profit 100M and carry 900M; member profit null, carry null, qty 90; honesty unavailable | PASS |
| I sale carrying | `equal qty with contaminated carrying 1066666667 blocks the next sale` | clean sale 90g/900M; provisional-consistent sale 140g/1493333334; after rejected provisional buy+sell, ops qty 100 matches layer qty but carrying 1066666667 is withheld; next sale denied; durable events/journals/movements/obligations/fulfilments/cost/receipts/outbox unchanged | PASS |

## 3. Requirement mapping

| ID | Coverage in this package |
|----|--------------------------|
| ACC-12 | TOMAN↔IRR helpers; ExactDecimal 0.1+0.2 |
| ACC-13 | Shared posting validation: currency scale, coin integer, fineness, zero qty, identity |
| ACC-14 | mithqal 4.6083; pure/equivalent fineness; independent half-up₁₂ expected |
| ACC-15 | WAC pool; restore round-trip; scope honesty; no market substitution |
| ACC-16 | Positive COGS; documented zero from floor; missing/mismatch/contaminated carrying block the sale |
| ACC-17 | 33+33+34 via actual deliveries; final depletion zeros |
| ACC-03/04/05 | Asset/ownership isolation fixture E |
| ACC-20/21 | Still open policy — not closed here |

## 4. Verification

| Check | Expected | Actual |
|-------|----------|--------|
| analyze `--no-fatal-infos` | 0 errors | **PASS** (25 pre-existing infos) |
| C2 suite A–I | 12 PASS | **12 PASS** |
| flutter test | green + 2 SKIP | **724 PASS / 2 SKIP** |
| five CI on prior tip `122d5f8` | SUCCESS | **SUCCESS** (unchanged historical result; not re-run as this residual) |
| five CI on `39f125c` | SUCCESS | **SUCCESS** (flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian). Job log body was not readable without auth; conclusions were read from the public check-runs API. |

## 5. Limitations

- E1-C2 is **ACCEPTED — DEV SCOPE ONLY**. Product ACC-* IDs stay unclosed (PARTIAL / not product-accepted). Do not reopen C2 for unrelated later requirements.
- Confirmed carrying is not reconstructed. No historical WAC repair and no second cost engine. A contaminated layer that again matches operational quantity stays unusable for COGS until valid cost evidence exists.
- Workspace-wide WAC ≠ cashbox-specific historical cost.
- Custom currency catalog lifecycle and end-to-end catalog hydration remain part of subsequent engineering acceptance. `trustConfiguredCurrencies` is test-driven; hydrate loads archived=0 codes only when a unified local database exists.
- ACC-20/21 open; returns/reversals → C3; full reports → C4; Dart/PB parity → C5. No C3–C5 in this residual.
- Two snapshot SKIPs retained.
- Historical E1-A CI failure at `909e659` is superseded by accepted E1-A `d70521f`. It is not reopened.
