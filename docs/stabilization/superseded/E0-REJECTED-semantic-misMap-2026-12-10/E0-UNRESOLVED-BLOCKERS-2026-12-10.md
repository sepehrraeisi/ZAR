# E0 — Unresolved engineering blockers (retained)

**Date:** 2026-12-10  
**Branch:** `feature/p6-ui-implementation` · Draft PR **#189**  
**P6-I1:** OPEN / NOT ACCEPTED  
**Rule:** Do not treat these as completed or harmless without evidence. No destructive data cleanup.

| Blocker | Evidence | Impact | Package |
| --- | --- | --- | --- |
| Biometric E2E with real disposable PocketBase authentication | Unit/widget lease+host only; no disposable PB 0.40.4 user/workspace chain; no cold unlock / cancel / offline / sensitive re-auth on device | SYS-13/14/16, UX-16 | E3 |
| Cloud workspace resolution failure | UI: `The requested resource wasn't found` on workspace resolve against prior cloud lab session; health probe 200 ≠ workspace OK | Auth/session, biometric path blocked | E3 |
| Journal-without-lines hydration failure | `FormatException: hydrate: journal without lines: jrn-…` in `zar_accounting_sqlite_io.dart` (fail-closed). Triggered when foundation briefly touched non-suffix `com.zarplus.app` DB | Upgrade/hydrate integrity; lab isolation | E1/E3 |
| Upgrade impact of incomplete journals | Complete journals hydrate; incomplete fail loud (correct). Prefer `com.zarplus.app.p6lab`. **No wipe/reset/migration/silent skip performed** | Data integrity | E3 |
| Snapshot-dependent skipped tests (2) | Full suite 679 PASS / **2 SKIP**; gated by unset `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE` | Sync acceptance not proven in CI without snapshot artifact | E3 |
| Second skip class (live drain) | Lab email/password live outbox drain not exercised in this gate when credentials unset | Outbox cold-start evidence | E3 |
| Financial correctness / industry readiness | ACC/RPT/CAP + GLD/MLT/FX/COIN/SLV/JWL/MIX still PARTIAL_LAB or STUB; period lock; bank/POS/check; valuation/FX policy open | Cannot claim E2/E5 | E1–E2 |
| Final visual acceptance | UX-01 REJECTED; GATE-06 OPEN; lab shots ≠ acceptance | D gate only after E5 | D |
| Stacked CI trigger (historical) | PR base `feature/p6-ux-redesign` excluded from workflow `pull_request.branches` → Actions idle; only GitGuardian observed | SYS-15 | E0 — fix pushed `fe5e61b` |

## Explicit non-actions

- No destructive DB wipe on device or workstation.
- No production deploy / merge / force-push.
- No marking register IDs ACCEPTED.
- No P6-I2/I3 visual expansion; no broad P7 implementation start.
