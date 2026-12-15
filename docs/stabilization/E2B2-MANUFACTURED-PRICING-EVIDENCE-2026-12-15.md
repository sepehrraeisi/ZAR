# E2-B2 — Manufactured Gold Commercial Pricing & Versioned Policy Snapshots

**Package status:** **NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**Not:** product acceptance, GLD-03/TX-14 completion, tax liability posting, financial sale posting, B3–B5, readiness promotion, production.

**Primary Requirement IDs (coordination only):** GLD-03, TX-14 — **incomplete**.  
**ACC-21 / ACC-20:** remain **OPEN**.

## Design / prior acceptance baselines

| Role | SHA / note |
| --- | --- |
| E2-B design accepted HEAD | `fd8f9e675263ea8f4629420e7c73258a442ddc74` |
| E2-B1 ACCEPTED — DEV SCOPE ONLY | impl `deb39f9…` / CI `c6c5c27…` / evidence `f9ac61f…` |
| Prior R1–R5 submission (superseded by F1–F3) | impl `3b030b8…` / CI `46c1906…` / evidence `c1d5137…` |

## SHAs

| Role | SHA |
| --- | --- |
| Implementation (F1–F3) | `91a5b1967cf8c4daf51546b5238a8d2235cdbc8a` |
| Reviewed / CI-verified tip | `9366ef76e4c3e43c645b8b566e6fe49729504c8c` |
| Evidence tip (docs-only; this pin) | *(this commit; no further SHA chase)* |
| Branch | `feature/e2b2-manufactured-pricing` |
| Draft PR | [#200](https://github.com/sepehrraeisi/ZAR/pull/200) (Draft; base B1) |

## Residual / final closure

| ID | Result |
| --- | --- |
| B2-R1 catalog bind | **PASS** (preserved) |
| B2-R5 BigInt arithmetic | **PASS** (preserved) |
| B2-R2 / R3 / R4 | **PASS** (preserved; R4 superseded by F3 witness rule) |
| **F1** policy substitution | **PASS** — optional precomputed pricing removed; snapshot always from `policyInput` recompute |
| **F2** durable-row validator | **PASS** — shared validator on insert verify / read / replay; SQLite column+payload corruption regressions |
| **F3** justified residual | **PASS** — exact pre-rounding witnesses; residual = round(sum)−sum(round); unsupported residual-2 rejected |

## Local verification

| Suite | Result |
| --- | ---: |
| Focused B2 suite | **23 PASS** (A–Q + R1–R5 + F1–F3) |
| Focused B1 + industry + C5 Dart | **46 PASS**; dartMatched=34; rejectionChecks=19 |
| `flutter test` full | **855 PASS / 1 SKIP** |
| `flutter analyze --no-fatal-infos` | exit **0**; **25 info** |

## Five required CI checks

CI-verified tip: `9366ef76e4c3e43c645b8b566e6fe49729504c8c`

| Check | Conclusion | Run |
| --- | --- | --- |
| flutter-checks | **pass** | [49506458151](https://github.com/sepehrraeisi/ZAR/actions/runs/49506458151) / job 152409895068 |
| pocketbase-authorization | **pass** | [49506458151](https://github.com/sepehrraeisi/ZAR/actions/runs/49506458151) / job 152409894546 |
| secrets-scan | **pass** | [49506458090](https://github.com/sepehrraeisi/ZAR/actions/runs/49506458090) / job 152409789696 |
| dependency-sbom | **pass** | [49506458090](https://github.com/sepehrraeisi/ZAR/actions/runs/49506458090) / job 152409789182 |
| GitGuardian Security Checks | **pass** | dashboard.gitguardian.com |

CI highlights: Analyze **25 info**; Dart/PB **34/34**; RejectionChecks=**19**; **sync=PASS**; Flutter **855 passed / 1 skipped**; Web artifact SUCCESS.

## Governance preserved

E1/E2-A/E2-B1 DEV accepted · E2-B design accepted bounded · InitialStatus×153 · REQUIREMENTS.csv byte-stable · GLD-01/02/03/04 + TX-14 incomplete · ACC-20/21 OPEN · GATE-05/06 OPEN · P6-I1 OPEN · ECC FALLBACK · PB E3 · no B3–B5 · no merge/force/prod · PR #198/#199/#200 Draft preserved.

**Final disposition:** **E2-B2 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
