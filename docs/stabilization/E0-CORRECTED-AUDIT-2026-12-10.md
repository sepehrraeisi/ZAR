# E0 CORRECTED Engineering Audit

**E0 status:** CORRECTED for independent review — **NOT ACCEPTED**  
**Cause of rejection of prior E0:** semantic mis-mapping in `tools/e0_generate_coverage_matrix.py` (now `superseded/E0-REJECTED-semantic-misMap-2026-12-10/`).  
**Registry:** `docs/product/TITAN-GOLD-REQUIREMENTS.csv` — **untouched** (153 IDs).  
**Corrected matrix:** `E0-CORRECTED-COVERAGE-MATRIX-2026-12-10.csv` + `.md`  
**Builder:** `tools/e0_corrected_matrix_builder.py` (reads register verbatim; per-ID evidence keyed to Requirement text).

## Verdict

Prior audit assigned wrong meanings to many IDs (e.g. PRD-05≠offline, ACC-11≠period lock, SYS-15≠CI). Corrected matrix rebinds every ID to the register’s Requirement + AcceptanceCriteria, then attaches path/symbol/test/runtime honestly (`LIVE` unused where unproven; mostly `PARTIAL` / `LAB_ONLY` / `MISSING` / `POLICY` / `BLOCKED`).

Foundation accounting remains **lab-gated** (`ZarAccountingFeatureFlags.foundationEnabled = false`). Dual legacy/canonical paths remain the central engineering risk. No ID ACCEPTED.

## Lifecycle histogram (corrected)

| Status | Count |
| --- | ---: |
| PARTIAL | 93 |
| MISSING | 29 |
| LAB_ONLY | 24 |
| POLICY | 4 |
| BLOCKED | 3 |

## Package histogram (corrected)

| Package | Count |
| --- | ---: |
| E1 | 58 |
| E2 | 29 |
| E4 | 19 |
| D | 15 |
| E3 | 12 |
| R | 11 |
| E1-A | 5 |
| E5 | 4 |

## Architecture (aligned with corrected IDs)

See also superseded deep-dive (architecture facts still useful; ID labels in old backlog were wrong).

| Layer | Reality |
| --- | --- |
| Presentation | `lib/features/**` + god-shell `repository_phase_a2_app_v2.dart` |
| Application | projectors/export/write coordinator — **no typed UseCase inventory** (E1-A) |
| Domain | `ZarPostAccountingEvent`, `ZarCanonicalLiveWriter`, WAC, reporting engine |
| Persistence | SQLite accounting + PB `zar_accounting.js` (parallel engine) |

**ACC-22 / TX-19 / UX-22:** dual readers/writers and shell KPI folds are first-class E1-A issues.  
**ACC-19:** period lock (`assertPeriodOpen`) — not ACC-11.  
**ACC-11:** controlled manual journal + `canPostManualJournal`.  
**ACC-23:** confirmed/provisional/rejected scopes (p5_corrections).  
**SYS-15:** migration/cutover/rollback — not CI (GATE-02).  
**SYS-17:** permission matrix — not `.p6lab` segregation (SYS-14).

## Financial / security priorities (corrected)

| Priority | IDs | Note |
| --- | --- | --- |
| Single ledger authority | PRD-03, ACC-01/22, TX-19, UX-22 | E1-A |
| WAC + sale COGS | ACC-15, ACC-16 | LAB_ONLY |
| Period lock / replay | ACC-19 | PARTIAL |
| Manual JE control | ACC-11 | PARTIAL → E1-A |
| Returns | TX-13 | PARTIAL |
| Bank/POS / checks | TX-17, TX-18 | MISSING |
| FX/valuation policy | ACC-20/21, FX-04 | POLICY / R |
| Auth biometric / workspace | UX-16 | BLOCKED |
| Permissions | SYS-17 | PARTIAL / R |
| Design gate | UX-01, GATE-06 | BLOCKED |

## What this audit does not do

- No E1 implementation, no foundation enablement in production, no legacy removal.
- No visual I2/I3, no merge/prod/force-push, no registry edits.
- No claim that ECC staged files alone equal role execution — see ECC execution evidence.
