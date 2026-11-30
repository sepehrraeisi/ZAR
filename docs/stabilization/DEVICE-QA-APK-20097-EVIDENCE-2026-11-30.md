# Device QA — APK 20097 (cloud-shell retry)

Date: 2026-11-30 (Tehran late night → ~23:38)  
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

## UI verify — «تلاش دوباره» (Pass)

2026-11-30 ~23:38 Tehran: NotificationShade clear; `MainActivity` focused.

| Step | Result |
|---|---|
| Cold-fail scaffold RTL text | Pass (no Directionality crash) |
| Gold FilledButton «تلاش دوباره» visible | Pass (screencap) |
| Tap remounts FutureBuilder | Pass (same scaffold returns after remount; no crash) |

Hydrate still fails on this device (no local workspace pin / ready mirror;
message asks for one successful online login). Device ping to
`app.titangold.ir` OK; Wi-Fi + dual LTE up. Retry UX itself is verified.

## Related

`CLOUD-SHELL-RETRY-BUTTON-EVIDENCE-2026-11-30.md` (#150)
