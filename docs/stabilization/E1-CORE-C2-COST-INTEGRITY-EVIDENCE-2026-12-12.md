# E1-C2 — Exact arithmetic & cost integrity (evidence)

**Status:** **NOT ACCEPTED** — pending independent review (DEV SCOPE draft only).  
**Branch:** `feature/e1-core-c2-cost-integrity`  
**Tip SHA (CI):** `e07a8f227914f1ec890c3e923bb1dafdc59c0ae8`  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/193 → `feature/e1-core-c1-integrity`  
**Base:** `feature/e1-core-c1-integrity` @ `dfbdf1562c5459f6cb9ed5ba008968c944d29541`  
**Prior accepted:** E1-C1 @ `7f7fd1b357cf59a44180708d5226fa5daba23ce0`; E1-B @ `7b33d05…`; E1-A @ `d70521f…`  
**Primary IDs (remain PARTIAL):** ACC-12, ACC-13, ACC-14, ACC-15, ACC-16, ACC-17  
**Supporting:** ACC-03, ACC-04, ACC-05  
**Open policy:** ACC-20, ACC-21  
**ECC:** FALLBACK — `docs/stabilization/E1-CORE-C2-ECC-FALLBACK-REVIEW-2026-12-12.md`

## 0. Scope

Preserve existing ExactDecimal / WAC / proportional consideration / COGS domain algorithms. Add explicit TOMAN↔IRR and fineness helpers; cost-basis honesty query (workspace-wide current layer ≠ cashbox-historical). Independent fixtures A–G. No second engine. No C3–C5 / E2 / FX-NRV policy invention.

## 1. Paths

| Item | Path |
|------|------|
| Exact money/metal | `lib/domain/accounting/zar_exact_money_and_metal.dart` |
| WAC / residual | `lib/domain/accounting/zar_cost_basis.dart` (preserved) |
| COGS recognition | `zar_post_accounting_event.dart` (preserved) |
| Cost honesty query | `zar_financial_queries.projectCostBasisHonesty` |
| Fixtures | `test/accounting/zar_e1_core_c2_cost_integrity_test.dart` |

## 2. Fixtures (expected = actual)

| Fixture | Expected | Actual |
|---------|----------|--------|
| A TOMAN/IRR + USD | 1,234,567→12,345,670; USD100.25; rejects | PASS |
| B mithqal/fineness | 4.6083g; 74 pure; 98.666…@750; identity intact | PASS |
| C WAC | rem120g; carry1.28B; COGS320M; GP70M | PASS |
| D residual | 33+33+34=100; final qty/cost zero | PASS |
| E isolation | 740≠750; custody no owned cost; transfer no P&L | PASS |
| F COGS honesty | zero allocate OK; missing cost blocks; cashbox historical incomplete | PASS |
| G persist | rehydrate; replay; durable deny equal | PASS |

## 3. Verification

| Check | Expected | Actual |
|-------|----------|--------|
| analyze | 0 errors | **PASS** (info-only pre-existing) |
| flutter test | green + 2 SKIP | **719 PASS / 2 SKIP** |
| five CI on `e07a8f2` | SUCCESS | **SUCCESS** |

## 4. Limitations

- E1-C2 **NOT ACCEPTED** until independent review.
- Product ACC-* IDs stay PARTIAL.
- Workspace-wide WAC is not cashbox-specific historical cost.
- ACC-20/21 open; returns/reversals → C3; full reports → C4; Dart/PB parity → C5.
- Two snapshot SKIPs retained.
