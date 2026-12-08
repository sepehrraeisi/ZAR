# Accounting Foundation P1 — schema draft (NOT applied to production)

Collections (PocketBase pattern: `id`, `workspace`, `data` JSON, `revision`):

- `zar_accounts`
- `zar_accounting_events`
- `zar_journal_entries`
- `zar_physical_asset_movements`
- `zar_trade_obligations`
- `zar_accounting_audit`

Local Drift: mirror tables with `payload` text JSON (same as cash entries).

**Do not** place these into `server/pb_migrations/` until cutover ADR + owner OK.

Backup codec: bump domain backup version when enabling persistence; keep legacy sections intact.
