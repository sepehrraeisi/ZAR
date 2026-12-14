# Handoff برای چت بعدی — ۲۰۲۶-۱۲-۰۳ (Asia/Tehran)

> **HISTORICAL SNAPSHOT (2026-12-03).** دیگر نقطهٔ شروع جاری نیست.  
> نقطهٔ شروع جاری: `docs/product/TITAN-GOLD-PROJECT-STATE.md`.

> این فایل را برای زمینهٔ تاریخی بخوان؛ برای ادامهٔ توسعه از Project State استفاده کن.

## هویت پروژه

- **ZAR+ / تایتان گلد** — اپ عملیات طلافروشی/صرافی (Flutter RTL + PocketBase خودمیزبان)
- Prod: `https://app.titangold.ir` — PB فقط `127.0.0.1:8090`؛ SSH `zar-vps`
- قوانین سخت: `AGENTS.md` (مخصوصاً **ZAR-OPS-001** = union هوک‌ها قبل از overwrite)
- `master` فقط با PR + CI سبز

## از کجا آمدیم (این جلسه / چند روز اخیر)

1. قفل دوره + owner void → prod + APK  
2. برندینگ تایتان‌گلد از stash برگشت؛ لندینگ/APK رفرش  
3. باگ: هدر «فروشگاه من» + موجودی صندوق→تاریخچه → فیکس؛ درس **ZAR-OPS-001**  
4. ملی‌پیامک `605305` تأیید شد  
5. OTP prod: migrate `1793604710` + `zar_otp*` + fix parse body (`$http.send` bytes)  
6. لاگین **phone-first** (موبایل→کد؛ ایمیل اختیاری)  
7. APK **20116** روی Samsung + moto؛ موتو OTP QA مالک Pass؛ سامسونگ هم کد پیامک گرفت (مورد ۲ صف)  
8. **PR #180 merge شد** روی `master` (`4ab87d5`)؛ #179 بسته به‌عنوان superseded  
9. تبلیغ عمومی multi-device: گیت فنی از RC2 باز بود — docs باید به‌روز شود که مالک اعلام کند/کرده  

## وضعیت الان (۲۰۲۶-۱۲-۰۳ شب)

| مورد | وضعیت |
|---|---|
| Merge #180 | **Done** → `master` |
| OTP smoke مالک (۲ شماره) | **Done** (مالک) |
| Device QA انتقال صندوق | **In progress / blocked-ish** — تا قبل از seed فقط ۱ till در کل prod؛ UI انتقال فقط وقتی `cashboxes.length > 1`. برای `زر پلاس` (`ixe0vpcgevkcdr3`) دو till با id یکتای سراسری seed شد / در حال seed؛ بعد force-refresh اپ و تست «گزینه‌های بیشتر» → «انتقال بین صندوق‌ها» |
| تبلیغ عمومی | گیت باز؛ چک‌لیست LAUNCH ردیف public advertise هنوز `[ ]` تا مالک پست کند — متن پیشنهادی در پایین |
| APK روی گوشی‌ها | **20116** (Samsung `R5CN70SG2BF`, moto `ZY22HS8MV4`) |

### شاخه / git

- کار mergeشده روی `master` است.
- تغییرات محلی ممکن روی شاخه‌های قبلی: بهبود cold-start (جزئیات خطا + «خروج از حساب») در `zar_cloud_shell.dart` و متن خروج در `backup_screen.dart` — اگر روی `master` نیست، در PR کوچک بعدی بیاور.

### Prod OTP

- Evidence: `PROD-DEPLOY-OTP-MELIPAYAMAK-EVIDENCE-2026-12-02.md`
- Rollback hooks: `/var/tmp/zar-prod-pending-rollback-20261202T1756Z/`
- Env: `/etc/zar/melipayamak.env` (هرگز چاپ نکن)
- Backup مرجع دیپلوی: `zar-20261202T175644Z`

### Cashboxes (مهم برای QA انتقال) — به‌روز بعد از فیکس PK

- جدول `zar_cashboxes`: ستون `id` هم **PRIMARY KEY سراسری** است (دامنه id نباید بین workspaceها تکرار شود).
- **زر پلاس** (`ixe0vpcgevkcdr3`, epoch 49): `cashbox-main` + `cboxixe0qa0001` (صندوق شعبه QA)
- **چناران** (`ws25716v19s7im6nf`, epoch 2): `cboxws25716main01` (rename از `cashbox-main`) + `cashbox-branch-qa`
- اگر اپ خطای `Record belongs to another workspace` داد: معمولاً seed پیش‌فرض `cashbox-main` با till متعلق به workspace دیگر برخورد کرده — الان فیکس شده؛ در صورت کش محلی خراب → `pm clear` + ورود دوباره.
- Samsung بعد از فیکس clear شد → باید دوباره با OTP/ایمیل وارد زر پلاس شود.
- مسیر UI: صندوق → **گزینه‌های بیشتر** → **انتقال بین صندوق‌ها** → مبلغ تومان → ثبت  
  (**نه** «سایر عملیات»)

