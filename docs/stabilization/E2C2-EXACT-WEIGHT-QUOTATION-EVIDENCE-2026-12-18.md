# E2-C2 — Exact Weight, Fineness & Quotation Contract

**Package status:** **E2-C2 — NOT ACCEPTED — PENDING INDEPENDENT IMPLEMENTATION REVIEW**  
**Owner authorization:** implementation authorized (DEV scope only) — **not** product acceptance, accounting-policy approval, production readiness, merge, or C3.  
**Primary Requirement IDs:** **MLT-02** (partial); **ACC-14** (preserve accepted baseline; extend evidence).  
**153 Requirement IDs / InitialStatus:** unchanged.  
**ECC:** FALLBACK.

---

## 1. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Accepted C1 engineering (frozen) | `f1e02ec2a1929ef35a786e4f0d1929a3e49c5cfe` |
| C1 acceptance documentation HEAD | `270d39707b38cd054ec43eb2e23a63a3be93d295` |
| C1 independent acceptance review | `6416591210` |
| Accepted E2-C design | `2acd182a71ca0fa5a2e110e94428639b17f6e9e8` |
| Frozen B5 engineering | `e7ffd9474bdab27fa5bb3e6eea3b312fe1fd0e6a` |
| Authoritative contract | `docs/stabilization/E2C-MELTED-GOLD-DESIGN-CONTRACT-2026-12-18.md` §5 / §14 C2 |
| Implementation branch | `feature/e2c2-exact-weight-quotation` (from C1 docs HEAD `270d397…`) |
| Draft PR base | `feature/e2c1-melted-lot-assay-foundation` |
| **E2-C2 engineering HEAD** | **`37a131e8f6c4dc11ec3df71142d912404d6e77da`** — Draft [#207](https://github.com/sepehrraeisi/ZAR/pull/207) CI pin only (do not merge) |
| Draft PR (package) | [#206](https://github.com/sepehrraeisi/ZAR/pull/206) stacked on C1 branch |
| **E2-C2 CI-verified documentation SHA** | **`4d7589ee648b86bd80ce9a500c3c5778b4c270eb`** — Phase A2 `50374961426`; Supply `50374961181` |

---

## 2. Architectural audit (pre-impl)

| Area | Finding |
| --- | --- |
| ExactDecimal / BigInt | `ZarExactDecimal` + `ZarManufacturedPricingCalculator.roundHalfUpQuotient` — reused for money path only |
| ACC-14 metal helpers | `ZarExactMoneyAndMetal` mithqal→g, pure grams, equivalent@ref (scale-12 display) — preserved; O1–O3 reuse |
| Manufactured pricing | Formula `N×F×R/F_ref` (no `W_ref`) — **not** coupled; C2 uses `N×F×Q/(F_ref×W_ref)` in new module |
| Mithqal constant | `zarGramsPerMesghal = 4.6083` — single conversion; never commercial quote default |
| Financial commands | Existing `ZarFinancialCommands.postPurchaseAgreement` for Q7 handoff only |
| C1 lots/assays | Untouched; freeze compared in C2 zero-effect fixtures |
| PB / outbox | No new melted quotation PB collection or accounting outbox |

**Minimal changed-file scope:** new `zar_melted_quotation.dart` + barrel export + C2 tests + CI base allowlist for stacked PR + evidence/memory docs.

---

## 3. Changed files and purpose

| Path | Purpose |
| --- | --- |
| `lib/domain/accounting/zar_melted_quotation.dart` | Exact weight helpers + BigInt quotation math + immutable envelope |
| `lib/domain/accounting/zar_accounting.dart` | Export C2 module |
| `test/accounting/zar_e2c2_exact_weight_quotation_test.dart` | O1–O3, Q1–Q7, boundaries, zero-effect, Q7 command handoff |
| `.github/workflows/phase_a2_ci.yml` | Allow PR base `feature/e2c1-melted-lot-assay-foundation` |
| `.github/workflows/supply_chain.yml` | Same allowlist |
| Project State / coverage / blockers / this evidence | Resume memory |

**Untouched:** E1 financial validators; WAC/COGS; C1 lot/assay persistence; B5 oracles; REQUIREMENTS.csv InitialStatus; manufactured pricing policy.

---

## 4. Exact arithmetic and rounding

- Physical mithqal → grams **once** via registered `4.6083`.
- Pure: `alloy × F / 1000` (ACC-14 helper).
- Equivalent@ref: display-only scale-12 half-up (ACC-14 / O3); **never** monetary input.
- Money: BigInt rational `C = (N×F×Q)/(F_ref×W_ref)` then **one** `round_half_up_toman`.
- No double/float; no premature display-round pricing (Q3-neg trap yields 2; money path stays 3).

---

## 5. Quotation envelope

Immutable `ZarMeltedQuotationEnvelope`: `N`, `F`, `Q`, `W_ref`, `F_ref`, `quoteCurrency=TOMAN`, `referenceBasis`, `quoteSource`, `quotedAt`, `roundingPolicyVersion=e2c2-r1-v1`, `previewConsiderationToman`, optional `agreedConsiderationToman` + note + `acceptedAt`, internally derived `contentFingerprint`.

Distinguishes raw inputs / preview / negotiated accept / sealed snapshot. Identity mutation after accept rejected. Fail-closed validation per §5 / task §5 (incl. Q6 mithqal label + 1 g contradiction).

Local/domain evidence only — **no** PB quotation sync authority in C2.

---

## 6. Literal oracle outcomes

| ID | Result |
| --- | --- |
| O1 | `4.6083` g |
| O2 | `74` g pure |
| O3 | `98.666666666667` g display |
| Q1 | exact `296000000`; money `296000000` |
| Q2 | money `296000000` |
| Q3 | exact `2.5`; money `3` |
| Q3-neg | trap `2`; money path `3` |
| Q4–Q6 | reject |
| Q7 | preview `296000000`; agreed `295000000` authoritative |

---

## 7. Zero financial effect

Populated melted purchase+delivery + C1 lot baseline. Quote calc / display / envelope accept leave events/journals/movements/obligations/cost layers/accounts/periods/policies/outbox/C1 lot+assay freeze unchanged.

Q7: quote-only freeze intact; separate `postPurchaseAgreement(..., amountToman: agreed 295000000)` mutates ledger — preview never posted as consideration.

---

## 8. Local verification (pre-CI)

| Suite | Result |
| --- | ---: |
| C2 focused | **18 PASS** |
| C2 + C1 + E1-C2/ACC-14 slice | **41 PASS** |
| `flutter analyze --no-fatal-infos` | exit **0** (pre-existing infos only) |
| Full Flutter `ZAR_B5_REQUIRE_SYNC=1` | **952 PASS / 3 SKIP / 0 FAIL** locally |
| Web release | **SUCCESS** (`√ Built build\web`) |

---

## 9. CI verification

Frozen C1 CI baseline: **936 PASS / 1 SKIP**. C2 adds **18** tests (954 total); **no** new SKIP.

### CI verification (engineering HEAD `37a131e…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50373605583](https://github.com/sepehrraeisi/ZAR/actions/runs/50373605583) |
| pocketbase-authorization | SUCCESS | [50373605583](https://github.com/sepehrraeisi/ZAR/actions/runs/50373605583) |
| secrets-scan | SUCCESS | [50373605669](https://github.com/sepehrraeisi/ZAR/actions/runs/50373605669) |
| dependency-sbom | SUCCESS | [50373605669](https://github.com/sepehrraeisi/ZAR/actions/runs/50373605669) |
| GitGuardian Security Checks | SUCCESS | Draft [#207](https://github.com/sepehrraeisi/ZAR/pull/207) @ `37a131e…` |

Raw Flutter CI (`ZAR_B5_REQUIRE_SYNC=1`): **954 PASS / 1 SKIP / 0 FAIL**. E1-C5: dartMatched=34; rejectionChecks=19; pbMatched=34. Web release SUCCESS in flutter-checks.

### CI verification (prior documentation tip `e2e5c43…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50373457905](https://github.com/sepehrraeisi/ZAR/actions/runs/50373457905) |
| pocketbase-authorization | SUCCESS | [50373457905](https://github.com/sepehrraeisi/ZAR/actions/runs/50373457905) |
| secrets-scan | SUCCESS | [50373457795](https://github.com/sepehrraeisi/ZAR/actions/runs/50373457795) |
| dependency-sbom | SUCCESS | [50373457795](https://github.com/sepehrraeisi/ZAR/actions/runs/50373457795) |
| GitGuardian Security Checks | SUCCESS | Draft [#206](https://github.com/sepehrraeisi/ZAR/pull/206) @ `e2e5c43…` |

### CI verification (final documentation tip `4d7589e…` — post-engineering diff docs-only)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50374961426](https://github.com/sepehrraeisi/ZAR/actions/runs/50374961426) |
| pocketbase-authorization | SUCCESS | [50374961426](https://github.com/sepehrraeisi/ZAR/actions/runs/50374961426) |
| secrets-scan | SUCCESS | [50374961181](https://github.com/sepehrraeisi/ZAR/actions/runs/50374961181) |
| dependency-sbom | SUCCESS | [50374961181](https://github.com/sepehrraeisi/ZAR/actions/runs/50374961181) |
| GitGuardian Security Checks | SUCCESS | Draft [#206](https://github.com/sepehrraeisi/ZAR/pull/206) @ `4d7589e…` |

Requirements blob unchanged vs engineering `37a131e…`. No recursive CI pin chain.

---

## 10. Known limitations / deferred

- No C3 purchase/sale/settlement orchestration or lot allocation.
- No PB melted quotation sync.
- No product UI / readiness / GATE-06.
- Hypothetical quote bases ≠ approved Iranian market conventions.
- **MLT-02 remains PARTIAL.**

---

## 11. Disposition

**E2-C2 — NOT ACCEPTED — PENDING INDEPENDENT IMPLEMENTATION REVIEW**

Do not commence C3. No merge / force-push / production / self-acceptance.
