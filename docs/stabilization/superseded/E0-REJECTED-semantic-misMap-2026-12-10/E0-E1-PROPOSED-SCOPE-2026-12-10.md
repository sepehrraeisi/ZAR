# Proposed E1 scope — awaiting owner review (DO NOT START)

**Status:** PROPOSAL ONLY  
**Prerequisite:** E0 deliverables reviewed; SYS-15 CI green (or documented exception); blockers list acknowledged  
**Out of scope:** visual I2/I3, broad P7, production, merge, engine rewrite, destructive cleanup

## Goal

Stabilize **canonical application contracts** and **financial posting/reporting correctness** so later industry (E2) and UX (E4/D) work bind to one ledger.

### Proposed internal slices (from architecture deep-dive; still unapproved)

- **E1-A** use-case contracts · **E1-B** DTO ownership invert · **E1-C** single reader path  
- **E1-D** report façade · **E1-E** Dart↔PB parity harness · **E1-F** exact margin math  

See `E0-ARCHITECTURE-DEEP-DIVE-2026-12-10.md`.

## In-scope Requirement IDs (proposed)

Primary: `ACC-01`…`ACC-24` (as applicable), `TX-01`…`TX-12`, `TX-14`…`TX-17`, `TX-19`…`TX-20`, `RPT-01`…`RPT-14`, `CAP-01`…`CAP-06`, `GATE-05` (evidence toward, not auto-close), related `SYS-17` hydrate/upgrade documentation.

Secondary (only if blocking fixtures): limited `SYS-15` verification follow-ups.

Explicitly **not** E1: full biometric E2E (E3), six-industry market completeness (E2), GATE-06 visuals (D).

## Acceptance criteria (proposed)

1. **Inventory of write paths:** every deal/settlement/cash/quick-add path classified as canonical-bridge / legacy-only / dual — with ticket per dual/legacy gap.
2. **Independent fixtures:** at least one buy, sell, partial settlement, reversal, custody/advance case with **precomputed expected** journal lines and balances (not re-derived from implementation).
3. **UI non-authority:** editors may parse input but posting totals come from domain commands; regression test fails if widget-only total diverges from engine receipt.
4. **Hydrate policy:** incomplete journal remains fail-closed; written upgrade/runbook for lab vs production packages; no silent drop.
5. **Reporting:** trial-balance / P&L / balance-sheet (as implemented) tie to same fixtures; completeness flags visible; no fake profit.
6. **Period lock spike or ADR:** either minimal enforce+test or owner-approved deferral with ACC-11 remaining BLOCKED — not silently ignored.
7. **Tests:** new unit/integration tests green locally; full `flutter test` non-regression; no weakening skips.
8. **Evidence doc + coverage matrix update** with exact SHA; no ID marked ACCEPTED without owner.
9. **Five CI checks** on the E1 PR HEAD.
10. **Fresh review** (code + security + DB as applicable) per ECC workflow or documented manual fallback.

## Exit

Owner/reviewer explicit go/no-go. Unresolved critical financial findings = E1 not closed.
