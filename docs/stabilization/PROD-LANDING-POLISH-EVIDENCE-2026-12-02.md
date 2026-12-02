# Production — polished public landing + APK download

Date: 2026-12-02  
Purpose: Melipayamak pattern `605305` review needs a real visible site (not a stub).

## Change

| Item | Detail |
|---|---|
| Landing | `/opt/zar/public/index.html` — Vazirmatn, hero, 6 features, 4 app shots, APK CTA |
| Shots | `/opt/zar/public/shots/01-home.png` … `04-history.png` (moto e13, workspace زر پلاس) |
| Brand mark | `/opt/zar/public/assets/titan_gold_mark.png` |
| APK | `/opt/zar/public/download/titan-gold-arm64.apk` (~28.6 MB, arm64 release) |
| Caddy | `@public_site` extended for `/assets/*` `/shots/*` `/download/*` |
| Backup before | `zar-20261202T140545Z` |
| Caddy rollback | `/var/tmp/zar-caddy-rollback-20261202Tlanding2/Caddyfile` |
| Perms fix | `/opt/zar/public` was `0700` → `0755` + world-readable files (else Caddy 403) |

## Postflight

| Check | Result |
|---|---|
| `caddy` | `active` after validate + reload |
| `GET /` | `200` HTML · title تایتان گلد |
| `GET /shots/01-home.png` | `200` image/png |
| `GET /download/titan-gold-arm64.apk` | `200` + `Content-Disposition: attachment` |
| `GET /api/health` | `200` |
| `GET /_/` | `404` (dashboard still blocked) |

## Owner next

1. Open https://app.titangold.ir/ and confirm layout + download
2. Resubmit Melipayamak pattern `605305`
3. After approval → deploy OTP hooks (do not drop SMS track)
