# Production deploy — workspace shop rename + snapshot displayName

Date: 2026-12-02  
Authorization: owner continuum (branding «تایتان گلد» + editable shop name; SMS still unapproved)  
Scope: hooks only — no PB migration

## Files

| File | Change |
|---|---|
| `zar_read.js` | snapshot includes `workspaceDisplayName` |
| `zar_bootstrap.js` | default displayName `فروشگاه من` |
| `zar_workspace_members.js` | `renameWorkspace` (owner-only) |
| `zar_workspace_members_routes.pb.js` | `POST /api/zar/workspace/rename` |

## Preconditions

1. Fresh backup **`zar-20261202T115605Z`**
   - `data.db` SHA-256 `7233b308263ea9453c35d25be71f4ef836c569d0e61e7bb45b25362e567b9e7f`
   - `quick_check=ok`
2. Off-site pull: verified at `%USERPROFILE%\Documents\ZAR-OffsiteBackups\zar-20261202T115605Z`
3. Rollback hooks: `/var/tmp/zar-prod-pending-rollback-20261202T1208Z/pb_hooks/`

## Host SHA-256 (post-install; match repo)

| File | SHA-256 |
|---|---|
| `zar_read.js` | `285f0c20c2d8676d87d442012c0c98a384dd76447797f480ede2974ce6e37a07` |
| `zar_bootstrap.js` | `b4818e225514e2ebe05dd2576ce914fead890165bd70e8f4691d59efbce2a172` |
| `zar_workspace_members.js` | `474f065273a9f6ebd690cac179fb753b7e5183563ad678d7ecf897e30951251a` |
| `zar_workspace_members_routes.pb.js` | `d719049ef9607c803044992bd00d9eba60122b29aa977c1d05418c92a388361a` |

## Postflight

| Check | Result |
|---|---|
| `zar-server` / `caddy` | `active` |
| `NRestarts` | `0` |
| Listener | `127.0.0.1:8090` only |
| Loopback health | `200` |
| External health | `200` |
| `POST /api/zar/workspace/rename` unauth | `401` |

## Rollback

1. stop → restore hooks from `/var/tmp/zar-prod-pending-rollback-20261202T1208Z/pb_hooks/`
2. Or restore backup `zar-20261202T115605Z`
3. start → health / listener / NRestarts

## Client APK

| Item | Result |
|---|---|
| Build `--build-number=18108` → versionCode **20108** | Pass |
| APK SHA-256 | `A7793A1F5BBCE302E95AF0659698EE51CD0E4CB42CCF5C3B0C1E529621184082` |
| moto e13 (`ZY22HS8MV4`) install | Success; home shows shop title «فروشگاه من» + header mark «تگ» |
| Samsung wireless | port `192.168.8.198:44783` refused this session — re-enable Wireless debugging and reinstall |

## Follow-up

- Owner rename UI: Settings → فضاهای کاری من → pencil (updates invoices/PDF/share)
- Reinstall Samsung when wireless adb is back
- SMS OTP prod deploy still waits Melipayamak pattern approval
