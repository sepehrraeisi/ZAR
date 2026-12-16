# E2-B5 — بستن نهایی شواهد، هیدریشن و یکپارچگی همگام‌سازی

**وضعیت بسته:** **E2-B5 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**نه:** پذیرش محصولی، تکمیل کامل GLD-01…04 / RPT-14، فعال‌سازی تولید، SKU-WAC، پیکربندی مشترک صنعت روی سرور (E3)، ارتقای readiness رجیستری، استقرار تولید، ادغام در master، force-push.

**شناسه‌های نیازمندی (هماهنگی فقط):** GLD-01، GLD-02، GLD-03، GLD-04، RPT-01…13، ACC/TX/SYS مرتبط — **ناقص تا شواهد مستقل بستهٔ بعدی / E3**.  
**ACC-20 / ACC-21:** همچنان **OPEN**.  
**GATE-05 محصولی / GATE-06 / P6-I1:** OPEN. **ECC:** FALLBACK.  
**پیگیری C5:** follow-up تحقق at/effectiveAt برای E3/E5.

## پایهٔ حکمرانی (immutable)

| نقش | SHA / شناسه دقیق |
| --- | --- |
| **E2-B4 HEAD بازبینی‌شدهٔ پذیرفته** | `62e4afa98ce6363d6baa078b393f11f242085ed5` |
| مهندسی قبلی (پنج چک SUCCESS) | `09860e29a417efca0abeaae18f6470e0e478824c` |
| پیاده‌سازی R1–R3 | `34252d48820ddff4a2fc09d317e5b22de3d9ab20` |
| HEAD بازبینی‌شدهٔ قبلی (شکست هیدریشن CI) | `26b84967749eef5eb8c874c39dc19018524165e9` |
| شاخهٔ B5 | `feature/e2b5-manufactured-reporting-parity` |
| Draft PR | [#203](https://github.com/sepehrraeisi/ZAR/pull/203) — Draft/unmerged؛ base B4 |
| **پیاده‌سازی بستن نهایی شواهد (این بسته)** | `b3c11d0fdeb4f52ca513d4e9f5ae838f325e9382` — تا سبز شدن پنج چک CI روی tip نهایی ≠ Final CI-tested HEAD |
| ثبت نیازمندی‌ها (۱۵۳) | بدون تغییر InitialStatus / acceptance / CSV byte-stable برای InitialStatus |

## تصمیم بازبینی مستقل (ورودی این بسته)

**E2-B5 — NOT ACCEPTED — FINAL EVIDENCE & SYNC INTEGRITY CLOSURE** روی Draft #203.  
سه مانع محدود: **F1** (ورودی هیدریشن CI)، **F2** (مقایسهٔ معنایی واقعی)، **F3** (یکپارچگی remap ترکیبی).  
کار تأییدشدهٔ R1–R3 و oracleهای A–D/M حفظ شده‌اند. B1–B4 بازگشایی نشده‌اند.

---

## F1 — تولید/مصرف اسنپ‌شات هیدریشن در همان job فلاتر

### ریشه
- اسکریپت پاریتی PB اسنپ‌شات‌ها را در job دیگر می‌نوشت؛ job فلاتر با `ZAR_B5_REQUIRE_SYNC=1` فایل `A-D-full` را نداشت → FAILURE.

### اصلاح
- در `.github/workflows/phase_a2_ci.yml` قبل از `flutter test`:
  1. `flutter test …shared_parity_test` → `dart-results.json`
  2. `pocketbase_manufactured_b5_parity_test.py` با `ZAR_B5_REQUIRE_DART_RESULTS=1` → اسنپ‌شات تازه + `pb-results.json`
- هیدریشن اجباری A–D و M از `build/manufactured-b5/snapshots/*.json` (بدون فیکسچر commit‌شدهٔ کهنه؛ بدون شل کردن REQUIRE_SYNC).

### مشاهدهٔ محلی
- هیدریشن A–D: pA ۱۲٫۸M / pB ۱۹٫۲M؛ SID؛ GL ۲۳۲M؛ mfg ۳۲M؛ melted ۲۰۰M؛ AP/advance صفر.
- هیدریشن M: درآمد ۳۵M؛ COGS ۳۲M؛ GP ۳M؛ mfg ۰؛ melted ۲۰۰M؛ GL ۲۰۰M.

---

## F2 — مقایسهٔ معنایی واقعی (نه پرچم اعلامی)

### ریشه
- `shared_parity_test` قبلاً `matched/aggregateMatched/semanticMatched` را hard-code می‌کرد؛ PB `semanticComparisons: 0`.

### اصلاح
- runner مشترک: `test/accounting/e2b5_manufactured_parity_support.dart` — اجرای واقعی موتور posting؛ پرچم‌ها از مقایسه با expect مستقل.
- سند معنایی با معماری E1-C5 (`e1c5SemanticDocument`) + ساختار (تراز ژورنال، ref تعهد، fulfilment حل‌شده، انواع رویداد لازم).
- قرارداد مشترک ۱۳ سناریو (engines dart+pocketbase): A–D، M، E–I، J/K، L-cancel/unpaid/paid، Q. O/P فقط application؛ SKU-WAC و… policyBlocked.
- PB: ۱۳ سناریو با semantic واقعی؛ cross با dart پس از نرمال‌سازی هویت‌های lab.

### شمارش مشاهده‌شده (محلی، تازه)

| متریک | Dart | PocketBase | Cross |
| --- | ---: | ---: | ---: |
| sharedScenarios | ۱۳ | ۱۳ | — |
| aggregateComparisons | ۱۳ | ۱۳ | ۱۳ |
| semanticComparisons | ۱۳ | ۱۳ | ۱۳ |
| durableRejection (PB primary) | — | ۳ | — |

Oracleهای حفظ‌شده: A–D (۷ رویداد؛ pA ۱۲٫۸M؛ pB ۱۹٫۲M؛ mfg ۳۲M؛ melted ۲۰۰M؛ GL ۲۳۲M؛ نقد ۱۸M؛ AP ۰) و M (۳۵/۳۲/۳ GP؛ نقد ۵۳M؛ mfg ۰؛ GL ۲۰۰M).

اصلاح محدود سرور برای return خرید: نرمال‌سازی اعشار کمیت لایه در `zar_accounting_corrections.js` (`4` ≡ `4.000`) — بدون موتور دوم.

---

## F3 — یکپارچگی remap ترکیبی (محدود)

### اصلاح منبع
- حذف fallback توافق تازه / حدس asset+direction وقتی همبستگی محلی غایب است.
- `remapPendingDeliveryAtomically` (BEGIN IMMEDIATE): outbox + رویداد provisional + fulfilment (فقط اگر ردیف تعهد سرور موجود باشد).
- `recoverPendingDeliveryRemapIfNeeded` برای نیمه‌اعمال پس از crash/reopen.
- `findObligationIdByCorrelation` فقط با تطابق یکتا؛ مبهم/غایب → null.
- prior محلی روی envelope (نه payload اثرانگشت).

### رگرسیون‌ها (`zar_e2b5_remap_integrity_test.dart`)
| ID | نتیجه |
| --- | --- |
| A Fixture P HTTP (marker) | PASS در sync lab |
| B بازیابی نیمه‌اعمال پس از reopen | PASS |
| C چند توافق؛ همبستگی مبهم/غایب امن | PASS |
| D replay یکسان پس از remap؛ payload تغییر یافته conflict | PASS |
| E رویداد rejected remap نمی‌شود | PASS |

Fixture P ترکیبی و staged HTTP همچنان PASS (lab جداگانه).

---

## حفظ R1 (گزارش)

بدون بازگشایی گزارش: binding پوسته‌ای manufactured، بدون جایگزینی melted→manufactured، تعهد تاریخی، `returnOf`، اتحاد هویت/هزینه، incomplete صادقانه، قراردادهای مجوز. **پذیرش UI نهایی ادعا نشده.**

---

## تأیید اجباری (محلی)

| مورد | نتیجه |
| --- | --- |
| Shared manufactured semantic (Dart+PB+cross) | ۱۳/۱۳ |
| هیدریشن اجباری از اسنپ‌شات تازه | A–D + M PASS |
| Remap integrity A–E | PASS |
| Compound + staged HTTP sync lab | PASS |
| Flutter کامل + `ZAR_B5_REQUIRE_SYNC=1` | **۹۱۶ PASS / ۴ SKIP** |
| Analyze (`--no-fatal-infos`) | فقط infoهای از پیش؛ بدون error/warning جدید |
| E1-C5 parity | ۳۴/۳۴ aggregate+semantic؛ cross ۳۴/۳۴ |
| E1-C5 corruption | ۱۳/۱۳ |
| Legacy outbox sync (داخل C5) | PASS |
| Manufactured PB support / fail-closed | PASS |
| Web `--release` | SUCCESS (`build/web`) |
| پنج چک CI روی tip نهایی | **پس از push — در انتظار** |

### دلیل هر SKIP (محلی بدون env کامل CI)

1. `zar_accounting_sync_acceptance_test` — `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE` در این invocation ست نشده (در CI ست می‌شود).
2. `zar_e1_c5_server_hydration_test` — پوشهٔ اسنپ‌شات C5 در همان invocation تولید نشده بود (در pipeline CI قبل از flutter test تولید می‌شود).
3. `zar_e1_c5_sync_roundtrip_test` — lab همگام C5 در این invocation درخواست نشده بود (CI با `ZAR_C5_RUN_DART_SYNC=1` اجرا می‌کند).
4. `zar_backup_v11_live_drain_test` — نیازمند `ZAR_LAB_EMAIL`/`ZAR_LAB_PASSWORD`؛ پذیرش فیزیکی جداگانه.

**هیچ SKIP جدیدی برای سبز کردن B5 اضافه نشده است.**

---

## تفکیک شواهد

| لایه | وضعیت |
| --- | --- |
| Implementation SHA | tip پس از commit این بسته |
| Final CI-tested HEAD | تا سبز شدن پنج چک روی tip — جدا از Implementation |
| نتایج مشاهده‌شدهٔ تازه | جدول‌های بالا |
| انتظارات مستقل | `accounting_manufactured_b5_scenarios.json` + oracleهای E2-B §۸ |
| شواهد پشتیبانی‌نشده / جدا | O/P application؛ E3 industry config؛ device فیزیکی؛ backup-v11 live drain؛ RPT-14 UI نهایی |

---

## Scope freeze (بدون تغییر)

بدون بازگشایی B1–B4؛ بدون E2-C؛ بدون پیکربندی مشترک PB؛ بدون SKU-WAC / custody / transfer / openingInventory؛ بدون سیاست حسابداری جدید؛ بدون موتور دوم؛ بدون ارتقای readiness؛ بدون redesign UI؛ بدون merge/force/prod.

**توقف:** **E2-B5 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**

---

## تاریخچهٔ R1–R3 (حفظ‌شده)

بستهٔ قبلی Targeted Integration Closure روی `34252d4…` / بازبینی `26b8496…` شامل R1 گزارش پنج‌مسیره، R2 compound HTTP، R3 قرارداد مشترک اولیه است و در این بستن نهایی بازنویسی نشده؛ فقط F1–F3 و شواهد معنایی/هیدریشن/remap تکمیل شده‌اند.
