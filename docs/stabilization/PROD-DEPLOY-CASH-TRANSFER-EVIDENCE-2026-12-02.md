# Production deploy — multi-cashbox till transfer hooks

Date: 2026-12-02  
Authorization: owner continuum («باشه، پس شروع کن» — deploy transfer after RC2/SMS env prep)  
Master tip: `4c43d1a` / includes `#173` (transfer) + later `#174` tip `cb9ddfc`

## Scope (hooks only — no PB migration)

| File | Role |
|---|---|
| `zar_write.js` | `zarWriteTransferCash` + `transfer` kind |
| `zar_write_routes.pb.js` | `POST /api/zar/write/cash/transfer` |
| `zar_restore.js` | restore allowlist + transfer pair validation |

## Preconditions

1. Fresh backup **`zar-20261202T110459Z`**
   - `data.db` SHA-256 `7233b308263ea9453c35d25be71f4ef836c569d0e61e7bb45b25362e567b9e7f`
   - `quick_check=ok`, `integrity_check=ok`
2. Off-site pull: **SUCCESS** latest `zar-20261202T110459Z`
3. Rollback hooks copy:
   `/var/tmp/zar-prod-pending-rollback-20261202T1105Z/pb_hooks/`

## Deploy

1. `systemctl stop zar-server`
2. Install three hooks as `zarapp:zarapp` mode `640`
3. `systemctl start zar-server`

### Host SHA-256 (post-install; match repo)

| File | SHA-256 |
|---|---|
| `zar_write.js` | `69f0c17054d022835bb3ae95cd257b381642bd1d3f2d7db83545cce5c5629d61` |
| `zar_write_routes.pb.js` | `a5e6430ed9fb06fd09a4721a185fd3ea5afa2a2726b2f7f73238f8783073044b` |
| `zar_restore.js` | `277cbc177726770eb74e5d3d7ede978f9eec952de3c1224caedf933f9890203f` |

## Postflight

| Check | Result |
|---|---|
| `zar-server` / `caddy` | `active` |
| `NRestarts` | `0` |
| Listener | `127.0.0.1:8090` only |
| Loopback health | `200` |
| External health | `200` |
| `POST /api/zar/write/cash/transfer` unauth | `401` |

## Rollback

1. stop → restore hooks from `/var/tmp/zar-prod-pending-rollback-20261202T1105Z/pb_hooks/`
2. Or restore backup `zar-20261202T110459Z`
3. start → health / listener / NRestarts

## Device smoke

| Item | Result |
|---|---|
| APK build `--build-number=18107` → versionCode **20107** | Pass |
| APK SHA-256 | `BCEAA04584151AEAD9785B14F3234A795E435F618625E2064DFF9392916B2898` |
| moto e13 install | Success; home loads گالری طلای مهر |
| Samsung | not attached this session |
| Full till→till UI path | deferred (needs ≥2 cashboxes + Samsung optional) |

## Follow-up

- Manual transfer Device QA when Samsung attached / multi-till shop
- SMS OTP prod deploy still waits Melipayamak pattern approval
