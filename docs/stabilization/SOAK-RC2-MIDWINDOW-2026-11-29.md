# RC2 soak — mid-window evidence (day ~5–6)

UTC window of this check: 2026-11-29 ~20:46–20:49Z  
Soak start: 2026-11-25 (`SOAK-RC2-START-2026-11-25.md`)  
Earliest close: **2026-12-02** UTC (≥7d)

## Production / ops

- `zar-health-check` exit **0**
- `zar-server` / `caddy` / backup+health timers **active**; `NRestarts=0`
- Listener loopback-only `127.0.0.1:8090`; `/api/health` **200**
- External probe OK: health=200, tlsDays=55,
  offsite=`zar-20261129T030019Z` ageHours≈17.8 (<50h)

## Client under soak

- Samsung + moto e13 both on versionCode **20092**
- Force-stop / reopen → home loads «گالری طلای مهر» on both (no crash)

## Local invariant suites (PocketBase 0.40.4)

All **PASS** (disposable instances; production untouched):

- `pocketbase_authz_test.py`
- `pocketbase_domain_hard_delete_test.py`
- `pocketbase_migration_lineage_test.py`
- `pocketbase_transactional_restore_test.py`
- `pocketbase_multi_device_cas_soak_test.py`
- `pocketbase_cloud_write_cas_test.py`
- `pocketbase_snapshot_consistency_test.py`
- `pocketbase_domain_write_invariants_test.py`
- `pocketbase_cash_append_cas_test.py`
- `pocketbase_allocation_replace_cas_test.py`
- `pocketbase_workspace_bootstrap_test.py`
- `pocketbase_signup_policy_test.py`
- `pocketbase_signup_launch_abuse_test.py`

## P0/P1

None attributed to ZAR+ in HANDOFF since soak start.

## Next

On/after **2026-12-02** UTC: execute `SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`
then owner may mark public advertise.
