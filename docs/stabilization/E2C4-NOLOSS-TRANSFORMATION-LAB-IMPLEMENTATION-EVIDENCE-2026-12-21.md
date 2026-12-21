# E2-C4 — Local No-Loss Transformation Implementation (DEV/LAB)

**Package status:** **E2-C4 — NOT ACCEPTED — PENDING INDEPENDENT DEV/LAB IMPLEMENTATION REVIEW**  
**Owner implementation authorization:** Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211) comment [`7895916871`](https://github.com/sepehrraeisi/ZAR/pull/211#issuecomment-7895916871) («بله، اجازه می‌دم»).  
**Policy:** `C4-NOLOSS-DEV-GOV-v0.2` — isolated **DEV/LAB ONLY**.  
**Engineering SHA:** `369718bcc2d6871a81505dc9bf7ff507c7b60eb7`  
**Implementation branch:** `feature/e2c4-noloss-transformation-lab-impl`  
**Draft implementation PR:** [#212](https://github.com/sepehrraeisi/ZAR/pull/212) — stacked on `#211` tip; **NOT ACCEPTED**  
**Draft design record (unchanged):** [#211](https://github.com/sepehrraeisi/ZAR/pull/211) @ `af92086ada809f2ab044fb82ea3f1a228dadc018`  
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
| Implementation branch | `feature/e2c4-noloss-transformation-lab-impl` from `#211` tip `af92086…` |
| **Engineering SHA** | **`369718bcc2d6871a81505dc9bf7ff507c7b60eb7`** |
| First evidence/docs SHA | `7572c8b6bd10ed7a9732d3487e532699e34f7a3b` |
| Implementation Draft PR | [#212](https://github.com/sepehrraeisi/ZAR/pull/212) — Draft/unmerged; **NOT ACCEPTED** |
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

## 3. Changed files and purpose

| Path | Purpose |
| --- | --- |
| `lib/domain/accounting/zar_c4_noloss_policy.dart` | Policy identity `C4-NOLOSS-DEV-GOV` / `v0.2`; lab workspace + authorization assert; exact no-loss match; representable dest |
| `lib/domain/accounting/zar_c4_noloss_transformation.dart` | Lot/assay/remaining validation, child-lot payload, two-binding bind, provenance, reversal eligibility |
| `lib/domain/accounting/zar_accounting_types.dart` | `physicalTransformation` / `physicalTransformationReversal` |
| `lib/domain/accounting/zar_melted_lot.dart` | C4 child lineage (`allowC4Lineage`); C1 observational create still rejects lineage |
| `lib/domain/accounting/zar_melted_lot_binding.dart` | C4 consume/produce and reverse kinds; graph requires exactly two C4 bindings |
| `lib/domain/accounting/zar_post_accounting_event.dart` | Lab gate; no-loss carrying transfer journal Dr/Cr `inventory_gold`; reversal restore |
| `lib/domain/accounting/zar_canonical_live_writer.dart` / `zar_financial_commands.dart` | Gated C4 command methods |
| `lib/data/local/zar_accounting_ddl.dart` | Additive schema **9**: `zar_acct_c4_lab_authorization`, `zar_acct_c4_policy_provenance` |
| `lib/data/local/zar_accounting_sqlite_io.dart` | C4 export/restore/hydrate; schema-7/8 restore; fail-closed non-lab restore; backup key `c4LabPermit` |
| `lib/data/local/zar_persistent_accounting_repository.dart` | Authoritative writer gate; dest child/bindings/provenance in the same atomic transaction |
| `lib/data/pocketbase/zar_cloud_offline_repository.dart` | Hold C4 events and later affected-pool cost-dependent posts **before** remap/POST |
| `test/accounting/zar_e2c4_noloss_transformation_lab_test.dart` | Executable W/GOV witnesses with independent oracles and durable freeze |
| `test/zar_backup_v11_*` | Schema-9 empty C4 blocks; backup key avoids V11 `authorization` secret scrubber |

**Untouched:** REQUIREMENTS.csv InitialStatus; PocketBase C4 routes; workflows; production; Draft #211.

V11 backup codec scrubs keys containing `authorization`. Durable SQL table remains `zar_acct_c4_lab_authorization`; backup block is `c4LabPermit`.

---

## 4. Mandatory numeric oracles (executed)

Common opening: owned `L740` **150** g `gold:740` / **1,500,000,000**; dest pool **26** g `gold:750` / **260,000,000** as legacy unattributed opening inventory.

| ID | Witness | Result |
| --- | --- | --- |
| W1 / F8 | Display-only 100 g @ 740 → equiv @ 750 **98.666666666667**; pure **74**; freeze unchanged | PASS |
| W2 | 75@740 → 74@750; allocated **750,000,000**; source **75** / **750,000,000**; dest **100** / **1,010,000,000**; total **1,760,000,000**; journal **750,000,000**; outbox **+1** | PASS |
| W3 | 37.5@740 → 37@750; allocated **375,000,000**; source **112.5** / **1,125,000,000**; dest **63** / **635,000,000**; total **1,760,000,000** | PASS |
| W4 | Full depletion 150 → 148; source **0** / **0**; dest **174** / **1,760,000,000** | PASS |
| W4-R | Source **150** / carrying **11**; first alloc **5**; rem **75** / **6**; dest **100** / **265**; then residual **6**; dest **174** / **271** | PASS |
| W11 / W20 / GOV-R3-N | Dest `0.986666666667`, `98.666666666667`, `74/75` reject with complete freeze | PASS |
| GOV-R3-P | 15@740 → **14.8**@750; `parse('14.80')` = `14.8` | PASS |
| W12 / W13 | Identical replay **+0**; changed dest grams conflict; original unchanged | PASS |
| W14 | `debugFailAt=after_accounting_before_c4_lot` rolls back durable state | PASS |
| W15 | SQLite reopen + backup restore preserve remaining, carrying, lineage, provenance | PASS |
| W16 / W16-U / W16-I / W17 / GOV-R2-N4 | C4 event, unbound dest sale COGS **10,100,000**, dependent collection held; cash contribution POSTs | PASS |
| W18 | Reversal restores **150** / **1,500,000,000** and **26** / **260,000,000**; journal **750,000,000** | PASS |
| W19 | Reversal after dest child sale reject; freeze | PASS |
| W19-P | Sell **26** legacy dest → dest **74** / **747,400,000**; reversal reject; later COGS unchanged | PASS |
| GOV-R2-P | Authorized `lab-c4-*` + exact v0.2 writer proceeds | PASS |
| GOV-R2-N1…N6 | Commercial, missing auth, `v0.1`, remote POST hold, restore into commercial, untrusted config — all fail closed with freeze | PASS |
| Unsupported | Zero recovery, same-key recast, custody, multi-source, excessive source, unknown fineness, gain, fee, verified loss, assay mismatch, denied actor, period lock | PASS |

**W5-A/B/C, W6, W23-*** remain policy-blocked / D6–D8 unapproved and are not claimed as posting oracles. Verified-loss and fee payloads are rejected.

---

## 5. GOV-R2 isolation

Isolation is enforced at repository/writer boundaries, not only UI:

- Workspace id must be `lab-c4-*`.
- Durable lab authorization row required with exact `C4-NOLOSS-DEV-GOV` / `v0.2`.
- Industry config / `c4Enabled` flags cannot activate C4.
- Direct `repo.post` bypass still fail-closed.
- Restore/import of nonempty C4 lab records into a non-lab workspace rejects before mutation, including rewritten `workspaceId`.
- Schema-7/8 backups with empty C4 blocks still restore; nonempty C4 payload on pre-schema-9 backups rejects.
- No ordinary-user enablement. No remote C4 HTTP POST.

---

## 6. Local verification (engineering SHA `369718b…`)

| Suite | Result |
| --- | ---: |
| Focused C4 | **16 PASS** |
| C1 | **11 PASS** |
| C2 | **27 PASS** |
| C3 | **41 PASS** |
| `flutter analyze --no-fatal-infos` | exit **0** (26 pre-existing infos) |
| E1-C5 Dart | dartMatched=**34**; rejectionChecks=19 |
| E1-C5 PB + corruption | pbMatched=**34**; sync=PASS; corruption **13/13** |
| B5 sync lab | **PASS** on retry after one environmental 30s timeout on staged roundtrip |
| B5 semantic negatives | PASS |
| B5 Dart shared + PB parity | matched=**13** |
| Hydration (E1-C5) | exactHydrationSemanticMatches=**34** |
| Full Flutter `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` + `ZAR_B5_REQUIRE_SYNC=1` | **1020 PASS / 1 SKIP / 0 FAIL** |
| Web release | **SUCCESS** (`build/web`) |

**SKIP (not PASS):** `test/zar_backup_v11_live_drain_test.dart` — live lab drain requires `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`. Policy-blocked D6/D7/D8 paths are not counted as PASS.

First B5 staged-roundtrip timeout was not reproduced on isolated retry (`PASS manufactured B5 sync lab`).

---

## 7. CI verification

Required checks: `flutter-checks`, `pocketbase-authorization`, `secrets-scan`, `dependency-sbom`, plus GitGuardian.

Stacked Draft PR [#212](https://github.com/sepehrraeisi/ZAR/pull/212) base is `feature/e2c4-melting-transformation-loss-policy-design`. That base is **not** on the current Phase A2 / Supply Chain `pull_request.branches` allowlist, which currently stops at `feature/e2c2-exact-weight-quotation`. Workflows were **not** modified.

Observed GitHub results after Draft #212 was opened:

| Ref | Result |
| --- | --- |
| Engineering SHA `369718bcc2d6871a81505dc9bf7ff507c7b60eb7` | **0** check-runs; GitHub Actions workflow runs on the implementation branch: **0** |
| Evidence/docs SHA `7572c8b6bd10ed7a9732d3487e532699e34f7a3b` (PR #212 HEAD at observation) | GitGuardian Security Checks **SUCCESS** (`https://github.com/sepehrraeisi/ZAR/runs/156431166072`); required `flutter-checks` / `pocketbase-authorization` / `secrets-scan` / `dependency-sbom` **not executed** |

Unexecuted checks are **not** claimed as passed. Local verification in §6 remains the executed engineering witness. A later docs-only commit that records this CI observation is **not** a recursive CI pin and is **not** independently claimed as five-check green.

No recursive CI pinning.

---

## 8. Requirement coverage (this package)

| ID | InitialStatus | This package | Product |
| --- | --- | --- | --- |
| MLT-03 | PLANNED | DEV/LAB no-loss physical transform implemented; not accepted | **Incomplete** |
| TX-15 | PLANNED | DEV/LAB transform poster + exact carrying; shortage/loss still blocked | **Incomplete** |
| MLT-01/02/04 | PARTIAL | Preserved | Incomplete |
| ACC-14/15/16/17 | various | Preserved | Incomplete |
| ACC-20/21 | DECISION | Open | Open |
| RPT-14 | DESIGN | Open | Open |
| GATE-06 | DESIGN | Open | Open |

D5/D9 remain unactivated for commercial use. D6/D7/D8 remain blocked. Independently authenticated specialist approval is **not** recorded.

---

## 9. Disposition

**E2-C4 — NOT ACCEPTED — PENDING INDEPENDENT DEV/LAB IMPLEMENTATION REVIEW**

Engineering SHA **`369718bcc2d6871a81505dc9bf7ff507c7b60eb7`**. Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212) is the stacked implementation review record. Draft #211 remains the design/governance record and was not modified. No self-acceptance, merge, force-push, production, C5, commercial compliance claim, or fabricated specialist approval.

**STOP: E2-C4 — NOT ACCEPTED — PENDING INDEPENDENT DEV/LAB IMPLEMENTATION REVIEW.**
