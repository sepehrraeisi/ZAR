# ADR — Phone SMS OTP via Melipayamak (auth slice 1)

تاریخ: 2026-12-02  
وضعیت: **Accepted** (owner product lock in-session)

## Context

- Phone identity today: synthetic `p{digits}@phone.zar.local` + password
  (`zar_auth_identity.dart`); no SMS verification.
- Owner purchased Melipayamak account + economy package; wants phone
  signup/login without typing a password; email keeps password.
- Secrets must never enter git / APK / evidence.

## Decision

| Path | Behavior |
|---|---|
| Mobile | Phone → OTP SMS → session (signup + login). «فراموشی رمز» for phone = resend OTP. |
| Email | Unchanged: email + password + PocketBase password-reset mail. |

Transport: Melipayamak **pattern** REST  
`POST https://rest.payamak-panel.com/api/SendSMS/BaseServiceNumber`  
with env `ZAR_MELIPAYAMAK_USERNAME`, `ZAR_MELIPAYAMAK_API_KEY`,
`ZAR_MELIPAYAMAK_BODY_ID` on the VPS only.

Server routes (unauthenticated):

- `POST /api/zar/auth/otp/request` `{ phone }`
- `POST /api/zar/auth/otp/verify` `{ phone, code, displayName? }` → PB auth token

Challenges live in `zar_otp_challenges` (code **hashed**, TTL, attempts,
rate limits). Stub mode `ZAR_OTP_STUB=1` skips Melipayamak and uses a fixed
test code for disposable CI only.

## Non-goals

- Workspace invite SMS
- Email OTP / Voice OTP
- Client-side Melipayamak credentials

## Consequences

- Migration `1793604710` + hooks deploy after pattern `bodyId` approved and
  VPS env + IP allowlist set.
- Existing phone+password accounts can sign in via OTP (same phone field /
  synthetic email); password path remains for email only in the UI.
