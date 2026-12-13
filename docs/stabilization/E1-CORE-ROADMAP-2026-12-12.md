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
**Current:** E1-C2 on `feature/e1-core-c2-cost-integrity` — **NOT ACCEPTED**. Implementation `99c3b70`; five CI SUCCESS on `39f125c` (724 PASS / 2 SKIP). Sale boundary requires full operational reconciliation before COGS. Custom currency catalog lifecycle and end-to-end hydration remain later acceptance. ACC-20/21 open. No C3–C5. E1-A `909e659` is not reopened.
Evidence: `E1-CORE-C2-COST-INTEGRITY-EVIDENCE-2026-12-12.md` · ECC: `E1-CORE-C2-ECC-FALLBACK-REVIEW-2026-12-12.md` · PR [#193](https://github.com/sepehrraeisi/ZAR/pull/193).
