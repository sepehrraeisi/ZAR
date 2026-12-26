# E2-C4 — Local No-Loss Transformation Implementation (DEV/LAB)

**Package status:** **E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY**  
**Independent acceptance review:** [`6446699074`](https://github.com/sepehrraeisi/ZAR/pull/212#pullrequestreview-6446699074) on engineering `17109cfc26455b442d6649b754c5392a99a721d9` / reviewed docs `db5c0d2560d499ccf7ee64f7f4679e8e7781b10c`. R1a, R2a, R3a, R4a and R5 resolved within the accepted bounded scope.  
**Owner implementation authorization:** Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211) comment [`7895916871`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7895916871) («بله، اجازه می‌دم»).  
**Independent boundary review request:** Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212) review [`6438089699`](https://github.com/sepehrraeisi/ZAR/pull/212#pullrequestreview-6438089699) on residual baseline `01835dabc4a5d5e9e9d272d413d0937a0143b05f`.  
**Prior residual review:** [`6433200502`](https://github.com/sepehrraeisi/ZAR/pull/212#pullrequestreview-6433200502) on baseline `369718bcc2d6871a81505dc9bf7ff507c7b60eb7` (C4-R1…R5; baselines preserved).  
**Authority-boundary correction baseline:** engineering `857f7817c7c7a52c129828495bbce967ee245233`; documentation `d71f7f9cf09744a3c80837dca356c62c999faf86`.  
**Finance-reconciliation review:** [`6443130811`](https://github.com/sepehrraeisi/ZAR/pull/212#pullrequestreview-6443130811) on engineering `08d67eec96c8ac3cb7dc45361c70f8ff720afa9d` / docs `c04371f86b5b2e0e524edd3ede7ef8d0f37c443f`. R1a and R5 remain accepted as resolved within that review boundary.  
**Causal-order review:** [`6443960981`](https://github.com/sepehrraeisi/ZAR/pull/212#pullrequestreview-6443960981) on engineering `9805275d8f7110c17c52fdcc05ef514daddaa92c` / docs `e7c0b73bbbedba0ad5958f9d0656434e82543e87`. R1a, R2a and R5 remain preserved.  
**Policy:** `C4-NOLOSS-DEV-GOV-v0.2` — isolated **DEV/LAB ONLY**.  
**Engineering SHA:** `17109cfc26455b442d6649b754c5392a99a721d9`  
**Implementation branch:** `feature/e2c4-noloss-transformation-lab-impl`  
**Draft implementation PR:** [#212](https://github.com/sepehrraeisi/ZAR/pull/212) — stacked on `#211` tip; **ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY**; Draft/unmerged  
**Draft design record (unchanged):** [#211](https://github.com/sepehrraeisi/ZAR/pull/211) @ `af92086ada809f2ab044fb82ea3f1a228dadc018`  
**CI pin (do not merge):** Draft [#218](https://github.com/sepehrraeisi/ZAR/pull/218) @ exact engineering SHA, base `feature/e2c2-exact-weight-quotation`  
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
| Prior boundary-corrected engineering SHA | `857f7817c7c7a52c129828495bbce967ee245233` |
| Prior documentation SHA | `d71f7f9cf09744a3c80837dca356c62c999faf86` |
| Boundary residual review | `6438089699` on baseline `01835da…` |
| Authority-boundary engineering SHA | `08d67eec96c8ac3cb7dc45361c70f8ff720afa9d` |
| Authority-boundary documentation SHA | `c04371f86b5b2e0e524edd3ede7ef8d0f37c443f` |
| Finance-reconciliation review | `6443130811` on `08d67ee…` / `c04371f…` |
| C4-R2a finance engineering SHA | `9805275d8f7110c17c52fdcc05ef514daddaa92c` |
| C4-R2a documentation SHA | `e7c0b73bbbedba0ad5958f9d0656434e82543e87` |
| Causal-order review | `6443960981` on `9805275…` / `e7c0b73…` |
| Implementation Draft PR | [#212](https://github.com/sepehrraeisi/ZAR/pull/212) — Draft/unmerged; **ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY** |
| Independent acceptance review | `6446699074` on engineering `17109cf…` / docs `db5c0d2…` |
| Reviewed documentation SHA | `db5c0d2560d499ccf7ee64f7f4679e8e7781b10c` — docs-only vs engineering |
| Prior CI pin (historical; do not merge) | Draft [#217](https://github.com/sepehrraeisi/ZAR/pull/217) @ `9805275…` |
| Prior CI pin (historical; do not merge) | Draft [#216](https://github.com/sepehrraeisi/ZAR/pull/216) @ `08d67ee…` |
| Prior CI pin (historical; do not merge) | Draft [#214](https://github.com/sepehrraeisi/ZAR/pull/214) @ `857f781…` |
| **C4-R3a/R4a causal-order engineering SHA** | **`17109cfc26455b442d6649b754c5392a99a721d9`** |
| **CI-only Draft pin (current)** | [#218](https://github.com/sepehrraeisi/ZAR/pull/218) — do not merge |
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

## 3. Residual corrections, authority-boundary correction, C4-R2a finance reconciliation, and C4-R3a/R4a causal-order authority

| ID | Correction |
| --- | --- |
| **C4-R1a** | Trusted disposable fixture file seal; ordinary existing file rejected before mutation. Public `ZarC4AtomicPostingGate.enter()` / `beginC4AtomicPersist()` removed. C4 authority is a library-private minted token issued only inside `ZarPersistentAccountingRepository.runAtomic`. Direct engine post, `commitReceipt`, child-lot, binding-pair, provenance insert, and provenance reversal mark fail closed without that token. Restore/import never grants authority. Review `6443130811` accepted this as resolved within that boundary; not reopened. |
| **C4-R2a** | Exact `inventory_gold` journal roles/cardinality remain. The `laterCost` skip is removed. Affected-pool carrying and saved C4 checkpoints are reconstructed from accounting history, including subsequent deliveries and returns. Corrupted or insufficient financial evidence is rejected. Review `6443960981` did not reopen this correction. |
| **C4-R3a / R4a** | `posting_seq` positivity and uniqueness are retained as storage checks, not causal authority. Reversal eligibility and transport hold now require independently proven pre-transform order from obligation/return lineage and C4 checkpoint quantity reachability. If an affected-pool cost event cannot be proven to precede the transformation, reversal stays blocked and dependent transport stays held. Wall-clock timestamps and unauthenticated checksums are not used as the sole authority. |
| **R5 guard** | `computeExactDestAlloy` rejects nonfinite reduced denominators before the multiply loop (e.g. 1@740→750); legitimate finite and floor-zero behavior unchanged. Review `6443130811` accepted this as resolved within that boundary; not reopened. |

Prior round **C4-R1…R5** (`6433200502`) remains in force; B5/C1/C2/C3 baselines and accepted numerical oracles were not reopened. No general ledger rewrite or new accounting policy.

---

## 4. Changed files and purpose (engineering `17109cf…`)

| Path | Purpose |
| --- | --- |
| `lib/data/local/zar_accounting_sqlite_io.dart` | Independent causal-order proof for later C4 pool effects; fail closed when pre-transform order cannot be established |
| `lib/data/local/zar_accounting_sqlite_stub.dart` | Web stub for the new hold probe |
| `lib/data/pocketbase/zar_cloud_offline_repository.dart` | C4 containment no longer treats backup `posting_seq` as transport authority |
| `test/accounting/zar_e2c4_noloss_transformation_lab_test.dart` | Mutated `posting_seq` witness: W2 + source sale/return moved before the transformation; reverse and held delivery remain blocked; unrelated cash still drains |

**Untouched:** `REQUIREMENTS.csv` InitialStatus; PocketBase C4 routes; workflows; production; Draft #211; R1a authority mint; R2a carrying reconstruction; R5 finite-decimal guard.

---

## 5. Mandatory numeric oracles and residual witnesses (executed on `17109cf…`)

Common opening: owned `L740` **150** g `gold:740` / **1,500,000,000**; dest pool **26** g `gold:750` / **260,000,000** as legacy unattributed opening inventory.

| ID | Witness | Result |
| --- | --- | --- |
| W1–W20 / GOV-R2 | Prior lab oracles (including W16 containment, W18/W19-P) | PASS |
| C4-R1…R4 / R5 (prior round) | Residual witnesses from review `6433200502` | PASS |
| **C4-R1a** | Ordinary-on-disk fixture reject; direct engine / forged-token / receipt / partial lot-provenance writes fail with freeze; authorized round trip | PASS |
| **C4-R2a** | Wrong cash/expense journal role; carrying+1; `dest_qty_after`; payload `destLotId`; `validateNow:false`; same-db freeze; W2 + dest sale / sale-and-return carrying+1 restore reject with zero durable delta; valid later-effect roundtrip | PASS |
| **C4-R3a / R4a** | Reordered restore holds reversal; reopen + repeated drain; snapshot affected-pool conflict reject; mutated `posting_seq` source sale/return cannot authorize reverse or release held delivery | PASS |
| **R5** | High-scale finite dest; `1@740→750` direct helper throws; floor-zero unchanged | PASS |

**W5-A/B/C, W6, W23-*** remain policy-blocked / D6–D8 unapproved and are not claimed as posting oracles.

---

## 6. Local verification (engineering SHA `17109cf…`)

| Suite | Result |
| --- | ---: |
| Focused C4 | **27 PASS** |
| C1 | **8 PASS** |
| C2 | **12 PASS** |
| C3 | **27 PASS** |
| `flutter analyze --no-fatal-infos` | exit **0** (26 pre-existing infos) |
| E1-C5 Dart | dartMatched=**34**; rejectionChecks=19 |
| E1-C5 PB + corruption | pbMatched=**34**; sync=PASS; corruption **13/13** |
| B5 semantic negatives | PASS |
| B5 Dart shared + PB parity | matched=**13** |
| B5 sync lab (includes H2/compound recovery) | **PASS** |
| Full Flutter `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` + `ZAR_B5_REQUIRE_SYNC=1` | **1031 PASS / 1 SKIP / 0 FAIL** |
| Web release | **SUCCESS** (`build/web`) |

**SKIP (not PASS):** `test/zar_backup_v11_live_drain_test.dart` — live lab drain requires `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`. Policy-blocked D6/D7/D8 paths are not counted as PASS.

---

## 7. CI verification

Required checks: `flutter-checks`, `pocketbase-authorization`, `secrets-scan`, `dependency-sbom`, plus GitGuardian.

Stacked Draft PR [#212](https://github.com/sepehrraeisi/ZAR/pull/212) base is `feature/e2c4-melting-transformation-loss-policy-design` and is **not** on the Phase A2 / Supply Chain `pull_request.branches` allowlist. Workflows were **not** modified. Draft #212 base was **not** changed. Draft #211 was **not** modified.

Five required checks were obtained on exact engineering SHA `17109cfc26455b442d6649b754c5392a99a721d9` via Draft CI pin [#218](https://github.com/sepehrraeisi/ZAR/pull/218) against allowlisted base `feature/e2c2-exact-weight-quotation`. **Do not merge #218.** Prior pins [#217](https://github.com/sepehrraeisi/ZAR/pull/217) at `9805275…`, [#216](https://github.com/sepehrraeisi/ZAR/pull/216) at `08d67ee…`, [#214](https://github.com/sepehrraeisi/ZAR/pull/214) at `857f781…` and [#213](https://github.com/sepehrraeisi/ZAR/pull/213) at `01835da…` remain historical only.

| Check | Result | Run / job |
| --- | --- | --- |
| `flutter-checks` | **SUCCESS** — CI Flutter **1031 PASS / 1 SKIP** | [50848136696](https://github.com/sepehrraeisi/ZAR/actions/runs/50848136696) / [156937706720](https://github.com/sepehrraeisi/ZAR/actions/runs/50848136696/job/156937706720) |
| `pocketbase-authorization` | **SUCCESS** | [50848136696](https://github.com/sepehrraeisi/ZAR/actions/runs/50848136696) / [156937706244](https://github.com/sepehrraeisi/ZAR/actions/runs/50848136696/job/156937706244) |
| `secrets-scan` | **SUCCESS** | [50848136550](https://github.com/sepehrraeisi/ZAR/actions/runs/50848136550) / [156937707284](https://github.com/sepehrraeisi/ZAR/actions/runs/50848136550/job/156937707284) |
| `dependency-sbom` | **SUCCESS** | [50848136550](https://github.com/sepehrraeisi/ZAR/actions/runs/50848136550) / [156937706174](https://github.com/sepehrraeisi/ZAR/actions/runs/50848136550/job/156937706174) |
| GitGuardian Security Checks | **SUCCESS** | Draft [#218](https://github.com/sepehrraeisi/ZAR/pull/218) @ `17109cf…` / [156937689058](https://github.com/sepehrraeisi/ZAR/runs/156937689058) |

A later docs-only commit that records this CI observation is **not** a recursive CI pin and is **not** independently claimed as five-check green unless the engineering SHA matches.

No recursive CI pinning.

---

## 8. Requirement coverage (this package)

| ID | InitialStatus | This package | Product |
| --- | --- | --- | --- |
| MLT-03 | PLANNED | DEV/LAB no-loss physical transform accepted bounded; product incomplete | **Incomplete** |
| TX-15 | PLANNED | DEV/LAB transform poster + exact carrying; shortage/loss still blocked | **Incomplete** |
| MLT-01/02/04 | PARTIAL | Preserved | Incomplete |
| ACC-14/15/16/17 | various | Preserved | Incomplete |
| ACC-20/21 | DECISION | Open | Open |
| RPT-14 | DESIGN | Open | Open |
| GATE-06 | DESIGN | Open | Open |

D5/D9 remain unactivated for commercial use. D6/D7/D8 remain blocked. Independently authenticated specialist approval is **not** recorded.

---

## 9. Disposition

**E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY**

Independent acceptance review **`6446699074`**. Accepted engineering SHA **`17109cfc26455b442d6649b754c5392a99a721d9`**. Reviewed documentation SHA **`db5c0d2560d499ccf7ee64f7f4679e8e7781b10c`**. Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212) remains Draft/unmerged. Draft #211 remains the design/governance record and was not modified. R1a, R2a, R3a, R4a and R5 are resolved within the accepted bounded scope. No merge, force-push, production, C5 implementation, commercial compliance claim, or fabricated specialist approval.

**Remaining limitations:** isolated DEV/LAB only; conservative causal-order restrictions and the 16-candidate proof boundary; potential conservative false-positive holds and computational limitations of prefix search; live backup drain SKIP is not PASS; independently authenticated specialist approval not recorded; D6/D7/D8 blocked; D5/D9 not commercially activated; integer Toman unchanged; MLT-03/TX-15 product-incomplete; stacked Draft #212 does not trigger Phase A2 / Supply Chain; process-local `rawDatabase` SQL on a disposable lab fixture remains outside the public C4 write APIs and is not a public authority activator; production-grade causal authority and certification of arbitrary corrupted histories are not claimed. Reviewer independently verified five check-runs and the mutated `posting_seq` witness; reported 27 focused / 1031 PASS / 1 SKIP / regression / web evidence was not independently rerun by the reviewer.

**STOP: E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY.**  
**C5 remains unauthorized.** **E2-C5 — SCOPE PREPARATION — IMPLEMENTATION NOT AUTHORIZED.**