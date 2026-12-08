# ADR — Unified local DB boundary (P2.2)

**Status:** Accepted (lab)  
**Supersedes:** temporary dual-file note in P2.1 boundary ADR  
**Product:** Titan Gold

## Decision

One local SQLite connection hosts Drift operational tables and `zar_acct_*`
accounting tables (schema version **12**).

- Factories: `ZarAccountingSqlite.openUnifiedMemory` / `openUnifiedFile`
  share `sqlite3.Database` with `ZarLocalDatabase(NativeDatabase.opened(...))`.
- Accounting commits use `BEGIN IMMEDIATE` on that connection; nested
  ops+accounting evidence uses `alreadyInTransaction`.
- In-memory `ZarAccountingLedgerStore` is a cache; SQLite is source of truth
  via `hydrateInto` on repository reopen.

## Non-goals this phase

- No production VPS migration
- No P3 Quick Add cutover
- No second accounting engine
