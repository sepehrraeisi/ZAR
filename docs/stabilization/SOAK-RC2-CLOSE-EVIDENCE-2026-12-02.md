# RC2 soak close — Pass evidence (2026-12-02)

Close UTC: **2026-12-02T09:31:00Z** (approx; suites finished 09:31:18Z)  
Start: 2026-11-25 (`SOAK-RC2-START-2026-11-25.md`)  
Checklist: `SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`  
Operator: agent (owner-authorized continuum)

## Pre-close gates

| Gate | Result |
|---|---|
| Calendar ≥7d since 2026-11-25 UTC | **Pass** (close day 2026-12-02) |
| No P0/P1 attributed to ZAR+ in HANDOFF §0 during window | **Pass** (none through close) |
| `zar-server` active; NRestarts=0; listener loopback-only | **Pass** (`ActiveState=active`, `NRestarts=0`, `127.0.0.1:8090`) |
| External health 200 | **Pass** (`https://app.titangold.ir/api/health`) |
| TLS remaining >14d | **Pass** (~53 days; expires ~2027-01-24 UTC) |
| Fresh off-site pull SUCCESS | **Pass** — `pull-offsite-backups.ps1` → `SUCCESS: off-site copy in sync (latest: zar-20261202T030159Z)` |
| External probe after pull | **Pass** — `health=200 tlsDays=53 offsite=zar-20261202T030159Z ageHours=6.5` (<50h) |
| Dual-phone cold start / force-stop reopen | **Pass** — Samsung + moto APK **20106**; home loads (`گالری طلای مهر`) |
| Disposable PB suites (min 5) on PB 0.40.4 | **Pass** — all EXIT=0 (see below) |

## Disposable PocketBase suites (close day)

Binary: `.tools/pocketbase.exe` (0.40.4)

| Suite | EXIT |
|---|---|
| `pocketbase_authz_test.py` | 0 |
| `pocketbase_domain_hard_delete_test.py` | 0 |
| `pocketbase_migration_lineage_test.py` | 0 |
| `pocketbase_transactional_restore_test.py` | 0 |
| `pocketbase_multi_device_cas_soak_test.py` | 0 |

## Close actions completed

1. HANDOFF §0 line recorded (this close)
2. `SOAK-RC2-START-2026-11-25.md` marked closed Pass
3. LAUNCH «RC soak ≥7d» checked
4. Public advertise gate **unlocked for owner** (product row may be checked by owner)
5. Period lock remains accountant-only (unchanged)

## Explicitly not required for this close

- Period lock implementation
- Invite-token for unregistered emails
- Multi-cashbox till-to-till transfer
