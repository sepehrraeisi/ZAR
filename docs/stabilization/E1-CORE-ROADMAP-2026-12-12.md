# E1 Core roadmap — bounded packages

**Status:** Planning SoT after E1-B ACCEPTED DEV-SCOPE ONLY.  
**Does not** authorize production foundation, merge, or product ACCEPTED IDs.  
**Does not** change original requirement meanings in `TITAN-GOLD-REQUIREMENTS.csv`.

| Package | Focus | Primary requirement meanings (original IDs) |
|---------|--------|---------------------------------------------|
| **E1-C1** | Event integrity, double entry, obligation lifecycle, settlement & scope reconciliation | ACC-01, ACC-02, ACC-06, ACC-07, ACC-08, ACC-22, ACC-23, ACC-24 (integrity gaps only) |
| **E1-C2** | Exact arithmetic, asset precision, WAC, carrying costs, COGS | **ACC-12–17**, supported by **ACC-03 / ACC-04 / ACC-05** |
| **E1-C3** | Reversals, returns, corrections, period lock, controlled manual journals | **ACC-09, ACC-10, ACC-11, ACC-18, ACC-19**, **TX-13** |
| **E1-C4** | Financial reports, capital, historical completeness, valuation | **RPT-***, **CAP-***, historical honesty of **ACC-24** |
| **E1-C5** | Dart↔PocketBase parity & comprehensive accounting acceptance | Dart/PB parity + comprehensive accounting acceptance (GATE-05 style) |

**Policy decisions remain open (not closed by E1 packages):** ACC-20, ACC-21.

Preserve accepted P1–P5 and E1-A/E1-B development evidence. Do not rewrite functioning accounting components. Only owner-approved package implementation.

**E1-C1:** **ACCEPTED — DEV SCOPE ONLY** @ `7f7fd1b357cf59a44180708d5226fa5daba23ce0` (PR #192; 712 PASS / 2 SKIP).  
**E1-C2:** **ACCEPTED — DEV SCOPE ONLY** @ `34acf6c2f28c2dd6d20b3d36fe6037abd67bd015` (PR #193; 724 PASS / 2 SKIP; five CI SUCCESS). Not product acceptance. Do not reopen C2 for unrelated requirements.  
**E1-C3:** **ACCEPTED — DEV SCOPE ONLY** @ `edc2847749ea2166c29b5dd35675b7def3196d25` (PR #194; 751 PASS / 2 SKIP; five CI SUCCESS). Not product acceptance. Do not reopen C3 for unrelated requirements. Cutoff implementation `e966418e88266cee0ad5a9584db46bdd98982120`. ACC-20/21 open. E1-A `909e659` is not reopened.  
**E1-C4:** **ACCEPTED — DEV SCOPE ONLY** @ `ecca8618ebbda74f801200e620cd4edb5476e4e6` (PR #195; independent review of Actions logs **781 PASS / 2 SKIP**; five CI SUCCESS on that exact HEAD). Temporal implementation remains `c390256b96a657c7f50251b466c0d3f3440cfa8f`. Not product acceptance. RPT-14 stays DESIGN. Prior `754155ee8dc7876d2409ce1469aab9b524d80649` was not accepted. Do not reopen C4 for unrelated requirements. The C4 acceptance itself did not start or accept C5.  
**E1-C5:** **ACCEPTED — DEV SCOPE ONLY** (independent review 2026-12-14). Reviewed HEAD `7e68311653c24545f5bea643696b6a63f45f71e7`; implementation `08281918b17bcd344ccaf3ea487cee3a73ca1fd7`; Draft PR [#196](https://github.com/sepehrraeisi/ZAR/pull/196). Flutter 802 PASS / 1 SKIP; Dart/PB 34/108; aggregate/semantic/hydration 34; rejection 19; corruption 13/13; flutter-checks `sync=PASS`; pocketbase-authorization sync NOT EXECUTED in that job; five CI SUCCESS. **Not** product acceptance or production activation. Do not reopen C5 for unrelated requirements. GATE-05 product acceptance remains open. ACC-20/21 open. RPT-14 DESIGN.  
**Next proposed (not authorized here):** E2 industry specialization — `E2-INDUSTRY-SPECIALIZATION-PROPOSAL-2026-12-14.md`. Current state: `docs/product/TITAN-GOLD-PROJECT-STATE.md`.  
Evidence: `E1-CORE-C5-CROSS-ENGINE-PARITY-EVIDENCE-2026-12-14.md` · residual / referential / strict-decimal C5 evidence · ECC FALLBACK: `E1-CORE-C5-ECC-FALLBACK-REVIEW-2026-12-14.md`.  
Evidence: `E1-CORE-C4-REPORTING-INTEGRITY-EVIDENCE-2026-12-14.md` · ECC: `E1-CORE-C4-ECC-FALLBACK-REVIEW-2026-12-14.md`.  
Evidence: `E1-CORE-C3-CORRECTIONS-INTEGRITY-EVIDENCE-2026-12-13.md`.  
Evidence: `E1-CORE-C2-COST-INTEGRITY-EVIDENCE-2026-12-12.md` · ECC: `E1-CORE-C2-ECC-FALLBACK-REVIEW-2026-12-12.md` · PR [#193](https://github.com/sepehrraeisi/ZAR/pull/193).
