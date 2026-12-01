# Hotfix — invite list `-created` without autodate fields

Date: 2026-12-01  
Symptom: Settings → «بارگذاری اعضا ناموفق بود» (empty members card, view-only copy)

## Root cause

`zar_workspace_invites` (migration `1793604708`) shipped without PocketBase
`created`/`updated` autodate columns. Owner refresh calls
`GET /api/zar/workspace/invites/list`, which sorted with `-created` → server
error. Client `_refresh` treated that as a full members-load failure, so the
successful `members/list` payload never painted.

## Fix

1. Migration `1793604709_workspace_invites_autodate.js` adds `created`/`updated`
2. Client: pending-invite fetch failures no longer wipe the members list
3. Prod deploy after backup `zar-20261201T095629Z` (off-site hash match)

## Verify

- Samsung APK 20099 settings: member row `شهاب · shahab@zarplus.cloud · مالک` +
  invite typeahead CTA visible (owner copy)
- Postflight: `zar-server` active, NRestarts=0, loopback+external health 200
