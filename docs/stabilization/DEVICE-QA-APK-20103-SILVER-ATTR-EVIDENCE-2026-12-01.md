# Device QA — APK 20103 silver summary + online attribution

تاریخ: 2026-12-01  
Build: `--build-number=18103` → versionCode **20103**  
APK arm64 SHA-256: `A116B88CE2BFBD79C05F90290E73E242F6EAEF3118A19BA12759DAC13F477A1B`  
PR: [#167](https://github.com/sepehrraeisi/ZAR/pull/167)

## Fixes (follow-up to invitee UX)

1. **نقره سفید می‌شد** — `_summary()` cast `ZarSilverDealPricing` as gold → ErrorWidget; also `tomanRate` was null for silver drafts.
2. **ویرایش عضو روی گوشی مالک دیده نمی‌شد** — online `loadCompleteSnapshot` rehydrated from Drift which drops `updatedBy`/activityLog; now returns cloud rows + local catalogs.

## Install

APK built. Dual-phone `adb install` pending device reconnect.
