# Device QA — APK 20101 dual-phone (invite-host freeze fix)

تاریخ: 2026-12-01  
Build: `--build-number=18101` → versionCode **20101**  
APK arm64 SHA-256: `E3C1B51ED0E3607EA55405BCB679DA879C1446E45D4B8C41ACD5A540E1F4C44D`  
Fix: [#163](https://github.com/sepehrraeisi/ZAR/pull/163) — `ZarPendingInvitesHost` under `MaterialApp.home`

## Root cause (moto e13 hang)

Pending invite host wrapped **above** `MaterialApp`. On cold start with a
pending invite, `showDialog` / banner `Text` threw `Navigator.of` /
`Directionality.of` null checks every frame → UI freeze (1–2 frames only).

## Install

| Device | Serial | Result | versionCode |
|---|---|---|---|
| Samsung SM-N986U | `R5CN70SG2BF` | `adb install -r` **Success**; account `shahab@zarplus.cloud` | **20101** |
| moto e13 | `ZY22HS8MV4` | `adb install -r` **Success**; account `sepehr.raeisi@gmail.com` | **20101** |

## Invite + workspace switch QA

| Step | Result |
|---|---|
| moto cold start with pending invite | Invite dialog + bottom banner render; **no** Directionality/Navigator exception storm |
| moto Accept path (prior session) | Member of `ZAR+ آزمایش shahab` |
| moto Settings → فعال‌سازی shahab | Remount; settings show **فعال · عضو**; members view-only (شهاب مالک / سپهر عضو) |
| moto Settings → فعال‌سازی personal `ZAR+` | Remount; **فعال · مالک**; shahab row shows فعال‌سازی again |
| Samsung settings | Owner of `ZAR+ آزمایش shahab`; member list includes سپهر + لغو دسترسی |
| Samsung / moto force-stop reopen home | Pass (homes load) |

## Soft gate

RC2 calendar close still ≥**2026-12-02** UTC (`SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`).
