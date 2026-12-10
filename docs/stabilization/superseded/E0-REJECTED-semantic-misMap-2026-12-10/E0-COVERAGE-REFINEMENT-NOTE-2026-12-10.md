# E0 coverage refinement note

**Purpose:** Record a second-pass source map that is **more path-specific** than the first generated matrix histogram.  
**Does not** rewrite `TITAN-GOLD-REQUIREMENTS.csv` InitialStatus.  
**Does not** mark any ID ACCEPTED.  
**Explore agent:** [153-ID map](ad4c8e4b-e7f0-4630-bc2b-71ce3209a817)  
**Companion coarse matrix:** `E0-ENGINEERING-COVERAGE-MATRIX-2026-12-10.csv` (keep; refine in E1 planning)

## Cross-cutting correction

Canonical JE/COGS/WAC/obligation paths are largely **LAB_ONLY** while `foundationEnabled=false`; production shell remains legacy deals/settlements/cash projectors. Treat first-matrix `PARTIAL` rows for ACC/TX as **PARTIAL + lab-gated** unless a specific path proves otherwise.

## Hotspots (refined)

| Cluster | Refined view |
| --- | --- |
| ACC-15/16 COGS+WAC | LAB_ONLY engine/tests; not live prod writer |
| ACC-19 period lock | IMPLEMENTED_PARTIAL (ops vs acct dual; Dart replay partial) — not “absent stub” |
| ACC-20/21, FX-04, SYS-17 policy, BIZ-06 | BLOCKED / package **R** (accountant/owner DECISION) |
| TX-14..18 | MISSING/DESIGN_ONLY (discount/melt/conversion/bank/check) |
| GLD/COIN/SLV/JWL specialized | Mostly MISSING or LAB_ONLY defaults |
| UX-01 / GATE-06 | BLOCKED / DESIGN |
| SYS-03/08 skips | Snapshot-gated flutter acceptance still skip without artifact |
| GATE-05 | P5 corrections evidence exists; re-verify on current HEAD |

## Action for E1 kickoff (when approved)

Replace coarse generator statuses with this pass’s path/symbol evidence row-by-row into an updated matrix CSV **without** changing register InitialStatus columns; cite Commit SHA of the update.
