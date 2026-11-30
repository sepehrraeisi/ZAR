# Device QA — APK 20097 (cloud-shell retry)

Date: 2026-11-30 (Tehran late night)  
Commit: `3fbfc95` (#150)  
Build: `--build-number=18097` → versionCode **20097**  
APK: `app-arm64-v8a-release.apk`  
SHA-256: `C0781793F2394FD5F1ECD9A1061416F5B8EA5FD38BD380A4861ED289B7695EBB`  
Server: `https://app.titangold.ir`

## Install

| Device | Result | versionCode |
|---|---|---|
| moto e13 `ZY22HS8MV4` | `adb install -r` **Success** | **20097** |

Samsung USB not attached at install time.

## UI verify

moto NotificationShade stayed focused (USB debug / system shade), blocking a clean
app screencap of «تلاش دوباره». Install + versionCode gate **Pass**; on-device
retry tap deferred until shade is clear / Samsung available.

## Related

`CLOUD-SHELL-RETRY-BUTTON-EVIDENCE-2026-11-30.md` (#150)
