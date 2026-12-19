# E2-C2 — Exact Weight, Fineness & Quotation Contract

**Package status:** **E2-C2 — ACCEPTED — DEV SCOPE ONLY**  
**Independent acceptance review:** `6422767391` (2026-12-19) — final independent boundary review.  
**Frozen engineering HEAD:** **`0d054fba7e4deb76fecb0a13e4b45ba61c02d638`** — Draft [#206](https://github.com/sepehrraeisi/ZAR/pull/206) Draft/unmerged; CI pin Draft [#209](https://github.com/sepehrraeisi/ZAR/pull/209) (do not merge).  
**CI-verified documentation SHA:** `204aeeb14fc10ba7b2e0c1d5027f648c7fd7c593` (5/5 SUCCESS). Acceptance recording is a later docs-only tip; **do not treat tip as engineering freeze** and **do not recursively pin** that tip.  
**Not:** product acceptance, accounting-policy approval, production readiness, merge, FeatureRegistry readiness, or C3–C5 authorization.  
**Independent review trail:** `6422490845` (R1–R4) → `6422643899` (R1a) → **`6422767391` (DEV acceptance)**. Do **not** reopen without a concrete integrity defect.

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
| Prior C2 engineering HEAD (review `6422490845`) | `37a131e8f6c4dc11ec3df71142d912404d6e77da` |
| Residual engineering HEAD (R1–R4; review `6422490845`) | `a4a9068ab15ea689dbb92cbbc557bd9086b35183` — Draft [#208](https://github.com/sepehrraeisi/ZAR/pull/208) historical pin |
| **E2-C2 accepted / frozen engineering HEAD** | **`0d054fba7e4deb76fecb0a13e4b45ba61c02d638`** — Draft [#209](https://github.com/sepehrraeisi/ZAR/pull/209) CI pin only (do not merge) |
| Independent acceptance review | **`6422767391`** — **ACCEPTED — DEV SCOPE ONLY** |
| Independent boundary review (R1a) | `6422643899` — R1a + outbox fixture; R1/R2/R3/R4 remain accepted |
| Draft PR (package) | [#206](https://github.com/sepehrraeisi/ZAR/pull/206) stacked on C1 branch |
| **E2-C2 CI-verified documentation SHA** | **`204aeeb14fc10ba7b2e0c1d5027f648c7fd7c593`** — Phase A2 `50470725896`; Supply `50470725885` |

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
- `exactConsiderationRational` returns reduced numerator/denominator (e.g. `1/3`); never a rounded 24-decimal approximation.
- No double/float; no premature display-round pricing (Q3-neg trap yields 2; money path stays 3). Q3-neg helper is test-only.

---

## 5. Quotation envelope

Immutable `ZarMeltedQuotationEnvelope`: `N`, `F`, `Q`, `W_ref`, `F_ref`, `quoteCurrency=TOMAN`, `referenceBasis`, `quoteSource`, `quotedAt`, `roundingPolicyVersion=e2c2-r1-v1`, `previewConsiderationToman`, optional `agreedConsiderationToman` + note + `acceptedAt`, internally derived `contentFingerprint`.

Distinguishes raw inputs / preview / negotiated accept / sealed snapshot. Identity mutation after accept rejected. Fail-closed validation per §5 / task §5.

**Residual R1:** wire decode requires canonical decimal strings for `N`/`W_ref`, canonical money strings for `Q` and agreed (strictly positive), typed integer fineness, exact text fields, known policy `e2c2-r1-v1` only, and canonical UTC timestamps. User-input normalization is a separate construction boundary. Fingerprint is verified after typed validation. Unknown policy is rejected even with a recomputed fingerprint.

**R1a (review `6422643899`):** derived `previewConsiderationToman` uses `parseCanonicalNonnegativePreviewMoney` — canonical `'0'` allowed when single half-up of valid `Q>0` inputs yields zero (e.g. `1/3` → `0`); `quotationTomanQ` and `agreedConsiderationToman` remain strictly positive. Malformed zero forms (`0`, `'00'`, `'-0'`, `'0.0'`) rejected. No formula or rounding-policy change.

**Residual R2:** `physicalMithqalLabeled` requires `W_ref` exactly `4.6083` g. Arbitrary gram references use `explicitGrams`. Q2 preserved.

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

Populated melted purchase+delivery + C1 lot **and assay** baseline (nonempty events/journals/obligations/cost layers/outbox/lots/assays). Quote calc / display / envelope accept / round-trip / failed decode leave durable financial + C1 freeze unchanged.

**Residual R4 / Q7:** quote is `gold:740` / `100` g. Quote-only freeze intact. Separate unchanged `postPurchaseAgreement` uses agreed `295000000` (not preview `296000000`) for matching `gold:740` / `100` g. Durable Toman obligation, consideration, delivery journal amount, and recognized payable are `295000000`. File reopen/hydrate preserves the posted witness. C3 owns trade orchestration/replay binding.

---

## 8. Local verification (pre-CI)

| Suite | Result |
| --- | ---: |
| C2 focused (incl. R1–R4 + R1a) | **27 PASS** |
| C2 + C1 + E1-C2/ACC-14 slice | **50 PASS** |
| `flutter analyze --no-fatal-infos` | exit **0** (pre-existing infos only) |
| E1-C5 Dart parity | dartMatched=34; rejectionChecks=19 |
| B5 Dart shared parity | **PASS** |
| Full Flutter `ZAR_B5_REQUIRE_SYNC=1` | **961 PASS / 3 SKIP / 0 FAIL** locally |
| E1-C5 PB parity + corruption (local) | pbMatched=34; rejectionChecks=19; sync=PASS; corruption **13/13** |
| Web release | **SUCCESS** (`√ Built build\web`) |

---

## 9. CI verification

Frozen C1 CI baseline: **936 PASS / 1 SKIP**. Residual R1–R4 CI: **961 PASS / 1 SKIP**. R1a engineering CI: **963 PASS / 1 SKIP** (**+2** focused C2 tests); **no** new CI SKIP.

### CI verification (R1a engineering HEAD `0d054fb…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50470120819](https://github.com/sepehrraeisi/ZAR/actions/runs/50470120819) |
| pocketbase-authorization | SUCCESS | [50470120819](https://github.com/sepehrraeisi/ZAR/actions/runs/50470120819) |
| secrets-scan | SUCCESS | [50470120856](https://github.com/sepehrraeisi/ZAR/actions/runs/50470120856) |
| dependency-sbom | SUCCESS | [50470120856](https://github.com/sepehrraeisi/ZAR/actions/runs/50470120856) |
| GitGuardian Security Checks | SUCCESS | Draft [#206](https://github.com/sepehrraeisi/ZAR/pull/206) / [#209](https://github.com/sepehrraeisi/ZAR/pull/209) @ `0d054fb…` |

Raw Flutter CI (`ZAR_B5_REQUIRE_SYNC=1`): **963 PASS / 1 SKIP / 0 FAIL**. E1-C5: dartMatched=34; rejectionChecks=19; pbMatched=34. Web release SUCCESS in flutter-checks.

### CI verification (residual engineering HEAD `a4a9068…`)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50465925095](https://github.com/sepehrraeisi/ZAR/actions/runs/50465925095) |
| pocketbase-authorization | SUCCESS | [50465925095](https://github.com/sepehrraeisi/ZAR/actions/runs/50465925095) |
| secrets-scan | SUCCESS | [50465924996](https://github.com/sepehrraeisi/ZAR/actions/runs/50465924996) |
| dependency-sbom | SUCCESS | [50465924996](https://github.com/sepehrraeisi/ZAR/actions/runs/50465924996) |
| GitGuardian Security Checks | SUCCESS | Draft [#206](https://github.com/sepehrraeisi/ZAR/pull/206) / [#208](https://github.com/sepehrraeisi/ZAR/pull/208) @ `a4a9068…` |

Raw Flutter CI (`ZAR_B5_REQUIRE_SYNC=1`): **961 PASS / 1 SKIP / 0 FAIL**. E1-C5: dartMatched=34; rejectionChecks=19; pbMatched=34. Web release SUCCESS in flutter-checks.

### Prior CI verification (engineering HEAD `37a131e…` — review baseline)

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

### CI verification (R1a documentation SHA `204aeeb…` — post-engineering diff docs-only)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50470725896](https://github.com/sepehrraeisi/ZAR/actions/runs/50470725896) |
| pocketbase-authorization | SUCCESS | [50470725896](https://github.com/sepehrraeisi/ZAR/actions/runs/50470725896) |
| secrets-scan | SUCCESS | [50470725885](https://github.com/sepehrraeisi/ZAR/actions/runs/50470725885) |
| dependency-sbom | SUCCESS | [50470725885](https://github.com/sepehrraeisi/ZAR/actions/runs/50470725885) |
| GitGuardian Security Checks | SUCCESS | Draft [#206](https://github.com/sepehrraeisi/ZAR/pull/206) @ `204aeeb…` |

Raw Flutter CI (`ZAR_B5_REQUIRE_SYNC=1`): **963 PASS / 1 SKIP / 0 FAIL**. E1-C5: dartMatched=34; rejectionChecks=19; pbMatched=34. Web release SUCCESS in flutter-checks. Diff vs engineering `0d054fb…` is docs-only.

### CI verification (residual documentation tip `6cca518…` — post-engineering diff docs-only)

| Check | Conclusion | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS | [50466464432](https://github.com/sepehrraeisi/ZAR/actions/runs/50466464432) |
| pocketbase-authorization | SUCCESS | [50466464432](https://github.com/sepehrraeisi/ZAR/actions/runs/50466464432) |
| secrets-scan | SUCCESS | [50466464433](https://github.com/sepehrraeisi/ZAR/actions/runs/50466464433) |
| dependency-sbom | SUCCESS | [50466464433](https://github.com/sepehrraeisi/ZAR/actions/runs/50466464433) |
| GitGuardian Security Checks | SUCCESS | Draft [#206](https://github.com/sepehrraeisi/ZAR/pull/206) @ `6cca518…` |

Requirements blob unchanged vs frozen engineering `0d054fb…` (`0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`). No recursive CI pin of the acceptance-recording tip.

---

## 9b. Residual closures (review `6422490845`)

| Residual | Correction |
| --- | --- |
| R1 | Strict canonical wire; supported policy only; UTC timestamp round-trip; independent fingerprint negatives (equal-preview source change) |
| R2 | Physical mithqal label requires exact `4.6083` g |
| R3 | Exact num/den rational API; test-only Q3-neg helper |
| R4 | Durable Q7 post of `295000000`; nonempty assay/ledger/outbox freeze |

## 9c. R1a closure (review `6422643899`)

| Item | Correction |
| --- | --- |
| C2-R1a | Canonical zero-rounded preview survives JSON roundtrip; Q and agreed remain strictly positive |
| R4 evidence | Outbox freeze asserts **nonempty** `syncOutbox` list + `workspaceId` in first pending payload |

---

## 10. Known limitations / deferred

- No C3 purchase/sale/settlement orchestration or lot allocation.
- No PB melted quotation sync.
- No product UI / readiness / GATE-06.
- Hypothetical quote bases ≠ approved Iranian market conventions.
- **MLT-02 remains PARTIAL.**

---

## 11. Disposition

**E2-C2 — ACCEPTED — DEV SCOPE ONLY**

Independent review `6422767391`. Frozen engineering: `0d054fba7e4deb76fecb0a13e4b45ba61c02d638`. CI-verified docs: `204aeeb14fc10ba7b2e0c1d5027f648c7fd7c593`. Draft [#206](https://github.com/sepehrraeisi/ZAR/pull/206) remains Draft/unmerged. **MLT-02 remains PARTIAL.** ACC-14 baseline preserved. No approved market convention, PB quotation sync, product readiness, RPT-14, GATE-06, E3, or C4 closure.

**STOP: E2-C3 — WAITING FOR SEPARATE OWNER AUTHORIZATION.**

No merge / force-push / production / C3 implementation.
