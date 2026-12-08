# ADR — Accounting DB boundary (P2.1)

**Status:** Accepted for lab / pre-P3  
**Product:** Titan Gold  
**Date:** 2026-12-05

## Context

P2 introduced a dedicated SQLite file for the experimental accounting ledger
(`ZarAccountingSqlite`), separate from the operational Drift database
(people / deals / settlements / cashboxes).

## Why separate (for now)

1. **Isolation of an unfinished engine** — accounting schema, CAS, and
   restore rules are still experimental; a separate file prevents accidental
   corruption of production operational data during lab iterations.
2. **Different integrity model** — accounting needs multi-table atomic
   posting (event + journals + lines + movements + obligations + receipt)
   with explicit rollback hooks; Drift ops DB already has its own sync/outbox
   contracts.
3. **Dual-writer guard** — simultaneous writes from legacy cash paths and
   the new engine must be detectable; a separate store makes the guard
   cheaper to enforce in P2.

## Is it temporary?

**Yes, as a physical split.** The product principle remains:

> Titan Gold — One Application, One Accounting Core.

The long-term target is **one logical workspace truth** with a single
transaction boundary (or a proven 2PC / outbox saga). Physical co-location
(same SQLite file / attached DB / single PocketBase workspace collections)
is preferred once P3 cutover is designed.

## How entities relate today

| Entity | Store | Link |
|--------|-------|------|
| People / cashboxes / deals | Drift + PocketBase ops collections | IDs referenced by accounting payloads (`personId`, `cashboxId`) |
| Accounting events / journals / movements / obligations | Accounting SQLite + `zar_accounting_*` PB collections | `workspace_id` + foreign ids in JSON `data` |
| User industry / experience prefs | Accounting SQLite prefs tables (device/user scoped) | Not part of workspace financial backup |
| Sync | `ZarAccountingOutbox` rows in Drift outbox (`entityType=accounting_event`) | One compound command = one sync unit |

## Failure modes (two DBs)

If ops write succeeds and accounting write fails (or vice versa) before a
unified boundary exists:

- **Must not** silently invent economic nature.
- Prefer: ops row stays provisional / outbox pending; UI marks provisional;
  retry or explicit repair. Never report server-confirmed books for pending.

P2.1 does **not** claim cross-DB atomicity on device. Server-side posting
**is** atomic inside PocketBase `runInTransaction` for accounting effects.

## Backup / restore

- Accounting SQLite has its own backup export/restore with journal integrity
  checks.
- App-wide codec integration (`ZarDomainBackupCodec`) is **PARTIAL** in P2.1:
  contract drafted; full V9 merge + permission stripping for cross-user
  restore remains a gate before production cutover.
- Permissions and other users' prefs must never be elevated from an untrusted
  backup.

## Clean schema option

With no real customer data, a clean accounting schema (no legacy dual paths)
is acceptable for the experimental collections/migrations. Do **not** rewrite
the operational Drift schema in P2.1 without a separate owner decision.

## Decision

Keep the physical split through P2.1/P3 lab, document the saga risk, and
block production advertise until either:

1. single-DB / attached transaction boundary, or  
2. proven outbox saga with provisional UI + restore atomicity evidence.
