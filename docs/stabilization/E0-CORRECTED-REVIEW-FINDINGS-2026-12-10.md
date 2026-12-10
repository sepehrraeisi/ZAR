# E0 CORRECTED — ECC FALLBACK review findings fold-in

**E0 remains NOT ACCEPTED.** These notes refine evidence quality; they do not accept capabilities.

## Code Reviewer — [matrix spot-check](7a4fae83-3e10-4fbb-bfd2-43c82f33d4f9)

- 16/16 critical IDs **PASS** semantic alignment with register.
- Path weaknesses fixed in builder/matrix: ACC-11 (permission bit ≠ UI), ACC-16 (no distinct `mismatch` enum), ACC-23 (`ZarAccountingEffectScope` real path), UX-22 (shell KPI assembly path).

## Architect — [layer map](478286f4-8d06-4dc3-99a7-5e5cef98675a)

- Confirms E1-A: typed ports, write/read inventory, dual projector switch out of shell, no foundation prod flip.
- Domain→application inversions remain: `zar_canonical_customer_balance.dart`, `zar_canonical_cash_projector.dart`.

## Planner — [prefix semantics](e34e9343-e455-46f6-872c-27565d8969c9)

- Register prefix meanings and flagged mis-map corrections align with corrected matrix.

## Security + Database — [combined FALLBACK](fe0578d9-795c-4a5a-8fc9-f39bc1f561d4)

- SYS-13/14/16/17, UX-16, GATE-02 meanings OK; gaps: release encryption proof, real OTP, owner permission DECISION, biometric E2E, pinned five-check URLs on HEAD.
- SYS-01/02/03/05/06/15, ACC-19 mappings OK; gaps: file-backed fault injection, full hydrate soak, cutover≠lineage, dual-lock replay case.

## TDD — [scenarios](70427ccc-bcc4-4621-a535-64d1fff232b8)

- See `E0-CORRECTED-TDD-SCENARIOS-ACC-TX-2026-12-10.md`.
