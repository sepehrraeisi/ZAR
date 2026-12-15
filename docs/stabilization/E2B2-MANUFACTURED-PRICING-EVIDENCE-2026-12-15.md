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
| Stacked base | `feature/e2b1-manufactured-identity` @ `bf0dca36eeec5ca88e1fcf8ba9288236f2235320` |

## SHAs

| Role | SHA |
| --- | --- |
| Implementation | `535a40f01dd85ef079d4ae78b1a9305deb35d4c8` |
| Reviewed / CI-verified tip | `1b6263db0bdd93a09bfe50a48cb7364b5d3e04f5` |
| Evidence tip (docs-only; this pin) | *(this commit after CI; no further SHA chase)* |
| Branch | `feature/e2b2-manufactured-pricing` |
| Draft PR | [#200](https://github.com/sepehrraeisi/ZAR/pull/200) (Draft; base `feature/e2b1-manufactured-identity`) |

## Scope delivered

- Pure deterministic `ZarManufacturedPricingCalculator` (ExactDecimal / integer-scaled; one money round for `M_ref`).
- Labour modes: none / fixed / weight / percent (explicit base).
- Markup modes: none / fixed / percent (explicit base).
- Discount validation; multi-line residual allocation.
- Hypothetical tax preview labeled separately; **no tax journal / liability**.
- Immutable versioned pricing snapshots with authorized SQLite persistence (schema 6).
- Zero financial side effects from pricing/snapshot; B1 manufactured posting gates preserved.

## Independent fixtures A–Q (oracle literals)

| ID | Independent expected | Observed |
| --- | --- | --- |
| A weight labour | Material 12,000,000; labour 800,000; total 12,800,000 | PASS |
| B fixed labour | Material 15,000,000; labour 1,000,000; total 16,000,000 | PASS |
| C percentage labour | Material 20,000,000; labour 2,000,000; total 22,000,000 | PASS |
| D fineness normalization | Material 29,600,000 | PASS |
| E half-toman rounding | 10,000,000.5 → 10,000,001 | PASS |
| F multi-line residual | 5,000,000 + 5,000,001 = 10,000,001 | PASS |
| G seller markup 5% | Markup 1,000,000 on 20,000,000 | PASS |
| H non-metal | +500,000; pre-tax 12,500,000; no COGS claim | PASS |
| I tax preview | Pre-tax 18,000,000; tax 1,800,000; preview 19,800,000; not posted | PASS |
| J zeros | Labour/markup/tax = 0 | PASS |
| K invalids | Discount / missing base / malformed rejected | PASS |
| L high-precision | Boundary material 1,334,000 | PASS |
| M–P snapshot | Immutable after rate change; reopen; authz reject; duplicate identity | PASS |
| Q side effects | No AE/JE/PAM/TO/CBL/outbox; posting still denied | PASS |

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

CI-verified tip: `1b6263db0bdd93a09bfe50a48cb7364b5d3e04f5`

| Check | Conclusion | Run |
| --- | --- | --- |
| flutter-checks | **pass** | [49496450216](https://github.com/sepehrraeisi/ZAR/actions/runs/49496450216) / job 152375580585 |
| pocketbase-authorization | **pass** | [49496450216](https://github.com/sepehrraeisi/ZAR/actions/runs/49496450216) / job 152375580074 |
| secrets-scan | **pass** | [49496450380](https://github.com/sepehrraeisi/ZAR/actions/runs/49496450380) / job 152375580775 |
| dependency-sbom | **pass** | [49496450380](https://github.com/sepehrraeisi/ZAR/actions/runs/49496450380) / job 152375580812 |
| GitGuardian Security Checks | **pass** | dashboard.gitguardian.com |

CI flutter-checks highlights (same tip): Analyze **25 issues**; Dart parity dartMatched=**34** rejectionChecks=**19**; PB/sync **sync=PASS** crossAggregate=34; Flutter **846 passed / 1 skipped**; Web preview artifact uploaded SUCCESS.

CI base allowlist adds `feature/e2b1-manufactured-identity` — job contents unchanged.

## Governance preserved

E1/E2-A/E2-B1 DEV accepted · E2-B design accepted bounded · InitialStatus×153 · REQUIREMENTS.csv byte-stable · GLD-01/02/03/04 incomplete · ACC-20/21 OPEN · GATE-05/06 OPEN · P6-I1 OPEN · ECC FALLBACK · PB E3 · no B3–B5 · no merge/force/prod · PR #198/#199 Draft preserved.

**Final disposition:** **E2-B2 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
