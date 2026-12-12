# E1-B — Layer boundaries (evidence)

**Status:** IMPLEMENTED on `feature/e1b-layer-boundaries` — **NOT ACCEPTED** pending independent review.  
**Base:** E1-A closure tip `3346f81e217f16dc31d63c99cc3548268f2c086c` (accepted impl `d70521f`).  
**Implementation tip:** `a366b6865411641061f728c96b2d5c50490a189a`  
**Final HEAD:** `6fc3238333f747e2dd477355f35a9ce22c842fed` (CI allowlist + evidence)  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/191 → `feature/e1a-application-contracts`  
**CI (exact tip `6fc3238`):** five checks SUCCESS; GitHub Actions **704 PASS / 2 SKIP**.  
**Requirement touchpoints (remain PARTIAL):** PRD-03, ACC-22, UX-22 (architecture honesty).  
**ECC:** FALLBACK — `docs/stabilization/E1B-ECC-FALLBACK-REVIEW-2026-12-12.md`

## 0. Objective

Enforce Presentation → Application → Domain → Persistence:

- Invert domain→application DTO ownership for person balance and cash projections.
- Keep a single accounting engine; no second reader/writer.
- Authority decisions stay in application (`ZarFinancialQueries` / commands).

## 1. Dependency analysis (before → after)

| Symbol | Before | After |
|--------|--------|-------|
| `ZarCanonicalCustomerBalance` | imported `application/customer_operational_balance_projector.dart` | imports `zar_person_balance_models.dart` (domain) |
| `ZarCanonicalCashProjector` | imported `application/zar_cash_projector.dart` | imports `zar_cash_projection_models.dart` (domain) |
| Result DTOs | lived under application | `lib/domain/accounting/zar_person_balance_models.dart`, `zar_cash_projection_models.dart` |
| Legacy projectors | owned DTOs | re-export domain models; remain application adapters over ops docs |
| `ZarFinancialQueries` | returned domain projectors directly | passes through `ZarFinancialPresentationAdapters` after authority resolve |

## 2. Real consumers

| Path | Consumer |
|------|----------|
| Domain projectors | `ZarFinancialQueries.projectPersonBalance` / `projectCashbox`; commands completeness gate; E1-A/E1-B tests |
| Adapters | `ZarFinancialPresentationAdapters` used by queries |
| Application re-exports | existing presentation/tests importing `customer_operational_balance_projector.dart` / `zar_cash_projector.dart` |
| Shell | still uses `ZarFinancialQueries` for authority (unchanged architecture) |

## 3. Fixtures (Expected → Actual)

| ID | Expected | Actual |
|----|----------|--------|
| B1 | No `lib/domain/**` → application / Flutter imports | PASS |
| B2 | Domain person payable 1B after buy; adapter identity; denied → null | PASS |
| B3 | Canonical customer/cash sources have no `application/` import | PASS |
| E1-A | Prior fixtures preserved | PASS |

Source: `test/accounting/zar_e1b_layer_boundaries_test.dart`

## 4. Local verification

| Check | Result |
|-------|--------|
| analyze | 0 errors (infos only) |
| full `flutter test` | **704 PASS / 2 SKIP** |
| production `foundationEnabled` | false |

## 5. Retained limitations

E1-A retained limitations unchanged (snapshot SKIPs, shell E2E, Dart↔PB parity, WAC/reporting, biometric/hydration). E1-B does not claim product ID ACCEPTED.

## 6. E1 Core backlog (unchanged)

See `E0-CORRECTED-BACKLOG-2026-12-10.md`. No E2, no foundation prod, no merge.

E1-B remains **NOT ACCEPTED**.
