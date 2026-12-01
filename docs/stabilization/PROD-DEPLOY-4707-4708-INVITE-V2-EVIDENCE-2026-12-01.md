# Production deploy — membership invite v2 (`4707`/`4708`)

Date: 2026-12-01 (Tehran midday)  
Authorization: owner continuum («ادامه بده» after merge/#158 + pending-deploy callout)  
Master tip at deploy: `2908a7b` (PR #158)

## Scope

| Item | Artifact |
|---|---|
| Users profile fields | `1793604707_users_profile_fields.js` (`displayName`, `phone`) |
| Pending invites collection | `1793604708_zar_workspace_invites.js` |
| Membership invite routes | `zar_workspace_members.js` + `zar_workspace_members_routes.pb.js` |
| Attribution validate (continuum) | `zar_domain_validate.js` (`updatedBy` / activity) |

Lineage tip remains `1793604800_transactional_restore.js` (forward-only).

## Preconditions

1. Fresh atomic backup **`zar-20261201T092545Z`**
   - `data.db` SHA-256 `4591e19a312d502805a8f08696721898bc7e97e1ec351325eb8e01f015f3292a`
   - `quick_check=ok`, `integrity_check=ok`
2. Off-site pull on owner PC:
   `Documents\ZAR-OffsiteBackups\zar-20261201T092545Z` — **OFFSITE_HASH_MATCH**
3. Rollback copy:
   `/var/tmp/zar-prod-pending-rollback-20261201T0927Z/pb_hooks/`

## Deploy

1. `systemctl stop zar-server`
2. Install migrations + hooks as `zarapp:zarapp` mode `640`
3. `pocketbase migrate up` → Applied `1793604707`, then `1793604708`
4. `systemctl start zar-server`

### Host SHA-256 (post-install)

| File | SHA-256 |
|---|---|
| `1793604707_users_profile_fields.js` | `af92806d39807ee955ba19e603a8b81ccbfbdb002305991a3c4e336929487cc5` |
| `1793604708_zar_workspace_invites.js` | `e40304507b2e6928d9804e005afa5802d7ebccba80cf0910c667fa75684154b4` |
| `zar_workspace_members.js` | `b5a6adb9d8dac6240b1cf7d34a1e10b231d1b635408affb2b3fbe7c9c1dd961f` |
| `zar_workspace_members_routes.pb.js` | `a3f5a443f2f403750dbc6b400d40ac5ca8bcb22f67da0731e03074659d8917a2` |
| `zar_domain_validate.js` | `14b6a53ed24a3f93dd637db2849f5b2dd2f0c1a1b08b3b729011669ecf1384eb` |

## Postflight

| Check | Result |
|---|---|
| `zar-server` / `caddy` | `active` |
| `NRestarts` | `0` |
| Loopback health | HTTP `200` |
| External health | HTTP `200` |
| Listener | `127.0.0.1:8090` only |
| `_migrations` includes `4707` + `4708` + tip `4800` | Pass |
| Collection `zar_workspace_invites` | present |
| `users` fields `displayName` + `phone` | Pass |
| `GET /api/zar/users/lookup` unauth | `401` |
| `GET /api/zar/workspace/invites/mine` unauth | `401` |

## Device smoke (APK 20099)

| Device | Result |
|---|---|
| Samsung SM-N986U | `adb install -r` Success → versionCode **20099** |
| moto e13 | `adb install -r` Success → versionCode **20099** |

APK SHA-256: `DF72AF2B93100F6973F433639BB89DFF876872F5D364DA85DEA7C77B787A807B`

## Rollback

1. stop → restore hooks from `/var/tmp/zar-prod-pending-rollback-20261201T0927Z/pb_hooks/`
2. Prefer restore backup `zar-20261201T092545Z` over migrate-down (forward-only lineage after receipts)
3. start → health / listener / NRestarts

## Follow-up

- Soft gates unchanged: RC2 calendar close ≥2026-12-02 UTC; period lock; cashbox/ownership transfer; invite-token for unregistered emails
- Manual Device QA: profile edit + invite typeahead/accept on two accounts (optional after smoke)
