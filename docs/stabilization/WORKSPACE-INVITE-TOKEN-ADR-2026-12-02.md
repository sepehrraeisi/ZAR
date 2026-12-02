# ADR — Invite token for unregistered emails (invite v3)

تاریخ: 2026-12-02  
وضعیت: **Proposed — owner defaults needed before migrate**

## Context

- Invite v2 (registered users) shipped: lookup → pending → accept/decline
  (`WORKSPACE-MEMBERSHIP-INVITE-V2-ADR-2026-12-01.md`, prod `4707`/`4708`/`4709`).
- Unregistered emails today dead-end with «کاربری یافت نشد».
- Backlog §۵: invite-token deferred after invite v2 soak; RC2 now closed Pass.

## Proposed day-1 shape

1. Owner enters email when lookup misses → **دعوت با ایمیل**.
2. Server creates pending invite with `inviteeEmail` + `tokenHash` (SHA-256 of
   32-byte secret) + `expiresAt` (default **14 days**); `invitee` relation
   optional until claim.
3. Mail (Postfix via `zar_mail.js`) sends workspace name + **opaque code**
   (no deep link required for slice 1).
4. After signup/login, invitee pastes code → `POST …/invites/claim` (auth);
   claim succeeds only if auth email matches invited email (normalized).
5. Claim attaches `invitee` = current user; existing **accept** path then
   adds membership + active-pin switch (reuse v2).

## Non-goals (slice 1)

- Phone-only / SMS invite (SMS OTP is separate backlog #7)
- Unauthenticated invite preview
- Deep links / App Links
- Ownership transfer

## Decision needed from owner

- TTL 14d OK?
- Code-in-email (not URL) OK for Android slice 1?
- Auto-accept after claim, or still require Accept dialog?

## Next after Accept

Migration `179360471x` (below tip `1793604800`) + hooks + Flutter CTA + claim
UI + disposable authz suite + evidence + guarded prod deploy.