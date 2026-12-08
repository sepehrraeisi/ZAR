# Titan Gold — P4-Final End Report

**Date:** 2026-12-06  
**Base SHA:** `adb6329311db71989e6bba04e2cf8cbd5f3a3571`  
**Worktree:** `ZAR-accounting-foundation`  
**No commit / no push / no production deploy.**

## Verdict

**P4-Final = NOT CLOSED (operational progress, acceptance incomplete).**

Core engine paths for buy/sell recognition, advances, WAC/COGS, settle-excess→advance,
customer remaining payment, CashboxScreen projector cutover, atomic outbox enqueue,
and file-based reopen were implemented and unit/persist-tested. Real device/UI/two-device
E2E and disposable PocketBase HTTP suite were **not executed** in this session (binary
or devices unavailable / suite authored but not run). Therefore the mandatory gate
cannot be labeled CLOSED.

---

## A. Independent findings and fixes

1. **PB owned sale was hard-rejected** — completed with durable cost basis + COGS + concurrent inventory gate.
2. **PB buy delivery lacked advances / executory cut / cost layers** — completed.
3. **Settle > recognized AP rejected** — local+server now split AP settle + supplier/customer advance.
4. **Sale cash movement without journal when AR=0** — fixed (cash movement only with journaled cash).
5. **Customer projector double-counted executory + advance** — remaining contractual payment nets advances.
6. **Ops `saveRecord` before accounting** — reversed: accounting first; presentation only after success.
7. **Outbox not in `runAtomic`** — raw enqueue into `zar_sync_outbox_entries` inside same SQLite txn (unified DB).
8. **`_mayAuthorizeFinancialPosting` any non-empty userId** — now owner-only (cloud); cleared on membership refresh.
9. **CashboxScreen legacy store** — optional `canonicalCashProjection` wired from shell (physical totals include custody via projector API).
10. **File reopen tests used memory()** — added unified file-based reopen WAC test.
11. **Migration `1793604714_zar_accounting_cost_basis`** — durable server cost layers.
12. **Lab launch** — `--dart-define=ZAR_ACCOUNTING_FOUNDATION_LAB=true` (debug/profile only).

---

## B. Actual UI call graph

```
ConfirmedQuickAddSheet
  → RepositoryZarPlusAppV2._saveQuickAdd
      → ZarQuickAddCanonicalBridge.postFromQuickAddDraft
          → ZarCanonicalLiveWriter.runAtomic
              → ZarPersistentAccountingRepository.runAtomic
                  → ZarPostAccountingEvent.post
                  → zar_acct_* commit + zar_sync_outbox_entries enqueue
      → ZarPhaseA2Store.saveRecord (presentation only, after accounting)
Home / CashboxScreen
  → ZarCanonicalCashProjector.project(memoryStore)
People / Person
  → ZarCanonicalCustomerBalance.project(memoryStore)
```

---

## C. Atomic compound posting evidence

- Source: `zar_persistent_accounting_repository.dart` `runAtomic` — `BEGIN IMMEDIATE` → posts → commitReceipt → outbox raw INSERT → `COMMIT`; failure restores snapshot + `ROLLBACK`.
- Quick Add trade+delivery uses one `runAtomic` body.
- **PASS** (unit/persist). Device compound path: **NOT EXECUTED**.

---

## D. Server cost basis and sale accounting

- `zar_accounting.js` delivery buy/sell; `zar_accounting_math.js` WAC COGS; collection `zar_accounting_cost_basis`.
- Test A/B/C/D harness: `server/tests/pocketbase_accounting_p4_final_test.py`.
- **NOT EXECUTED** (PocketBase binary not located in this session).

---

## E. Gold and USD parity

- Same delivery recognition path (`inventory_gold` / `inventory_fx`).
- Dart persist tests gold; USD uses same identity keying.
- **PARTIAL** (gold exercised; USD not separately HTTP-run).

---

## F. Customer balance reconciliation

- Example full advance no delivery: remaining payment = 0; advance bucket shown; gold delivery remains.
- Source: `zar_canonical_customer_balance.dart`.
- **PASS** (logic); screen walkthrough **NOT EXECUTED**.

---

## G. Unified cashbox

- Home + CashboxScreen both use canonical projector when foundation on.
- Breakdown API: physical / owned / custody.
- Multi-cashbox transfer (gold + TOMAN) supported in Dart; PB TOMAN + multi-asset transfer.
- Physical multi-cashbox acceptance numbers: **NOT EXECUTED** on device.

---

## H. Real persistent restart

- Test: `P4-Final file-based reopen survives purchase then sale WAC` → **PASS** (9/9 in p4 persist file).
- Encrypted Android path: **NOT EXECUTED**.

---

## I / J. Offline sync + two-device

- Outbox enqueue wired; drain/transport shell connection incomplete for full app worker.
- Two-device convergence: **NOT EXECUTED**.

---

## K. Security / authorization

- Client: owner-only posting; session clear on membership change.
- Server: member assert + independent effect build (unchanged pattern).
- Role HTTP matrix: **NOT EXECUTED**.

---

## L. Backup/restore

- Accounting export/restore paths exist from prior P4; full app backup with pending outbox: **NOT EXECUTED**.

---

## M. Screenshots

**NOT EXECUTED.**

---

## N. Full regression

- JS selftest: **PASS**.
- `test/accounting/zar_accounting_p4_persist_cost_test.dart`: **9 passed**.
- Full `flutter test`: see terminal capture in review pack (`P4-FINAL-FLUTTER-TEST-OUTPUT.txt`).

---

## O. Remaining blockers (prevent CLOSED)

1. Execute disposable PB Test A/B/C/D and record numerical matrix.
2. Actual app Quick Add UI acceptance + screenshots.
3. Two-device outbox convergence + conflict inspectability.
4. Encrypted Android reopen.
5. Full backup/restore with pending outbox.
6. CashboxScreen history tabs still mix legacy movement lists for non-balance surfaces — balance header/projector cut over; full movement history cutover may need follow-up.
7. Server period-lock + role grants finer than owner.

---

## P. P5 readiness

**Not ready.** Do not start professional reporting (P5) until P4-Final CLOSED.

---

## Q. Review ZIP

`docs/stabilization/TitanGold-P4-Final-Review.zip` + `.sha256`.

### Safe lab launch

```bash
flutter run --dart-define=ZAR_ACCOUNTING_FOUNDATION_LAB=true
# optional disposable PB:
# flutter run --dart-define=ZAR_ACCOUNTING_FOUNDATION_LAB=true \
#   --dart-define=ZAR_SERVER_URL=http://127.0.0.1:8090
```

Release builds ignore the lab flag.
