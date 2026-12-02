# Production deploy — period lock + owner void

Date: 2026-12-02  
Authorization: owner («عالی، بریم مرحله بعد. تاییده») after CI-green PR #176  
Master tip: `5293623` (merge of #176)

## Scope

| Item | Artifact |
|---|---|
| Periods collection | `1793604711_zar_periods.js` |
| Period lock route | `zar_period.js` + `zar_period_routes.pb.js` |
| Write gate + owner cancel/reversal | `zar_write.js` |
| Snapshot emit periods | `zar_read.js` |
| Restore periods + reversesId | `zar_restore.js` |
| Owner helper export | `zar_workspace_members.js` |

Lineage tip remains `1793604800_transactional_restore.js` (forward-only).  
OTP migration `1793604710` was **not** deployed (still waiting Melipayamak).

## Preconditions

1. Fresh atomic backup **`zar-20261202T152404Z`**
   - `data.db` SHA-256 `f0bec7b18e4b551f35a0138c63903301951169a7e4cfcd5eff881b47ee9a87c7`
   - `quick_check=ok`, `integrity_check=ok`
2. Off-site pull on owner PC:
   `Documents\ZAR-OffsiteBackups\zar-20261202T152404Z` — **OFFSITE_HASH_MATCH** + quick_check ok
3. Rollback copy:
   `/var/tmp/zar-prod-pending-rollback-20261202T1524Z/{pb_hooks,pb_migrations}/`

## Deploy

1. `systemctl stop zar-server`
2. Install migration + hooks as `zarapp:zarapp` mode `640`
3. `pocketbase migrate up` → Applied `1793604711_zar_periods.js`
4. `systemctl start zar-server`

### Host SHA-256 (post-install; match repo)

| File | SHA-256 |
|---|---|
| `1793604711_zar_periods.js` | `bda825d9afc6e19a72c256340823e1664c187b97185278e62d5dda95d6f59f53` |
| `zar_period.js` | `e1c80592325953c85e7e6fbb9a7ad381050954ec896141a3856e434858e721e6` |
| `zar_period_routes.pb.js` | `b00fe3797ac046430215c84200334003303e3cc7b9a01318f5c4210c0468c4db` |
| `zar_write.js` | `329b15720d5d2b5404c311f37072a966eb2a9b70c456c9accb261a4b0b17101d` |
| `zar_read.js` | `047534061ee15e6a574aacecc9f9436edf600b99076d45e8a36a8fb006ee6603` |
| `zar_restore.js` | `b968530404f4a7fcb4fcf2979c72a82a1f2f19e2b0909a8d6c48ebdc65faab70` |
| `zar_workspace_members.js` | `ec417d40dbe3abc4677984bbd28008c8bd1f9a5b0cca38f7c0c615c899324a56` |

## Postflight

| Check | Result |
|---|---|
| `zar-server` / `caddy` | `active` |
| `NRestarts` | `0` |
| Listener | `127.0.0.1:8090` only |
| Loopback health | HTTP `200` |
| External health | HTTP `200` |
| `_migrations` includes `4711` + tip `4800` | Pass |
| Collection `zar_periods` | present |
| `POST /api/zar/period/lock` unauth | `401` |

## Rollback

1. stop → restore hooks/migrations from `/var/tmp/zar-prod-pending-rollback-20261202T1524Z/`
2. Prefer restore backup `zar-20261202T152404Z` over migrate-down (forward-only after receipts)
3. start → health / listener / NRestarts

## Follow-up

- Device QA APK with settings «قفل دوره» + owner «پاک کردن / برگشت»
- SMS OTP prod still waits Melipayamak pattern
