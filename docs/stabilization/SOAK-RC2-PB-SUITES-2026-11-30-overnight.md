# RC2 close-prep — disposable PocketBase suites (2026-11-30 overnight)

Operator: agent (owner-authorized continuum). Production untouched.
Binary: local PocketBase **0.40.4** (`.tools/pocketbase.exe`).
Window: Tehran ~23:21–23:22 (~19:51–19:52 UTC).

## Suites (all EXIT=0)

| Suite | Result |
|---|---|
| `pocketbase_authz_test.py` | Pass |
| `pocketbase_domain_hard_delete_test.py` | Pass |
| `pocketbase_migration_lineage_test.py` | Pass |
| `pocketbase_transactional_restore_test.py` | Pass |
| `pocketbase_multi_device_cas_soak_test.py` | Pass |

These are the **minimum** disposable suites named by
`SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`. Same-night prod soak probe:
`SOAK-RC2-PROBE-2026-11-30-overnight.md`.

## Soft gate

Calendar close still gated ≥**2026-12-02 UTC**. Do not mark RC2 close Pass yet.
