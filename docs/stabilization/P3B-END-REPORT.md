# Titan Gold — گزارش پایانی P3-B (Live Transaction Integration)

**تاریخ:** 2026-12-06  
**ورودی ممیز:** `TitanGold-P3A-Review.zip` SHA `3f1bfda47f37bb3badc26646b58d019a5b1548875ccdc796b417bf2adf6cdb87` (مطابقت)  
**Worktree:** `ZAR-accounting-foundation` / شاخه `feature/unified-accounting-foundation`  
**محدودیت‌ها رعایت شد:** بدون commit / push / merge / production deploy / migration prod

---

## A. Exact files changed (اصلی)

### Server
- `server/pb_hooks/zar_accounting.js` — period/policy/refs داخل `runInTransaction`؛ رد policy نامعتبر؛ inject فقط با lab-gate سمت سرور؛ reversal بدون lines کلاینت
- `server/pb_hooks/zar_accounting_math.js` — حساب دقیق رشته‌ای
- `server/pb_hooks/zar_accounting_routes.pb.js`
- `server/pb_hooks/zar_period.js` — seed دوره باز lab
- `server/pb_migrations/1793604712_zar_accounting_foundation.js`
- `server/pb_migrations/1793604713_zar_accounting_fulfilments.js`
- `server/tests/pocketbase_accounting_p2_1_test.py` (+ outbox/selftest stubs)

### Dart accounting / persistence
- `lib/domain/accounting/*` — engine، live writer، economic types، auth مالی، reversal، trade side
- `lib/data/local/zar_accounting_*.dart`، `zar_persistent_accounting_repository.dart`، `zar_local_database.dart`
- `lib/features/editors/confirmed_quick_add_sheet.dart` — adaptive assets
- `lib/features/accounting/*`، `lib/features/industry/*`، `lib/domain/industry/*`

### Tests / evidence
- `test/accounting/*`، `test/industry/*`، `test/fixtures/*`
- `docs/stabilization/zar-p3b-*.txt`، این گزارش، `build_p3b_review_zip.ps1`

## B. Economic types actually supported

| Type | Dart | PocketBase | وضعیت |
|------|------|------------|--------|
| opening / openingReceivable / openingPayable | بله | opening (+ OAR path) | PASS |
| collection | بله | بله | PASS |
| deposit | بله | بله | PASS |
| payablePayment | بله | PARTIAL (مسیر PB کامل نیست) | PARTIAL |
| expense | بله | بله | PASS |
| transfer | بله | بله | PASS |
| tradeAgreement buy/sell | بله | validation + obligations | PASS (تعهد؛ نه شناسایی درآمد) |
| delivery | بله | NOT EXECUTED کامل روی PB | PARTIAL |
| adjustment / journal_reversal | بله — lines فقط از سند اصلی | بله | PASS |
| فروش با COGS / درآمد شناسایی‌شده | — | — | **BLOCKED** |

## C. Real UI integration map

```
ConfirmedQuickAddSheet (فرم موجود)
  → draft/ops document (نمایش/سازگاری)
  → وقتی foundation lab روشن و legacy writers خاموش:
       EconomicCommand → ZarCanonicalLiveWriter
         → Accounting Core → SQLite txn (آثار provisional + outbox)
         → ZarAccountingOutbox → HTTP → /api/zar/accounting/post
```

**Cutover:** `foundationEnabled && !legacyFinancialWritersActive` — ثبت مالی همزمان از writer قدیم و جدید ممنوع (پرتاب خطا).

Legacy data فقط به‌عنوان presentation adapter موقت مجاز است؛ منبع محاسبه مالی مستقل نیست.

## D. Simple / Professional status

| مورد | وضعیت |
|------|--------|
| ذخیره ترجیح حالت | PASS (`ZarIndustryPrefsStore` / mode prefs) |
| تأثیر بر مجوز مالی | هیچ — mode مجوز را عوض نمی‌کند |
| صفحات کامل دفتر/تراز/سودزیان Professional | **NOT BUILT** (عمدی P3-B) |
| اعداد ساختگی در UI | ممنوع / نمایش داده نشد |

## E. Industry-Adaptive status

| پروفایل | وضعیت |
|---------|--------|
| USD-only → Buy/Sell بدون عیار/طلا | PASS (فیلتر `enabledTradingAssetLabels`) |
| Melted Gold-only → وزن/عیار/قیمت | PASS |
| Mixed → انتخاب دارایی + ترتیب | PASS |
| غیرفعال‌سازی دارایی ≠ حذف مانده/تاریخچه | PASS (داده حفظ می‌شود) |
| Onboarding شل کامل انتخاب فعالیت | PARTIAL (store آماده؛ شل کامل UI محدود) |

## F. Expected vs Actual — vertical slice

اجرا: `test/accounting/zar_accounting_p3b_vertical_slice_test.dart` → **+28 All tests passed**

