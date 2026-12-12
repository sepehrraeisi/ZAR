# E1 Core roadmap — bounded packages

**Status:** Planning SoT after E1-B ACCEPTED DEV-SCOPE ONLY.  
**Does not** authorize production foundation, merge, or product ACCEPTED IDs.

| Package | Focus | Primary requirement meanings |
|---------|--------|------------------------------|
| **E1-C1** | Event integrity, double entry, obligation lifecycle, settlement & scope reconciliation | ACC-01, ACC-02, ACC-06, ACC-07, ACC-08, ACC-22, ACC-23, ACC-24 (integrity gaps only) |
| **E1-C2** | Exact arithmetic, asset precision, WAC, carrying costs, COGS | ACC-03, ACC-04, ACC-05, ACC-09, ACC-10 (and related cost layers) |
| **E1-C3** | Reversals, returns, corrections, period lock, controlled manual journals | ACC-11..ACC-19 (period/manual surfaces as scoped) |
| **E1-C4** | Financial reports, capital, historical completeness, valuation | RPT-*, CAP-*, ACC-24 valuation honesty |
| **E1-C5** | Dart↔PocketBase parity & comprehensive accounting acceptance | SYS/ACC parity + GATE-05 style acceptance |

Preserve accepted P1–P5 and E1-A/E1-B development evidence. Do not rewrite functioning accounting components. Only owner-approved package implementation.

**Current:** E1-C1 on `feature/e1-core-c1-integrity` (base `feature/e1b-layer-boundaries`) — **NOT ACCEPTED** until independent review.  
Evidence: `E1-CORE-C1-INTEGRITY-EVIDENCE-2026-12-12.md` · ECC FALLBACK: `E1-CORE-C1-ECC-FALLBACK-REVIEW-2026-12-12.md`.
