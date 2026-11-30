# Device QA — APK 20096 (Directionality fix on device)

Date: 2026-11-30 (Tehran evening)  
Commit: `d135081` (#147)  
Build: `--build-number=18096` → versionCode **20096**  
APK: `app-arm64-v8a-release.apk`  
SHA-256: `2E80FD4666B7BB347E781585613A0A9D6ADDA8BA6608797B8B584CCBB466A2F2`  
Server: `https://app.titangold.ir`

## Pre-fix (APK 20095)

| Device | Serial | Symptom |
|---|---|---|
| moto e13 | `ZY22HS8MV4` | Blank light-gray screen after launch |
| Samsung | `R5CN70SG2BF` | Home/people OK |

moto logcat (20095):

```text
Directionality.of (package:flutter/src/widgets/basic.dart:198)
ScaffoldState.build (package:flutter/src/material/scaffold.dart:3016)
```

Matches `CLOUD-SHELL-DIRECTIONALITY-EVIDENCE-2026-11-30.md` (signed-in path
has no outer MaterialApp).

## Install

| Device | `adb install -r` | versionCode |
|---|---|---|
| moto e13 | Success | **20096** |
| Samsung | Success | **20096** |

## Post-fix

| Device | Result |
|---|---|
| moto e13 | **Pass** — no `Directionality` / exception spam; RTL Persian error scaffold renders: «اتصال به سرور برقرار نشد و نسخه محلی آماده‌ای هم نیست…» (cold device without local snapshot). Screencap: `.tmp-moto/moto-20096.png` |
| Samsung | **Pass** — home loads (گالری طلای مهر، موجودی صندوق). Screencap: `.tmp-moto/samsung-20096.png` |

moto still needs one successful online hydrate to seed a local snapshot
(separate from the crash fix; LTE path may be flaky on that handset).

## Verdict

Device regression for #147 **Pass** on APK **≥20096**.
