# Release Runbook — ZAR+ (the "update loop")

هر آپدیت برنامه با همین گردکار منتشر می‌شود. مالک/اپراتور: same person یا اپراتور ثابت.

## ۰. پیش‌نیازهای یک‌بارکه (status: done)

- release keystore: `C:\Users\simin\Documents\ZAR-Signing\zar-release.jks` + `credentials.txt` (گواهی SHA-256 `d19ad112…2667`) — نسخه پشتیبان `ZAR-Ops`
- `android/key.properties` روی ماشین build موجود (git-ignored)
- master محافظت‌شده: ۴ چک اجباری؛ هر تغییر = branch → CI → PR → merge

## ۱. تغییر کد/وابستگی

1. branch جدید از master
2. تغییرات + تست؛ `flutter analyze --no-fatal-infos` و `flutter test` سبز لوکال
3. push → CI سبز (۵ چک) → merge PR
4. اگر migration سرور دارد: فقط فایل نسخه‌دار جدید؛ هیچ‌گاه migration قبلی را تغییر نده

## ۲. بیلد و راستی‌آزمایی

```powershell
flutter build apk --release --split-per-abi --target-platform android-arm64 `
  --dart-define=ZAR_SERVER_URL=https://app.titangold.ir --build-number=<N+1>
```

- versionCode نصب‌شده = build-number **+ 2000** (آفست پروژه) — همیشه صعودی
- `apksigner verify --print-certs` → گواهی باید دقیقاً `d19ad112…2667` باشد
- `sha256sum` خروجی را ثبت کن

## ۳. نصب و تست دستگاه

- `adb install -r` (release→release بدون پاک شدن داده)
- ورود/سشن، صندوق، یک عملیات واقعی، اسکرین‌شات

## ۴. انتشار

1. tag `vX.Y.Z(-rcN)` روی commit دقیق build + push
2. GitHub Release (pre-release تا RC نهایی) با APK + `SHA256SUMS.txt`
3. یادداشت release: commit، versionCode، هش APK، تغییرات

## ۵. اگر تغییرات سمت سرور هم هست

- بدون fresh atomic backup + کپی off-site + راستی‌آزمایی، deploy ممنوع
- migration فقط نسخه‌دار؛ **هیچ‌گاه migration پایین‌تر از `1793604800_transactional_restore.js` را down نکن** (پس از اولین receipt: فقط forward-only)
- ترتیب: stop → `migrate up` صریح با `--dir`/`--migrationsDir` → راستی‌آزمایی schema → start → postflight (health، NRestarts=0، listener، دقیقه ۰/۵/۱۵)
- برای مهاجرت‌های جدید: **هرگز بالای `1793604800` شماره نزن** (تست refuse-down restore به lineage حساس است) — شماره‌ی `17936047xx` بگیر

### ۵.۱ Hook overlay checklist (اجباری — درس ZAR-OPS-001)

اشتراک فایل‌های `pb_hooks` بین featureها زیاد است. نصب یک باندل ناقص، قابلیت
قبلی پرود را پاک می‌کند (۲۰۲۶-۱۲-۰۲: period-lock، `workspaceDisplayName` و
`renameWorkspace` را از روی host انداخت).

قبل از `install` هر `zar_*.js`:

1. `sha256sum` فایل روی host را با evidence آخرین deploy همان فایل مقایسه کن
2. `diff` محتوای candidate در برابر host (نه فقط در برابر tip شاخه‌ی feature)
3. برای فایل‌های مشترک این قراردادها را **grep** کن و در evidence بنویس:
   - `zar_read.js` → `workspaceDisplayName` داخل پاسخ snapshot + کلیدهای collection
     فعلی پرود (`periods`, `cashboxes`, …)
   - `zar_workspace_members.js` → `module.exports` شامل `renameWorkspace` و
     هر export دیگری که routes صدا می‌زنند (`actorIsOwner`, invite APIs, …)
   - `zar_write.js` / `zar_restore.js` → CAS / period / silver / cash-transfer
     gatesی که قبلاً روی پرود هستند
4. اگر candidate export یا فیلدی را نسبت به host کم دارد → **deploy نکن**؛
   اول merge/union روی شاخه، بعد SHA جدید، بعد install
5. postflight: علاوه بر health، یک smoke قرارداد (مثلاً snapshot شامل
   `workspaceDisplayName`، یا route rename هنوز `401` بدون auth نه `500`)

## ۶. به‌روزرسانی اسناد

- `HANDOFF.md` §0 (post-handoff log) + در صورت تغییر رفتار: evidence doc مربوطه

## ۷. Second-operator release drill (checklist)

اپراتور دوم (ماشین/حساب جدا از build روزانه) قبل از sign-off انتشار:

1. از `master` سبز: `flutter analyze --no-fatal-infos` و `flutter test`
2. بیلد signed با build-number جدید (آفست +2000) و `ZAR_SERVER_URL=https://app.titangold.ir`
3. `apksigner verify --print-certs` → گواهی `d19ad112…2667`
4. `adb install -r` روی دستگاه QA؛ ورود، یک عملیات واقعی، force-stop/reopen
5. ثبت UTC، versionCode، SHA-256 APK، Pass/Fail در `HANDOFF.md` §0

تا این drill لاگ نشده، «اجرای دوباره توسط اپراتور دوم» در ROADMAP باز می‌ماند.
