# TITAN GOLD — Current blockers and decision register (2026-12-14)

**Authority:** Current consolidated blocker / open-decision register (documentation gate correction).  
**Preserves:** `E0-CORRECTED-BLOCKERS-2026-12-10.md` as historical planning snapshot (not deleted).  
**Not:** authorization to implement follow-ups listed here.

Severity: **P0** production/integrity stop · **P1** blocks next package quality · **P2** product completeness · **P3** polish/commercial.

Reconciliation legend vs E0 historical list:

| Status | Meaning |
| --- | --- |
| Still open | No bounded resolution |
| Partially resolved | Some DEV evidence; acceptance criteria incomplete |
| Resolved in bounded development scope | Package DEV accepted for scoped behaviors; product still open |
| Deferred | Explicitly postponed |
| Awaiting policy decision | Owner/accountant |
| Awaiting device/production readiness | Needs real device/prod verification |

| Item | Requirement IDs | Severity | Reconciliation | Evidence / note | Dependency | Intended package | Owner/accountant decision? |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Dual legacy vs canonical authority | PRD-03, ACC-22, TX-19, UX-22 | P1 | Partially resolved | E1-A DEV authority contracts; `foundationEnabled=false` remains default | Foundation prod decision | E1-A done; prod enable separate | **Yes** for prod foundation |
| Journal-without-lines hydrate fail-closed | SYS-02, ACC-01/02 | P1 | Partially resolved | Fail-closed behavior exists; full product hydrate matrix open | E1-C1/C5 hydrate evidence | E3 | No |
| Snapshot-gated skipped flutter tests | SYS-08, SYS-03 | P2 | Partially resolved | C5/CI use snapshot gates; residual lab SKIP paths remain | Lab/CI env | E3 | No |
| Live outbox drain skip without lab creds | SYS-07, SYS-12 | P2 | Still open | Remaining Flutter SKIP — **not PASS** | Lab credentials | E3 | Ops owner for lab |
| WAC / sale COGS live path | ACC-15, ACC-16 | P1 | Resolved in bounded development scope | E1-C2/C5 DEV cost integrity; historical WAC / zero-COGS return policies still open | Policy | POLICY / E3 | **Yes** for historical/zero-COGS |
| Period lock dual / replay | ACC-19 | P1 | Partially resolved | E1-C3 period integrity DEV; dual-lock product proof open | Ops/accountant | E1-C3 + E3 | **Yes** |
| Controlled manual JE UI/audit | ACC-11 | P1 | Partially resolved | Guards/posting DEV accepted; Pro account-management UI incomplete | UX | E4 / D | Owner for UI |
| Bank/POS / check instruments | TX-17, TX-18 | P2 | Corrected bounded DEV implementation pending independent review of H-R1 through H-R6 | E2-H scope accepted `6516408994`; historical review `6516359487` remains **NOT ACCEPTED YET**; historical engineering `059bd2c…` review `6516989977` remains **NOT ACCEPTED**; corrected engineering `9115f29…` is **NOT ACCEPTED**; historical CI pin #239 preserved; correction CI pin #240; TX-17/TX-18 remain PLANNED; endorsement/partial check/chargeback/overdraft deferred; no product completion | Independent implementation review of H-R1 through H-R6 | E2-H | **Yes** |
| Industry product readiness | GLD/MLT/FX/COIN/SLV/JWL/MIX, PRD-04 | P1 | Partially resolved | E2-A DEV accepted; E2-B **DESIGN ACCEPTED** (`fd8f9e6…`); E2-B1/B2/B3/B4 **ACCEPTED — DEV SCOPE ONLY** (B4 reviewed `62e4afa…`); E2-B5 **ACCEPTED — DEV SCOPE ONLY** (engineering `e7ffd94…`; docs `2960229…`; Draft #203); E2-C **DESIGN ACCEPTED — DEV SCOPE ONLY** (`2acd182…`; Draft [#204](https://github.com/sepehrraeisi/ZAR/pull/204)); **E2-C1 ACCEPTED — DEV SCOPE ONLY** (frozen eng `f1e02ec…`; Draft [#205](https://github.com/sepehrraeisi/ZAR/pull/205)); **E2-C2 ACCEPTED — DEV SCOPE ONLY** (frozen eng `0d054fb…`; review `6422767391`; evidence `E2C2-…`); **E2-C3 ACCEPTED — DEV SCOPE ONLY** (frozen eng `2159436…`; review `6429365878`; docs boundary `9ef8362…`; Draft [#210](https://github.com/sepehrraeisi/ZAR/pull/210); evidence `E2C3-MELTED-PURCHASE-SALE-LOT-BINDING-EVIDENCE-2026-12-19.md`); product GLD/MLT/RPT/**RPT-14** incomplete; **no shared PB industry config** (E3); **E2-C4 ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY** (acceptance review `6446699074`; accepted engineering SHA `17109cfc26455b442d6649b754c5392a99a721d9`; reviewed docs `db5c0d2560d499ccf7ee64f7f4679e8e7781b10c`; owner implementation authorization `7895916871`; boundary review `6438089699` on baseline `01835da…`; finance review `6443130811` on `08d67ee…`; causal-order review `6443960981` on `9805275…`; policy `C4-NOLOSS-DEV-GOV-v0.2`; design HEAD `7dd34ff…`; amendment `e4a3ba9…`; review `6432882886`; Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211) unchanged; implementation Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212); CI pin Draft [#218](https://github.com/sepehrraeisi/ZAR/pull/218); evidence `E2C4-NOLOSS-TRANSFORMATION-LAB-IMPLEMENTATION-EVIDENCE-2026-12-21.md`; MLT-03/TX-15 product-incomplete; D6/D7/D8 blocked; five required checks SUCCESS on exact engineering SHA via #218; independently authenticated specialist approval not recorded; integer Toman preserved) | E1 + E2-A + E2-B1…B5 DEV + E2-C design + E2-C1/C2/C3 DEV + E2-C4 bounded DEV/LAB | Authenticated specialist approval remains required before commercial / production use; D6/D7/D8 stay blocked; conservative C4 causal-order holds remain; **E2-C5 ACCEPTED — BOUNDED DEV SCOPE ONLY** (acceptance review `6464261629`; accepted engineering SHA `90d969819c337b46c73c089e4b69aecdf557d84b`; reviewed evidence `bce3da6f3ffb5b37876ac82cc201e38ab651087c`; pointer `15a6cbf77641e700711b97d5e6598153c09d4080`; Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221); CI pin Draft [#223](https://github.com/sepehrraeisi/ZAR/pull/223); MLT-01/02/04 remain PARTIAL; F16 deferred); **E2-D ACCEPTED — BOUNDED DEV SCOPE ONLY** (acceptance review `6478409523`; accepted engineering SHA `ae37d91f5bcee749f3a7c71a1f3ae2b321e23896`; reviewed evidence `b7c849c30a9e4b43959546b8ec36a9a88474fc93`; pointer `4ec0037687ed3f6452f5ee11927d46eb3ad83ad2`; Draft #224; CI pin #225; FX-01/02/03 remain PARTIAL; FX-04 open); **E2-E ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY** (acceptance review `6494046172`; accepted engineering SHA `4b2bcef3108148a343bb6df824fc38e30b49b675`; reviewed tree `1ca79bc5e7116959e1a168952a6ef681570a79ff`; pointer `ecc1b2c4faec5311c17ca5dd6767d84084a5226e`; Draft #226; CI pin #227; coin-only; bullion deferred; COIN-01 not completed; five required checks SUCCESS on the exact engineering SHA); **E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY** (accepted engineering `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260`; review `6514459116`; historical reviews `6513481498` / `6513746650` / `6514230939` remain NOT ACCEPTED for their original snapshots; Draft #228; CI pins #229/#230/#231/#232 preserved); E2-G design/scope accepted `6514581153`; historical engineering `e9632da36f595e8d955f14c5e5bb932bff3ac14e` review `6515172019` NOT ACCEPTED; corrected engineering `4df3f697cf6174b08d86358d71664233e9aa7e3e` review `6515646826` NOT ACCEPTED; residual engineering `cf16962df99108f77968aadbe2e4462f455a4769` review `6515976495` NOT ACCEPTED; accepted engineering `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` independently accepted by `6516278225` as bounded unique-piece jewelry DEV only; historical CI pin #234 preserved; correction CI pin #235 preserved; residual CI pin #236 preserved; accepted CI pin #237; historical review 6514524062 remains NOT ACCEPTED YET; E2-H design/scope accepted `6516408994`; historical review 6516359487 remains NOT ACCEPTED YET; historical E2-H engineering `059bd2c…` review `6516989977` NOT ACCEPTED; corrected E2-H engineering `9115f29…` pending independent review of H-R1 through H-R6; E3 | Independent E2-H DEV implementation review; FX-03 remains PARTIAL; FX-04 / ACC-20/21 specialist policy; silver bullion identity/unit and manufactured-silver/wage remain owner/accountant decisions; specialist accountant before commercial use; D6 A/B/C only if a loss path is later activated; conditional assay trading & gold-weight profit; do not reopen C5, E2-D, or E2-E without a concrete regression |
| Manufactured vs melted identity | GLD-01, GLD-02, ACC-13/15 | P1 | Partially resolved (DEV) | E2-B1 DEV: distinct `mgold:`; B3 acquisition **ACCEPTED — DEV**; B4 sale eligibility requires exact `mgold:piece:` in tradingAssets (not `gold:750`); GLD-01/02 still incomplete; no historical reclassification | Design contract + B1/B3/B4 evidence | B5 reporting/parity → product | Owner before product claim |
| Shared workspace industry config | PRD-09, MIX-01, SYS-* membership | P1 | Still open / Deferred | Missing PocketBase CAS/versioned industry-profile field + authenticated write route; device-local SQLite only; no multi-device parity claim | Auth/CAS patterns | **E3** (bounded) | Owner before shared claim |
| Accountant/policy decisions | ACC-20, ACC-21, FX-04, SYS-17, BIZ-06 | P0/P1 | Awaiting policy decision | Register DECISION / open | Specialist | POLICY / R | **Yes** |
| Final visual / design gate | UX-01, GATE-06 | P1 | Still open | P6.2 REJECTED; GATE-06 OPEN | Design process | D | **Yes** |
| Migration cutover/rollback product proof | SYS-15 | P0 | Still open | Lineage tests ≠ full cutover | Ops | E3 / E5 | Owner before prod |
| Biometric E2E + disposable PB auth | UX-16, SYS-16 | P1 | Still open | Unit/widget only historically | Auth design | E3 | Owner |
| Cloud workspace resolve 404 | UX-16, SYS-13 | P1 | Still open / Partially resolved historically | Track in E3; do not claim closed without current evidence | Auth/cloud | E3 | No |
| Historical WAC reconstruction | ACC-15, ACC-16, ACC-18 | P1 | Awaiting policy decision | Policy-blocked in C5 suite | Accountant | POLICY | **Yes** |
| Backdated correction policies | ACC-18, ACC-19 | P1 | Awaiting policy decision | C3 rejects unsafe backdating; full policy open | Historical WAC | POLICY / E3 | **Yes** |
| Mixed-cost purchase returns | ACC-09, ACC-16 | P1 | Awaiting policy decision | Policy-blocked | Cost policy | POLICY | **Yes** |
| Zero-COGS return policy | ACC-09, ACC-16 | P1 | Awaiting policy decision | Distinct from explicit-zero carrying control | Cost policy | POLICY | **Yes** |
| Formal FX / inflation / NRV | FX-04, ACC-20/21 area | P1 | Awaiting policy decision | Policy-blocked scenarios; E2-D bounded DEV acceptance does not close FX-04 | Specialist | POLICY / R | **Yes** |
| RPT-14 professional report pages | RPT-14 | P2 | Deferred / DESIGN | Remains DESIGN | GATE-06 | D then E4 | Design + owner |
| Full device + Windows acceptance | SYS-10, UX-*, GATE-* | P2 | Awaiting device/production readiness | Historical soak ≠ current acceptance | GATE-06 / E3 | E3 / E5 | Owner |
| Security/upgrade/cutover/rollback | SYS-14, SYS-15, GATE-02… | P0 | Awaiting device/production readiness | | Ops | E3 / E5 | Owner |
| ECC FALLBACK / review limits | GATE-04 process | P2 | Still open (process) | ECC FALLBACK; no invented agent execution | ECC pilot | Process | Review when changing |
| **C5 integrity follow-up: fulfilment `at` vs event `effectiveAt`** | ACC-07, ACC-18, GATE-05 integrity, SYS-05/06 | P1 | Still open | Valid same-workspace `eventId` with `at` ≠ authoritative `effectiveAt` not fully covered by corruption equality cases. Track for **E3/E5**. **Not authorized** here. | C5 accepted | E3/E5 integrity | Possibly accountant if policy expands |

## Explicit non-claims

- Policy-blocked and SKIP tests are **not** PASS.
- E1-C5 DEV acceptance does **not** close GATE-05 product acceptance.
- Development-branch evidence ≠ production status.
- Historical E0 blocker rows are preserved above with reconciliation — not deleted.

## Pointers

- Project state: `docs/product/TITAN-GOLD-PROJECT-STATE.md`
- Current coverage matrix: `docs/stabilization/TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.*`
- E0 historical blockers: `docs/stabilization/E0-CORRECTED-BLOCKERS-2026-12-10.md`
