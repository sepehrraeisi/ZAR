# ADR — Active workspace pin + invite privacy + phone/email identity

تاریخ: 2026-12-01  
وضعیت: **Accepted** (defaults قفل‌شده در continuum مالک)  
مرتبط: `WORKSPACE-MEMBERSHIP-INVITE-V2-ADR-2026-12-01.md`

## Context

پس از invite v2 روی prod مشخص شد:

1. CTA ورود گیج‌کننده بود («حساب دارید؟ وارد شوید» در حالت login به signup می‌رفت)
2. Lookup با prefix، ایمیل/موبایل کامل را لو می‌داد
3. Accept با pin قبلی شخصی → `workspace_already_pinned`
4. Inbox دعوت فقط یک‌بار و پنهان بود
5. مالک می‌خواهد ثبت‌نام با موبایل یا ایمیل + اعلان ایمیل

## Decision

- **CTA:** login = فرم + «ساخت حساب جدید»؛ signup = «قبلاً حساب ساخته‌اید؟ وارد شوید»
- **Lookup:** فقط ایمیل exact یا موبایل کامل (≥۱۰ رقم نرمال)؛ خروجی ماسک؛ بدون جستجوی نام
- **Pin:** `users.workspace` = فضای **فعال**؛ عضویت چندتایی در `members` می‌ماند؛ Accept/Switch پین را عوض می‌کند
- **Auth day-1:** موبایل یا ایمیل + رمز؛ هویت موبایل = `p{digits}@phone.zar.local` + فیلد `phone`؛ بدون SMS OTP
- **Mail:** welcome بعد از create کاربر + notify بعد از createInvite از Postfix محلی؛ fail = silent

## Non-goals

- SMS OTP
- Invite token برای ثبت‌نام‌نشده
- Ownership transfer
