# E2-B5 — بستن یکپارچه‌سازی هدفمند (Targeted Integration Closure)

**وضعیت بسته:** **E2-B5 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**نه:** پذیرش محصولی، تکمیل کامل GLD-01…04 / RPT-14، فعال‌سازی تولید، SKU-WAC، پیکربندی مشترک صنعت روی سرور (E3)، ارتقای readiness رجیستری، استقرار تولید، ادغام در master.

**شناسه‌های نیازمندی (هماهنگی فقط):** GLD-01، GLD-02، GLD-03، GLD-04، RPT-01…13، ACC/TX/SYS مرتبط — **ناقص تا شواهد مستقل بستهٔ بعدی / E3**.  
**ACC-20 / ACC-21:** همچنان **OPEN**.  
**GATE-05 محصولی / GATE-06 / P6-I1:** OPEN. **ECC:** FALLBACK.

## پایهٔ حکمرانی (immutable)

| نقش | SHA / شناسه دقیق |
| --- | --- |
| **E2-B4 HEAD بازبینی‌شدهٔ پذیرفته** | `62e4afa98ce6363d6baa078b393f11f242085ed5` |
| B4 governance baseline | `449f7b69f1a645464fc211b8ef4f514d33625788` |
| بازبینی نهایی قبلی (پیش از R1–R3) | `c1c455410c4f5c349b59bbf1c5a80d8694da6285` |
| مهندسی قبلی (پنج چک SUCCESS) | `09860e29a417efca0abeaae18f6470e0e478824c` |
| شاخهٔ B5 | `feature/e2b5-manufactured-reporting-parity` |
| Draft PR | [#203](https://github.com/sepehrraeisi/ZAR/pull/203) — Draft/unmerged؛ base B4 |
| **پیاده‌سازی بستن یکپارچه‌سازی (محلی)** | `34252d48820ddff4a2fc09d317e5b22de3d9ab20` — جدا از HEAD بازبینی/CI تا سبز شدن پنج چک روی همین tip |
| ثبت نیازمندی‌ها (۱۵۳) | بدون تغییر InitialStatus |

## تصمیم بازبینی مستقل (ورودی این بسته)

**E2-B5 — NOT ACCEPTED — TARGETED INTEGRATION CLOSURE** روی Draft #203.  
سه مانع یکپارچه‌سازی محدود: **B5-R1**، **B5-R2**، **B5-R3** + بازگردانی **web --release**.

کار تأییدشدهٔ قبلی (پنج چک روی `09860e2`، ۹۰۷/۱ Flutter، aggregates، Fixture P محلی، staged HTTP، C5 اصلی، fail-closed) حفظ شده است. پیاده‌سازی مالی پذیرفتهٔ B1–B4 و فیکسچرهای عددی بازنویسی نشده‌اند.

---

## B5-R1 — یکپارچه‌سازی گزارش و مسیرهای برنامه

### R1.1 — مسیرهای واقعی برنامه
- داشبورد مصنوعات دیگر از melted کپی نمی‌شود؛ از `ZarFinancialQueries` / `ZarManufacturedReports` با وضعیت unavailable/incomplete صادقانه.
- Quick Add shell: تشخیص manufactured + `pricingSnapshotId` الزامی + `assetType`/`pricingKind` = `manufacturedGold` (نه ذوب‌شدهٔ عمومی).
- هاب گزارش: کارت‌های خلاصهٔ مصنوعات از گزارش canonical.
- پنج مسیر از طریق آداپترهای مجاز (نه فقط writer مستقیم): داشبورد، موجودی/صندوق، خرید، فروش، گزارش‌ها.

### R1.2 — تعهد تاریخی با `asOf`
- AR/AP تاریخی از `ZarObligationScope.remaining` (قرارداد پذیرفتهٔ E1) — نه از `remainingQuantity` جاری به‌تنهایی.
- شمارش تعهد خرید/فروش manufactured بر اساس جهت فیزیکی دارایی؛ طرف تومان جداگانه به‌عنوان فروش/خرید manufactured شمرده نمی‌شود.
- مثال اجباری: فروش روز۱ → AR ۱۱M؛ وصول روز۵؛ داشبورد asOf روز۳ = ۱۱M؛ پس از روز۵ = صفر. موارد خرید/AP و تحقق موقت معادل نیز پوشش داده شده‌اند.

### R1.3 — انتساب سودآوری دقیق
- بازگشت با پیوند `returnOf=` به رویداد فروش اصلی؛ فروش مجدد پس از بازگشت هویت فروش جدید.
- فیکسچر فروش → بازگشت کامل → فروش مجدد.

### R1.4 — کامل بودن تطبیق GL
- اتحاد هویت‌های موجودی + مالکیت + شواهد هزینه؛ نبود لایهٔ هزینه برای قطعهٔ ملکی → incomplete (نه صفر خاموش).
- `inventory_gold = melted owned + manufactured owned` حفظ شده است.

---

## B5-R2 — sync ترکیبی آفلاین Fixture P

### ریشهٔ نقص قبلی
- پس از ack توافق، `_persistRevisionMap` روی ردیف ops با `manufacturedGold` پرتاب می‌کرد و **قبل از remap** مسیر را قطع می‌کرد؛ delivery با `tob-…` محلی به سرور می‌رفت → «Delivery obligation not found».

### اصلاح
- پس از ack توافق: capture همبستگی → snapshot → **remap** `obligationId` در outbox و رویداد provisional → سپس persist revision (best-effort).
- ترتیب drain: `tradeAgreement` قبل از delivery.
- خواندن تازهٔ payload قبل از POST.
- decode ops manufactured برای snapshot محلی (بهای کل؛ assay placeholder) تا revision map نشکند.
- آزمایش HTTP ترکیبی: یک Quick Add آفلاین → ۲ outbox → بستن/بازگشایی DB → یک drain → هر دو confirmed؛ AP ۵M؛ نقد ۵۰M؛ بدون اثر تکراری.
- lab جدا برای compound و staged (دو نمونهٔ disposable PB) تا تداخل دوره/SID/نقد رخ ندهد.
- staged HTTP قبلی به‌عنوان رگرسیون حفظ شده است.

---

## B5-R3 — پاریتی معنایی مشترک

- قرارداد مشترک: `test/fixtures/accounting_manufactured_b5_scenarios.json` (۳۴ سناریوی E1-C5 دست‌نخورده).
- oracle کامل A–D هفت‌رویدادی روی PocketBase: حمل pA ۱۲٫۸M / pB ۱۹٫۲M؛ mfg ۳۲M؛ melted ۲۰۰M؛ GL ۲۳۲M؛ نقد ۱۸M؛ AP ۰.
- aggregates مشترک A–D و M؛ rejectهای Q=۳؛ O/P فقط application.
- hydrate اسنپ‌شات سرور A–D به دفتر Dart.
- fail-closed / DEV enablement / legacy حفظ شده‌اند.

---

## Web release

- CI: `flutter build web --release` (نه debug به‌جای release).
- تأیید محلی: `√ Built build\web`.

---

## شمارش شواهد (جداگانه)

| کلاس | نتیجه |
| --- | --- |
| Dart-only (گزارش R1 + C5 addendum + shared contract + hydration gate) | ۱۸+ PASS در برش R3؛ Fixture P محلی جدا |
| PocketBase-only support | PASS |
| PocketBase fail-closed | ۹ reject + کنترل‌های مثبت legacy — PASS |
| Shared scenarios (قرارداد) | A–D-full، M، Q (+ J/K Dart؛ O/P application-only) |
| Cross-engine aggregate | A–D-full و M — تطبیق اعداد مستقل |
| Cross-engine semantic | از طریق hydrate + قرارداد هویت پایدار؛ موتور گزارش سرور ادعایی نیست |
| Hydration | A–D snapshot → Dart PASS (هنگام حضور اسنپ‌شات) |
| HTTP sync ترکیبی Fixture P | PASS (`compound-sync-result.json`) |
| HTTP sync staged | PASS (`sync-result.json`) |
| Durable rejection | PB Q=۳؛ fail-closed manufactured؛ period-lock staged |
| Flutter کامل + `ZAR_B5_REQUIRE_SYNC=1` | **۹۱۰ PASS / ۴ SKIP** |
| Analyze | exit 0 / ۲۵ infos |
| Web --release | SUCCESS |
| E1-C5 اصلی ۳۴/۳۴ | حفظ‌شده (بدون تغییر سناریو) |
| B4 / B3 / B1 / B2 / E2-A | بدون بازگشایی مالی پذیرفته |

۴ SKIP: آزمایش‌های اختیاری بدون فایل اسنپ‌شات acceptance / lab جدا (سیاست قبلی؛ نه تضعیف انتظار).

---

## اعداد مستقل حفظ‌شده

| فیکسچر | انتظار |
| --- | --- |
| A–D نهایی | pA ۱۲٫۸M؛ pB ۱۹٫۲M؛ mfg ۳۲M؛ melted ۲۰۰M؛ GL ۲۳۲M؛ نقد ۱۸M؛ AP ۰ |
| M | درآمد ۳۵M؛ COGS ۳۲M؛ GP ۳M؛ GP قطعه pA ۲٫۲M / pB ۰٫۸M |
| Fixture P پس از sync | حمل SID ۵M؛ AP ۵M؛ نقد ۵۰M؛ یک deal عملیاتی |
| J/K / H | مطابق جدول قبلی B5.4 |

---

## شکاف‌ها / موکول (صادقانه)

- پیکربندی صنعت مشترک PocketBase → **E3**.
- SKU-WAC، custody acquisition، transfer manufactured، openingInventory → unsupported.
- RPT-14 UI نهایی، ACC-20/21، GATE-05/06، P6-I1 → OPEN.
- device force-stop / backup-v11 live drain → جداگانه.
- follow-up fulfilment at/effectiveAt → E3/E5.
- readiness manufactured در FeatureRegistry ارتقا نیافته.
- پنج چک CI روی HEAD جدید بستهٔ R1–R3 تا پس از push — جدا از تأیید محلی.

## عدم‌ادعا

- ≠ پذیرش محصولی / تجاری / تولید / merge.
- GLD-01…04 و RPT کامل نشده‌اند.
- گزارش سرور مستقل ادعا نمی‌شود.
- ده تست Dart ≠ ده سناریوی مشترک Dart/PB؛ فقط سناریوهای صریح `sharedScenarios` مشترک‌اند.
- Draftهای #۱۹۸…#۲۰۳ Draft/unmerged.

**Disposition:** **E2-B5 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
