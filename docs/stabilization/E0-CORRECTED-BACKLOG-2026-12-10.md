# E0 CORRECTED prioritized backlog

**Replaces** superseded backlog that used wrong ID meanings.  
**E0 NOT ACCEPTED** (audit baseline only).  
**Engineering packages:** E1-A closed (dev scope); E1-B in progress.

## P0 — Correctness of audit & CI hygiene

1. Keep corrected matrix as working SoT for planning; independent review still required.
2. Retain blockers with **correct** IDs (see `E0-CORRECTED-BLOCKERS-2026-12-10.md`).
3. Five CI checks remain required on every HEAD (GATE-02) — distinct from SYS-15.

## P1 — E1-A (CLOSED — ACCEPTED DEV SCOPE ONLY)

Application contracts + canonical financial **authority** without enabling foundation in production:

- Accepted tip: `d70521ffd8595e15a9889ae0c00908a96cb4b994` on `feature/e1a-application-contracts` (Draft PR #190).  
- Evidence: `E1A-APPLICATION-CONTRACTS-EVIDENCE-2026-12-11.md`.  
- Touchpoint IDs PRD-03, ACC-22, TX-19, UX-22, ACC-11 remain **PARTIAL** in the register — not product ACCEPTED.  
- Do **not** reopen E1-A for unrelated work.

## P1 — E1-B (layer boundaries — NOT ACCEPTED)

Invert domain→application DTO ownership (`ZarCanonicalCustomerBalance`, `ZarCanonicalCashProjector`); enforceable Presentation → Application → Domain → Persistence. Branch: `feature/e1b-layer-boundaries`. No second engine; no foundation prod flip.

## P1 — E1 core (after E1-B / owner package approval)

ACC-01..10, ACC-12..19, ACC-23..24, TX-01..13, TX-19, RPT-*, CAP-*, GATE-05 — lab→contracted paths with independent fixtures; **do not** flip `foundationEnabled` in production without explicit owner decision.

## P2 — E3 infra (interleave if blocking)

UX-16 biometric/workspace; SYS-04/07/08/12/13/14/16; SYS-15 migration/cutover (not CI).

## P3 — E2 industries + instruments

GLD/MLT/FX/COIN/SLV/JWL/MIX; TX-14..18 (discount/melt/conversion/bank/check).

## P4 — E4 product behavior

PRD-05..11 Simple/Pro & adaptive; UX non-visual completeness.

## P5 — D / E5 / R

GATE-06/UX-01 design; GATE-07/08; POLICY ACC-20/21 FX-04 SYS-17 BIZ-*.

## Forbidden now

Foundation prod enable, legacy removal, visual redesign, merge, prod, force-push, destructive DB cleanup, engine rewrite, E0/E1-A reopen for unrelated scope.
