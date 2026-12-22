# E2-C5 — Melted Five-Path Integration (DEV)

**Package status:** **E2-C5 — ACCEPTED — BOUNDED DEV SCOPE ONLY**  
**Date:** 2026-12-22  
**This document:** implementation evidence for the authorized bounded DEV package, including the consolidated independent-review correction, the residual correction for review `6458831795`, the narrow R3a/R3b correction for review `6460977102`, the remaining R3b false-hold correction for review `6462673512`, and the independent acceptance recording for review `6464261629`. Bounded DEV acceptance is **not** product acceptance and **not** a merge/production authorization.  
**Independent bounded DEV acceptance:** Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) review [`6464261629`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6464261629).  
**Independent scope acceptance / owner implementation authorization:** Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212) review [`6446932308`](https://github.com/sepehrraeisi/ZAR/pull/212#pullrequestreview-6446932308). Owner chat «بله تایید میکنم» was relayed; this is not a direct owner-authored GitHub statement.  
**Independent DEV scope review (NOT ACCEPTED):** Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) review [`6457379080`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6457379080).  
**Independent residual review (NOT ACCEPTED):** Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) review [`6458831795`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6458831795).  
**Independent narrow R3 closure review (NOT ACCEPTED):** Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) review [`6460977102`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6460977102). R1, R2, R4 and the closed R3 identity parts remain closed; only R3a and R3b were corrected in that round.  
**Independent residual R3b false-hold review (historical NOT ACCEPTED):** Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) review [`6462673512`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6462673512). R1, R2, R4, R3a and previously accepted R3 identity checks remain closed. R3b containment of actual C4-dependent settlements and server echoes remains closed. Only the SQLite false-positive settlement hold was corrected in that round. Review `6464261629` later closed R3b.  
**Accepted scope boundary:** `docs/stabilization/E2C5-MELTED-FIVE-PATH-SCOPE-PREPARATION-2026-12-21.md`  
**Authoritative melted design:** `docs/stabilization/E2C-MELTED-GOLD-DESIGN-CONTRACT-2026-12-18.md` §§10–11, 14, F1–F10.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **MLT-01**, **ACC-22**, **ACC-23**, **ACC-24**.  
**Coordination / preservation:** **MLT-02**, **MLT-04**, **ACC-14/15/16/17**, **TX-01…08**.  
**Remain product-incomplete / open:** **MLT-01/02/04** remain **PARTIAL**; **MLT-03**, **TX-15**, **RPT-14**, **GATE-05** product, **GATE-06**, **ACC-20/21**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

---

