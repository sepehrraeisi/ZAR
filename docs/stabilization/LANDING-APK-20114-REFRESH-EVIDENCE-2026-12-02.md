# Landing APK + shots refresh — versionCode 20114

Date: 2026-12-02  
Reason: Public Melipayamak landing still served APK **20112** with old «زر پلاس» screenshots; owner flagged it as outdated / not final.

## Root cause

Titan Gold branding + history UX lived in local stash `wip-before-period-lock` and never landed on `master`. Period-lock APK **20113** therefore lacked the brand; `/opt/zar/public/download/titan-gold-arm64.apk` stayed on **20112**.

## Fix

| Item | Detail |
|---|---|
| Branch | `fix/restore-titan-gold-branding-and-history-ux` |
| Client | launcher label «تایتان گلد», adaptive icon, `zar_brand.dart`, shop rename UI, history UX polish |
| Build | `--build-number=18114` → versionCode **20114** · label «تایتان گلد» |
| APK SHA-256 | `22FC281323ACDC904FD230294C8463D281C49193CE4B8938ADD7DD976D7A4846` |
| Cert | `d19ad112…2667` (release) |
| Devices | moto e13 + Samsung SM-N986U `adb install -r` Success → **20114** |
| Landing | replaced `/opt/zar/public/download/titan-gold-arm64.apk` + `shots/01..04` |
| Backup before public write | `zar-20261202T165757Z` |

## Postflight

| Check | Result |
|---|---|
| `GET /download/titan-gold-arm64.apk` | versionCode **20114**, label تایتان گلد, hash match |
| `GET /shots/01-home.png` | 200 · header shows تایتان گلد mark + فروشگاه من |
| `GET /` | 200 (HTML unchanged) |
| Analyze / tests | infos-only / **494** Pass |
