# E2-B5 — گزارش‌گیری مصنوعات، پاریتی PocketBase و یکپارچه‌سازی

**وضعیت بسته:** **E2-B5 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**نه:** پذیرش محصولی، تکمیل کامل GLD-01…04 / RPT-14، فعال‌سازی تولید، SKU-WAC، پیکربندی مشترک صنعت روی سرور (E3)، ارتقای readiness رجیستری، استقرار تولید.

**شناسه‌های نیازمندی (هماهنگی فقط):** GLD-01، GLD-02، GLD-03، GLD-04، RPT-01…13، ACC/TX/SYS مرتبط — **ناقص تا شواهد مستقل بستهٔ بعدی / E3**.  
**ACC-20 / ACC-21:** همچنان **OPEN**.  
**GATE-05 محصولی / GATE-06 / P6-I1:** OPEN. **ECC:** FALLBACK.

## پایهٔ حکمرانی (immutable)

| نقش | SHA / شناسه دقیق |
| --- | --- |
| **E2-B4 HEAD بازبینی‌شدهٔ پذیرفته** | `62e4afa98ce6363d6baa078b393f11f242085ed5` |
| B4 eligibility | `269f92d092d15d399c41f0f8c50a23f6b6120d30` |
| B4 residual R1/R2 | `5edac303757b072605bf60c852d2650ca22684ab` |
| B4 baseline E–M | `787a7cea92c569428769df167a5c225ec0e46f26` |
| شاخهٔ B5 | `feature/e2b5-manufactured-reporting-parity` |
| Draft PR | [#203](https://github.com/sepehrraeisi/ZAR/pull/203) — Draft/unmerged؛ base B4 |
| پیاده‌سازی B5.1 گزارش | `3803f09…` |
| پیاده‌سازی B5.2 PocketBase | `6247b7a…` |
| پیاده‌سازی B5.3 Fixture P | `969740e…` |
| پیاده‌سازی B5.3 sync HTTP | `d1172ae…` |
| پیاده‌سازی B5.4 parity addendum | `e0b7993…` |
| اصلاح دروازهٔ Quick Add (snapshot الزامی) | `1a7d535618e3a95036bad7a6bb226f509dbe21ea` |
| بستن اسنادی + harden sync | `09860e29a417efca0abeaae18f6470e0e478824c` |
| **HEAD نهایی CI-tested (پنج چک SUCCESS)** | `09860e29a417efca0abeaae18f6470e0e478824c` |
| Phase A2 CI | `49761852883` |
| Supply Chain CI | `49761852843` |

پنج چک اجباری روی HEAD `09860e2…` SUCCESS. بستن اسنادی بعدی جایگزین این SHA نیست مگر CI مجدد.

## دامنهٔ B5 (DEV)

### B5.1 — گزارش canonical
- `ZarManufacturedReports`: داشبورد، موجودی/صندوق، سودآوری قطعه، تطبیق `inventory_gold = melted + manufactured`.
- بدون موتور گزارش دوم؛ قیمت تجاری از سود حسابداری جدا است.
- وضعیت incomplete/unavailable هنگام شواهد ناکافی یا لایهٔ غیر-SID.

### B5.2 — پشتیبانی مالی PocketBase
- مسیر یکتای قطعه B1–B4 روی موتور حسابداری موجود؛ flag DEV سرور (`ZAR_MANUFACTURED_FINANCIAL_DEV` / marker) — **نه** payload کلاینت.
- کاتالوگ/snapshot پایدار؛ rejectهای قبلی fail-closed حفظ شده‌اند.
- پیکربندی مشترک صنعت سرور = **E3** (این بسته ادعا نمی‌کند).

### B5.3 — Quick Add باریک + sync
- Fixture P: توافق+تحویل، ۲ رویداد، ۲ outbox، حمل ۵٬۰۰۰٬۰۰۰، AP ۵٬۰۰۰٬۰۰۰، نقد ۵۰٬۰۰۰٬۰۰۰؛ replay دقیق.
- پرچم گستردهٔ `manufacturedFinancialPostingEnabled` خاموش می‌ماند؛ Quick Add قطعه یکتا نیازمند `pricingSnapshotId`.
- sync واقعی: provisional → drain HTTP → snapshot → remap obligation → delivery → ack؛ reopen؛ replay؛ period-lock reject.
- زنجیرهٔ outbox بدون remap obligation محلی همچنان deferred (مستند شده).

### B5.4 — پاریتی manufactured جدا از C5 اصلی
- ۳۴ سناریوی E1-C5 **بدون تغییر**.
- addendum Dart مستقل (A–D، M، J/K، H، Q، فساد گزارش، five-path).
- aggregates سرور: حمل ۳۲٬۰۰۰٬۰۰۰ سپس درآمد ۳۵٬۰۰۰٬۰۰۰ / COGS ۳۲٬۰۰۰٬۰۰۰ / حمل ۰.
- مسیر کامل ۷رویدادی پیش‌پرداخت روی سرور = lite در PB؛ کامل در Dart.

## تأیید محلی (پیش از CI نهایی)

| کلاس شواهد | نتیجه |
| --- | --- |
| B5.1 reporting | ۳/۳ PASS |
| B5.4 Dart C5 addendum | ۱۰/۱۰ PASS |
| B5.3 Fixture P | PASS |
| B5 sync lab + Flutter roundtrip | PASS (`build/e2b5/sync-result.json`) |
| B5.2 PB support | PASS |
| B5.4 PB parity | PASS (rejects=3 aggregates=2) |
| PB fail-closed | ۹ reject + ۲ کنترل مثبت legacy |
| B4 ترکیبی | ۲۵/۲۵ PASS |
| B3/B1/B2/E2-A (industry+compound) | PASS |
| Analyze | exit 0 / ۲۵ infos |
| E1-C5 Dart/PB | ۳۴/۳۴ aggregate+semantic؛ sync PASS؛ rejection ۱۹ |
| Server corruption | ۱۳/۱۳ |
| Flutter کامل | **۹۰۷ PASS / ۱ SKIP** |
| Web debug | SUCCESS |
| پنج چک CI روی `09860e2…` | SUCCESS |

## اعداد مستقل حفظ‌شده

| فیکسچر | انتظار |
| --- | --- |
| A–D نهایی | pA ۱۲٫۸M؛ pB ۱۹٫۲M؛ mfg ۳۲M؛ melted ۲۰۰M؛ GL ۲۳۲M؛ نقد ۱۸M؛ AP ۰ |
| M | درآمد ۳۵M؛ COGS ۳۲M؛ GP ۳M؛ نقد ۵۳M؛ GL ۲۰۰M؛ GP قطعه pA ۲٫۲M / pB ۰٫۸M |
| J/K کامل | درآمد ۱۱M؛ هزینه ۹M؛ بازگشت SID ۹M؛ refund پرداخت → نقد ۵۰M |
| J/K جزئی ۴M | AR ۷M حذف؛ refund payable ۴M؛ SID ۹M؛ بدون refund خودکار نقد |
| H | درآمد ۱۸M؛ COGS ۱۰M؛ GP ۸M؛ پیش‌نمایش مالیات ۱٫۸M؛ ۱۹٫۸M تجاری؛ بدون GL مالیات |

## شکاف‌ها / موکول

- پیکربندی صنعت مشترک PocketBase → **E3**.
- remap زنجیره‌ای obligation در outbox چندفرمانه بدون snapshot میانی → deferred.
- SKU-WAC، custody acquisition، transfer manufactured، openingInventory → unsupported.
- RPT-14 UI نهایی، ACC-20/21، GATE-05/06، P6-I1 → OPEN.
- device force-stop / backup-v11 live drain SKIP → حل‌نشده مگر اجرای واقعی.
- readiness manufactured در FeatureRegistry ارتقا نیافته.

## عدم‌ادعا

- ≠ پذیرش محصولی / تجاری / تولید.
- GLD-01…04 و RPT کامل نشده‌اند.
- گزارش سرور مستقل ادعا نمی‌شود اگر خروجی از موتور Dart روی دادهٔ hydrate‌شده باشد.
- Draftهای #۱۹۸…#۲۰۳ Draft/unmerged.

**Disposition:** **E2-B5 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