## 1. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Accepted C4 closure / C5 implementation base | `050035d27d48dd4ddf20bb62b2963de953277085` |
| Accepted C4 engineering | `17109cfc26455b442d6649b754c5392a99a721d9` — review `6446699074` |
| Scope acceptance / implementation authorization | review `6446932308` |
| R3b false-hold correction engineering SHA | `90d969819c337b46c73c089e4b69aecdf557d84b` |
| Prior R3a/R3b correction engineering SHA (review `6462673512` baseline) | `1a4fce7635f95a29c445859c1e95b7437606ccf0` |
| Prior residual-correction engineering SHA (review `6460977102` baseline) | `4aa050276f5be9288ec3c27dea3f3fe79fe12a05` |
| Prior review-correction engineering SHA (review `6458831795` baseline) | `e11e89d9999fdefbded77cd0c9ed40d99932d96d` |
| Prior C5 engineering SHA (review `6457379080` baseline) | `90c1232656ddb68cbdc3ffaf594be93852eced7f` |
| Prior documentation SHA | `0e24a27d0437cb485e0774f1ad6019910b25b5ae` |
| Prior docs pointer tip | `a63bfe9b3b9c546aaff05f0796595cab7a2ba5c4` |
| Documentation SHA | `bce3da6f3ffb5b37876ac82cc201e38ab651087c` — docs-only vs engineering `90d9698…`; not claimed as five-check green |
| Reviewed pointer tip | `15a6cbf77641e700711b97d5e6598153c09d4080` — docs-only; independently reviewed with acceptance `6464261629` |
| Closure recording SHA | `973dcfb37cdbbeddd230c01f3fff24634bb46541` — docs-only acceptance recording + E2-D scope prep; not a recursive CI pin |
| Implementation branch | `feature/e2c5-fivepath-integration` |
| Draft implementation PR | [#221](https://github.com/sepehrraeisi/ZAR/pull/221) — stacked on `feature/e2c4-noloss-transformation-lab-impl`; **Draft/unmerged** |
| CI pin (do not merge) | Draft [#223](https://github.com/sepehrraeisi/ZAR/pull/223) @ exact correction engineering SHA, base `feature/e2c2-exact-weight-quotation` |
| Historical C5 engineering / pin (superseded; do not merge) | `90c1232…` / [#222](https://github.com/sepehrraeisi/ZAR/pull/222); `86c2152…` / `f7a941b…`; Draft [#219](https://github.com/sepehrraeisi/ZAR/pull/219) / [#220](https://github.com/sepehrraeisi/ZAR/pull/220) |
| Preserved C4 Draft | [#212](https://github.com/sepehrraeisi/ZAR/pull/212) unchanged |
| Preserved C4 design record | [#211](https://github.com/sepehrraeisi/ZAR/pull/211) unchanged |

The isolated prior engineering SHA `90c1232…` has the same tree as remediated SHA `f7a941b…`. History isolation removed the earlier GitGuardian Generic Password findings that remained on ancestor commit `86c2152…`. Residual-correction SHA `4aa0502…`, R3a/R3b correction SHA `1a4fce7…` and R3b false-hold correction SHA `90d9698…` GitGuardian **SUCCESS**. No force-push. Workflows were not modified. Historical GitGuardian failure on superseded `86c2152…` is classified in §7; no secret is restated here.

**Not:** product acceptance, commercial compliance, specialist accountant approval, merge, production, F16 completion, RPT-14 pages, or GATE-06 design acceptance.

---

## 2. Implementation summary

C5 integrates the five melted-gold market paths on the existing canonical accounting engine:

1. Dashboard  
2. Cashbox / inventory  
3. Purchase  
4. Sale  
5. Reports  

`ZarMeltedFivePathQueries` is a read model over the one ledger, C1 lot/assay overlay, C3 bindings, and `ZarReportingEngine`. It is not a second ledger, reporting engine, cost calculator, or competing writer. Existing home, cashbox, Quick Add, and reports hub remain a functional harness. Display conversion posts zero accounting events, journals, movements, or outbox rows.

Same-device C3 binding persistence/remap and native gold-obligation identity recovery were implemented without F16 PocketBase lot/assay collections. After HTTP POST, local event/movement/obligation identities remap atomically; binding `boundAt` follows remapped event `created_at`; discarded bindings fail closed. C3-R4b/R4c POST holds were lifted only for proven same-device persistence/remap. C4 lab containment remains. F16 remains deferred. Second-device lot overlay is not claimed.

### Review correction `6457379080` (engineering `e11e89d…`)

| Finding | Correction |
| --- | --- |
| **C5-R1** | Melted purchase/sale submission plans typed `gold:*` identity, fail-closed C2 preview, and explicit sale lot. Lot creation joins `runAtomic.beforePost`; rejected compounds leave zero durable lot/assay delta. Manufactured/silver never enter the melted resolver. |
| **C5-R2** | Five-path readers apply confirmed/operational scope and historical cutoff to quantities, remaining, bindings, obligations and financial figures. Cashbox-filtered carrying is labeled unavailable; workspace native WAC remains workspace-wide. Lots are not truncated to four. Operational/degraded reports are not labeled complete. |
| **C5-R3** | Event identity is unique semantic + fingerprint, with legitimate obligation-ID correlation. Movement match uses exact signed decimal comparison. Same-id snapshots are revalidated. C4 held payloads and dependent original-event rewrites stay unmodified. Bound sale/return/settlement persist through real HTTP. |
| **C5-R4** | Distinct interrupted-ack recovery; exact H2 intermediate counts; remaining gold **10** and executory Toman **100000000**; identical four-command replay; Simple/Professional hub switching; ACC-22 identical-scope consumers; Dart/PB signed gold movement identity. |

### Residual correction `6458831795` (engineering `4aa0502…`)

| Finding | Correction |
| --- | --- |
| **R1** | Negotiated consideration may differ from the C2 preview when an explicit negotiation note is present. Preview **296000000** posts **295000000**. Missing explanation rejects with zero durable delta. Remaining-lot check is skipped only for an already-posted ops document so exact full-depletion sale replay succeeds; changed payload conflicts; fresh insufficient stock remains rejected. Atomic lot creation, explicit lot selection and typed asset classification are preserved. |
| **R2** | Sensitive GL, carrying and financial reconciliation fields and rendered strings are gated. Restricted active-member tests use actual 100g inventory carrying **1000000000** Toman. Historical GL uses the requested cutoff and reports unavailable when canonical evidence cannot establish it. GL mismatch and reconciliation completeness enter the completeness decision. Dashboard person balances distinguish receive vs deliver and economic kinds. Workspace-wide vs location-specific amounts are labeled. Mixed-workspace P&L and Toman obligations are not attributed to melted gold. |
| **R3** | Canonical remap identity compares effective time and actor, recomputes fingerprints from canonical payloads, and validates both sides of obligation and original-event references. Altered `effectiveAt` with the original supplied fingerprint is rejected and durable state is frozen. Changed non-reference payload facts during legitimate obligation-ID remap are rejected. C4 held descendant payloads, bindings, fingerprints and outbox state remain unchanged during unrelated remap. C4 policy and F16 are not expanded. |
| **R4** | Proxy-only tests were replaced with a bounded executable harness using the real Quick Add submission callback and actual Home / cashbox / reports consumers. Real HTTP F9, interrupted acknowledgement, checkpoint recovery and command replay remain. No final UI redesign. |

### Narrow R3a/R3b correction `6460977102` (engineering `1a4fce7…`)

Independent review `6460977102` closed R1, R2, R4, and the previously open R3 identity parts (effective time, actor, recomputed fingerprints, non-reference payload comparison). Those closed findings were not reopened. Only the remaining reference-identity and C4 descendant-containment residuals were corrected.

| Finding | Correction |
| --- | --- |
| **R3a** | Snapshot obligation identity requires an exact existing row/alias, or a reminted row proven only when the supplied id is the already-resolved local obligation id plus opening-event idempotency and fulfilment lineage. Unknown or ambiguous ids are rejected. Economic-fact uniqueness is not treated as identity proof. Changing only a reminted bound-delivery payload `obligationId` to a nonexistent id, with a recomputed fingerprint and otherwise valid movement/obligation/fulfilment rows, is rejected and durable state is frozen. Legitimate remint and real HTTP F9 remain successful. |
| **R3b** | SQLite C4 hold now follows the same durable descendant containment as transport: C4 type/provenance/affected-pool, then payablePayment/collection fulfilment, opening-event and trade-related delivery links. Ambiguous or missing state holds. Local preservation, identity mapping, keep-local rewrite and pending outbox rewrite use that hold. A W2 transformation, held sale delivery and associated Toman collection stay frozen during unrelated remap and attempted held-settlement echo. Unrelated eligible cash traffic still remaps. C4 policy and F16 are not expanded. |

### Residual R3b false-hold correction `6462673512` (engineering `90d9698…`)

Independent review `6462673512` closed R1, R2, R4, R3a, previously accepted R3 identity checks, and R3b containment of actual C4-dependent settlements and server echoes. Those closed findings were not reopened. Only the remaining SQLite false-positive settlement hold was corrected.

| Finding | Correction |
| --- | --- |
| **R3b false-positive settlement hold** | One shared durable hold predicate `eventIsC4Held` is used by SQLite remap and cloud transport. Clean workspaces with no C4 provenance and no orphan C4 events keep ordinary payablePayment and collection events eligible. Missing or ambiguous C4 authority fails closed. Settlement expansion inspects opening events and related deliveries without treating the settlement itself, or a repeated valid dependency, as a C4 cycle. Ordinary clean linked-trade settlements remap to canonical server identities, stay acknowledged, preserve fulfilment identities, exact AP/AR/cash, empty pending outbox, and reopen/repeated snapshot consistency. In a valid isolated C4 lab, an independent unaffected linked-trade settlement remains eligible and remaps, while W2 → held delivery → held collection stays frozen and attempted server echo cannot rewrite held descendants. Transport and SQLite classifications agree for these witnesses. Existing C4 safeguards are not weakened. |

---

## 3. Five functional paths

| Path | Executed behavior | Result |
| --- | --- | --- |
| Dashboard | Owned weight by native fineness; labeled 750-equivalent and pure gold; native person balances; separate gold and Toman obligations; pending assay; quote source/basis/timestamp/availability; permission-gated P&L; honest incomplete/unavailable/stale states; melted-only default layout hides manufactured inventory widget; Simple/Professional figures identical | PASS |
| Cashbox / inventory | Lot id, native weight/fineness, cashbox/location, owned vs custody vs physical, assay mismatch visibility, carrying only with evidence | PASS |
| Purchase | Canonical agreement/delivery/payment; C3 lot binding; agreement creates no inventory; payment/payable/advance separation; fail-closed wrong lot | PASS |
| Sale | Owned inventory at location; native pool WAC; historical COGS; remaining gold obligation; original-cost return; lot-specific COGS remains a negative | PASS |
| Reports | `ZarReportingEngine` native weights, carrying/WAC, purchases/sales, realized profit, labeled equivalents, carrying vs market, obligations, GL reconciliation, confirmed vs operational, historical cutoff | PASS |

---

## 4. Mandatory numerical witnesses

Accepted contract literals were preserved. Implementation output was not used to rewrite expected values.

| ID | Witness | Result |
| --- | --- | --- |
| **T02** | Agreement posts no inventory; delivery and payment separate | PASS |
| **T04 / F1** | Pooled COGS **300000000**; remaining **70**; carrying **700000000**; GP **90000000** | PASS |
| **F1 negative** | Lot-specific COGS **270000000** must fail | PASS |
| **F2** | Distinct native pools; 750 remaining **20** / carrying **240000000**; COGS **360000000**; GP **30000000** | PASS |
| **F3** | Pending assay then confirmed 740 does not rewrite economic `gold:750` | PASS |
| **F4** | Partial delivery and collection without double-counting | PASS |
| **F5** | Native gold obligation remaining **30**; cross-fineness rejected | PASS |
| **F6** | Original-cost return restores **150** / **1600000000**; residual **0** | PASS |
| **F7 / F8** | 100g@740 = **74** g pure and **98.666666666667** g 750-equivalent; posts **0** | PASS |
| **F9** | Real HTTP; 4 events; remaining native gold delivery obligation **10**; duplicates **0** | PASS |
| **F10** | Wrong lot rejects with zero durable delta | PASS |
| **Q7** | Preview **296000000**; negotiated posted consideration **295000000** with explanation; missing explanation rejects | PASS |
| **ACC-22** | Same-scope dashboard / cashbox / report figures match | PASS |
| **ACC-23 / T07** | Confirmed **100M**; pending collection **40M**; operational **60M** | PASS |
| **ACC-24** | Settlement after cutoff leaves historical receivable open | PASS |
| **C4 W2** | Read-only presentation of existing authorized lab facts | PASS |

---

## 5. F9 recovery, remap, and durable transport

Executable F9 uses disposable PocketBase 0.40.4 over real HTTP, file-backed SQLite, atomic remap, reopen, and forced hydration.

| Checkpoint | Result |
| --- | --- |
| Compound drain remaps native gold obligation; remaining **10**; executory Toman **100000000**; reopen preserves lot remaining and binding | PASS |
| Distinct interrupted acknowledgement; server events `setup+2`; purchase delivery still unpublished | PASS |
| H2 pre-snapshot / post-snapshot / post-committed; exact mid events `setup+2`; pending `ba/bd/bp`; sale agreement already posted; remaining gold **10** / Toman **100000000** | PASS |
| Identical four-command replay after recovery; zero duplicate server events | PASS |
| Unrelated cash traffic continues while C3 remap recovers | PASS |
| Cross-workspace snapshot rejected; corrupted gold movement identity rejected; remaining **10** preserved | PASS |
| Real HTTP bound sale, signed delivery `-10`, collection, return `+10`; lot remaining **100** after recovery | PASS |
| Same-device remapped snapshot rewrites C3 binding identities | PASS |
| Clean non-C4 linked-trade payablePayment and collection drain, remap, acknowledge and recover over real HTTP | PASS |

C3 hold lift is limited to proven same-device persistence/remap. C4 held dependent accounting traffic remains held. F16 cross-device lot/assay synchronization remains deferred.

---

## 6. Local verification (engineering SHA `90d9698…`)

| Suite | Result |
| --- | ---: |
| Focused C5 five-path + F9 + residual/R3a/R3b correction | **40 PASS** (16 + 6 + 18) |
| Combined C1–C5 focused | **146 PASS** |
| C1 | **11 PASS** |
| C2 | **27 PASS** |
| C3 | **41 PASS** |
| C4 | **27 PASS** |
| `flutter analyze --no-fatal-infos` | exit **0** (26 pre-existing infos) |
| E1-C5 Dart | dartMatched=**34**; rejectionChecks=19; dartScenarios=**34**; dartSteps=**108**; hydratedSnapshots=34; **20 PASS** |
| E1-C5 PB + corruption | pbMatched=**34**; sync=PASS; corruption **13/13** |
| B5 semantic negatives | PASS |
| B5 Dart shared + C5 parity + sync roundtrip | **12 PASS** |
| B5 PB parity | matched=**13** |
| B5 sync lab | **PASS** |
| Full Flutter `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` + `ZAR_B5_REQUIRE_SYNC=1` | **1071 PASS / 1 SKIP / 0 FAIL** |
| Web release | **SUCCESS** (`build/web`) |

**SKIP (not PASS):** `test/zar_backup_v11_live_drain_test.dart` — live lab drain requires `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`. Policy-blocked D6/D7/D8 and E1-C5 historical/policy BLOCKED rows are not counted as PASS.

**Separate failed local Flutter runs (not PASS):**
- Prior residual mid-tree, before final `4aa0502…` green **1068 PASS / 1 SKIP**: local **1065 PASS / 1 SKIP / 3 FAIL** on Quick Add UX `TextField` index shift. That failed local run is not a committed engineering SHA.
- First local full Flutter on prior engineering `1a4fce7635f95a29c445859c1e95b7437606ccf0`: **1068 PASS / 1 SKIP / 1 FAIL**. Failure was `W16/W16-U/W16-I/W17/GOV-R2-N4 C4 containment holds affected posts` with `TimeoutException after 0:00:30`. Isolated W16 rerun **PASS**; isolated C4 file **27 PASS**; exact-SHA CI Flutter **1069 PASS / 1 SKIP**. A subsequent local full Flutter rerun on the same SHA: **1069 PASS / 1 SKIP / 0 FAIL**. The timeout run is recorded separately and is not counted as PASS.

---

## 7. CI verification

Required checks: `flutter-checks`, `pocketbase-authorization`, `secrets-scan`, `dependency-sbom`, plus GitGuardian.

Stacked Draft PR [#221](https://github.com/sepehrraeisi/ZAR/pull/221) base is `feature/e2c4-noloss-transformation-lab-impl` and is **not** on the Phase A2 / Supply Chain `pull_request.branches` allowlist. Workflows were **not** modified. Draft #212 was **not** changed.

Five required checks were obtained on exact R3b false-hold correction engineering SHA `90d969819c337b46c73c089e4b69aecdf557d84b` via Draft CI pin [#223](https://github.com/sepehrraeisi/ZAR/pull/223) against allowlisted base `feature/e2c2-exact-weight-quotation`. **Do not merge #223.** Historical pins [#222](https://github.com/sepehrraeisi/ZAR/pull/222) / [#219](https://github.com/sepehrraeisi/ZAR/pull/219) / [#220](https://github.com/sepehrraeisi/ZAR/pull/220) remain superseded and unmerged. Prior C4 pins remain historical only.

| Check | Result | Run / job |
| --- | --- | --- |
| `flutter-checks` | **SUCCESS** — CI Flutter **1071 PASS / 1 SKIP**; F9 HTTP tests executed; R3a unknown-obligation witness, R3b held-collection witness, clean non-C4 settlement remap witness and real HTTP clean linked-trade settlement recovery witness executed; web preview built | [51102524158](https://github.com/sepehrraeisi/ZAR/actions/runs/51102524158) / [157801193250](https://github.com/sepehrraeisi/ZAR/actions/runs/51102524158/job/157801193250) |
| `pocketbase-authorization` | **SUCCESS** | [51102524158](https://github.com/sepehrraeisi/ZAR/actions/runs/51102524158) / [157801193900](https://github.com/sepehrraeisi/ZAR/actions/runs/51102524158/job/157801193900) |
| `secrets-scan` | **SUCCESS** | [51102524103](https://github.com/sepehrraeisi/ZAR/actions/runs/51102524103) / [157801208180](https://github.com/sepehrraeisi/ZAR/actions/runs/51102524103/job/157801208180) |
| `dependency-sbom` | **SUCCESS** | [51102524103](https://github.com/sepehrraeisi/ZAR/actions/runs/51102524103) / [157801208794](https://github.com/sepehrraeisi/ZAR/actions/runs/51102524103/job/157801208794) |
| GitGuardian Security Checks | **SUCCESS** | Draft [#223](https://github.com/sepehrraeisi/ZAR/pull/223) @ `90d9698…` / [157801377329](https://github.com/sepehrraeisi/ZAR/runs/157801377329) |

Historical GitGuardian **FAILURE** remains on superseded ancestor `86c2152c7ce1d6df97fc7718f547f9b89e05d865`. Prior evidence classified those findings as disposable lab secrets on a superseded tree; the remediated trees `90c1232…`, `e11e89d…`, `4aa0502…`, `1a4fce7…` and `90d9698…` are GitGuardian SUCCESS. No history rewrite. No secret is restated. Current correction SHA does not re-expose those ancestor literals.

A later docs-only commit that records this CI observation is **not** a recursive CI pin and is **not** independently claimed as five-check green unless the engineering SHA matches.

No recursive CI pinning.

---

## 8. Requirement coverage (this package)

| ID | InitialStatus | This package | Product |
| --- | --- | --- | --- |
| MLT-01 | PARTIAL | Five harness paths + dashboard projections contributed | **PARTIAL** |
| MLT-02 | PARTIAL | Quote/lot/fineness coordination preserved | **PARTIAL** |
| MLT-04 | PARTIAL | Pooled WAC / native obligation / labeled equivalent contributed | **PARTIAL** |
| ACC-22 | BASELINE | Same-scope melted dashboard/cashbox/report figures | Bounded DEV contribution; product incomplete |
| ACC-23 | PARTIAL | T07 confirmed/operational melted reporting | Bounded DEV contribution; product incomplete |
| ACC-24 | PARTIAL | Historical cutoff / completeness honesty | Bounded DEV contribution; product incomplete |
| ACC-14/15/16/17 | various | Preserved | Incomplete |
| TX-01…08 | various | Preserved | Incomplete |
| MLT-03 / TX-15 | PLANNED | Not completed | **Incomplete** |
| ACC-20/21 | DECISION | Open | Open |
| RPT-14 | DESIGN | Open | Open |
| GATE-06 | DESIGN | Open | Open |

Coverage buckets remain **PARTIAL 56 / NOT_IMPLEMENTED 17 / ACCEPTED_BOUNDED 44 / DESIGN_ONLY 29 / BLOCKED_POLICY 7**.

---

## 9. Remaining limitations

- Harness UI only; final professional UI remains GATE-06.
- MLT-01/02/04 remain PARTIAL; RPT-14 pages not implemented.
- F16 melted PocketBase cross-device lot/assay sync remains deferred; second-device C3 overlay is not claimed.
- C4 remains isolated DEV/LAB; C5 does not release C4 or held dependent accounting traffic.
- D6/D7/D8 blocked; D5/D9 commercially unactivated.
- Live backup drain SKIP is not PASS.
- Integer Toman preserved; Toman-to-Rial migration remains rejected.
- Independently authenticated specialist approval is not recorded.
- Stacked Draft #221 does not trigger Phase A2 / Supply Chain.

---

## 10. Disposition

**E2-C5 — ACCEPTED — BOUNDED DEV SCOPE ONLY**

Independent acceptance review [`6464261629`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6464261629). Accepted engineering SHA **`90d969819c337b46c73c089e4b69aecdf557d84b`**. Reviewed evidence documentation SHA **`bce3da6f3ffb5b37876ac82cc201e38ab651087c`**. Reviewed pointer tip **`15a6cbf77641e700711b97d5e6598153c09d4080`**. Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) remains Draft/unmerged. CI pin Draft [#223](https://github.com/sepehrraeisi/ZAR/pull/223) remains do-not-merge at `90d9698…`. Draft #212 remains the accepted C4 record. Five required checks SUCCESS on the exact engineering SHA. Flutter **1071 PASS / 1 SKIP**. R1, R2, R3, R3a, R3b and R4 closed. Prior reviews `6462673512`, `6460977102`, `6458831795` and `6457379080` remain historical NOT ACCEPTED. **MLT-01/02/04** remain **PARTIAL**. ACC-22/23/24 bounded DEV contribution only. F16 deferred. No merge, force-push, production, E2-D implementation, Rial migration, or final professional UI. Do not reopen C5 without a concrete regression.

**STOP: E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY.**  
**STOP: E2-C5 — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-D — SCOPE CORRECTION COMPLETE — PENDING INDEPENDENT REVIEW — IMPLEMENTATION NOT AUTHORIZED.**
