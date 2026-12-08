# Titan Gold P4 — Review Deliverables

**Date:** 2026-12-06  
**Worktree:** `ZAR-accounting-foundation`  
**Flutter regression:** **604 passed / 0 failed**  
**Commercial-ready:** **NO**  
**Production deploy:** **NOT DONE** (stop condition honored)

## A. Exact files changed (primary)

- `lib/main.dart` — unified persistent DB open + inject accounting
- `lib/data/local/zar_unified_local_open.dart` (new)
- `lib/data/local/zar_unified_local_bundle.dart` (new)
- `lib/data/local/zar_accounting_sqlite.dart` — cost persist/hydrate/restore
- `lib/data/local/zar_persistent_accounting_repository.dart` — `runAtomic`
- `lib/domain/accounting/zar_posting_receipt.dart` — costLayersUpserted
- `lib/domain/accounting/zar_cost_basis.dart` — residual proportion + COGS scale
- `lib/domain/accounting/zar_trade_obligation.dart` — allocatedConsiderationToman
- `lib/domain/accounting/zar_post_accounting_event.dart` — settle buy, advances, transfer multi-asset, cashbox sale guard
- `lib/domain/accounting/zar_quick_add_canonical_bridge.dart` — explicit fulfillment + atomic compound
- `lib/domain/accounting/zar_canonical_live_writer.dart` — runAtomic + multi-asset transfer
- `lib/domain/accounting/zar_canonical_cash_projector.dart` (new)
- `lib/domain/accounting/zar_canonical_customer_balance.dart` (new)
- `lib/repository_phase_a2_app_v2.dart` — persistent core, dates, grams, UI projectors
- `lib/features/auth/zar_cloud_shell.dart` — accountingDb wire
- `lib/features/editors/confirmed_quick_add_sheet.dart` — stable operationIdentity
- `lib/app_core.dart` — QuickAddDraft.operationIdentity
- `server/pb_hooks/zar_accounting.js` — authoritative buy delivery; reject incomplete sale
- `server/pb_hooks/zar_accounting_math.js` — proportional consideration
- Tests: `test/accounting/zar_accounting_p4_*.dart`

## B. Persistent shell database

`openZarUnifiedLocalForDevice()` opens one SQLite file (encrypted on Android release). Injected as `accountingDb` into the real shell. `memory()` only when injection absent (widget/lab).

## C. Atomic compound posting

`ZarPersistentAccountingRepository.runAtomic` — single `BEGIN IMMEDIATE` for trade+delivery/prepay. Stable `operationIdentity` on Quick Add retries.

## D. Cost basis persistence

Committed in same receipt transaction; hydrated on reopen; backup/restore includes `zar_acct_cost_basis`. WAC restart test asserts durable remaining 120g / carrying 1.28B / COGS 320M / GP 70M.

## E. Independent review findings

| Finding | Status |
|---|---|
| Shell memory() DB | Fixed (unified open) |
| Cost basis not durable | Fixed |
| Cash purchase ignore settle | Fixed |
| Delivery from payment | Fixed |
| Rounding residual | Fixed |
| Advances double-count | Fixed (prepay does not cut executory) |
| Compound non-atomic | Fixed (accounting compound) |
| PB delivery PARTIAL | Buy recognition added; sale without COGS rejected |
| Unified cashbox/customer | Foundation mode projectors wired |
| Effective date / mithqal | Fixed in shell bridge path |
| Real outbox E2E | **REMAINING** |
| Ops+acct one SQLite txn | **PARTIAL** (stable id; ops save still separate) |
| Full sale COGS on PB | **REMAINING** |
| CashboxScreen legacy store | **PARTIAL** |
| UI screenshots device | **NOT EXECUTED** |

## F–I. Server / parity / cashbox / customer

- PB buy delivery posts inventory+AP (+ optional settle).
- PB owned sale without cost basis → explicit reject.
- Multi-cashbox gold+TOMAN transfer test Pass; wrong-cashbox sale blocked.
- Customer balances from canonical obligations in foundation mode.

## J. Legacy retirement map

| Path | Foundation mode |
|---|---|
| ZarCashProjector (home) | Replaced by ZarCanonicalCashProjector |
| balanceFor (people) | Replaced by ZarCanonicalCustomerBalance |
| Commercial inventory | Redirects to cashbox |
| Coin Quick Add | Rejected (no silent legacy bypass) |
| CashboxScreen(_store) | Still present — finish in follow-up |

## K–M. Offline / backup / screenshots

- Offline app E2E: **NOT EXECUTED** (no device process-kill harness this slice)
- Backup/restore cost+WAC: covered in unit tests
- Screenshots: **NOT EXECUTED**

## N. Fresh regression

```
604 passed / 0 failed
```

## O. Remaining blockers

1. Real application outbox lifecycle + authoritative PB sale COGS/cost layers  
2. Ops document + accounting single shared transaction  
3. CashboxScreen full cutover off legacy `_store`  
4. Device/emulator UI evidence  
5. Complete acceptance matrix A–S with independent expected tables for every intermediate state  

## P. P5 proposal

1. Finish PB sale recognition + shared cost-layer store  
2. Wire `ZarAccountingOutbox` enqueue inside `runAtomic` with HTTP drain + ack  
3. Cut over CashboxScreen + journal/trial-balance verification UI  
4. Device E2E soak (airplane → restart → sync → retry identity)  
5. Only then consider commercial-ready gate  

## Q. Review ZIP

`TitanGold-P4-Review.zip` (see packaging notes; no secrets).
