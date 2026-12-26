# TITAN GOLD — Current Requirement Coverage Matrix (2026-12-14)

**Authority:** Current documentation-gate coverage matrix after evidence-traceability correction.
**Not:** product acceptance, production readiness, completion percentages, or InitialStatus mutation.

- Register IDs: **153** unique.
- InitialStatus / original requirement / acceptance criteria: preserved from register.
- Historical E0 matrix preserved: `E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv` (audit snapshot 2026-12-10).
- E1-C5 primary accepted scope: **GATE-05** DEV ONLY @ reviewed `7e68311653c24545f5bea643696b6a63f45f71e7` / impl `08281918b17bcd344ccaf3ea487cee3a73ca1fd7` (#196).
- C5 parity support IDs receive contributed evidence without silent package-scope expansion.
- Register schema-quality (pre-existing): 13 rows have 14 fields vs 15 header columns (ACC-09, ACC-10, ACC-11, ACC-12, ACC-13, ACC-14, ACC-15, ACC-16, ACC-17, ACC-18, ACC-19, TX-13, GATE-05). Recorded only — meanings not rewritten.

## Coverage bucket counts (not product completion %)

| Bucket | Count |
| --- | ---: |
| ACCEPTED_BOUNDED_DEV_PACKAGE | 44 |
| BLOCKED_POLICY | 7 |
| DESIGN_ONLY | 29 |
| NOT_IMPLEMENTED | 17 |
| PARTIAL_IMPLEMENTATION | 56 |

- VerifiedPR empty/unverified rows: 107
- VerifiedPR non-`#N` values (must be 0): 0

## Attention examples (semantic)

- **SYS-10** — historical soak ≠ current Android/Windows acceptance.
- **SYS-11** — partial v11 suite ≠ complete backup requirements.
- **SYS-12** — live SKIP remaining; SKIP ≠ PASS.
- **ACC-11** — PARTIAL: controlled journal guards DEV-accepted; Pro account UI incomplete (package ≠ full requirement).
- **TX-13** — C3 returns/corrections bounded; historical policies open.
- **ACC-14/15/16** — C2 exact/WAC/COGS boundaries (retain C2 PR/SHA); C5 parity support only; historical/zero-COGS policies open.
- **GATE-05** — sole C5 primary accepted ID (DEV); product GATE still open.
- **PRD-04 / 08 / 09 / 10 / 11 / MIX-01** — E2-A **ACCEPTED — DEV SCOPE ONLY** (Draft [#198](https://github.com/sepehrraeisi/ZAR/pull/198); reviewed HEAD `932c8d3…`) — **not product-ready**; PB shared config E3.
- **GLD-01 / 02 / 03 / 04** — E2-B **DESIGN ACCEPTED — BOUNDED DEV SCOPE ONLY** (`fd8f9e6…`); E2-B1 identity **ACCEPTED — DEV SCOPE ONLY** (`deb39f9…` / `c6c5c27…` / `f9ac61f…`; does **not** complete GLD-01/02); E2-B2 pricing **ACCEPTED — DEV SCOPE ONLY** (`91a5b19…` / `9366ef7…` / `e676c85…`; does **not** complete GLD-03/TX-14); E2-B3 purchase/receive/SID **ACCEPTED — DEV SCOPE ONLY** (reviewed `f4fbbed…` / impl `14bc4ce…`; does **not** complete GLD-01/02/04); E2-B4 sale/SID COGS/settlement/returns **ACCEPTED — DEV SCOPE ONLY** (reviewed `62e4afa…` / eligibility `269f92d…` / residual `5edac30…` / baseline `787a7cea…`; evidence `E2B4-MANUFACTURED-SALE-RETURNS-EVIDENCE-2026-12-15.md`; does **not** complete GLD-01…04/TX-14); E2-B5 **ACCEPTED — DEV SCOPE ONLY** (engineering `e7ffd94…`; docs `2960229…`; Draft #203; evidence `E2B5-MANUFACTURED-REPORTING-PARITY-EVIDENCE-2026-12-16.md` — does **not** mark GLD/RPT/**RPT-14** fully implemented); shared PB industry config remains E3.
- **MLT-01 / 02 / 03 / 04** — E2-C **DESIGN ACCEPTED — DEV SCOPE ONLY** (`2acd182…`; Draft [#204](https://github.com/sepehrraeisi/ZAR/pull/204)). **E2-C1** **ACCEPTED — DEV SCOPE ONLY** (frozen eng `f1e02ec…`; Draft [#205](https://github.com/sepehrraeisi/ZAR/pull/205)). **E2-C2** **ACCEPTED — DEV SCOPE ONLY** (frozen eng `0d054fb…`; review `6422767391`; evidence `E2C2-…`). **E2-C3** **ACCEPTED — DEV SCOPE ONLY** (`feature/e2c3-melted-purchase-sale-lot-binding`; frozen eng `2159436…`; review `6429365878`; docs boundary `9ef8362…`; Draft [#210](https://github.com/sepehrraeisi/ZAR/pull/210); evidence `E2C3-MELTED-PURCHASE-SALE-LOT-BINDING-EVIDENCE-2026-12-19.md`) — T02/T04/F1–F7 lab oracles; **MLT-01/02/04** still **PARTIAL**; ACC-14 preserved; F9 / PB C3 binding sync not claimed; **E2-C4** **ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY** (accepted engineering SHA `17109cfc26455b442d6649b754c5392a99a721d9`; reviewed docs `db5c0d2560d499ccf7ee64f7f4679e8e7781b10c`; acceptance review `6446699074`; boundary review `6438089699` on baseline `01835da…`; finance review `6443130811` on `08d67ee…`; causal-order review `6443960981` on `9805275…`; owner implementation authorization `7895916871`; policy `C4-NOLOSS-DEV-GOV-v0.2`; design HEAD `7dd34ff…`; amendment `e4a3ba9…` / review `6432882886`; Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211) unchanged; implementation Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212); CI pin Draft [#218](https://github.com/sepehrraeisi/ZAR/pull/218); evidence `E2C4-NOLOSS-TRANSFORMATION-LAB-IMPLEMENTATION-EVIDENCE-2026-12-21.md`) — MLT-03 / TX-15 remain product-incomplete (InitialStatus PLANNED unchanged); isolated lab no-loss posting finance-reconciled and causal-order fail-closed; D6/D7/D8 blocked; independently authenticated specialist approval not recorded; integer Toman preserved. **E2-C5** **ACCEPTED — BOUNDED DEV SCOPE ONLY** (accepted engineering SHA `90d969819c337b46c73c089e4b69aecdf557d84b`; reviewed evidence `bce3da6f3ffb5b37876ac82cc201e38ab651087c`; pointer `15a6cbf77641e700711b97d5e6598153c09d4080`; acceptance review `6464261629`; Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221); CI pin [#223](https://github.com/sepehrraeisi/ZAR/pull/223); evidence `E2C5-MELTED-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-21.md`). **MLT-01/02/04** remain **PARTIAL**. ACC-22/23/24 bounded DEV contribution only. F16 remains deferred. **E2-D** FX five-path integration is **ACCEPTED — BOUNDED DEV SCOPE ONLY** (accepted engineering SHA `ae37d91f5bcee749f3a7c71a1f3ae2b321e23896`; reviewed evidence `b7c849c30a9e4b43959546b8ec36a9a88474fc93`; pointer `4ec0037687ed3f6452f5ee11927d46eb3ad83ad2`; acceptance review `6478409523`; Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224); CI pin [#225](https://github.com/sepehrraeisi/ZAR/pull/225); evidence `E2D-FX-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-22.md`). R1–R4 closed. FX-01/02/03 remain PARTIAL; FX-04 remains DECISION / BLOCKED_POLICY. Fee posting and direct FX-to-FX conversion stay deferred. **E2-E** coin-only five-path integration is **ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY** (accepted engineering SHA `4b2bcef3108148a343bb6df824fc38e30b49b675`; reviewed tree `1ca79bc5e7116959e1a168952a6ef681570a79ff`; pointer `ecc1b2c4faec5311c17ca5dd6767d84084a5226e`; acceptance review `6494046172`; Draft #226; CI pin #227; evidence `E2E-COIN-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-23.md`). Bounded DEV implementation is coin-only; bullion deferred. COIN-01 remains DESIGN and is not completed; COIN-02 PARTIAL including open bar unit; COIN-03 PLANNED; COIN-04 BASELINE backup roundtrip; live-path QA recorded as bounded DEV evidence only. **E2-F** silver is **NOT ACCEPTED — PENDING INDEPENDENT REVIEW OF R3b/R4b** (`E2F-SILVER-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-24.md`; corrected-scope acceptance `6494417062`; accepted pointer `79e8bb6bcad3a2286e95a89fa8f3ae1d851bfaa4`; original engineering `63ee52125886b389ddfd4fdf4927251de28ca027` review `6513481498` NOT ACCEPTED; corrected engineering `3b307d8542b2b0a88ad481c35b6cc738dce992b3` review `6513746650` NOT ACCEPTED; residual-corrected engineering `f2835521e5d21671ff1384d9e6c11172f7de2738` review `6514230939` NOT ACCEPTED; R3b/R4b-corrected engineering `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260`; evidence `E2F-SILVER-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-24.md`). SLV-01 remains DESIGN; SLV-02 remains PARTIAL; SLV-03 remains PLANNED. Bounded DEV five-path witnesses are not product completion.

CSV: [`TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv`](./TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.csv).

Owner-facing dated roadmap and interpretation of coverage counts: [TITAN-GOLD-OWNER-ROADMAP.md](../product/TITAN-GOLD-OWNER-ROADMAP.md). Counts above are not product completion percentages; no bucket, ID, or acceptance status is changed by this pointer.
