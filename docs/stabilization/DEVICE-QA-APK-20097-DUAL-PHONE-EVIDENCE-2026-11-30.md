# Device QA — APK 20097 dual-phone smoke (Samsung + moto)

Date: 2026-12-01 ~00:09 Tehran (2026-11-30 ~20:39 UTC)  
APK: arm64 release SHA-256 `C0781793…95EBB` → versionCode **20097**  
Workspace: **گالری طلای مهر** / `shahab@zarplus.cloud`  
Server: `https://app.titangold.ir`

## Install / versions

| Device | Serial | versionCode | Notes |
|---|---|---|---|
| Samsung SM-N986U | `R5CN70SG2BF` | **20097** | upgraded from 20096 via `adb install -r` |
| moto e13 | `ZY22HS8MV4` | **20097** | already on 20097 after shahab reinstall |

## Home parity (Pass)

Both devices show matching home after launch:

- عنوان: گالری طلای مهر · سه‌شنبه ۱۰ آذر  
- موجودی صندوق امروز: ۲۵۰٬۰۰۰ تومان  
- دریافتنی: SoakAirA214710 / USD ۲ (۴ روز عقب‌افتاده)

## Force-stop / reopen (Pass)

`am force-stop` → `MainActivity` on both → home loads again (no cold-fail /
Directionality crash).

## Device labels

| Device | Label |
|---|---|
| Samsung | **Samsung** (already set) |
| moto e13 | **moto-e13** (set earlier same night) |

## Related

`DEVICE-QA-APK-20097-SHAHAB-REINSTALL-EVIDENCE-2026-11-30.md`  
`SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md` (dual-phone gate pre-fill)