## صف باقی‌مانده (بعد از ۱–۴)

از `WORK-QUEUE-2026-12-02.md` / توافق مالک:

1. ~~Merge PR~~ ✅  
2. ~~OTP smoke~~ ✅ (مالک)  
3. Device QA انتقال صندوق → evidence کوتاه (این را تمام کن)  
4. تبلیغ عمومی — اعلام مالک + تیک LAUNCH  
5. **قابل‌فروش کردن اندروید** (پولیش UX/باگ/پایداری) — شامل UI «افزودن صندوق» اگر هنوز نیست  
6. Invite token (ایمیل ثبت‌نشده)  
7. انتقال مالکیت workspace  
8. Document activity ADR Accept  
9. PWA (بعد از ۵)

### کارهای نرم/حسابداری باز

- Period lock Accept حسابدار (LAUNCH accounting row)  
- Invite-token / ownership / activity ADR  

## دستورهای مفید

```bash
# CI / PR
gh pr checks <n>
gh pr merge <n> --squash

# دستگاه‌ها
adb devices -l
# Samsung USB: R5CN70SG2BF
# moto: ZY22HS8MV4
# versionCode = build-number + 2000

# بیلد
flutter build apk --release --split-per-abi --target-platform android-arm64 \
  --dart-define=ZAR_SERVER_URL=https://app.titangold.ir --build-number=18117

# سرور
ssh zar-vps
# PB: /opt/zar/server ; hooks: pb_hooks ; migrations: pb_migrations
```

## متن پیشنهادی تبلیغ عمومی (مورد ۴ — مالک پست می‌کند)

> تایتان گلد / ZAR+ روی اندروید آماده کار چنددستگاهی ابری است: ورود با پیامک، همگام‌سازی امن بین گوشی‌های فروشگاه، صندوق و تعهدات. لینک دانلود: https://app.titangold.ir  

بعد از پست واقعی مالک:

- `LAUNCH-SIGNOFF-CHECKLIST-2026-11-25.md` ردیف public advertise → `[x]` + تاریخ UTC  
- `HANDOFF.md` §0 یک خط  
- `ROADMAP-2026-11.md` تیک public advertise  

## قوانین برای ایجنت بعدی

1. راز/توکن/`.env` چاپ نکن؛ `melipayamak.env` را cat نکن  
2. هوک مشترک را بدون diff با host نصب نکن (ZAR-OPS-001)  
3. migrate جدید زیر `1793604800`  
4. وقتی نزدیک محدودیت چت شدی، همین فایل را به‌روز کن یا `NEXT-CHAT-HANDOFF-*.md` جدید بساز  

## تصحیح محصول مالک (۲۰۲۶-۱۲-۰۳ شب) — اولویت بالاتر از smoke تومان‌فقط

مالک صریحاً گفت رفتار فعلی چندصندوق اشتباه است: مثل پروژهٔ جدا، نه حسابداری
عملیاتی طلافروشی. سند کامل:

**`MULTI-CASHBOX-PRODUCT-CORRECTION-2026-12-03.md`**

خلاصهٔ مالک:

- باید جایی برای **تعریف/نام‌گذاری** ده‌ها صندوق باشد (نه seed مخفی ۲ تا)
- انتقال فقط تومان غلط است؛ صندوق طلافروشی طلا/سکه/ارز/نقره/نقد دارد
- روی **همان فرم** دریافت/پرداخت/ثبت سریع باید صندوق انتخاب شود؛ نه ترک فرم
- فرم‌ها و تفکیک till به هم وابسته‌اند؛ تک‌feature تمام‌شده حساب نمی‌شود

ترتیب ساخت پیشنهادی مالک‌محور: مدیریت صندوق → picker روی همهٔ فرم‌ها →
transfer چندجنسی → گزارش. Smoke تومان‌فقط را هدف نهایی نگیر.

## اولین کار چت بعدی

1. بخوان و با مالک قفل کن: `MULTI-CASHBOX-PRODUCT-CORRECTION-2026-12-03.md`  
2. شروع اسلایس **A — UI مدیریت صندوق** (افزودن/نام/بایگانی)  
3. بعد B picker روی فرم‌های روزمره؛ بعد C transfer چندجنسی  
4. تبلیغ عمومی / polish اندروید را موازی فقط اگر مالک بگوید؛ صندوق ناقص را اول درست کن  

