# E2-B2 — Manufactured Gold Commercial Pricing & Versioned Policy Snapshots

**Package status:** **NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**Not:** product acceptance, GLD-03/TX-14 completion, tax liability posting, financial sale posting, B3–B5, readiness promotion, production.

**Primary Requirement IDs (coordination only):** GLD-03, TX-14 — **incomplete**.  
**ACC-21:** remains **OPEN** (hypothetical tax preview only).  
**ACC-20:** remains **OPEN**.

## Design / prior acceptance baselines

| Role | SHA / note |
| --- | --- |
| E2-B design accepted HEAD | `fd8f9e675263ea8f4629420e7c73258a442ddc74` |
| Numerical-final content | `ee932d5261339bcc377362507e3ccbf4eb228bbf` |
| E2-B1 ACCEPTED — DEV SCOPE ONLY | impl `deb39f9…` / CI `c6c5c27…` / evidence `f9ac61f…` |
| Stacked base | `feature/e2b1-manufactured-identity` @ `bf0dca36eeec5ca88e1fcf8ba9288236f2235320` |
| Prior B2 submission (superseded by R1–R5) | impl `535a40f…` / CI `1b6263d…` / evidence `1422697…` |

## SHAs

| Role | SHA |
| --- | --- |
| Implementation (R1–R5) | `3b030b848083d095b5a2d4c9d91d03eb783ee4ac` |
| Reviewed / CI-verified tip | `46c1906b19dd0e9ec2342ae86f2da5fd0450f76d` |
| Evidence tip (docs-only; this pin) | *(this commit; no further SHA chase)* |
| Branch | `feature/e2b2-manufactured-pricing` |
| Draft PR | [#200](https://github.com/sepehrraeisi/ZAR/pull/200) (Draft; base `feature/e2b1-manufactured-identity`) |

## Residual closure (R1–R5)

| ID | Result |
| --- | --- |
| **B2-R1** catalog bind | **PASS** — authoritative SQLite catalog required; N/F/P + sealed attrs compared; missing/foreign/fabricated rejected before mutation |
| **B2-R2** complete policy | **PASS** — canonical `policyInput` persisted; round-trip recompute; same money / different base distinguishable; missing fixed + conflicting modes rejected; supported vs deferred bases documented |
| **B2-R3** immutable integrity | **PASS** — unmodifiable allocations; SHA-256 derived fingerprint; hydrate recomputes policy + verifies fp; stale fp / corrupt payload rejected; identical replay OK |
| **B2-R4** allocation integrity | **PASS** — bounded rounding residual only; 5M+5M→10,000,001 OK; 1+1 vs 10,000,001 rejected; negative/zero lines rejected; consideration/discount/tax/residual separated |
| **B2-R5** exact arithmetic | **PASS** — BigInt half-up (no platform `int` narrowing); weight labour half-toman; fractional %; >JS-safe and >i64 BigInt OK; digit ceiling reject; `netRefGrams` display-only |

## Independent fixtures A–Q (preserved)

| ID | Independent expected | Observed |
| --- | --- | --- |
| A–L numerical | prior oracles unchanged | PASS |
| M–P snapshot | catalog-backed; reopen; authz; duplicate | PASS |
| Q side effects | No AE/JE/PAM/TO/CBL/outbox; posting denied | PASS |

## Local verification

| Suite | Result |
| --- | ---: |
| Focused B2 suite | **20 PASS** (A–Q + R1–R5) |
| Focused B1 suite | **15 PASS** |
| `test/industry/` | **30 PASS** |
| `flutter test` full | **852 PASS / 1 SKIP** |
| `flutter analyze --no-fatal-infos` | exit **0**; **25 info**, 0 warning, 0 error |
| E1-C5 Dart parity | dartMatched=34; rejectionChecks=19 PASS |

## Five required CI checks

CI-verified tip: `46c1906b19dd0e9ec2342ae86f2da5fd0450f76d`

| Check | Conclusion | Run |
| --- | --- | --- |
| flutter-checks | **pass** | [49501398220](https://github.com/sepehrraeisi/ZAR/actions/runs/49501398220) / job 152392592473 |
| pocketbase-authorization | **pass** | [49501398220](https://github.com/sepehrraeisi/ZAR/actions/runs/49501398220) / job 152392592880 |
| secrets-scan | **pass** | [49501398234](https://github.com/sepehrraeisi/ZAR/actions/runs/49501398234) / job 152392506481 |
| dependency-sbom | **pass** | [49501398234](https://github.com/sepehrraeisi/ZAR/actions/runs/49501398234) / job 152392506115 |
| GitGuardian Security Checks | **pass** | dashboard.gitguardian.com |

CI highlights: Analyze **25 info**; Dart/PB parity **34/34**; RejectionChecks=**19**; **sync=PASS**; Flutter **852 passed / 1 skipped**; Web artifact SUCCESS.

## Governance preserved

E1/E2-A/E2-B1 DEV accepted · E2-B design accepted bounded · InitialStatus×153 · REQUIREMENTS.csv byte-stable · GLD-01/02/03/04 incomplete · TX-14 incomplete · ACC-20/21 OPEN · GATE-05/06 OPEN · P6-I1 OPEN · ECC FALLBACK · PB E3 · no B3–B5 · no merge/force/prod · PR #198/#199/#200 Draft preserved.

**Final disposition:** **E2-B2 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
