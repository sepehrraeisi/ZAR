# Production deploy — restore workspaceDisplayName + renameWorkspace

Date: 2026-12-02  
Authorization: owner bug report (header stuck on «فروشگاه من»; rename broken after period-lock hook overwrite)

## Root cause

Period-lock prod deploy replaced:
- `zar_read.js` without `workspaceDisplayName` in snapshot
- `zar_workspace_members.js` without `renameWorkspace` export

Routes still called rename; snapshot omitted shop name → client fell back to «فروشگاه من».

## Preconditions

1. Backup **`zar-20261202T171410Z`** — `data.db` SHA-256 `bbdf9699870b355eecc741928143341b06be988ffb083a0351009f5c970ab3c7`, quick_check=ok
2. Off-site: `%USERPROFILE%\Documents\ZAR-OffsiteBackups\zar-20261202T171410Z` — hash match
3. Rollback: `/var/tmp/zar-prod-pending-rollback-20261202T1715Z/pb_hooks/`

## Deploy

Hooks only (no migration): stop → install → start

| File | SHA-256 |
|---|---|
| `zar_read.js` | `e89fead6a52340d140b7253a9decc6cf65974a684c939fa2825ff38dcfecdc26` |
| `zar_workspace_members.js` | `ac4c1347ab2162d15c87d26b46b346004421618d88ce07b76beb1d5a9e5e0709` |

## Postflight

| Check | Result |
|---|---|
| `zar-server` / `caddy` | active |
| `NRestarts` | 0 |
| Listener | `127.0.0.1:8090` |
| Loopback / external health | 200 / 200 |
| `workspaceDisplayName` in zar_read | present |
| `renameWorkspace` export | present |
