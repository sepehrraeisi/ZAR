# Evidence — Membership invite v2 (lookup + pending + profile)

تاریخ: 2026-12-01  
ADR: `WORKSPACE-MEMBERSHIP-INVITE-V2-ADR-2026-12-01.md` (**Accepted** defaults)  
شاخه: `feature/membership-invite-v2`

## Shipped

- Migrations below tip: `1793604707_users_profile_fields.js`, `1793604708_zar_workspace_invites.js`
- Routes: users lookup/profile; invites create/cancel/list/mine/accept/decline
- UI: clearer login signup CTA; account profile edit; members typeahead + green confirm + pending list; invitee banner
- Soft deferred still tracked in backlog §۵ (RC2 / period lock / transfer / invite-token)

## Tests

- Local: `flutter analyze`, focused widget/auth tests; CI flutter-checks + pocketbase-authorization Pass on #158
- Prod deploy of migrations/hooks: **Pass** 2026-12-01 — see `PROD-DEPLOY-4707-4708-INVITE-V2-EVIDENCE-2026-12-01.md`
- Device QA APK **20099** dual-phone home smoke Pass — `DEVICE-QA-APK-20099-DUAL-PHONE-EVIDENCE-2026-12-01.md`

## Non-goals day-1

- Invite token for unregistered emails
- Ownership transfer
