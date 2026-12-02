# ADR — Period lock + reversal-only correction (ZAR-DATA-008 remainder)

تاریخ: 2026-11-25  
وضعیت: **Owner Accepted (2026-12-02)** — decisions locked; implementation on
`feat/period-lock-owner-void`.

### Status 2026-12-02 (evening)

| Question | Decision |
|---|---|
| Period + reversal-only correction | **Accept** |
| Who may lock a period | **Owner only** |
| Retention of reversed originals | **Keep** |
| «پاک کردن سند» | Cancel for open/active; reversal for posted/completed; **never** hard-delete; owner only |

## Context

- Terminal deal/settlement status cannot leave `completed`/`cancelled`
  (`lifecycle_locked`).
- Field freeze: only `note` / `updatedAt` mutable on terminal rows
  (`terminal_field_locked`).
- Server denies hard-delete on people/deals/settlements/catalog.
- Cash is append-only (reversal rows already exist).

## Model (Accepted)

1. **Period** — workspace-scoped `{id, label, startsAt, endsAt, lockedAt,
   lockedBy}`. While locked, create/update of deals/settlements/cash whose
   business timestamp falls inside the period → `409 period_locked`, except
   note-only on already-terminal rows.
2. **Reversal** — new deal/settlement/cash row with `reversesId`; amounts
   negated; original stays immutable. UI: «برگشت» / «پاک کردن».
3. **Unlock** — ops/migration only (no shopkeeper unlock). Lock: owner only.
4. **Open/active void** — owner sets status `cancelled` (blocked inside a
   locked period by `period_locked`; use reversal after lock).

## Out of scope

- Full GL / tax / P&L
- Automatic fiscal calendar
- Hard-delete of domain rows
