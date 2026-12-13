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
**Current:** E1-C3 on `feature/e1-core-c3-corrections-integrity` — **NOT ACCEPTED**. Obligation cutoff `e966418e88266cee0ad5a9584db46bdd98982120` (local 751 PASS / 2 SKIP; five CI SUCCESS on `1eba95e9ae51bb00d73c070e62f78e8465bc46f4`). Residual gate `94c38bc` (748/2, five CI on `4fd26fe`) is superseded only for the effective-date cutoff and is not reopened. Prior gate `c424f27` (741/2) is superseded. Draft PR [#194](https://github.com/sepehrraeisi/ZAR/pull/194) targets the C2 branch. ACC-20/21 open. No C4–C5. E1-A `909e659` is not reopened.  
Evidence: `E1-CORE-C3-CORRECTIONS-INTEGRITY-EVIDENCE-2026-12-13.md`.
Evidence: `E1-CORE-C2-COST-INTEGRITY-EVIDENCE-2026-12-12.md` · ECC: `E1-CORE-C2-ECC-FALLBACK-REVIEW-2026-12-12.md` · PR [#193](https://github.com/sepehrraeisi/ZAR/pull/193).
