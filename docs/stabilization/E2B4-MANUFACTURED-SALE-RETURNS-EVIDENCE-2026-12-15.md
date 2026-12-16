# E2-B4 — فروش مصنوعات، بهای تمام‌شده SID، تسویه و برگشت‌ها

**وضعیت بسته:** **E2-B4 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**نه:** پذیرش محصولی، تکمیل کامل GLD-01/02/03/04 یا TX-14، فعال‌سازی B5، SKU-WAC، Quick Add گسترده، استقرار تولید.

**شناسه‌های نیازمندی (هماهنگی فقط):** GLD-01، GLD-02، GLD-03، GLD-04، ACC-14…19 در محدودهٔ کاربرد، TX-03/04/05/06/13/14 — **ناقص تا شواهد مستقل**.  
**ACC-20 / ACC-21:** همچنان **OPEN**.  
**GATE-05 محصولی / GATE-06 / P6-I1:** OPEN. **ECC:** FALLBACK.

## SHAهای مبنا و پیاده‌سازی

| نقش | SHA دقیق |
| --- | --- |
| مبنا (پذیرش حکمرانی B3) | `4e5baf422241ce12e3bd2e6a1dac2da7a1bd56cb` |
| پیاده‌سازی اولیه B4 (E–M) | `787a7cea92c569428769df167a5c225ec0e46f26` |
| HEAD بازبینی‌شدهٔ قبلی (هدف residual) | `d8257bed2d5c63312cb6900d5993193e76747d8a` |
| پیاده‌سازی residual B4-R1/R2 | `5edac303757b072605bf60c852d2650ca22684ab` |
| HEAD با پنج چک CI سبز (residual) | `5edac303757b072605bf60c852d2650ca22684ab` |
| Phase A2 CI (residual) | `49740808580` |
| Supply Chain CI (residual) | `49740808531` |
| HEAD بررسی‌شدهٔ B3 (immutable) | `f4fbbedee81d4672575351a70fd2ec72cf67e0be` |
| پیاده‌سازی پذیرفتهٔ B3 | `14bc4cefa6e12eb209500988bfb2ef2ae1458cd4` |
| Draft PR پایه | [#201](https://github.com/sepehrraeisi/ZAR/pull/201) — Draft/unmerged |
| Draft PR این بسته | [#202](https://github.com/sepehrraeisi/ZAR/pull/202) — Draft/unmerged؛ base `feature/e2b3-manufactured-purchase` |

پنج چک اجباری روی `5edac30…` SUCCESS. پذیرش بسته همچنان **معلق بازبینی مستقل** است.

## بستن باقیماندهٔ هدفمند B4-R1 / B4-R2

### B4-R1 — مرز کاربرد فروش
- `ZarFinancialCommands.postSaleAgreement` اکنون `allowManufacturedSaleReturns`، `pricingSnapshotId` / `catalogPiece` / `pricingSnapshot` و `bindManufacturedAuthSession` را مانند مسیر خرید B3 ارسال می‌کند.
- مسیر DEV باریک: فعالیت **configured** طلای ساخته‌شده در پیکربندی SQLite الزامی است؛ readiness رجیستری ارتقا نمی‌یابد؛ Quick Add / SKU-WAC همچنان رد.
- پرچم B4 به‌تنهایی محدودیت melted-only / disabled را دور نمی‌زند.
- تست‌های مرز کاربرد واقعی (نه فقط writer): فروش مجاز، fabricated/missing، disable، melted-only، stale/foreign profile، actor بیگانه، purchase-only، QA، replay/conflict.

### B4-R2 — یکپارچگی برگشت قطعه یکتا + SID در تحویل
- `_physicalReturn`: رد برگشت جزئی/تکراری قطعه یکتا **قبل از** هر جهش اقتصادی؛ مکان برگشت = مکان تحویل اصلی؛ بازگردانی SID فقط با `specific_identification` (بدون fallback WAC آب‌شده).
- `_deliverySaleRecognition`: قبل از COGS، لایه SID باید هویت درست، روش SID، بهای مثبت، مقدار کامل و مکان هم‌خوان داشته باشد.
- شمارنده‌های R2-A…D + برگشت پس از وصول جزئی (AR۷M حذف، refund payable ۴M، بدون نقد خودکار).

فیکسچرهای پذیرفتهٔ E–M بدون تغییر انتظار حفظ شدند.

## دامنهٔ تحویل‌شده (DEV)

- پرچم باریک `manufacturedSaleReturnsEnabled` (بدون پرچم گسترده / Quick Add / SKU-WAC).
- حفظ `manufacturedPurchaseReceiveEnabled` و محدودیت‌های E2-A.
- توافق فروش اجرایی → تحویل کامل → درآمد/AR → COGS SID → وصول → برگشت فروش/خرید کامل → ابطال اجرایی E1.
- ACC-21: پیش‌نمایش مالیات‌شمول ≠ ملاحظات شناسایی‌شده.

## فیکسچرهای عددی E–M (حفظ‌شده)

| فیکسچر | نتیجهٔ کلیدی |
| --- | --- |
| E…M | همان literals پذیرفتهٔ طراحی (بدون تضعیف) |

## نتایج تأیید محلی (پس از residual)

| کلاس شواهد | نتیجه |
| --- | --- |
| B4 residual R1/R2 | **۷/۷ PASS** |
| B4 fixtures + integrity E–M | **۱۴/۱۴ PASS** |
| B3/B1/B2/E2-A regressions | PASS |
| Flutter کامل | **۸۸۸ PASS / ۱ SKIP** |
| Analyze | exit 0 / ۲۵ infos |
| E1-C5 Dart/PB aggregate+semantic | ۳۴/۳۴ |
| Exact hydration | ۳۴/۳۴ |
| Durable rejection | ۱۹ |
| Server corruption | ۱۳/۱۳ |
| Live outbox sync | PASS |
| PB manufactured fail-closed | ۹ HTTP 400 + ۲ کنترل مثبت legacy |
| Web release | SUCCESS |
| `TITAN-GOLD-REQUIREMENTS.csv` | byte-stable؛ InitialStatus ×۱۵۳ بدون تغییر |

## عدم‌ادعا / موکول

- بدون B5، E2-C، موتور حسابداری دوم، سیاست مالیات/ارز جدید.
- بدون SKU-WAC، Quick Add گسترده (Fixture P موکول)، transfer ساخته‌شده، redesign نهایی UI.
- ACC-20/21 OPEN؛ GATE-05/06 OPEN؛ P6-I1 OPEN؛ ECC FALLBACK.
- Draftهای #۱۹۸/#۱۹۹/#۲۰۰/#۲۰۱/#۲۰۲ Draft/unmerged.
- پذیرش بسته تا **بازبینی مستقل** انجام نشده است.

**Disposition نهایی این سند:** **E2-B4 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
