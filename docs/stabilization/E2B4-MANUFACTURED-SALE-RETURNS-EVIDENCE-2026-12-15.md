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
| HEAD بازبینی‌شدهٔ قبلی (هدف residual R1/R2) | `d8257bed2d5c63312cb6900d5993193e76747d8a` |
| پیاده‌سازی residual B4-R1/R2 | `5edac303757b072605bf60c852d2650ca22684ab` |
| HEAD شواهد residual (docs) | `91feecf32519745db8dda4a459b6218697169a47` |
| پیاده‌سازی بستن واجدشرایطی محلی (eligibility) | `269f92d092d15d399c41f0f8c50a23f6b6120d30` |
| HEAD شواهد eligibility (docs tip با CI سبز) | `ab3cafb19d7f12c8232d38dd15f3ebcb35b61d09` |
| Phase A2 CI (روی `ab3cafb…`) | `49745717274` |
| Supply Chain CI (روی `ab3cafb…`) | `49745717513` |
| HEAD بررسی‌شدهٔ B3 (immutable) | `f4fbbedee81d4672575351a70fd2ec72cf67e0be` |
| پیاده‌سازی پذیرفتهٔ B3 | `14bc4cefa6e12eb209500988bfb2ef2ae1458cd4` |
| Draft PR پایه | [#201](https://github.com/sepehrraeisi/ZAR/pull/201) — Draft/unmerged |
| Draft PR این بسته | [#202](https://github.com/sepehrraeisi/ZAR/pull/202) — Draft/unmerged؛ base `feature/e2b3-manufactured-purchase` |

پنج چک اجباری روی `ab3cafb…` SUCCESS. پذیرش بسته همچنان **معلق بازبینی مستقل** است.

## بستن واجدشرایطی محلی (Final Local Eligibility Closure)

**تصمیم بازبینی مستقل روی شواهد `91feecf…` / residual `5edac30…`:**  
E2-B4 — **NOT ACCEPTED — LOCAL ELIGIBILITY CLOSURE ONLY** (تک باگ کارکردی باقیمانده).

### باگ بسته
`denyIfManufacturedDevSaleNotConfigured` فقط فعالیت configured را می‌سنجید، `caps.tradingAssets` را نادیده می‌گرفت، و با `caps == null` موفقیت برمی‌گرداند. هلپر تست فقط `gold:750` را enable می‌کرد ولی فروش `mgold:piece:*` قبول می‌شد. تست disable فعالیت manufactured را حذف می‌کرد نه دارایی را.

### اصلاح باریک (بدون بازگشایی اجزای مالی تأییدشده)
- پیکربندی پایدار الزامی؛ فعالیت manufactured configured الزامی.
- عضویت صریح هویت قطعه در `tradingAssets` (`mgold:piece:<id>`) — نه `gold:750`، نه visibility تاریخی، نه readiness رجیستری.
- پیکربندی غایب / خراب / در دسترس‌نبودن و مرجع کاربرد غایب → fail-closed برای فروش جدید manufactured از مسیر application.
- مسیرهای legacy پذیرفته (دارایی‌های قبلی بدون manufactured B4) حفظ شدند.
- replay دقیق توافق پذیرفته پس از disable بدون جهش اقتصادی؛ payload تغییرکرده conflict؛ بازفعال‌سازی از مسیر پیکربندی مجاز.

### نگاشت باریک واجدشرایطی قطعه یکتا
واجدشرایطی معاملهٔ جدید برای قطعهٔ یکتا = عضویت کلید دقیق در `ZarEnabledTradingAssets` پایدار. `disableAssetForNewTrading` همان قرارداد E2-A است و پس از disable، فروش جدید همان قطعه رد می‌شود در حالی که فعالیت manufactured configured باقی می‌ماند.

### رگرسیون اجباری A–E (SQLite واقعی + دستورات مجاز)
| مورد | نتیجه |
| --- | --- |
| A — دارایی صریح واجدشرایط | فروش application موفق |
| B — disable دارایی، فعالیت configured | رد فروش جدید؛ برابری پایدار |
| C — config غایب/خراب/authority غایب | رد بدون جهش مالی؛ legacy آب‌شده حفظ |
| D — پس از disable: تحویل/وصول/برگشت موجود | فروش جدید رد؛ تکمیل تعهدات موجود موفق |
| E — replay / conflict / re-enable | replay دقیق؛ conflict؛ فروش جدید پس از بازفعال‌سازی |

فیکسچرهای E–M و شمارنده‌های R2 حفظ شدند. اجزای مالی تأییدشدهٔ residual بازنویسی نشدند.

## بستن باقیماندهٔ هدفمند B4-R1 / B4-R2 (حفظ‌شده)

### B4-R1 — مرز کاربرد فروش
- `ZarFinancialCommands.postSaleAgreement` پارامترهای binding و session مجوز را forward می‌کند.
- پرچم B4 به‌تنهایی محدودیت melted-only / disabled را دور نمی‌زند.
- readiness رجیستری ارتقا نمی‌یابد؛ Quick Add / SKU-WAC همچنان رد.

### B4-R2 — یکپارچگی برگشت قطعه یکتا + SID در تحویل
- رد برگشت جزئی/تکراری قبل از جهش؛ مکان برگشت = تحویل اصلی؛ SID فقط specific_identification.
- شمارنده‌های R2-A…D + برگشت پس از وصول جزئی (AR۷M حذف، refund payable ۴M).

## دامنهٔ تحویل‌شده (DEV)

- پرچم باریک `manufacturedSaleReturnsEnabled` (بدون پرچم گسترده / Quick Add / SKU-WAC).
- حفظ `manufacturedPurchaseReceiveEnabled` و محدودیت‌های E2-A (configured / readiness / tradingAssets / historical / obligations / auth).
- توافق فروش اجرایی → تحویل کامل → درآمد/AR → COGS SID → وصول → برگشت فروش/خرید کامل.
- ACC-21: پیش‌نمایش مالیات‌شمول ≠ ملاحظات شناسایی‌شده.

## فیکسچرهای عددی E–M (حفظ‌شده)

| فیکسچر | نتیجهٔ کلیدی |
| --- | --- |
| E…M | همان literals پذیرفتهٔ طراحی (بدون تضعیف) |

## نتایج تأیید محلی (پس از eligibility closure)

| کلاس شواهد | نتیجه |
| --- | --- |
| B4 eligibility A–E + gate + R2 | **۱۱/۱۱ PASS** |
| B4 fixtures + integrity E–M | **۱۴/۱۴ PASS** |
| B4 combined (E–M + residual) | **۲۵/۲۵ PASS** |
| B3/B1/B2/E2-A regressions | **۶۵/۶۵ PASS** |
| Flutter کامل | **۸۹۲ PASS / ۱ SKIP** |
| Analyze | exit 0 / ۲۵ infos |
| E1-C5 Dart aggregate+semantic | ۳۴/۳۴ |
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
