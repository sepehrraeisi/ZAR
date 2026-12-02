# Device QA — APK 20113 period lock (post prod deploy)

Date: 2026-12-02  
Prod deploy: `PROD-DEPLOY-PERIOD-LOCK-EVIDENCE-2026-12-02.md`  
Build: `--build-number=18113` → versionCode **20113**  
`--dart-define=ZAR_SERVER_URL=https://app.titangold.ir`  
APK arm64 SHA-256: `F68EEFCCC53003F676C95E5686544F9D082F0D7CEFFCCC88D67555EA089051C2`

Note: first attempt `--build-number=18108` (versionCode 20108) failed install —
devices already had **20112** (VERSION_DOWNGRADE).

## Install

| Device | Serial | Result | versionCode |
|---|---|---|---|
| moto e13 | `ZY22HS8MV4` | `adb install -r` Success | **20113** |
| Samsung SM-N986U | `192.168.8.198:34655` | `adb install -r` Success | **20113** |

## Smoke

| Device | Result |
|---|---|
| moto e13 | Force-stop + `MainActivity` → home **گالری طلای مهر** loads |
| Samsung | Same — home + صندوق / تعهد summaries load |

## Manual follow-up (owner on-device)

- Settings → فضای کاری → «قفل دوره» (owner only)
- Open deal: «پاک کردن»; completed: «پاک کردن / برگشت»
- Member account: cancel/lock affordances hidden / 403
