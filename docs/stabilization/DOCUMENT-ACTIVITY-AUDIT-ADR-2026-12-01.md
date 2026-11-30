# ADR — Document activity audit timeline (attribution slice B)

تاریخ: 2026-12-01  
وضعیت: **Proposed** (پیاده‌سازی day-1 روی شاخه continuum؛ Accept مالک برای تبلیغ عمومی)  
پیش‌نیاز: Attribution slice A (`updatedBy` + meta ایمیل/دستگاه)  
مرجع مرتبط: `DEVICE-ACTOR-ATTRIBUTION-ADR-2026-11-25.md`

## Context

بعد از stamp جزئیات (ثبت‌کننده / دستگاه / آخرین ویرایش)، مالک هنوز می‌خواهد
بفهمد «چه کسی چه کاری روی سند کرد» — نه فقط آخرین actor. نیاز به تایم‌لاین
کوتاه روی جزئیات معامله/تعهد است، بدون SIEM کامل.

## Decision drivers

1. Append-only برای create / update / complete / cancel.
2. هر رویداد: `actorUserId`, `deviceRef?`, `at`, `summary`, `kind`.
3. بدون شکستن lineage tip `1793604800` و بدون collection جدید روز۱.
4. حجم محدود برای بکاپ/سینک چنددستگاه.

## Options

| Option | Idea | Pros | Cons |
|--------|------|------|------|
| A | آرایهٔ capped داخل domain JSON سند (`activityLog`, max 40) | بدون migration؛ بکاپ V8+ حمل می‌کند | حجم روی ردیف؛ truncate قدیمی‌ها |
| B | Collection جدید `zar_document_events` زیر tip | جداسازی تمیز | migration + restore + CAS جدا |
| C | فقط derived از stampهای فعلی | صفر ذخیره | تاریخچهٔ چندمرحله‌ای نیست |

## Recommendation

**Option A (day-1):** `activityLog` اختیاری روی `ZarDeal` / `ZarSettlement`.

- کلاینت روی هر upsert موفق یک رویداد append می‌کند (cap ۴۰، newest-kept).
- سرور فقط structural validate می‌کند؛ omission برای کلاینت‌های قدیمی مجاز است.
- UI: بخش «فعالیت» در جزئیات معامله/تعهد (تایم‌لاین کوتاه، نه صفحهٔ جدا).

## Non-goals (روز۱)

- SIEM / export forensic / جستجوی سراسری رویدادها
- Immutable forensic chain با hash chaining
- Activity روی people یا cash entries

## Consequences

- بکاپ/restore باید `activityLog` را به‌صورت اختیاری بپذیرد.
- وقتی cap پر شود، قدیمی‌ترین رویدادها حذف می‌شوند — برای حسابرسی عملیاتی
  کافی است، برای forensic نه.
- Option B می‌تواند بعداً با Accept مالک و migration زیر tip جایگزین شود.

## Owner decision

باز — Proposed تا Accept صریح مالک برای advertise عمومی این قابلیت.
