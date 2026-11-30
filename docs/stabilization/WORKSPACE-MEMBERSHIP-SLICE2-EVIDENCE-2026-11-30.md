# Workspace membership — slice 2 revoke enforcement (evidence)

Date: 2026-11-30  
ADR: `WORKSPACE-MEMBERSHIP-ADR-2026-11-30.md`  
Depends on slice 1 (`1793604706`) — **no new migration**.

## Scope

- Map PocketBase `403 Not a workspace member` → `ZarMembershipRevokedException`.
- Cloud writes/snapshot/epoch peek surface revoke; shell signs out (pin cleared
  via existing auth `_clear`).
- Online bootstrap clears stale workspace pin when `users.workspace` is empty
  after revoke unpin.
- Authz: after owner remove, invitee snapshot + upsert → 403.

## Out of scope

- Immediate server-side token kill / blocklist
- Ownership transfer
- Invite unregistered users
- Prod deploy of `1793604706` (still backup-gated)

## Tests

- `test/zar_membership_revoke_test.dart`
- `server/tests/pocketbase_authz_test.py` (revoked invitee 403s)
