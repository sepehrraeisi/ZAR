# E0 CORRECTED prioritized backlog

**Replaces** superseded backlog that used wrong ID meanings.  
**E0 NOT ACCEPTED** (audit baseline only).  
**Engineering packages:** E1-A…E1-C5 closed (dev scope). **Next proposed:** E2 (see `E2-INDUSTRY-SPECIALIZATION-PROPOSAL-2026-12-14.md`) — not authorized by the docs gate alone. Resume: `docs/product/TITAN-GOLD-PROJECT-STATE.md`.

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

## P1 — E1-B (CLOSED — ACCEPTED DEV SCOPE ONLY)

Invert domain→application DTO ownership. Accepted tip: `7b33d05fb1dcebbc8b8ed472f0ddbcc9922353e1` (Draft PR #191). Do not reopen for unrelated work.

## P1 — E1 Core packages (see `E1-CORE-ROADMAP-2026-12-12.md`)

- **E1-C1** — **ACCEPTED DEV SCOPE ONLY** @ `7f7fd1b357cf59a44180708d5226fa5daba23ce0` (PR #192). Do not reopen for unrelated work.
- **E1-C2** exact arithmetic / WAC / COGS — **ACCEPTED DEV SCOPE ONLY** @ `34acf6c2f28c2dd6d20b3d36fe6037abd67bd015` (PR #193). Do not reopen for unrelated work.
- **E1-C3** reversals / period lock / manual JE — **ACCEPTED DEV SCOPE ONLY** @ `edc2847749ea2166c29b5dd35675b7def3196d25` (PR #194). Do not reopen for unrelated work.
- **E1-C4** reports / capital / valuation — **ACCEPTED DEV SCOPE ONLY** @ `ecca8618ebbda74f801200e620cd4edb5476e4e6` (PR #195; Actions logs 781 PASS / 2 SKIP; five CI SUCCESS). Temporal gate `c390256b96a657c7f50251b466c0d3f3440cfa8f`. Not product acceptance. Product IDs unclosed. RPT-14 stays DESIGN. Prior `754155e` was not accepted. Do not reopen for unrelated work.
- **E1-C5** Dart↔PB parity & accounting acceptance — **ACCEPTED — DEV SCOPE ONLY** @ reviewed HEAD `7e68311653c24545f5bea643696b6a63f45f71e7` / implementation `08281918b17bcd344ccaf3ea487cee3a73ca1fd7` (PR #196; 802 PASS / 1 SKIP; 34/108 parity; corruption 13/13; flutter-checks sync=PASS). No production engine activation. Product IDs unclosed. GATE-05 product acceptance open. RPT-14 stays DESIGN. Do not reopen for unrelated work.

**Do not** flip `foundationEnabled` in production without explicit owner decision.

## P2 — E2 industries + instruments (PROPOSED NEXT)

GLD/MLT/FX/COIN/SLV/JWL/MIX; TX-14..18 as policy allows. Proposal only: `E2-INDUSTRY-SPECIALIZATION-PROPOSAL-2026-12-14.md`.

## P3 — E3 infra (interleave if blocking)

UX-16 biometric/workspace; SYS-04/07/08/12/13/14/16; SYS-15 migration/cutover (not CI); C5 follow-up fulfilment `at`↔event `effectiveAt` integrity (see current blockers).

## P4 — E4 product behavior

PRD-05..11 Simple/Pro & adaptive; UX non-visual completeness.

## P5 — D / E5 / R

GATE-06/UX-01 design; GATE-07/08; POLICY ACC-20/21 FX-04 SYS-17 BIZ-*.

## Forbidden now

Foundation prod enable, legacy removal, visual redesign, merge, prod, force-push, destructive DB cleanup, engine rewrite, E0/E1-A reopen for unrelated scope.
