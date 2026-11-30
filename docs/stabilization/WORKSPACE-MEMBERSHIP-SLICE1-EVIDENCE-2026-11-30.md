# Workspace membership admin — slice 1 evidence

Date: 2026-11-30  
ADR: `WORKSPACE-MEMBERSHIP-ADR-2026-11-30.md` (**Accepted**)  
Branch: `feature/workspace-membership-slice1`

## Scope shipped

- Migration `1793604706_workspace_owners.js` (below lineage top `1793604800`): `owners`
  relation (single select), backfill from `ws{userId}` heuristic, extend locked
  workspace `updateRule` to forbid Record API `owners` edits.
- Lineage top `1793604800_transactional_restore.js`: locked rule also blocks
  `owners` on fresh installs.
- Hooks: `GET /api/zar/workspace/members/list`,
  `POST /api/zar/workspace/members/add`,
  `POST /api/zar/workspace/members/remove` — owner-only, pre-registered email,
  epoch CAS + `zar_write_receipts`, cannot remove last owner; pins/unpins
  `users.workspace` on add/remove.
- Bootstrap sets `owners: [creator]` on new workspaces.
- Client: backup/account section «اعضای فضای کاری» via `ZarWorkspaceMembershipClient`.
- Authz tests extended in `server/tests/pocketbase_authz_test.py`.

## Product locks (owner 2026-11-30)

- Invite only users already in `users`.
- Single owner; no ownership transfer in slice 1.
- No immediate session kill after revoke (cold-start membership check).

## Validation

| Check | Result |
|---|---|
| `flutter analyze --no-fatal-infos` | Pass (1 pre-existing info in unrelated test) |
| `flutter test` | Pass (446) |
| `pocketbase_authz_test.py` | Pass (PB 0.40.4 `.tmp-ops2/pocketbase.exe`) |
| `pocketbase_migration_lineage_test.py` | Pass |

## Deploy note

Production deploy of `1793604706` still requires guarded backup → off-site →
`migrate up` → postflight (no prod changes in this PR).