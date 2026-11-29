# ADR — Offline cold-start + durable outbox (cloud path)

تاریخ: 2026-11-30  
وضعیت: **Accepted (owner product intent + engineering recommendation)**  
مرجع: `PRODUCT-BACKLOG-POST-RC2-2026-11-30.md` §P0؛ کد فعلی `ZarCloudShell`

## Context

مغازه‌دار ممکن است در زیرزمین/نقطهٔ کور کار کند: اینترنت ندارد، باید
اشخاص/معاملات/تعهدها را بزند، بعد بالا بیاید و با سرور سینک شود.

امروز در مسیر cloud اگر `bootstrap/resolve workspace` شبکه را نبیند، UI فقط
خطای «اتصال به سرور برقرار نشد» می‌دهد و اپ به خانه نمی‌رسد. کش محلی
رمزنگاری‌شده وجود دارد ولی برای cold-start cloud به‌عنوان source UI
استفاده نمی‌شود.

سرور همین الان CAS + idempotency روی `/api/zar/write/*` دارد — پایه‌ی درست
برای replay امن صف آفلاین.

## Decision

**نه فقط‌خواندنی.** حالت هدف: **offline-capable writes با outbox**، نه صرفاً
cache read-only.

دلیل فنی (در برابر فقط‌خواندن):

1. سناریوی مالک (کار زیرزمین → سینک بعدی) بدون صف نوشتن بی‌معناست.
2. فقط‌خواندن باز هم cold-start را حل می‌کند ولی محصول را نصف می‌کند و
   کاربر را به کاغذ برمی‌گرداند.
3. CAS/revision + idempotency key موجود، الگوی استاندارد outbox را ممکن
   می‌کند؛ last-write-wins خام ممنوع می‌ماند.

### معماری سه‌لایه

1. **Local store (Drift encrypted)** — تنها منبع UI؛ همیشه در دسترس
2. **Outbox** — لاگ بادوام دستورات تأییدنشده (نه cache)
3. **Sync engine** — با برگشت شبکه outbox را drain می‌کند؛ روی 409
   همان UX تازه‌سازی/conflict فعلی

### رفتار محصول

| حالت | رفتار |
|---|---|
| Online | مثل امروز؛ write مستقیم + به‌روز کردن local + revision |
| Offline / degraded | UI از آخرین snapshot محلی؛ write محلی + enqueue outbox؛ بنر فارسی «آفلاین — بعداً همگام می‌شود» |
| Back online | drain مرتب per-entity؛ idempotency key ثابت؛ 409 → conflict UX موجود |

### قوانین سخت

- Identity برای create روی دستگاه ساخته شود (UUID پایدار قبل از ACK سرور)
- Outbox row: `{id=idempotencyKey, entityType, entityId, op, payload, baseRevision, attempts}`
- ترتیب drain: per-`entityId`؛ backoff با jitter برای خطاهای گذرا
- خطای اعتبارسنجی دائمی: park + نمایش به کاربر (حلقهٔ بی‌نهایت ممنوع)
- Session Keystore: اگر توکن معتبر محلی باشد cold-start بدون شبکه مجاز است؛
  اگر توکن نیست → صفحهٔ ورود (نه خانهٔ خالی)
- Workspace id پین‌شده محلی برای bypass bootstrap شبکه در cold-start
- Restore ابری / multi-member destructive همچنان فقط آنلاین

### اسلایس‌های اجرا

1. Cold-start از آخرین snapshot محلی + بنر آفلاین (حتی بدون write)
2. Outbox برای people/deals/settlements upsert (مسیر CAS موجود)
3. Catalog + cash append در outbox
4. Device QA: airplane cold-start، صف، آنلاین‌شدن، conflict دو گوشی

## Consequences

- پیچیدگی sync و تست dual-device بیشتر می‌شود (قابل قبول در برابر P0)
- باید revision side-map و snapshot محلی بعد از هر ACK هم‌تراز بمانند
- تبلیغ multi-device و آفلاین هم‌زمان: conflict UX حیاتی‌تر می‌شود

## Non-goals (این ADR)

- CRDT / merge خودکار فیلد مالی
- کار بدون حساب ورود‌کرده
- «حالت مهمان» آفلاین کامل بدون workspace pin
