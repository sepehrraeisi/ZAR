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

## SHAs (fill after residual closure commit)

| Role | SHA |
| --- | --- |
| Prior reviewed HEAD | `3a573054cc36a17e3928308b7fb231cb0d2e83c7` |
| Prior implementation | `9c69ad932de62ef2725160865f1a91d611b5ad19` |
| Prior CI-verified tip | `73d83dd7fe9f09051d2dd743f3754e3e001dc810` |
| Residual implementation | `ac445afe5784d869979912c187aabbf702185f15` |
| Reviewed / CI-verified tip | `39f4f18a38a37900ad8854ca0c1c5c1ac77c6c82` |
| Evidence tip | `39f4f18a38a37900ad8854ca0c1c5c1ac77c6c82` |
| Branch | `feature/e2b1-manufactured-identity` |
| Draft PR | [#199](https://github.com/sepehrraeisi/ZAR/pull/199) |

## Residual closure (B1-R1…R5)

| ID | Result |
| --- | --- |
| **B1-R1** Catalog auth bypass | **Closed** — removed unconstrained `insertManufacturedCatalogRow`; public write is `insertAuthorizedManufacturedCatalogRow` (trusted actor + owner + typed mgold record + workspace/identity match + txn verify/rollback). Raw SQL injection is out of app threat model. |
| **B1-R2** Pure-metal arithmetic | **Closed** — `P = N × F × 0.001` ExactDecimal multiply only (no divide `decimalPlaces:12`). Literals: 4×750→3; 10×740→7.4; fractional F; `1e-12×1→1e-15`. |
| **B1-R3** Durable rejection | **Closed** — outbox-enabled unified SQLite; `e1c5DurableCanonical` + catalog + pending outbox + `zar_deals` + ledger counts; opsWriter not invoked. |
| **B1-R4** Entry-point rejection | **Closed** — actual `postPurchaseAgreement`, `postSaleAgreement`, `postQuickAdd` (manufactured label), live writer opening/trade, engine `repo.post`, contradictory `assetType=manufactured` + `gold:750`; no silent melted fallback. |
| **B1-R5** Evidence accuracy | **Closed here** — CI analyzer exit **0** (Analyze step SUCCESS); **25 issues found** (local severity: **25 info / 0 warning / 0 error**). Not described as clean. CI allowlist add for `feature/e2a-industry-capabilities` base does **not** weaken required checks. |

## Scope / non-claims

Identities `mgold:piece:` / `mgold:sku:`; sealed catalog; eligibility isolation; fail-closed financial posting; readiness **undeveloped**.  
No B2–B5, SKU-WAC, historical reclassification, PB industry E3, readiness promotion.

## Local verification (residual tip `ac445af…`)

| Suite | Result |
| --- | ---: |
| B1 residual suite | 9 PASS |
| `test/industry/` | 30 PASS |
| `flutter test` full | 826 PASS / 1 SKIP |
| `flutter analyze --no-fatal-infos` | exit **0**; **25 info**, 0 warning, 0 error |
| E1-C5 Dart parity | dartMatched=34; rejectionChecks=19 PASS |

## CI verification (tip `39f4f18…`; residual code `ac445af…` / intermediate CI tip `82895cf…`)

| Suite | Result |
| --- | ---: |
| `flutter test` | **826 passed, 1 skipped** |
| `flutter analyze --no-fatal-infos` | exit **0**; **25 issues found** (not clean; local severity 25 info / 0 warning / 0 error) |
| E1-C5 Dart/PB parity | dartMatched=34; pbMatched=34; rejectionChecks=19; sync=PASS |
| Web build | SUCCESS (`✓ Built build/web`) |

## CI workflow note (PR #199)

`.github/workflows/phase_a2_ci.yml` + `supply_chain.yml` add PR **base** `feature/e2a-industry-capabilities` so stacked Draft PR #199 receives the same five required checks. Job contents unchanged — verification not weakened.

## Five required CI checks (tip `39f4f18…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | run [49393273670](https://github.com/sepehrraeisi/ZAR/actions/runs/49393273670) / job 152023125691 |
| pocketbase-authorization | SUCCESS | run [49393273670](https://github.com/sepehrraeisi/ZAR/actions/runs/49393273670) / job 152023126719 |
| secrets-scan | SUCCESS | run [49393273908](https://github.com/sepehrraeisi/ZAR/actions/runs/49393273908) / job 152022952567 |
| dependency-sbom | SUCCESS | run [49393273908](https://github.com/sepehrraeisi/ZAR/actions/runs/49393273908) / job 152022953169 |
| GitGuardian Security Checks | SUCCESS | dashboard.gitguardian.com (PR #199) |

Prior residual-code CI tip `82895cf…`: Phase A2 `49390851201`, Supply Chain `49390851291` (also five SUCCESS).

## Governance preserved

InitialStatus ×153 · REQUIREMENTS.csv byte-stable · E2-A/E1 DEV · E2-B design accepted bounded · one engine · ACC-20/21 OPEN · GATE-05/06 OPEN · P6-I1 OPEN · ECC FALLBACK · PB E3 · no merge/force/prod · PR #199 Draft.

**Final disposition:** **E2-B1 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
