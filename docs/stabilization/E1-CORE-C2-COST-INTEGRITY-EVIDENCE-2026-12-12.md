# E1-C2 — Exact arithmetic & cost integrity (evidence)

**Status:** **NOT ACCEPTED** — bounded corrections applied; pending fresh independent review (DEV SCOPE draft only).  
**Branch:** `feature/e1-core-c2-cost-integrity`  
**Tip SHA (code):** `522decbf5d6454ade3398928632d055a66fa7850`  
**Tip SHA (docs + CI):** `75c4faead23f918b9554609d4c6eb56a7220458b`  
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

No second engine. No C3–C5 / E2 / FX-NRV policy invention. No merge/prod.

## 1. Paths

| Item | Path |
|------|------|
| Exact money/metal | `lib/domain/accounting/zar_exact_money_and_metal.dart` |
| Posting precision contract | `lib/domain/accounting/zar_asset_posting_validation.dart` |
| Wired boundaries | `zar_post_accounting_event.dart` (`_tradeAgreement`, `_openingInventory`, `_physicalDelivery`, sale mismatch gate) |
| WAC / residual | `lib/domain/accounting/zar_cost_basis.dart` (preserved) |
| Cost honesty + purchase consumer | `zar_financial_queries.projectCostBasisHonesty` / `projectPurchasePosition` |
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

## 3. Requirement mapping

| ID | Coverage in this package |
|----|--------------------------|
| ACC-12 | TOMAN↔IRR helpers; ExactDecimal 0.1+0.2 |
| ACC-13 | Shared posting validation: currency scale, coin integer, fineness, zero qty, identity |
| ACC-14 | mithqal 4.6083; pure/equivalent fineness; independent half-up₁₂ expected |
| ACC-15 | WAC pool; restore round-trip; scope honesty; no market substitution |
| ACC-16 | Positive COGS; documented zero from floor; missing/mismatch block |
| ACC-17 | 33+33+34 via actual deliveries; final depletion zeros |
| ACC-03/04/05 | Asset/ownership isolation fixture E |
| ACC-20/21 | Still open policy — not closed here |

## 4. Verification

| Check | Expected | Actual |
|-------|----------|--------|
| analyze `--no-fatal-infos` | 0 errors | **PASS** (info-only pre-existing) |
| C2 suite | 7 PASS | **7 PASS** |
| C1 + E1-A slice | green | **PASS** |
| flutter test | green + 2 SKIP | **719 PASS / 2 SKIP** on `522decb` |
| five CI on `75c4fae` | SUCCESS | **SUCCESS** (flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian) |

## 5. Limitations

- E1-C2 remains **NOT ACCEPTED** until independent review of this correction tip.
- Product ACC-* IDs stay PARTIAL.
- Confirmed carrying not reconstructed via invented historical WAC when provisional/rejected mix the mutable layer — returns incomplete/null.
- Workspace-wide WAC ≠ cashbox-specific historical cost.
- ACC-20/21 open; returns/reversals → C3; full reports → C4; Dart/PB parity → C5.
- Two snapshot SKIPs retained.