| سناریو | Expected | Actual |
|--------|----------|--------|
| A OAR 100 تومان (نه فروش) | AR+100، Revenue=0 | PASS |
| B دریافت 40 سپس 60 | مانده=0، صندوق+100، Revenue=0 | PASS |
| C ودیعه 100 | Dr Cash / Cr Deposit Liability | PASS |
| D پرداخت بدهی | Dr AP / Cr Cash (نه deposit) | PASS |
| E هزینه 100 | Dr Expense / Cr Cash | PASS |
| F انتقال 200 A→B | مجموع نقد ثابت | PASS |
| خرید طلا 100g بدون تحویل/پرداخت | تعهد طلا+پول؛ inventory=0؛ revenue=0 | PASS |
| تحویل جزئی / پیش‌پرداخت | باقیمانده تعهد درست | PASS |
| فروش با COGS | — | **BLOCKED** |

## G. Screenshots

**NOT EXECUTED** روی دستگاه/امولاتور واقعی. شواهد = ترمینال تست.

## H. Local / server parity

| لایه | نتیجه |
|------|--------|
| Dart fixture/selftest | PASS (`zar-p3b-selftest.txt`) |
| PB P2.1 suite (همه سناریوها از جمله E) | **PASS** (`zar-p3b-pb.txt`) |
| ماتریس فیلدبه‌فیلد کامل همه caseهای P3-B روی هر دو موتور | **PARTIAL** |

### اصلاح inject (ممیزی P3-A)
- هدر `X-Zar-Accounting-Test-Inject` به‌تنهایی مجوز نیست.
- Lab-gate سمت سرور: `meta.zarAccountingTestInject` یا فایل marker یا env lab.
- Trigger: `_debugFailAfterJournal` و/یا هدر — فقط وقتی lab-gate باز است.
- Scenario E: `status=400`، `dEvents=0`، `dJ=0` → PASS

### Period / policy (ممیزی)
- `zarAccountingAssertPeriodOpen` + resolve policy + validate refs **داخل** `app.runInTransaction`
- Missing/invalid policy → رد posting جدید
- Replay idempotent پس از قفل دوره همچنان مجاز

## I. Offline / Outbox evidence

| مورد | وضعیت |
|------|--------|
| Outbox Dart + drain | PASS |
| Python PB outbox e2e | PASS (شواهد P3-A/P2.2) |
| HTTP از shell برنامه واقعی + process-kill دستگاه | **NOT EXECUTED** |
| Retry → همان receipt منطقی (PB Scenario C) | PASS |

## J. Full regression

```
flutter test → 582 passed / 0 failed
(docs/stabilization/zar-p3b-flutter-full.txt)

PB accounting P2.1 → all PASS including Scenario E
(docs/stabilization/zar-p3b-pb.txt)

Node accounting selftest → all PASS
(docs/stabilization/zar-p3b-selftest.txt)

Vertical slice Dart → 28 passed
(docs/stabilization/zar-p3b-dart-slice.txt)
```

## K. Remaining limitations

1. فروش commercial با cost basis/COGS معتبر: **BLOCKED**
2. `payablePayment` / `delivery` کامل روی PocketBase: **PARTIAL**
3. Screenshots دستگاه و process-kill واقعی: **NOT EXECUTED**
4. Cutover کامل Quick Add در shell تولیدی: lab-only تا پذیرش مالک
5. گزارش‌های حرفه‌ای پیشرفته / موتور کامل FIFO-WAC: خارج از scope (عمدی)
6. ماتریس parity فیلدبه‌فیلد ۱۰۰٪: **PARTIAL**

## L. Legacy writer retirement status

| مورد | وضعیت |
|------|--------|
| فلگ `legacyFinancialWritersActive` | موجود |
| dual financial write با foundation | پرتاب خطا — ممنوع |
| Writerهای ops برای نمایش موقت | مجاز (نه منبع GL) |
| بازنشستگی کامل projectorهای مالی قدیمی | در انتظار soak / پذیرش مالک — **NOT COMPLETE** |

## M. Next phase proposal (P3-C — پیشنهاد؛ اجرا نشده)

1. تکمیل PB برای `payablePayment` و `delivery` + parity فیلدبه‌فیلد
2. سیاست cost basis + فروش با COGS غیرساکت (بدون سود ساختگی)
3. Cutover UI کامل + خلاصه فارسی پس از ثبت (بدون اصطلاحات داخلی)
4. Outbox HTTP از shell برنامه + device kill واقعی
5. Screenshots پذیرش کاربر روی Samsung / moto
6. سپس و فقط سپس: جواهرات / گزارش‌های پیشرفته / مسیر prod

## N. Review ZIP

- مسیر: `docs/stabilization/TitanGold-P3B-Review.zip`
- Sidecar: `docs/stabilization/TitanGold-P3B-Review.zip.sha256`
- شامل accounting / industry / prefs / UI / migrations / tests / fixtures / evidence از P1 تا P3-B
- بدون secret

---

**Stop condition:** P3-B تکمیل و متوقف. ورود به جواهرات کامل / COGS کامل / انتشار production انجام نشد.
