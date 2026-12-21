# E2-C4 — Local No-Loss Transformation Implementation (DEV/LAB)

**Package status:** **E2-C4 — NOT ACCEPTED — PENDING FINAL INDEPENDENT DEV/LAB BOUNDARY REVIEW**  
**Owner implementation authorization:** Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211) comment [`7895916871`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7895916871) («بله، اجازه می‌دم»).  
**Independent boundary review request:** Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212) review [`6438089699`](https://github.com/sepehrraeisi/ZAR/pull/212#pullrequestreview-6438089699) on residual baseline `01835dabc4a5d5e9e9d272d413d0937a0143b05f`.  
**Prior residual review:** [`6433200502`](https://github.com/sepehrraeisi/ZAR/pull/212#pullrequestreview-6433200502) on baseline `369718bcc2d6871a81505dc9bf7ff507c7b60eb7` (C4-R1…R5; baselines preserved).  
**Policy:** `C4-NOLOSS-DEV-GOV-v0.2` — isolated **DEV/LAB ONLY**.  
**Engineering SHA:** `857f7817c7c7a52c129828495bbce967ee245233`  
**Implementation branch:** `feature/e2c4-noloss-transformation-lab-impl`  
**Draft implementation PR:** [#212](https://github.com/sepehrraeisi/ZAR/pull/212) — stacked on `#211` tip; **NOT ACCEPTED**  
**Draft design record (unchanged):** [#211](https://github.com/sepehrraeisi/ZAR/pull/211) @ `af92086ada809f2ab044fb82ea3f1a228dadc018`  
**CI pin (do not merge):** Draft [#214](https://github.com/sepehrraeisi/ZAR/pull/214) @ exact engineering SHA, base `feature/e2c2-exact-weight-quotation`  
**Not:** product acceptance, commercial compliance, specialist accountant approval, merge, production, C5, or D6/D7/D8 loss/fee/byproduct activation.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **MLT-03**, **TX-15** — remain product-incomplete. InitialStatus **PLANNED** unchanged.  
**Coordination / preservation:** **MLT-01/02/04** remain **PARTIAL**; **ACC-14/15/16/17** preserved; **ACC-20/21**, **RPT-14**, **GATE-06** open.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

---

## 1. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| C4 technical design | `7dd34ffec12a55cc35df0e3166b552babdb9e700` — review `6429515607` |
| Governance amendment v0.2 | `e4a3ba9a67517baaedab6fce6bf9daeb8d95772b` — review `6432882886` |
| Acceptance-recording / implementation base | `af92086ada809f2ab044fb82ea3f1a228dadc018` |
| Frozen C3 engineering | `215943626209c6d624f2ee98d7c9bf4a1225faf1` |
| Owner implementation authorization | comment `7895916871` |
| First isolated implementation (review `6433200502`) | `369718bcc2d6871a81505dc9bf7ff507c7b60eb7` |
| Residual implementation C4-R1…R5 | `c987a5b324423129e75c5b63a2146365bbb3c182` |
| Gitleaks false-positive clear | `7be16b39a7b0048923bbe98c6fc6f881f8b921de` |
| Prior residual engineering SHA (review `6438089699` baseline) | `01835dabc4a5d5e9e9d272d413d0937a0143b05f` |
| Prior CI pin (historical; do not merge) | Draft [#213](https://github.com/sepehrraeisi/ZAR/pull/213) @ `01835da…` |
| **Boundary-corrected engineering SHA** | **`857f7817c7c7a52c129828495bbce967ee245233`** |
| Boundary residual review | `6438089699` on baseline `01835da…` |
| Implementation Draft PR | [#212](https://github.com/sepehrraeisi/ZAR/pull/212) — Draft/unmerged; **NOT ACCEPTED** |
| **CI-only Draft pin (current)** | [#214](https://github.com/sepehrraeisi/ZAR/pull/214) — do not merge |
| Design Draft PR | [#211](https://github.com/sepehrraeisi/ZAR/pull/211) — unchanged |

---

## 2. Architecture invariants preserved

- Single engine path: `ZarFinancialCommands` → `ZarCanonicalLiveWriter` → `ZarPersistentAccountingRepository.runAtomic` → C4 validate → `ZarPostAccountingEvent.post` → SQLite commit / outbox.
- Integer Toman. No Rial migration.
- Native gold weight, fineness, assay, lot identity, and distinct `gold:<F>` WAC pools.
- 750-equivalent normalization remains display-only; W1/F8 posts nothing.
- Allocated source-pool carrying transfers to dest pool; total carrying unchanged; shared `inventory_gold` / `acct-1400` net unchanged.
- Integer floor allocation for partial consumption; full depletion transfers residual carrying; carrying is never reconstructed from rounded unit cost.
- Exact pure-gold conservation via aligned integer rationals in accepted `ZarExactDecimal` domain; canonical round-trip required; display substitutes rejected.
- Owned stock, one authoritative source lot, dest child lot with immutable lineage, same cashbox/workspace, distinct economic keys, positive quantities.
- No C4 PocketBase persistence, HTTP POST, or synchronization implementation.
- Accepted C3-R4b/R4c containment and independently eligible B5 traffic preserved.

---

## 3. Residual corrections (review `6438089699` on `01835da…`)

| ID | Correction |
| --- | --- |
| **C4-R1a** | Trusted disposable fixture file seal; ordinary existing file rejected before mutation; non-forgeable `ZarC4AtomicPostingGate` (Expando) + SQLite persist session; direct `ZarPostAccountingEvent.post` and public `commitReceipt` fail closed; restore/import never grants authority. |
| **C4-R2a** | Exact `inventory_gold` journal roles/cardinality; reconcile `costBasis` carrying and post-pool quantities against provenance graph; bind command payload identities; public `insertMeltedLotBinding(validateNow:false)` rejected; internal C4 pair staging only; same-db peer freeze on reject. |
| **C4-R3a / R4a** | Durable `posting_seq` semantic order survives restore/snapshot reorder; `hasLaterC4PoolCostEffect` and cloud hold use `posting_seq` not `rowid`; snapshot merge rejects affected-pool conflicts and server/local identity collisions; repeated drain after reopen. |
| **R5 guard** | `computeExactDestAlloy` rejects nonfinite reduced denominators before the multiply loop (e.g. 1@740→750); legitimate finite and floor-zero behavior unchanged. |

Prior round **C4-R1…R5** (`6433200502`) remains in force; B5/C1/C2/C3 baselines and accepted numerical oracles were not reopened.

---

## 4. Changed files and purpose (engineering `857f781…`)

| Path | Purpose |
| --- | --- |
| `lib/domain/accounting/zar_c4_noloss_policy.dart` | 2/5 finiteness; `computeExactDestAlloy` guard; `ZarC4AtomicPostingGate` |
| `lib/domain/accounting/zar_post_accounting_event.dart` | Engine posts only under non-forgeable gate |
| `lib/data/local/zar_accounting_ddl.dart` | `posting_seq`; `zar_acct_c4_lab_fixture_seal` |
| `lib/data/local/zar_accounting_sqlite_io.dart` | Fixture openers/seal; restore finance graph; snapshot conflict reject; `posting_seq` |
| `lib/data/local/zar_persistent_accounting_repository.dart` | Gate + persist session around C4 atomic path |
| `lib/data/pocketbase/zar_cloud_offline_repository.dart` | Hold probe uses `posting_seq` |
| `lib/data/local/zar_accounting_sqlite_stub.dart` | Web stub surface |
| `test/accounting/zar_e2c4_noloss_transformation_lab_test.dart` | W/GOV + C4-R1a/R2a/R3a/R4a/R5 witnesses |

**Untouched:** `REQUIREMENTS.csv` InitialStatus; PocketBase C4 routes; workflows; production; Draft #211.

---

## 5. Mandatory numeric oracles and residual witnesses (executed on `857f781…`)

Common opening: owned `L740` **150** g `gold:740` / **1,500,000,000**; dest pool **26** g `gold:750` / **260,000,000** as legacy unattributed opening inventory.

| ID | Witness | Result |
| --- | --- | --- |
| W1–W20 / GOV-R2 | Prior lab oracles (including W16 containment, W18/W19-P) | PASS |
| C4-R1…R4 / R5 (prior round) | Residual witnesses from review `6433200502` | PASS |
| **C4-R1a** | Ordinary-on-disk fixture reject; direct engine + gate-only persist bypass; authorized round trip | PASS |
| **C4-R2a** | Wrong cash/expense journal role; carrying+1; `dest_qty_after`; payload `destLotId`; `validateNow:false`; same-db freeze | PASS |
| **C4-R3a / R4a** | Reordered restore holds reversal; reopen + repeated drain; snapshot affected-pool conflict reject | PASS |
| **R5** | High-scale finite dest; `1@740→750` direct helper throws; floor-zero unchanged | PASS |

**W5-A/B/C, W6, W23-*** remain policy-blocked / D6–D8 unapproved and are not claimed as posting oracles.

---

## 6. Local verification (engineering SHA `857f781…`)

| Suite | Result |
| --- | ---: |
| Focused C4 | **25 PASS** |
| C1 | **11 PASS** |
| C2 | **27 PASS** |
| C3 | **41 PASS** |
| `flutter analyze --no-fatal-infos` | exit **0** (26 pre-existing infos) |
| E1-C5 Dart | dartMatched=**34**; rejectionChecks=19 |
| E1-C5 PB + corruption | pbMatched=**34**; sync=PASS; corruption **13/13** |
| B5 semantic negatives | PASS |
| B5 Dart shared + PB parity | matched=**13** |
| B5 sync lab (includes H2/compound recovery) | **PASS** |
| Full Flutter `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` + `ZAR_B5_REQUIRE_SYNC=1` | **1029 PASS / 1 SKIP / 0 FAIL** |
| Web release | **SUCCESS** (`build/web`) |

**SKIP (not PASS):** `test/zar_backup_v11_live_drain_test.dart` — live lab drain requires `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`. Policy-blocked D6/D7/D8 paths are not counted as PASS.

---

## 7. CI verification

Required checks: `flutter-checks`, `pocketbase-authorization`, `secrets-scan`, `dependency-sbom`, plus GitGuardian.

Stacked Draft PR [#212](https://github.com/sepehrraeisi/ZAR/pull/212) base is `feature/e2c4-melting-transformation-loss-policy-design` and is **not** on the Phase A2 / Supply Chain `pull_request.branches` allowlist. Workflows were **not** modified. Draft #212 base was **not** changed. Draft #211 was **not** modified.

Five required checks were obtained on exact engineering SHA `857f7817c7c7a52c129828495bbce967ee245233` via Draft CI pin [#214](https://github.com/sepehrraeisi/ZAR/pull/214) against allowlisted base `feature/e2c2-exact-weight-quotation`. **Do not merge #214.** Prior pin [#213](https://github.com/sepehrraeisi/ZAR/pull/213) at `01835da…` remains historical only.

| Check | Result | Run / job |
| --- | --- | --- |
| `flutter-checks` | **SUCCESS** — CI Flutter **1029 PASS / 1 SKIP** | [50784763299](https://github.com/sepehrraeisi/ZAR/actions/runs/50784763299) / [156719949578](https://github.com/sepehrraeisi/ZAR/actions/runs/50784763299/job/156719949578) |
| `pocketbase-authorization` | **SUCCESS** | [50784763299](https://github.com/sepehrraeisi/ZAR/actions/runs/50784763299) / [156719949375](https://github.com/sepehrraeisi/ZAR/actions/runs/50784763299/job/156719949375) |
| `secrets-scan` | **SUCCESS** | [50784763138](https://github.com/sepehrraeisi/ZAR/actions/runs/50784763138) / [156719944171](https://github.com/sepehrraeisi/ZAR/actions/runs/50784763138/job/156719944171) |
| `dependency-sbom` | **SUCCESS** | [50784763138](https://github.com/sepehrraeisi/ZAR/actions/runs/50784763138) / [156719943826](https://github.com/sepehrraeisi/ZAR/actions/runs/50784763138/job/156719943826) |
| GitGuardian Security Checks | **SUCCESS** | Draft [#214](https://github.com/sepehrraeisi/ZAR/pull/214) @ `857f781…` |

A later docs-only commit that records this CI observation is **not** a recursive CI pin and is **not** independently claimed as five-check green unless the engineering SHA matches.

No recursive CI pinning.

---

## 8. Requirement coverage (this package)

| ID | InitialStatus | This package | Product |
| --- | --- | --- | --- |
| MLT-03 | PLANNED | DEV/LAB no-loss physical transform boundary-corrected; not accepted | **Incomplete** |
| TX-15 | PLANNED | DEV/LAB transform poster + exact carrying; shortage/loss still blocked | **Incomplete** |
| MLT-01/02/04 | PARTIAL | Preserved | Incomplete |
| ACC-14/15/16/17 | various | Preserved | Incomplete |
| ACC-20/21 | DECISION | Open | Open |
| RPT-14 | DESIGN | Open | Open |
| GATE-06 | DESIGN | Open | Open |

D5/D9 remain unactivated for commercial use. D6/D7/D8 remain blocked. Independently authenticated specialist approval is **not** recorded.

---

## 9. Disposition

**E2-C4 — NOT ACCEPTED — PENDING FINAL INDEPENDENT DEV/LAB BOUNDARY REVIEW**

Engineering SHA **`857f7817c7c7a52c129828495bbce967ee245233`**. Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212) is the stacked implementation review record. Draft #211 remains the design/governance record and was not modified. No self-acceptance, merge, force-push, production, C5, commercial compliance claim, or fabricated specialist approval.

**STOP: E2-C4 — NOT ACCEPTED — PENDING FINAL INDEPENDENT DEV/LAB BOUNDARY REVIEW.**