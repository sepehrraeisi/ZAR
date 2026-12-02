# Production — public landing for Melipayamak pattern review

Date: 2026-12-02  
Trigger: Melipayamak pattern `605305` status **نیاز به ویرایش** — manager note:
«محتوای وبسایت قابل رویت نمی‌باشد»

## Cause

`GET https://app.titangold.ir/` previously reverse-proxied to PocketBase and
returned JSON `404 File not found` — no human-visible site for reviewers.

## Change

| Item | Detail |
|---|---|
| Static root | `/opt/zar/public/index.html` (تایتان گلد intro) |
| Caddy | serve `@public_site` (`/`, `/index.html`, …) then PB proxy |
| Rollback copy | `/var/tmp/zar-caddy-rollback-20261202T1347Z/Caddyfile` |
| Backup before change | `zar-20261202T134636Z` |

## Postflight

| Check | Result |
|---|---|
| `caddy` | `active` |
| `https://app.titangold.ir/` | `200` HTML |
| `https://app.titangold.ir/api/health` | `200` |
| `https://app.titangold.ir/_/` | `404` (dashboard still blocked) |

## Next (owner / Melipayamak)

1. Open `https://app.titangold.ir/` in a browser and confirm the page shows
2. In Melipayamak panel, edit/resubmit pattern `605305` for review
3. When status becomes approved, tell agent to deploy OTP hooks
