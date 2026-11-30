# ADR — Workspace membership invite v2 (secure lookup + pending accept + profile)

تاریخ: 2026-12-01  
وضعیت: **Accepted** (پیاده‌سازی day-1 روی continuum مالک؛ defaults حرفه‌ای قفل شد)  
پیش‌نیاز: Membership slice 1–2 (`WORKSPACE-MEMBERSHIP-ADR-2026-11-30.md`)  
مرجع backlog: `PRODUCT-BACKLOG-POST-RC2-2026-11-30.md` §۵

## Context

Slice 1 فقط add فوری با ایمیل دقیق داشت. مالک می‌خواهد:

1. ساجست امن روی کاربران ثبت‌نام‌شده (بدون dump کل فهرست)
2. دعوت **pending** تا طرف Accept کند (+ تاریخ / لغو)
3. پروفایل قابل‌جستجو (نام / موبایل) در هاب تنظیمات
4. ثبت‌نام روی صفحه ورود واضح‌تر دیده شود

## Decision

### پروفایل روی `users`

- فیلدهای اختیاری: `displayName` (text ≤80)، `phone` (text ≤20، ارقام نرمال)
- لاگین همچنان **email + password**
- ویرایش از بخش حساب در «تنظیمات و داده‌ها»
- Signup می‌تواند `displayName` اختیاری بفرستد

### Lookup امن (owner-only)

- `GET /api/zar/users/lookup?q=` با `q` حداقل ۳ نویسه پس از trim
- جستجو روی `email` / `displayName` / `phone` (prefix / contains محدود)
- حداکثر ۵ نتیجه؛ بدون صفحه‌بندی عمومی
- Rate-limit نرم در hook (مثلاً رد درخواست‌های خیلی پرتکرار در همان ثانیه — best-effort)
- خروجی: `{ userId, email, displayName?, phone? }` — هرگز لیست کامل users

### دعوت pending

Collection جدید `zar_workspace_invites` (migration زیر tip `1793604800`):

| فیلد | معنی |
|---|---|
| `workspace` | relation |
| `invitee` | relation → users |
| `invitedBy` | relation → users |
| `status` | `pending` / `accepted` / `cancelled` / `declined` |
| `created` | PB system |
| `respondedAt` | date اختیاری |

Routes:

- `POST /api/zar/workspace/invites/create` — owner؛ body `{ workspaceId, inviteeUserId, expectedEpoch?, idempotencyKey }`
- `POST /api/zar/workspace/invites/cancel` — owner؛ pending فقط
- `GET /api/zar/workspace/invites/list?workspaceId=` — owner می‌بیند pendingهای workspace
- `GET /api/zar/workspace/invites/mine` — دعوت‌های pending برای کاربر جاری
- `POST /api/zar/workspace/invites/accept` / `decline` — فقط invitee

Accept: همان invariants add فعلی (append members + pin + epoch CAS + receipt).

UI مالک: typeahead → انتخاب صریح (+ تیک سبز) → ارسال دعوت — **نه** add فوری از ایمیل آزاد.  
مسیر `members/add` برای سازگاری سرور می‌ماند اما UI جدید فقط invite می‌زند.

### کاربر ثبت‌نام‌نشده

روز۱: «یافت نشد» + راهنما برای ثبت‌نام در اپ. **بدون** ساخت حساب از دعوت.

### ثبت‌نام UI

CTA ساخت حساب هم‌سطح ورود روی `LoginScreen` (feature از قبل موجود بود).

## Non-goals (روز۱)

- Invite token / لینک برای ایمیل خارج از `users`
- Ownership transfer / multi-owner
- SMS OTP / لاگین با موبایل
- Kill فوری توکن پس از revoke (slice 2 قبلی کافی است)

## Consequences

- دو migration زیر tip: profile fields + invites collection
- تست authz برای lookup/invite/accept
- Evidence + Device QA؛ deploy prod با backup + owner ok
