# Device QA — APK 20098 dual-phone (attribution continuum)

Date: 2026-12-01 (~01:13–01:24 Tehran)  
Branch: `feature/settings-hub-redesign` (uncommitted attribution + settings hub continuum)  
Build: `--build-number=18098` → versionCode **20098**  
APK: `app-arm64-v8a-release.apk`  
SHA-256: `BE1389014E703579BAB22D0375F09F5EB8D57F4F09174EE8BBB42C651291E01D`  
Server: `https://app.titangold.ir`

## Install

| Device | Serial | Result | versionCode |
|---|---|---|---|
| Samsung SM-N986U | `R5CN70SG2BF` | `adb install -r` **Success** | **20098** |
| moto e13 | `ZY22HS8MV4` | `adb install -r` **Success** | **20098** |

## Smoke

| Check | Samsung | moto |
|---|---|---|
| `MainActivity` resumes | Pass | Pass |
| Home workspace `گالری طلای مهر` | Pass (screencap) | Pass (screencap) |
| Balance card parity `۲۵۰,۰۰۰ تومان` | Pass | Pass |
| Force-stop / reopen still hydrates home | Pass | Pass |

## Attribution / settings hub on-device

- Widget/domain coverage already Pass (`history_detail_test`, bridge, PB forged `updatedBy`).
- On-device gear→«تنظیمات و داده‌ها» and settlement meta stamp not fully captured via adb:
  top-chrome taps hit search/history or system shade on this density; Flutter a11y tree has empty `text=` nodes.
- Manual follow-up when convenient: open gear → confirm hub sections; open one deal/settlement → confirm ثبت‌کننده / دستگاه / فعالیت.

## Soft gates unchanged

RC2 calendar close ≥2026-12-02 UTC; public advertise blocked until close.
Prod deploy of `zar_domain_validate.js` (`updatedBy` + `activityLog`) still needs owner ok + backup.
