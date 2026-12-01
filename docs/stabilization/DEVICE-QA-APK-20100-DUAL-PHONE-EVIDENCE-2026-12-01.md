# Device QA — APK 20100 dual-phone (invite privacy / pin switch)

تاریخ: 2026-12-01  
Build: `--build-number=18100` → versionCode **20100**  
APK arm64 SHA-256: `B155E52CAD0CEEB40C76AD705C9505816AC941922FA2FE8A289D1D9C5F71E78B`  
Server: invite-privacy hooks live (PR #161)

## Install + home smoke

| Device | Serial | Result | versionCode |
|---|---|---|---|
| Samsung SM-N986U | `R5CN70SG2BF` | `adb install -r` **Success**; force-stop/reopen home **گالری طلای مهر** (صندوق ۲۵۰٬۰۰۰) | **20100** |
| moto e13 | `ZY22HS8MV4` | `adb install -r` **Success**; force-stop/reopen home **گالری طلای مهر** (صندوق ۰ — session/hydrate جدا) | **20100** |

## Manual follow-up (owner)

- روی حساب `sepehr.raeisi@gmail.com`: دیالوگ/کارت «دعوت‌های من» → پذیرش → remount به فضای شهاب
- تنظیمات → فضاهای کاری من → بازگشت به فضای شخصی
- Lookup مالک: فقط ایمیل/موبایل کامل + ماسک
