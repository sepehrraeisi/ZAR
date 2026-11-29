# ADR — named multi-cashbox (operational tills)

تاریخ: 2026-11-30  
وضعیت: **Accepted for slice-1 shape** (owner answers locked)  
مرجع: `PRODUCT-BACKLOG-POST-RC2-2026-11-30.md`

## Context

امروز یک journal فیزیکی ضمنی روی `businessId` است (`ZarCashEntry`).
فروشگاه زنجیره‌ای/چندنقطه‌ای می‌خواهد چند صندوق نام‌دار داشته باشد
(مثلاً «تهران»، «اصفهان») و در سند بگوید خرید دلار از کدام صندوق بوده.

انتقال مستقیم صندوق→صندوق در روز اول لازم نیست (مالک).

## Decision

### Slice 1 (اولین اسلایس قابل‌کشتی)

1. موجودیت `ZarCashbox`: `{id, workspace, name, archived, createdAt, …}`
2. هر workspace حداقل یک صندوق پیش‌فرض «صندوق اصلی» (مهاجرت ردیف‌های
   قدیمی به همین id)
3. `ZarCashEntry.cashboxId` اجباری پس از migration
4. در UI ثبت دریافت/پرداخت/آورده/برداشت: انتخاب صندوق (پیش‌فرض = آخرین
   استفاده‌شده یا صندوق اصلی)
5. مانده و گزارش روزانه **per cashbox** + جمع کل workspace
6. **بدون** عملیات «انتقال بین صندوق» در slice 1

### Attribution روی اسناد عملیاتی

مالک: سند باید بتواند بگوید «خرید دلار از صندوق اصفهان / تهران».

در slice 1:

- ردیف‌های صندوق (`ZarCashEntry`) همیشه `cashboxId` دارند
- برای deal/settlement که به تحویل/وجه فیزیکی وصل می‌شوند: فیلد اختیاری
  `cashboxId` (یا پیوند از طریق cash entry مرتبط) تا در تاریخچه و
  صورت‌حساب نام صندوق دیده شود
- اگر کاربر صندوق انتخاب نکند → صندوق اصلی

جزئیات دقیق پیوند deal↔cashbox در spike UI قبل از migration نهایی قفل
می‌شود؛ اصل: نام صندوق روی سند قابل‌مشاهده و فیلترپذیر باشد.

### Later slices (عمداً عقب)

- انتقال append-only بین صندوق‌ها (دو ردیف متقابل)
- سقف سخت تعداد (فعلاً نرم‌افزاری معقول: ده‌ها، نه هزاران)
- نقش/ACL per-cashbox (وابسته به membership admin)

## Non-goals

- دفتر کل / بانک / چک / سرفصل حسابداری
- انبار کالا به‌جای صندوق فیزیکی

## Consequences

- Backup codec + cloud collections + restore validate باید `cashboxId` را
  بشناسند
- CAS cash append باید cashbox را در کلید دامنه در نظر بگیرد
- Device QA با دو صندوق نام‌دار روی یک workspace
