# Offline outbox slice 3 — catalog + cash + allocations — Evidence

تاریخ UTC: 2026-11-30  
مرجع: `OFFLINE-COLD-START-OUTBOX-ADR-2026-11-30.md` slice 3  
شاخه: `feature/offline-outbox-catalog-cash`

## Scope

- Coin/currency catalog saves use the same CAS outbox path as people/deals.
- Cash append enqueues `cash_append` with fixed idempotency; drain via
  `syncCashAppend` (no ephemeral key rewrite).
- Payment allocation replace enqueues `alloc_replace` with captured
  `expectedBefore` from the local mirror + new rows; drain via
  `syncAllocationsReplace`.
- Revision side-map persistence includes coin/currency ids.

## Verification

- `flutter analyze` on changed PocketBase files — clean
- Targeted repo/offline tests — Pass
- Full `flutter test` — **431** All tests passed

## Production

No server mutate. Client-only reuse of existing write CAS endpoints.
