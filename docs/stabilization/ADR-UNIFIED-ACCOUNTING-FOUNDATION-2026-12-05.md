# ADR — Unified Accounting Foundation (P1)

**Status:** Accepted for isolated development behind feature flag  
**Date:** 2026-12-05  
**Branch:** `feature/unified-accounting-foundation`  
**Base:** `adb6329` (master after PR #185)

## Context

Phase 1–2 audits showed multiple derived projectors (person ledger, commercial inventory, physical cash) with conflicting semantics (F2 collection vs deposit, open→completed flip, multi-asset obligations). Owner confirmed full double-entry scope with Simple + Professional UI modes sharing one engine.

## Decision

1. Introduce an `AccountingEvent`-centric posting engine (`PostAccountingEvent`) that may emit **0..N** `JournalEntry` documents plus physical movements and trade obligations.
2. Physical custody (`PhysicalAssetMovement`) is independent of economic ownership (`owned` vs `consignment`).
3. Settlement economic type is explicit (`collection`, `deposit`, …); status changes never invert economics.
4. Default operational currency for balancing journals: **TOMAN** (policy-versioned; display/export units separable later).
5. Inventory cost methods are declared in `AccountingPolicy` but not hard-locked for production cutover without accountant sign-off.
6. Legacy projectors remain until cutover; new engine is behind `zarAccountingFoundationEnabled`.
7. Simple/Professional is a **per-user UI preference**, not a workspace financial state and not a permission grant.
8. **Industry-Adaptive Experience** (Axis B Business Profile) is orthogonal to Experience Mode (Axis A). One app, one accounting core, multiple business profiles. See `ADR-INDUSTRY-ADAPTIVE-EXPERIENCE-2026-12-05.md`.

## Consequences

- P1 ships an in-memory + serializable domain store and tests for the vertical slice.
- No production migration or dual-write of live user trades in this phase.
- Rollback requires preserving event journal + backup, not a flag alone.

## Corrections vs Phase 3 draft

- Event→Journal cardinality is 0..N (not 1:1); zero journals allowed (e.g. unfulfilled trade agreement).
- Physical inventory totals include all custody; owned inventory is a filter — custody ≠ ownership.
- Trade lifecycle stages are independent: agreement / control transfer / physical delivery / monetary settlement.
- Internal cashbox transfers post Dr/Cr between cashbox control accounts; no COGS/revenue/person residue; cost basis metadata preserved.
- Journal reversal ≠ automatic physical return; historical as-of uses effective dates.
- Feature flag alone is insufficient for rollback — event journal + exportable snapshot + reconciliation required.
- Policy decisions (FX, tax, inflation, Iranian statutory reports) remain versioned drafts pending accountant sign-off.
