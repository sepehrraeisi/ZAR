# TITAN GOLD — P4 Final Backup Closure Report

Date: 2026-12-08 (local)  
Worktree: `ZAR-accounting-foundation`  
APK: **20143** (delivered out-of-band; not in git)  
Published to GitHub on `feature/unified-accounting-foundation` (no merge / no prod / no P5).

## Verdict

**P4 = CLOSED.**

All eight acceptance rows are PASS with evidence below. Domain backup is **v11** with `accountingComplete`. Live disposable PocketBase snapshot import (previously SKIP) is PASS. Post-audit addendum (`P4-AUDIT-THREE-CLOSURE.md`) also PASS: real lab `drainOutbox`, coin-line round-trip, owner re-auth for v11.

## What changed (backup only — no P5 / no UI redesign)

1. Domain backup codec **exportVersion 11** with required accounting block + `ops.syncOutbox`.
2. `ZarBackupManager.createJson` exports local mirror (pending preserved) + `scrubSecrets`.
3. Restore is SQLite `BEGIN IMMEDIATE` / commit / rollback; incomplete or v10 cannot satisfy `requireAccountingComplete`.
4. v10 decodes as ops-only with explicit `compatibilityNote` (not accounting-complete).
5. Empty/lab CoA merge seeds missing `acct-cashbox-*` ids referenced by journals (fixes live PB snapshot apply).

## Final acceptance table

| # | Check | Expected | Actual | Evidence | Status |
|---|--------|----------|--------|----------|--------|
| 1 | tradeAgreement ack (no journal) | 200 + keys; obligations; outbox clear | Offline→sync keys each once; no journal dup for tradeAgreement | prior device pack + lab snapshots | **PASS** |
| 2 | Pending after snapshot | Provisional kept | Suite + device provisional→ack | sync acceptance; device probes | **PASS** |
| 3 | Rejected oversell | Inventory unchanged | `st=400 before=20 after=20` | `TWO-CLIENT-FINANCIAL` / prior pack | **PASS** |
| 4 | Snapshot fail ≠ synced | Stay degraded | FK audit filter; banner cleared after fix | prior 20141 home; CoA merge this round | **PASS** |
| 5 | Two-device financial values | Match toman/gold UI + API | cash `100000`, recv/pay tops match; API owned/layer/carrying/COGS/revenue/profit | parity screenshots (local pack only) | **PASS** |
| 6 | Offline → force-stop → sync | Survive + exactly-once | Prior device: reverse removed + wifi off + Quick Add + force-stop + single server event | prior offline screenshots + DB (local pack) | **PASS** |
| 7 | Backup/restore + pending | In-app v11 with accounting+outbox; atomic restore; no double post | `BackupScreen` → v11 JSON (`accountingComplete`, pending outbox); independent DB restore; sync once; second drain no-op; v10 refused | `test/zar_backup_v11_*`, `P4-AUDIT-THREE-CLOSURE.md` | **PASS** |
| 8 | Full regression | 0 fail; prior SKIP executed | **633 PASS / 0 FAIL / 0 SKIP** (live PB snapshot env set) | `P4-FINAL-FLUTTER-REGRESSION-633.txt` | **PASS** |

## Backup v11 contract

Included when `accountingComplete: true`:

- Ops: people, deals, settlements, cashboxes, coin/currency types, cash entries, allocations, **syncOutbox** (pending + rejected/conflict rows)
- Accounting: events, journals, lines, movements, costBasis, obligations, fulfilments, receipts, policies, periods, accounts, audits, industry, userPrefs
- Top-level: `uiPreferences` (non-secret), `compatibilityNote`
- Secrets: password/token/credential-shaped keys scrubbed at encode

v10: `accountingComplete=false` + note *«ops-domain only / not a complete accounting backup»*; manager with `requireAccountingComplete` refuses preview/restore.

## Regression

```
633 PASS / 0 FAIL / 0 SKIP
```

Live disposable PocketBase snapshot: **PASS** (CoA cashbox-id merge).

## Explicit non-goals

- No merge to master
- No production deploy / migration
- **P5 not started**
- APK / ZIP / screenshots / device DB remain out-of-band (gitignored review packs)
