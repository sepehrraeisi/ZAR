# E2-B4 — فروش مصنوعات، بهای تمام‌شده SID، تسویه و برگشت‌ها

**وضعیت بسته:** **E2-B4 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**نه:** پذیرش محصولی، تکمیل کامل GLD-01/02/03/04 یا TX-14، فعال‌سازی B5، SKU-WAC، Quick Add گسترده، استقرار تولید.

**شناسه‌های نیازمندی (هماهنگی فقط):** GLD-01، GLD-02، GLD-03، GLD-04، ACC-14…19 در محدودهٔ کاربرد، TX-03/04/05/06/13/14 — **ناقص تا شواهد مستقل**.  
**ACC-20 / ACC-21:** همچنان **OPEN**.  
**GATE-05 محصولی / GATE-06 / P6-I1:** OPEN. **ECC:** FALLBACK.

## SHAهای مبنا و پیاده‌سازی

| نقش | SHA دقیق |
| --- | --- |
| مبنا (پذیرش حکمرانی B3) | `4e5baf4…` (روی پذیرفته‌شدهٔ B3) |
| پیاده‌سازی B4 (کد + تست) | `787a7cea92c569428769df167a5c225ec0e46f26` |
| HEAD با پنج چک CI سبز (اسناد+کد پیش از پین نهایی) | `aee46dca08478d21fb48b67db673875f21edc3b6` |
| HEAD بررسی‌شدهٔ B3 (immutable) | `f4fbbedee81d4672575351a70fd2ec72cf67e0be` |
| پیاده‌سازی پذیرفتهٔ B3 | `14bc4cefa6e12eb209500988bfb2ef2ae1458cd4` |
| Draft PR پایه | [#201](https://github.com/sepehrraeisi/ZAR/pull/201) — Draft/unmerged |
| Draft PR این بسته | [#202](https://github.com/sepehrraeisi/ZAR/pull/202) — Draft/unmerged؛ base `feature/e2b3-manufactured-purchase` |
| Phase A2 CI | `49541032555` (flutter-checks + pocketbase-authorization SUCCESS) |
| Supply Chain CI | `49541032418` (secrets-scan + dependency-sbom SUCCESS) |
| GitGuardian | SUCCESS روی همان HEAD |

پنج چک اجباری روی `aee46dc…` SUCCESS. SHA پیاده‌سازی `787a7ce…` جدا از پین اسناد نگه داشته می‌شود. پذیرش بسته همچنان **معلق بازبینی مستقل** است.

## دامنهٔ تحویل‌شده (DEV)

- پرچم باریک `manufacturedSaleReturnsEnabled` (بدون روشن کردن پرچم گستردهٔ مالی مصنوعات / Quick Add / SKU-WAC).
- حفظ `manufacturedPurchaseReceiveEnabled` و محدودیت‌های E2-A.
- توافق فروش اجرایی → تحویل کامل قطعهٔ یکتا → شناسایی درآمد و AR → تخلیهٔ بهای SID واقعی → وصول → برگشت فروش کامل → برگشت خرید کامل → ابطال اجرایی تحت قواعد E1.
- اتصال فروش به کاتالوگ B1، اسنپ‌شات B2، مالکیت/مکان، لایهٔ SID و هویت معاملهٔ یکتا.
- COGS = بهای حمل واقعی همان قطعه (نه نرخ بازار، نه markup، نه WAC آب‌شده، نه قطعهٔ دیگر).
- ACC-21: پیش‌نمایش مالیات‌شمول ≠ ملاحظات شناسایی‌شده؛ بدون پست GL مالیات.

## فیکسچرهای عددی E–M (مستقل مورد انتظار = مشاهده‌شده)

| فیکسچر | نتیجهٔ کلیدی مشاهده‌شده |
| --- | --- |
| E فروش pA | COGS 12.8M؛ GP0؛ نقد 30.8M؛ موجودی باقی pB 19.2M؛ AR0؛ +۳ رویداد/outbox |
| F اجرت ثابت | درآمد 16M؛ COGS 15M؛ GP 1M؛ نقد 66M |
| G اجرت درصدی | درآمد 22M؛ COGS 18M؛ GP 4M؛ نقد 72M |
| H تخفیف/مالیات فرضی | درآمد شناسایی ۱۸M (نه ۱۹.۸M)؛ COGS 10M؛ GP 8M؛ نقد 68M؛ مالیات GL صفر |
| I SID نابرابر | فروش فقط لایهٔ ۱۰M؛ قطعهٔ ۱۴M دست‌نخورده؛ GP0 |
| J نسیه + وصول | پس از تحویل نقد ۵۰M / AR ۱۱M؛ پس از وصول نقد ۶۱M / AR0 بدون درآمد تکراری |
| K برگشت پس از وصول | بازگردانی موجودی ۹M؛ sales returns ۱۱M؛ refund payable؛ سپس پرداخت صریح → نقد ۵۰M |
| L ابطال / برگشت خرید | L-cancel اجرایی؛ L-unpaid AP۷M پاک؛ L-paid AR تأمین‌کننده سپس وصول ۴۳M→۵۰M |
| M دو فروش | درآمد ۳۵M؛ COGS ۳۲M؛ GP ۳M؛ نقد ۵۳M؛ موجودی مصنوع ۰؛ لایهٔ آب‌شده ۲۰۰M؛ +۶ رویداد/outbox |

بذر قطعات از مسیرهای پذیرفتهٔ B3 (تحصیل پرداخت‌شده)؛ رویدادهای بذر از شمارش lifecycle فروش جدا شده‌اند.

## یکپارچگی / انزوا

- رد فروش کسری، مکان اشتباه، فروش تکراری، پیش‌نمایش مالیات‌شمول به‌عنوان درآمد.
- پرچم فقط‌خرید: فروش جدید رد؛ opening/transfer مصنوع همچنان رد.
- replay ایدمپوتنت + تعارض payload تغییر‌یافته؛ outbox pending واقعی.
- انزوای workspace غیرمرتبط + رد قفل دوره.
- reopen دیسک پس از فروش+برگشت؛ rollback اتمی `before_commit`.
- Fixture P (Quick Add) **عمداً پیاده‌نشده** — وابسته به یکپارچه‌سازی بعدی؛ پرچم گسترده خاموش.

## نتایج تأیید محلی (پیش از/همراه CI)

| کلاس شواهد | نتیجه |
| --- | --- |
| B4 fixtures + integrity | **۱۴/۱۴ PASS** |
| B3 regression (اصلی+باقیمانده) | **۱۲/۱۲ PASS** |
| B1 + B2 + E2-A | PASS |
| Flutter کامل | **۸۸۱ PASS / ۱ SKIP** |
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
- بدون SKU-WAC، Quick Add گسترده، redesign نهایی UI.
- بدون ادعای parity متقابل manufactured روی PocketBase یا drain موفق outbox مصنوعات.
- ACC-20/21 OPEN؛ GATE-05/06 OPEN؛ P6-I1 OPEN؛ ECC FALLBACK.
- Draftهای #۱۹۸/#۱۹۹/#۲۰۰/#۲۰۱ Draft/unmerged می‌مانند.
- پذیرش این بسته تا **بازبینی مستقل** انجام نشده است.

**Disposition نهایی این سند:** **E2-B4 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
