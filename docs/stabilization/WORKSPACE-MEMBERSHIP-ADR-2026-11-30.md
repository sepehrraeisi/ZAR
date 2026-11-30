# ADR — workspace membership admin (add / invite / revoke)

تاریخ: 2026-11-30  
وضعیت: **Accepted** (owner soft-gate answers locked 2026-11-30; continuous product pass)  
مرجع: `PRODUCT-BACKLOG-POST-RC2-2026-11-30.md` §P1 membership

## Context

امروز هر کاربر یک workspace دارد که در bootstrap ساخته می‌شود و
`members` فقط از طریق مسیرهای قفل‌شدهٔ غیر Record-API قابل تغییر نیست
(عضویت immutable via Record API). برای مغازه‌ی چندنفره باید مالک بتواند
کاربر دوم را اضافه یا لغو کند — بدون اینکه device label جای ACL بنشیند
(ADR attribution جداست).

## Decision (پیشنهاد مهندسی)

### مدل نقش slice 1

| نقش | قدرت |
|---|---|
| `owner` | دعوت/لغو عضو، تغییر نام workspace، restore ابری |
| `member` | خواندن/نوشتن عملیاتی مثل امروز |

یک owner اولیه = سازنده‌ی bootstrap. انتقال owner خارج از slice 1.

### جریان دعوت

1. Owner ایمیل کاربر را وارد می‌کند (باید قبلاً در `users` ثبت‌نام کرده باشد
   — بدون ساخت حساب از روی دعوت در slice 1، تا spam/abuse کم شود).
2. سرور: endpoint اختصاصی مثلاً `/api/zar/workspace/members/add` با
   CAS روی `members` + receipt؛ Record API مستقیم همچنان ممنوع.
3. لغو: `/api/zar/workspace/members/remove` — نمی‌تواند آخرین owner را حذف کند.
4. UI: بخش حساب / پشتیبان → «اعضای workspace» با لیست ایمیل + نقش.

### قوانین سخت

- device label ≠ نقش
- عضویت فقط از طریق write hooks اختصاصی (مثل cash append)
- revoke فوری sessionهای عضو لغو‌شده در cold-start بعدی (token هنوز تا
  expire کار می‌کند مگر revoke لیست محلی — slice 2 برای blocklist)
- هیچ secret یا ایمیل مشتری در evidence عمومی

### خارج از slice 1

- دعوت با لینک/رمز یک‌بارمصرف برای کاربر جدید
- نقش‌های ریز (فقط‌خواندنی، فقط صندوق X)
- انتقال مالکیت / حذف workspace

## جواب‌های قفل‌شده مالک (۲۰۲۶-۱۱-۳۰)

1. **دعوت فقط کاربران ثبت‌نام‌شده:** بله برای slice 1 (بدون ساخت حساب از
   روی دعوت — abuse کمتر).
2. **چند owner:** خیر در slice 1؛ فقط یک `owner` (= سازنده bootstrap).
   انتقال مالکیت خارج از slice 1.
3. **قطع جلسه‌ی فوری پس از revoke:** نه در slice 1. کافی است cold-start /
   hydrate بعدی عضویت را چک کند و عضو لغو‌شده وارد نشود. blocklist /
   kill فوری = slice 2.

## Consequences

- migration کوچک برای فیلد نقش (یا نگه‌داشتن `members: string[]` و
  `owners: string[]` جدا)
- تست authz: member نمی‌تواند عضو اضافه کند؛ owner می‌تواند
- پیاده‌سازی slice 1 می‌تواند شروع شود: hooks add/remove + UI لیست اعضا
