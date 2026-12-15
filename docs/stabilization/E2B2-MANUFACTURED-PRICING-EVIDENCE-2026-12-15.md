# E2-B2 — Manufactured Gold Commercial Pricing & Versioned Policy Snapshots

**Package status:** **NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**Not:** product acceptance, GLD-03/TX-14 completion, tax liability posting, financial sale posting, B3–B5, readiness promotion, production.

**Primary Requirement IDs (coordination only):** GLD-03, TX-14 — **incomplete**.  
**ACC-21:** remains **OPEN** (hypothetical tax preview only).

## Design / prior acceptance baselines

| Role | SHA / note |
| --- | --- |
| E2-B design accepted HEAD | `fd8f9e675263ea8f4629420e7c73258a442ddc74` |
| Numerical-final content | `ee932d5261339bcc377362507e3ccbf4eb228bbf` |
| E2-B1 ACCEPTED — DEV SCOPE ONLY | impl `deb39f9…` / CI `c6c5c27…` / evidence `f9ac61f…` |
| Stacked base | `feature/e2b1-manufactured-identity` @ acceptance docs tip |

## SHAs

| Role | SHA |
| --- | --- |
| Implementation | `535a40f01dd85ef079d4ae78b1a9305deb35d4c8` |
| Reviewed / CI-verified tip | *(fill after CI)* |
| Evidence tip (docs-only; may differ) | *(single pin after CI; no SHA chase)* |
| Branch | `feature/e2b2-manufactured-pricing` |
| Draft PR | *(fill after create)* |

## Scope delivered

- Pure deterministic `ZarManufacturedPricingCalculator` (ExactDecimal / integer-scaled; one money round for `M_ref`).
- Labour modes: none / fixed / weight / percent (explicit base).
- Markup modes: none / fixed / percent (explicit base).
- Discount validation; multi-line residual allocation.
- Hypothetical tax preview labeled separately; **no tax journal / liability**.
- Immutable versioned pricing snapshots with authorized SQLite persistence (schema 6).
- Zero financial side effects from pricing/snapshot; B1 manufactured posting gates preserved.

## Independent fixtures A–Q

Covered in `test/accounting/zar_e2b2_manufactured_pricing_test.dart` with oracle literals independent of the calculator.

## Local verification

| Suite | Result |
| --- | ---: |
| Focused B2 suite | **14 PASS** (fixtures A–Q) |
| Focused B1 suite | **15 PASS** |
| `test/industry/` | **30 PASS** |
| `flutter test` full | **846 PASS / 1 SKIP** |
| `flutter analyze --no-fatal-infos` | exit **0**; **25 info**, 0 warning, 0 error |
| E1-C5 Dart parity | dartMatched=34; rejectionChecks=19 PASS |

## Five required CI checks

| Check | Conclusion | Run |
| --- | --- | --- |
| flutter-checks | pending | |
| pocketbase-authorization | pending | |
| secrets-scan | pending | |
| dependency-sbom | pending | |
| GitGuardian Security Checks | pending | |

CI base allowlist adds `feature/e2b1-manufactured-identity` — job contents unchanged.

## Governance preserved

E1/E2-A/E2-B1 DEV accepted · E2-B design accepted bounded · InitialStatus×153 · REQUIREMENTS.csv byte-stable · GLD-01/02/03/04 incomplete · ACC-20/21 OPEN · GATE-05/06 OPEN · P6-I1 OPEN · ECC FALLBACK · PB E3 · no B3–B5 · no merge/force/prod · PR #198/#199 Draft preserved.

**Final disposition:** **E2-B2 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
