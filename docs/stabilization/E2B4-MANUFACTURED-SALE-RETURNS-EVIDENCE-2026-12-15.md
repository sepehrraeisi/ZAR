# E2-B4 — فروش مصنوعات، بهای تمام‌شده SID، تسویه و برگشت‌ها

**وضعیت بسته:** **E2-B4 — ACCEPTED — DEV SCOPE ONLY**  
**نه:** پذیرش محصولی، تکمیل کامل GLD-01/02/03/04 یا TX-14، فعال‌سازی تولید، SKU-WAC، Quick Add گسترده (موکول به B5 Fixture P)، استقرار تولید.

**شناسه‌های نیازمندی (هماهنگی فقط):** GLD-01، GLD-02، GLD-03، GLD-04، ACC-14…19 در محدودهٔ کاربرد، TX-03/04/05/06/13/14 — **ناقص تا شواهد مستقل بستهٔ بعدی**.  
**ACC-20 / ACC-21:** همچنان **OPEN**.  
**GATE-05 محصولی / GATE-06 / P6-I1:** OPEN. **ECC:** FALLBACK.

## SHAهای immutable پذیرفته‌شده

| نقش | SHA دقیق |
| --- | --- |
| **HEAD بازبینی‌شدهٔ پذیرفته (immutable)** | `62e4afa98ce6363d6baa078b393f11f242085ed5` |
| پیاده‌سازی eligibility (E2-A tradingAssets) | `269f92d092d15d399c41f0f8c50a23f6b6120d30` |
| HEAD شواهد eligibility | `ab3cafb19d7f12c8232d38dd15f3ebcb35b61d09` |
| پیاده‌سازی residual B4-R1/R2 | `5edac303757b072605bf60c852d2650ca22684ab` |
| پیاده‌سازی اولیه B4 (E–M) | `787a7cea92c569428769df167a5c225ec0e46f26` |
| Phase A2 CI (روی HEAD پذیرفته) | `49746634427` |
| Supply Chain CI (روی HEAD پذیرفته) | `49746634426` |
| HEAD بررسی‌شدهٔ B3 (immutable) | `f4fbbedee81d4672575351a70fd2ec72cf67e0be` |
| پیاده‌سازی پذیرفتهٔ B3 | `14bc4cefa6e12eb209500988bfb2ef2ae1458cd4` |
| Draft PR این بسته | [#202](https://github.com/sepehrraeisi/ZAR/pull/202) — Draft/unmerged؛ base `feature/e2b3-manufactured-purchase` |

پنج چک اجباری روی HEAD پذیرفتهٔ `62e4afa…` SUCCESS.  
بستن حکمرانی اسنادی پس از این HEAD به‌صورت جدا ثبت می‌شود و جایگزین SHA بازبینی‌شده نیست.

## دامنهٔ پذیرفته (DEV)

- پرچم باریک `manufacturedSaleReturnsEnabled` (بدون پرچم گسترده / readiness رجیستری).
- مرز کاربرد فروش: `postSaleAgreement` با binding اختیاری + session مجوز.
- واجدشرایطی فروش جدید: پیکربندی پایدار + فعالیت manufactured configured + عضویت صریح `mgold:piece:<id>` در `tradingAssets`.
- `gold:750` و visibility تاریخی مجوز معاملهٔ جدید نمی‌دهند؛ config/authority غایب fail-closed.
- تکمیل تعهدات موجود و replay دقیق پس از disable پشتیبانی می‌شود.
- COGS SID، تسویه، برگشت کامل قطعه یکتا، شمارنده‌های R2، فیکسچرهای E–M.

## تأیید پذیرفته

| کلاس شواهد | نتیجه |
| --- | --- |
| Flutter کامل | **۸۹۲ PASS / ۱ SKIP** |
| B4 E–M | **۱۴/۱۴** |
| B4 eligibility/residual | **۱۱/۱۱** |
| B4 ترکیبی | **۲۵/۲۵** |
| B3/B1/B2/E2-A | **۶۵/۶۵** |
| Analyze | exit 0 / ۲۵ infos |
| E1-C5 Dart/PB | ۳۴/۳۴ |
| Exact hydration | ۳۴/۳۴ |
| Durable rejection | ۱۹ |
| Server corruption | ۱۳/۱۳ |
| Live outbox sync | PASS |
| PB manufactured fail-closed | ۹ HTTP 400 + ۲ کنترل مثبت legacy |
| Web release | SUCCESS |
| `TITAN-GOLD-REQUIREMENTS.csv` | byte-stable؛ InitialStatus ×۱۵۳ بدون تغییر |

## عدم‌ادعا

- ≠ پذیرش محصولی / تجاری / تولید.
- GLD-01/02/03/04 و TX-14 کامل نشده‌اند.
- Fixture P / Quick Add manufactured / parity سرور manufactured / گزارش تخصصی manufactured → **E2-B5** (بستهٔ جدا).
- ACC-20/21 OPEN؛ GATE-05/06 OPEN؛ P6-I1 OPEN؛ ECC FALLBACK.
- Draftهای #۱۹۸/#۱۹۹/#۲۰۰/#۲۰۱/#۲۰۲ Draft/unmerged.

**Disposition نهایی:** **E2-B4 — ACCEPTED — DEV SCOPE ONLY**
