# E0 CORRECTED unresolved blockers

> **Historical planning snapshot (2026-12-10).** Current consolidated register: `TITAN-GOLD-CURRENT-BLOCKERS-AND-DECISIONS-2026-12-14.md`. This file is preserved; do not delete.

Prior blocker doc mixed **wrong Requirement IDs**. This list uses register semantics.

| Blocker | Correct IDs | Evidence | Package |
| --- | --- | --- | --- |
| Biometric E2E + disposable PB auth | UX-16, SYS-16 (OTP/login) | Unit/widget only; no disposable PB chain | E3 |
| Cloud workspace resolve 404 | UX-16, SYS-13 | Resource not found on workspace resolve | E3 |
| Journal-without-lines hydrate fail-closed | SYS-02, ACC-01/02 integrity | `zar_accounting_sqlite_io` FormatException; no destructive wipe | E1/E3 |
| Snapshot-gated skipped flutter tests (2) | SYS-08, SYS-03 | `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE` unset | E3 |
| Live outbox drain skip without lab creds | SYS-07, SYS-12 | Credentials unset | E3 |
| Dual legacy vs canonical authority | PRD-03, ACC-22, TX-19, UX-22 | `foundationEnabled=false`; shell dual projectors | E1-A |
| WAC / sale COGS not live | ACC-15, ACC-16 | Engine/tests LAB_ONLY | E1 |
| Period lock dual / replay incomplete | ACC-19 | `assertPeriodOpen` + ops `lockPeriod`; dual locks | E1 |
| Controlled manual JE UI/audit incomplete | ACC-11 | `canPostManualJournal` bit only | E1-A |
| Bank/POS / check instruments absent | TX-17, TX-18 | MISSING | E2 |
| Industry product readiness | GLD/MLT/FX/COIN/SLV/JWL/MIX | Lab defaults ≠ five paths | E2 |
| Accountant/policy decisions | ACC-20, ACC-21, FX-04, SYS-17, BIZ-06 | POLICY / DECISION | R |
| Final visual / design gate | UX-01, GATE-06 | REJECTED visuals / OPEN | D |
| Migration cutover/rollback product proof | SYS-15 | Lineage tests ≠ full cutover | E3 |

**Non-actions:** no destructive DB cleanup; no marking IDs ACCEPTED; no foundation prod enable.
