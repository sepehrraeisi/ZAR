# ADR — Persistent Accounting Core & Server Integrity (P2)

**Status:** Accepted for isolated development  
**Date:** 2026-12-05  
**Branch:** `feature/unified-accounting-foundation`  
**Base:** `adb6329`

## Decision

1. Persist accounting core in an **isolated SQLite** database (`ZarAccountingSqlite`), separate from operational Drift schema until cutover — clean schema, real SQL transactions, FKs/uniques/indexes.
2. Authoritative experimental route: `POST /api/zar/accounting/post` — economic command in, server-built effects, gated by `meta.zarAccountingFoundation` (off in production).
3. Canonical SHA-256 fingerprint (`acct-cmd-v1`) shared conceptually by Dart + JS.
4. Dual-write (`foundationEnabled && legacyTradeWritersActive`) hard-rejected.
5. Posted journals immutable except via reversal events.
6. Accounting outbox unit = whole event command (not partial journals).
7. Industry/experience prefs persisted in accounting SQLite tables (workspace vs user).
8. Backup/restore transactional with balance + duplicate-key validation before mutate.

## Non-goals (P3+)

Wire Quick Add / live deals to foundation; production cutover; full COGS/tax UI.
