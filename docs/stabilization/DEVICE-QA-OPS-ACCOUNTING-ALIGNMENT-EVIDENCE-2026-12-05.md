# Device QA — operational accounting alignment evidence (APK 20126)

Date: 2026-12-05 (local IRST)  
Build: `--build-number=18126` → versionCode **20126**  
APK: `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` (arm64, `ZAR_SERVER_URL=https://app.titangold.ir`)  
Checklist: `DEVICE-QA-OPS-ACCOUNTING-ALIGNMENT-CHECKLIST-2026-12-05.md`  
Shots: `.tmp-qa-ops-acct-20126/*.png`

## Devices

| Device | Serial | Install | versionCode | Workspace / account surface |
|---|---|---|---|---|
| Samsung SM-N986U | `R5CN70SG2BF` | `adb install -r --user 0` Success | **20126** | Home **زر پلاس** · صندوق تهران |
| moto e13 | `ZY22HS8MV4` | `adb install -r --user 0` Success | **20126** | Same hydrated workspace · صندوق تهران |

No live mutating writes for over-delivery (F); fulfilment cap covered by `cashbox_test` unit suite.

## Results

| Area | Result | Notes / shots |
|---|---|---|
| A Glossary | **Pass** | Filters **طلبکاران** / **بدهکاران** (not بستانکار). Settled Rouzbeh: **بدون مانده**. Mixed مهیار: تومان—طلب + USD—بدهی. `03/14` filter sheets; `01/13` people cards |
| B Multi-asset filters | **Pass** | طلبکاران ۱ includes مهیار (USD+تومان). بدهکاران ۴ includes مهیار + SoakAirA214710 (۲ USD بدهی). ارزی/طلایی ۳. `04/05/18` |
| C Receive/pay wording | **Pass** | Home overdue + detail title **پرداخت** (Rouzbeh USD ۱٬۴۵۰). History chip **پرداخت**. Cashbox تعهدهای آینده: دریافت/پرداخت. `02/06/08/12/16/17` |
| D History timestamp | **Pass (smoke)** | Grouped day headers + chips; open obligations appear under تاریخچه with overdue cue. Empty-state helper **N/A** (۱۹ مورد present). Full D1→D2 completion-day filter not exercised live |
| E Physical vs commercial | **Pass (partial)** | Home **مانده صندوق (فیزیکی)** + طلا/نقره/سکه/ارز. Hero tap → صندوق (not history). Home TOMAN **۱٬۲۴۳٬۲۶۰٬۰۰۰** matches cashbox وجه نقد. Commitments banner: do not change physical till until done. **موقعیت تجاری** screen **not reachable** from main shell (widget-only / unwired) |
| F Deal fulfilment cap | **N/A live** | Not forced on prod UX data; unit test `deal-linked settlements alone cannot over-deliver the deal` Pass locally |
| G Hygiene | **Pass** | UX campaign workspace; no secrets in shots; no بستانکار label observed |

## Overall

**Pass for device smoke of alignment slice** on Samsung + moto e13 @ **20126**, with two explicit gaps:

1. `OperationalInventoryScreen` («موقعیت تجاری») is not wired into the production bottom-nav shell — commercial vs physical copy is validated on home hero + cashbox commitments banner + widget tests instead.
2. Live over-delivery rejection and empty-history helper text were not exercised on-device this run.

## Operator notes

- Samsung work-profile shell needed `--user 0` for install/package queries.
- PowerShell `>` corrupts PNG from `adb exec-out`; captures used `cmd /c` redirect.
- Prior tablet mismatch (home cash ≠ cashbox) **not** reproduced on this phone workspace for TOMAN till.
