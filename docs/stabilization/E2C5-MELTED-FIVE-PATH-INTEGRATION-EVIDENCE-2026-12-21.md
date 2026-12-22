# E2-C5 — Melted Five-Path Integration (DEV)

**Package status:** **E2-C5 — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW**  
**Date:** 2026-12-22  
**This document:** implementation evidence for the authorized bounded DEV package, including the consolidated independent-review correction. It is **not** independent acceptance, **not** product acceptance, and **not** a merge/production authorization.  
**Independent scope acceptance / owner implementation authorization:** Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212) review [`6446932308`](https://github.com/sepehrraeisi/ZAR/pull/212#pullrequestreview-6446932308). Owner chat «بله تایید میکنم» was relayed; this is not a direct owner-authored GitHub statement.  
**Independent DEV scope review (NOT ACCEPTED):** Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) review [`6457379080`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6457379080).  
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
| Review-correction engineering SHA | `e11e89d9999fdefbded77cd0c9ed40d99932d96d` |
| Prior C5 engineering SHA (review `6457379080` baseline) | `90c1232656ddb68cbdc3ffaf594be93852eced7f` |
| Prior documentation SHA | `ef721af67138a232640355a5f3282564e026fc1c` |
| Documentation SHA | `59a13652d56d0781efb6eb99c4ac161b36e29c1c` — docs-only vs engineering `e11e89d…`; not claimed as five-check green |
| Implementation branch | `feature/e2c5-fivepath-integration` |
| Draft implementation PR | [#221](https://github.com/sepehrraeisi/ZAR/pull/221) — stacked on `feature/e2c4-noloss-transformation-lab-impl`; **Draft/unmerged** |
| CI pin (do not merge) | Draft [#223](https://github.com/sepehrraeisi/ZAR/pull/223) @ exact correction engineering SHA, base `feature/e2c2-exact-weight-quotation` |
| Historical C5 engineering / pin (superseded; do not merge) | `90c1232…` / [#222](https://github.com/sepehrraeisi/ZAR/pull/222); `86c2152…` / `f7a941b…`; Draft [#219](https://github.com/sepehrraeisi/ZAR/pull/219) / [#220](https://github.com/sepehrraeisi/ZAR/pull/220) |
| Preserved C4 Draft | [#212](https://github.com/sepehrraeisi/ZAR/pull/212) unchanged |
| Preserved C4 design record | [#211](https://github.com/sepehrraeisi/ZAR/pull/211) unchanged |

The isolated prior engineering SHA `90c1232…` has the same tree as remediated SHA `f7a941b…`. History isolation removed the earlier GitGuardian Generic Password findings that remained on ancestor commit `86c2152…`. Correction SHA `e11e89d…` GitGuardian **SUCCESS**. No force-push. Workflows were not modified. Historical GitGuardian failure on superseded `86c2152…` is classified in §7; no secret is restated here.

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
| **Q7** | Agreed quotation **295000000** | PASS |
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

C3 hold lift is limited to proven same-device persistence/remap. C4 held dependent accounting traffic remains held. F16 cross-device lot/assay synchronization remains deferred.

---

## 6. Local verification (engineering SHA `e11e89d…`)

| Suite | Result |
| --- | ---: |
| Focused C5 five-path + F9 + review correction | **34 PASS** (16 + 5 + 13) |
| Combined C1–C5 focused | **140 PASS** |
| C1 | **11 PASS** |
| C2 | **27 PASS** |
| C3 | **41 PASS** |
| C4 | **27 PASS** |
| `flutter analyze --no-fatal-infos` | exit **0** (26 pre-existing infos) |
| E1-C5 Dart | dartMatched=**34**; rejectionChecks=19; hydratedSnapshots=**34** |
| E1-C5 PB + corruption | pbMatched=**34**; sync=PASS; corruption **13/13** |
| B5 semantic negatives | PASS |
| B5 Dart shared + PB parity | matched=**13** |
| B5 sync lab | **PASS** (isolated rerun after one Windows timeout while a concurrent web build was running) |
| Full Flutter `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` + `ZAR_B5_REQUIRE_SYNC=1` | **1065 PASS / 1 SKIP / 0 FAIL** |
| Web release | **SUCCESS** (`build/web`) |

**SKIP (not PASS):** `test/zar_backup_v11_live_drain_test.dart` — live lab drain requires `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`. Policy-blocked D6/D7/D8 and E1-C5 historical/policy BLOCKED rows are not counted as PASS.

---

## 7. CI verification

Required checks: `flutter-checks`, `pocketbase-authorization`, `secrets-scan`, `dependency-sbom`, plus GitGuardian.

Stacked Draft PR [#221](https://github.com/sepehrraeisi/ZAR/pull/221) base is `feature/e2c4-noloss-transformation-lab-impl` and is **not** on the Phase A2 / Supply Chain `pull_request.branches` allowlist. Workflows were **not** modified. Draft #212 was **not** changed.

Five required checks were obtained on exact correction engineering SHA `e11e89d9999fdefbded77cd0c9ed40d99932d96d` via Draft CI pin [#223](https://github.com/sepehrraeisi/ZAR/pull/223) against allowlisted base `feature/e2c2-exact-weight-quotation`. **Do not merge #223.** Historical pins [#222](https://github.com/sepehrraeisi/ZAR/pull/222) / [#219](https://github.com/sepehrraeisi/ZAR/pull/219) / [#220](https://github.com/sepehrraeisi/ZAR/pull/220) remain superseded and unmerged. Prior C4 pins remain historical only.

| Check | Result | Run / job |
| --- | --- | --- |
| `flutter-checks` | **SUCCESS** — CI Flutter **1065 PASS / 1 SKIP**; F9 HTTP tests executed; web preview built | [51042542020](https://github.com/sepehrraeisi/ZAR/actions/runs/51042542020) / [157594072135](https://github.com/sepehrraeisi/ZAR/actions/runs/51042542020/job/157594072135) |
| `pocketbase-authorization` | **SUCCESS** | [51042542020](https://github.com/sepehrraeisi/ZAR/actions/runs/51042542020) / [157594072111](https://github.com/sepehrraeisi/ZAR/actions/runs/51042542020/job/157594072111) |
| `secrets-scan` | **SUCCESS** | [51042542175](https://github.com/sepehrraeisi/ZAR/actions/runs/51042542175) / [157594072320](https://github.com/sepehrraeisi/ZAR/actions/runs/51042542175/job/157594072320) |
| `dependency-sbom` | **SUCCESS** | [51042542175](https://github.com/sepehrraeisi/ZAR/actions/runs/51042542175) / [157594071679](https://github.com/sepehrraeisi/ZAR/actions/runs/51042542175/job/157594071679) |
| GitGuardian Security Checks | **SUCCESS** | Draft [#223](https://github.com/sepehrraeisi/ZAR/pull/223) @ `e11e89d…` / [157594061452](https://github.com/sepehrraeisi/ZAR/runs/157594061452) |

Historical GitGuardian **FAILURE** remains on superseded ancestor `86c2152c7ce1d6df97fc7718f547f9b89e05d865`. Prior evidence classified those findings as disposable lab secrets on a superseded tree; the remediated trees `90c1232…` and `e11e89d…` are GitGuardian SUCCESS. No history rewrite. No secret is restated. Current correction SHA does not re-expose those ancestor literals.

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

**E2-C5 — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW**

Engineering SHA **`e11e89d9999fdefbded77cd0c9ed40d99932d96d`**. Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) remains Draft/unmerged. CI pin Draft [#223](https://github.com/sepehrraeisi/ZAR/pull/223) is do-not-merge. Draft #212 remains the accepted C4 record. Independent review `6457379080` remains the last recorded NOT ACCEPTED disposition until a new independent review. No merge, force-push, production, E2-D, Rial migration, or final professional UI. Do not self-accept.

**STOP: E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY.**  
**STOP: E2-C5 — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**
