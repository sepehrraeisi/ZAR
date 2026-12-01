# Device QA — APK 20102 invitee UX fixes

تاریخ: 2026-12-01  
Build: `--build-number=18102` → versionCode **20102**  
APK arm64 SHA-256: `C7A3D259D1E726121187A1B7847CFB3296197B5954D9DFBADD3B183AAC61F794`  
PR: [#165](https://github.com/sepehrraeisi/ZAR/pull/165) merged

## Fixes

1. **دریافت وجه نقد → «مقادیر نامعتبر»**  
   Formatted `amountDisplay` (`… تومان`) failed bridge parse. Strip `تومان` in `_numericOnly`.

2. **نقره + کیبورد → صفحه سفید / ثبت بی‌اثر**  
   Bottom sheet double-applied keyboard inset; validation failure returned silently. Cap height once; show Persian validation error.

3. **نام ویرایش‌کننده / دستگاه**  
   Actor map prefers `displayName`; always show «آخرین ویرایش‌کننده»; label «دستگاه ثبت» vs «دستگاه ویرایش»; refresh labels on remote epoch.

## Install

APK built locally. Dual-phone `adb install` deferred — devices not attached at install time. Re-run when Samsung + moto reconnect.
