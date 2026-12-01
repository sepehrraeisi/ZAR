# Evidence — Invite privacy + pin switch + phone/email UX

تاریخ: 2026-12-01  
ADR: `WORKSPACE-ACTIVE-PIN-AND-INVITE-PRIVACY-ADR-2026-12-01.md`

## Shipped

- Login CTA: فقط «ساخت حساب جدید» در حالت ورود؛ لینک اشتباه «حساب دارید؟ وارد شوید» حذف شد
- Lookup: exact email / full phone؛ پاسخ ماسک
- Accept: `zarMembersSwitchPin` (دیگر `workspace_already_pinned` روی Accept)
- `GET /api/zar/workspace/mine` + `POST /api/zar/workspace/switch`
- Inbox دعوت: دیالوگ ورود + کارت تنظیمات + remount فوری بعد از Accept
- Auth: ایمیل یا موبایل (`p{digits}@phone.zar.local`)؛ resolve-identity
- Mail: `zar_mail.js` + welcome hook + invite notify (Postfix localhost)

## Tests

- `login_screen_test`, `zar_auth_identity_test`, auth gate signup CTA, account card

## Prod

- Backup `zar-20261201T102920Z` (off-site hash match)
- Hooks deployed: members + routes + `zar_mail.js` + `zar_auth_welcome.pb.js`
- Postflight: active / NRestarts=0 / loopback+external 200
- `POST /api/zar/auth/resolve-identity` empty → 400; `GET /api/zar/workspace/mine` unauth → 401
- Pending invite still present for `sepehr.raeisi@gmail.com` → accept with pin-switch after APK update
