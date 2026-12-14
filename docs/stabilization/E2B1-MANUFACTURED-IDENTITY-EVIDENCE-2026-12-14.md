# E2-B1 — Manufactured Gold Identity & Piece Foundation

**Package status:** **NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**Not:** product acceptance, GLD-01/02/03/04 completion, readiness promotion, B2–B5, production.

**Primary Requirement IDs (coordination only):** GLD-01, GLD-02 — **incomplete**.  
**GLD-03 / GLD-04:** incomplete / out of B1.

## Design baseline (immutable)

| Role | SHA |
| --- | --- |
| E2-B design accepted HEAD | `fd8f9e675263ea8f4629420e7c73258a442ddc74` |
| Numerical-final content | `ee932d5261339bcc377362507e3ccbf4eb228bbf` |
| E2-A accepted DEV | `932c8d3484b6e697179c4a04b01a86a583cdc0e0` (PR #198 preserved) |

## SHAs

| Role | SHA |
| --- | --- |
| Prior reviewed HEAD | `9da0bbfb737fc783134c0e0f8a4503c3b19c1bab` |
| Prior residual implementation | `ac445afe5784d869979912c187aabbf702185f15` |
| Final-targeted implementation (F1–F3) | `3f019326489c72216109a93adf73e3f905fb7ab8` |
| Prior reviewed / CI tip (F1–F4) | `7428d01412e59b47fbbd05631bd4a9b30d8d2d07` |
| F1 residual implementation | `deb39f9cabd0157a91235fe0b6b6702fab4e49cd` |
| Reviewed / CI-verified tip | *(fill after CI)* |
| Evidence tip (docs-only; may differ) | *(single pin after CI; no SHA chase)* |
| Branch | `feature/e2b1-manufactured-identity` |
| Draft PR | [#199](https://github.com/sepehrraeisi/ZAR/pull/199) |

## Final-targeted closure (F1–F4)

| ID | Result |
| --- | --- |
| **B1-R2** Pure-metal arithmetic | **Preserved** — `P = N × F × 0.001` ExactDecimal; not redesigned. |
| **F1** Catalog read authz | **Closed** — public reads are `loadAuthorizedManufacturedCatalog[Row]` only. **F1 residual:** removed unauthenticated `diagnosticManufacturedCatalogCanonical` from SQLite IO + stub; durable snapshot lives only as test helper `e2b1TestManufacturedCatalogCanonical` via `rawDatabase`. Authorized write/read unchanged. No claim vs raw SQL / external DB tampering. |
| **F2** Post-commit create window | **Closed** — `insertAuthorizedManufacturedCatalogRow` validates existing catalog integrity inside the txn before insert, returns the verified record; `ZarManufacturedCatalogRepository.create` does not post-commit re-hydrate the full catalog. Corrupt existing row → fail-closed create + durable equality + reopen absence of attempted piece. |
| **F3** Prior coverage restored | **Closed** — assertion map in test file header; restored fineness>1000/negative, weight inconsistency, fractional hydrate count, invalid pure, missing location, sealed mutation, SKU parse, workspace/actor mismatch, corrupt identity/payload mismatch. Transfer gated; delivery/return evidenced unreachable without prior manufactured economic events (obligation_not_found / missing original). Outbox-enabled durable harness preserved. |
| **F4** Evidence accuracy | **Closed here** — records actual reviewed tip + matching CI. Prior Windows background B1 run exit `4294967295` = **interrupted/unsuccessful** (not a pass). Successful local reruns and CI are authoritative. Analyzer: exit **0**, **25 issues** (info); not “clean”. |

## Scope / non-claims

Identities `mgold:piece:` / `mgold:sku:`; sealed catalog; eligibility isolation; fail-closed financial posting; readiness **undeveloped**.  
No B2–B5, SKU-WAC, historical reclassification, PB industry E3, readiness promotion.

## Local verification (F1 residual tip)

| Suite | Result |
| --- | ---: |
| Focused B1 suite | **15 PASS** |
| `flutter test` full | **832 PASS / 1 SKIP** |
| `flutter analyze --no-fatal-infos` | exit **0**; **25 info**, 0 warning, 0 error |
| E1-C5 Dart parity | dartMatched=34; rejectionChecks=19 PASS |
| Interrupted prior Windows B1 background run | exit **4294967295** — unsuccessful/interrupted; **not** counted as pass |

## CI workflow note (PR #199)

`.github/workflows/phase_a2_ci.yml` + `supply_chain.yml` add PR **base** `feature/e2a-industry-capabilities` so stacked Draft PR #199 receives the same five required checks. Job contents unchanged — verification not weakened.

## Five required CI checks (F1 residual tip — fill after CI)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | pending | |
| pocketbase-authorization | pending | |
| secrets-scan | pending | |
| dependency-sbom | pending | |
| GitGuardian Security Checks | pending | |

Prior F1–F4 CI tip `7428d01…`: Phase A2 `49399974959`, Supply Chain `49399975022` (five SUCCESS; 832/1; analyze 25; Dart/PB 34/34; sync=PASS).

## Governance preserved

InitialStatus ×153 · REQUIREMENTS.csv byte-stable · E2-A/E1 DEV · E2-B design accepted bounded · one engine · ACC-20/21 OPEN · GATE-05/06 OPEN · P6-I1 OPEN · ECC FALLBACK · PB E3 · no merge/force/prod · PR #199 Draft.

**Final disposition:** **E2-B1 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
