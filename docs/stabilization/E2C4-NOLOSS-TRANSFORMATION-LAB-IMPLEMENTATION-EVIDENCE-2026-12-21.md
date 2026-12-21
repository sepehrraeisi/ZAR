# E2-C4 — Local No-Loss Transformation Implementation (DEV/LAB)

**Package status:** **E2-C4 — NOT ACCEPTED — PENDING INDEPENDENT DEV/LAB RESIDUAL REVIEW**  
**Owner implementation authorization:** Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211) comment [`7895916871`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7895916871) («بله، اجازه می‌دم»).  
**Independent residual review request:** Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212) review [`6433200502`](https://github.com/sepehrraeisi/ZAR/pull/212#pullrequestreview-6433200502) on baseline `369718bcc2d6871a81505dc9bf7ff507c7b60eb7`.  
**Policy:** `C4-NOLOSS-DEV-GOV-v0.2` — isolated **DEV/LAB ONLY**.  
**Engineering SHA:** `01835dabc4a5d5e9e9d272d413d0937a0143b05f`  
**Implementation branch:** `feature/e2c4-noloss-transformation-lab-impl`  
**Draft implementation PR:** [#212](https://github.com/sepehrraeisi/ZAR/pull/212) — stacked on `#211` tip; **NOT ACCEPTED**  
**Draft design record (unchanged):** [#211](https://github.com/sepehrraeisi/ZAR/pull/211) @ `af92086ada809f2ab044fb82ea3f1a228dadc018`  
**CI pin (do not merge):** Draft [#213](https://github.com/sepehrraeisi/ZAR/pull/213) @ exact engineering SHA, base `feature/e2c2-exact-weight-quotation`  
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
| Independent implementation review (residuals) | review `6433200502` on baseline `369718bcc2d6871a81505dc9bf7ff507c7b60eb7` |
| Prior unaccepted engineering SHA | `369718bcc2d6871a81505dc9bf7ff507c7b60eb7` |
| Residual implementation commit | `c987a5b324423129e75c5b63a2146365bbb3c182` |
| Gitleaks false-positive clear | `7be16b39a7b0048923bbe98c6fc6f881f8b921de` |
| **Engineering SHA** | **`01835dabc4a5d5e9e9d272d413d0937a0143b05f`** |
| Implementation Draft PR | [#212](https://github.com/sepehrraeisi/ZAR/pull/212) — Draft/unmerged; **NOT ACCEPTED** |
| CI-only Draft pin | [#213](https://github.com/sepehrraeisi/ZAR/pull/213) — do not merge |
| Design Draft PR | [#211](https://github.com/sepehrraeisi/ZAR/pull/211) — left unchanged as the design record |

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

## 3. Residual corrections C4-R1…R5

| ID | Correction |
| --- | --- |
| **C4-R1** | Writer authority requires a process-bound disposable fixture open. Public `lab-c4-*` naming, imported permit rows, ordinary/live DB open, and untrusted restore never grant authority. Restore never inserts permit authority. Direct repo/writer bypass remains fail-closed. |
| **C4-R2** | Restore validates the exact C4 graph: event kind/actor/time, quantities, lot/asset identity, movement pair, binding kinds, journal amount (or zero-journal floor), reciprocal original/reversal links, no orphan/duplicate/non-C4 provenance. `insertMeltedLotBinding(validateNow:false)` remains internal atomic pair staging with durable validation before commit. Fail before mutation or roll back the whole unit. |
| **C4-R3** | Server snapshot keep preserves local C4 permit/provenance and affected `costBasis`. Drain/hold uses durable SQLite `rowid`, not wall clock. Missing/orphan C4 state fail-closes before remap and POST. |
| **C4-R4** | Reversal is blocked by later durable cost-consuming effects on either affected pool, including sale + compensating saleReturn that restore nets. W18 remains valid; W19-P remains negative. No retroactive COGS. |
| **C4-R5** | Dest representability uses reduced-denominator 2/5 factors, not a scale>48 cutoff. Repeating `74/75` remains rejected. Floor-zero allocation posts movements without a journal; full-depletion residual carrying remains exact. Existing WAC engine is not widened. |

Gitleaks `generic-api-key` hit on historical `auth.policyId ==` vs public `C4-NOLOSS-DEV-GOV` was a false positive (not a credential). Locals were renamed to `labPermit` / `isExactPolicy`; historical fingerprint recorded in `.gitleaksignore`.

---

## 4. Changed files and purpose

| Path | Purpose |
| --- | --- |
| `lib/domain/accounting/zar_c4_noloss_policy.dart` | Policy identity; 2/5 finiteness; `computeExactDestAlloy`; `isExactPolicy` |
| `lib/domain/accounting/zar_c4_noloss_transformation.dart` | Lot/assay validation; later-pool-cost probe; zero-journal floor |
| `lib/domain/accounting/zar_accounting_ledger_store.dart` | Atomic C4 posting session |
| `lib/domain/accounting/zar_post_accounting_event.dart` | Atomic gate; zero-floor dest acquire without widening WAC |
| `lib/data/local/zar_accounting_sqlite_io.dart` | Fixture openers; restore graph validation; snapshot keep; `rowid` later-effect probe |
| `lib/data/local/zar_accounting_sqlite_stub.dart` | Web stub fixture flag |
| `lib/data/local/zar_persistent_accounting_repository.dart` | Fixture/permit reload; atomic session |
| `lib/data/pocketbase/zar_cloud_offline_repository.dart` | `rowid` hold; fail-closed orphan C4 |
| `test/accounting/zar_e2c4_noloss_transformation_lab_test.dart` | W/GOV plus C4-R1…R5 adversarial witnesses |
| `.gitleaksignore` | Historical false-positive fingerprint for public policy identity check |

**Untouched:** REQUIREMENTS.csv InitialStatus; PocketBase C4 routes; workflows; production; Draft #211.

---

## 5. Mandatory numeric oracles and residual witnesses (executed)

Common opening: owned `L740` **150** g `gold:740` / **1,500,000,000**; dest pool **26** g `gold:750` / **260,000,000** as legacy unattributed opening inventory.

| ID | Witness | Result |
| --- | --- | --- |
| W1 / F8 | Display-only 100 g @ 740 → equiv @ 750 **98.666666666667**; pure **74**; freeze unchanged | PASS |
| W2 | 75@740 → 74@750; allocated **750,000,000**; source **75** / **750,000,000**; dest **100** / **1,010,000,000**; total **1,760,000,000** | PASS |
| W3 / W4 / W4-R / W11 / GOV-R3 | Prior W fixtures | PASS |
| W12 / W13 / W14 | Replay / conflict / injected rollback | PASS |
| W15 | Fixture reopen; ordinary open of same file grants no authority; restore never grants authority | PASS |
| W16 / W16-U / W16-I / W17 | C4 + unbound dest sale + dependent collection held; cash contribution POSTs; snapshot keep | PASS |
| W18 / W19 / W19-P | Reversal restore; dest child sale reject; later dest-pool sale reject | PASS |
| C4-R1 | Forged permit / untrusted restore / direct engine bypass; durable freeze | PASS |
| C4-R2 | Equal-cardinality restore corruption of carrying, IDs, kind/movements, reverse links, non-C4 and duplicate provenance; peer-workspace freeze; valid authorized round trip | PASS |
| C4-R3 | Backwards-clock dest sale held; empty snapshot keep; stripped/remapped snapshot reject; repeated drain; SQLite reopen; peer isolation; unrelated cash POST | PASS |
| C4-R4 | Dest sale + compensating saleReturn restoring nets still blocks reversal; source lot sale + compensating return restoring nets still blocks reversal; COGS unchanged | PASS |
| C4-R5 | High-scale finite dest `15×10^-48`@740 → `14.8×10^-48`@750; repeating `74/75` reject; 150 g / 1 Toman floor-zero transform posts no journal | PASS |
| GOV-R2-P / N1…N6 | Authorized lab writer; commercial/missing auth/`v0.1`/remote hold/non-lab restore/untrusted config fail closed | PASS |

**W5-A/B/C, W6, W23-*** remain policy-blocked / D6–D8 unapproved and are not claimed as posting oracles.

---

## 6. Local verification (engineering SHA `01835da…`)

| Suite | Result |
| --- | ---: |
| Focused C4 | **21 PASS** |
| C1 | **11 PASS** |
| C2 | **27 PASS** |
| C3 | **41 PASS** |
| `flutter analyze --no-fatal-infos` | exit **0** (26 pre-existing infos) |
| E1-C5 Dart | dartMatched=**34**; rejectionChecks=19 |
| E1-C5 PB + corruption | pbMatched=**34**; sync=PASS; corruption **13/13** |
| B5 semantic negatives | PASS |
| B5 Dart shared + PB parity | matched=**13** |
| B5 sync lab (includes H2/compound recovery) | **PASS** |
| Full Flutter `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` + `ZAR_B5_REQUIRE_SYNC=1` | **1025 PASS / 1 SKIP / 0 FAIL** |
| Web release | **SUCCESS** (`build/web`) |

**SKIP (not PASS):** `test/zar_backup_v11_live_drain_test.dart` — live lab drain requires `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`. Policy-blocked D6/D7/D8 paths are not counted as PASS.

---

## 7. CI verification

Required checks: `flutter-checks`, `pocketbase-authorization`, `secrets-scan`, `dependency-sbom`, plus GitGuardian.

Stacked Draft PR [#212](https://github.com/sepehrraeisi/ZAR/pull/212) base is `feature/e2c4-melting-transformation-loss-policy-design` and is **not** on the current Phase A2 / Supply Chain `pull_request.branches` allowlist. Workflows were **not** modified. Draft #212 base was **not** changed.

Five required checks were obtained on exact engineering SHA `01835dabc4a5d5e9e9d272d413d0937a0143b05f` via Draft CI pin [#213](https://github.com/sepehrraeisi/ZAR/pull/213) against allowlisted base `feature/e2c2-exact-weight-quotation` (same pattern as #209). **Do not merge #213.**

| Check | Result | Run / job |
| --- | --- | --- |
| `flutter-checks` | **SUCCESS** — CI Flutter **1025 PASS / 1 SKIP** | [50769956706](https://github.com/sepehrraeisi/ZAR/actions/runs/50769956706) / [156669922993](https://github.com/sepehrraeisi/ZAR/actions/runs/50769956706/job/156669922993) |
| `pocketbase-authorization` | **SUCCESS** | [50769956706](https://github.com/sepehrraeisi/ZAR/actions/runs/50769956706) / [156669923443](https://github.com/sepehrraeisi/ZAR/actions/runs/50769956706/job/156669923443) |
| `secrets-scan` | **SUCCESS** | [50769956786](https://github.com/sepehrraeisi/ZAR/actions/runs/50769956786) / [156669923569](https://github.com/sepehrraeisi/ZAR/actions/runs/50769956786/job/156669923569) |
| `dependency-sbom` | **SUCCESS** | [50769956786](https://github.com/sepehrraeisi/ZAR/actions/runs/50769956786) / [156669923919](https://github.com/sepehrraeisi/ZAR/actions/runs/50769956786/job/156669923919) |
| GitGuardian Security Checks | **SUCCESS** | Draft [#213](https://github.com/sepehrraeisi/ZAR/pull/213) @ `01835da…` |

Prior pin SHA `c987a5b…` failed `secrets-scan` on a false-positive policy-id comparison; that SHA is **not** the engineering checkpoint. Intermediate `7be16b3…` later received five SUCCESS checks but is superseded by `01835da…`.

A later docs-only commit that records this CI observation is **not** a recursive CI pin and is **not** independently claimed as five-check green.

No recursive CI pinning.

---

## 8. Requirement coverage (this package)

| ID | InitialStatus | This package | Product |
| --- | --- | --- | --- |
| MLT-03 | PLANNED | DEV/LAB no-loss physical transform implemented; residual-corrected; not accepted | **Incomplete** |
| TX-15 | PLANNED | DEV/LAB transform poster + exact carrying; shortage/loss still blocked | **Incomplete** |
| MLT-01/02/04 | PARTIAL | Preserved | Incomplete |
| ACC-14/15/16/17 | various | Preserved | Incomplete |
| ACC-20/21 | DECISION | Open | Open |
| RPT-14 | DESIGN | Open | Open |
| GATE-06 | DESIGN | Open | Open |

D5/D9 remain unactivated for commercial use. D6/D7/D8 remain blocked. Independently authenticated specialist approval is **not** recorded.

---

## 9. Disposition

**E2-C4 — NOT ACCEPTED — PENDING INDEPENDENT DEV/LAB RESIDUAL REVIEW**

Engineering SHA **`01835dabc4a5d5e9e9d272d413d0937a0143b05f`**. Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212) is the stacked implementation review record. Draft #211 remains the design/governance record and was not modified. No self-acceptance, merge, force-push, production, C5, commercial compliance claim, or fabricated specialist approval.

**STOP: E2-C4 — NOT ACCEPTED — PENDING INDEPENDENT DEV/LAB RESIDUAL REVIEW.**
