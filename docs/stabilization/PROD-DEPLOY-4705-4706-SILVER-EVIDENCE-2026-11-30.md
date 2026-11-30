# Production deploy — cashboxes + owners + silver restore hooks

Date: 2026-11-30 (Tehran night)  
Authorization: owner continuum («ادامه بده» after pending-deploy callout)  
Master tip at deploy: `6d8a9c4`

## Scope

| Item | Artifact |
|---|---|
| Multi-cashbox collection | `1793604705_zar_cashboxes.js` |
| Workspace owners field | `1793604706_workspace_owners.js` |
| Membership routes | `zar_workspace_members.js` + `zar_workspace_members_routes.pb.js` |
| Silver restore + cashbox restore/read/write/bootstrap/validate | updated `zar_restore.js`, `zar_bootstrap.js`, `zar_read.js`, `zar_write.js`, `zar_domain_validate.js` |

Lineage tip remains `1793604800_transactional_restore.js` (forward-only).

## Preconditions

1. Fresh atomic backup **`zar-20261130T182446Z`**
   - `data.db` SHA-256 `02189e5a4a027836207e45b9637f0fada6585f32ffecf78e7f3b98f1173e50da`
   - `quick_check=ok`, `integrity_check=ok`
2. Off-site pull on owner PC:
   `Documents\ZAR-OffsiteBackups\zar-20261130T182446Z` — **OFFSITE_HASH_MATCH**
3. Rollback copy:
   `/var/tmp/zar-prod-pending-rollback-20261130T1833Z/pb_hooks/`

## Deploy

1. `systemctl stop zar-server`
2. Install migrations + hooks as `zarapp:zarapp` mode `640`
3. `pocketbase migrate up` → Applied `1793604705`, then `1793604706`
4. `systemctl start zar-server`

### Host SHA-256 (post-install)

| File | SHA-256 |
|---|---|
| `1793604705_zar_cashboxes.js` | `a51f1d106a048540bdf12f8e52c41904f61d57cfe53d5b3a6ea1ea129c8eb56b` |
| `1793604706_workspace_owners.js` | `2426fa2ac5a1801b2cf7e8f338a9b6884f735a1b13a43ff4d9740e2b05311b3a` |
| `zar_workspace_members.js` | `0f998bca58320c9e61bfb36b074d45bb71b4c808b19fea454d240195469ead7a` |
| `zar_restore.js` | `042d05f7027522ffae8dbbe8c0b5e9f53df5fffd35af12b3b4c03b38c40efe3d` |

## Postflight

| Check | Result |
|---|---|
| `zar-server` / `caddy` | `active` |
| `NRestarts` | `0` |
| Loopback health | HTTP `200` |
| Listener | `127.0.0.1:8090` only |
| External health | HTTP `200` |
| `_migrations` includes `4705` + `4706` + tip `4800` | Pass |
| Collection `zar_cashboxes` | present |
| `zar_workspaces.fields` contains `owners` | Pass (`instr` = 1) |
| `zar_cashboxes` row count | `0` (seeded by clients on next bootstrap/ensure) |

## Device smoke (APK 20096)

| Device | Result |
|---|---|
| Samsung | Home still loads after deploy (force-stop reopen) |
| moto e13 | Directionality error scaffold still healthy; device still lacks local snapshot (LTE hydrate flaky — unrelated to migrate) |

## Rollback

1. stop → restore hooks from `/var/tmp/zar-prod-pending-rollback-20261130T1833Z/pb_hooks/`
2. Prefer restore backup `zar-20261130T182446Z` over migrate-down (forward-only lineage after receipts)
3. start → health / listener / NRestarts

## Follow-up

- Update `PROD-DEPLOY-PENDING-2026-11-30.md` → deployed
- Client APK ≥20096 already has soft-tolerate + membership UI; cashbox collection now live
- RC2 calendar close still ≥2026-12-02 UTC
