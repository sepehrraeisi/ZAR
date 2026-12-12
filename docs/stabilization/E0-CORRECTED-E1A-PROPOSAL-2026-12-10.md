# E1-A proposal — application contracts & canonical financial authority

**Status:** **ACCEPTED — DEV SCOPE ONLY** (independent review 2026-12-12).  
**Accepted SHA:** `d70521ffd8595e15a9889ae0c00908a96cb4b994` on `feature/e1a-application-contracts` (Draft PR #190).  
Evidence: `docs/stabilization/E1A-APPLICATION-CONTRACTS-EVIDENCE-2026-12-11.md`.  
**Size:** smallest independently testable engineering package.  
**Does not:** enable `foundationEnabled` in production, remove legacy path, rewrite engine, start E2/D, accept full requirement IDs, authorize merge/release.  
**Next package:** E1-B layer boundaries (DTO ownership invert).

## Goal

Make **read/write authority explicit** so UI and shell cannot silently choose competing financial truths, without flipping production onto the lab foundation.

## In-scope Requirement IDs

Primary: **PRD-03**, **ACC-22**, **TX-19**, **UX-22**, **ACC-11** (permission surface for manual JE — not period lock).  
Supporting inventory only: touchpoints in `repository_phase_a2_app_v2.dart`, `zar_quick_add_canonical_bridge.dart`, legacy projectors vs `zar_canonical_*_projector.dart`, `ZarUserPermissionSnapshot.canPostManualJournal`.

## Deliverables (when approved)

Aligned with [Architect FALLBACK](478286f4-8d06-4dc3-99a7-5e5cef98675a) gap list (contracts only).

1. **Write-path inventory** — every Quick Add / deal / settlement / cash / expense / capital entry classified: `canonical-bridge` | `legacy-only` | `dual`.  
2. **Read-path inventory** — Home/Cashbox/Person/report KPI sources classified the same way (explicit dual projector switches in `repository_phase_a2_app_v2.dart`).  
3. **Typed commands / read models (skeleton)** — e.g. `PostQuickAdd`, `ProjectPersonBalance`, `ProjectCashbox`, `GetFinancialSummary` with errors/permissions; **implementations may still delegate** to existing writers/projectors.  
4. **Authority rules documented** — while `foundationEnabled=false`, legacy remains live authority; canonical path lab-only; UI must not invent nets/account-code folds as source of truth (UX-22).  
5. **Independent fixtures (minimal)** — at least one buy collection and one balance read with **precomputed expected** amounts (see TDD FALLBACK ACC/TX scenarios), asserted via application ports not widget internals.  
6. **Dart↔PB parity note** — list which commands have shared fixtures today (`accounting_parity_fixtures.json` / PB accounting tests) vs gaps (no new engine).  
7. **Migration risks** — no schema cutover in E1-A; document that SYS-15 cutover remains out of scope.  
8. **Policy exclusions** — ACC-20/21, FX-04 untouched; ACC-19 period lock not E1-A (belongs E1 core).  
9. **DTO ownership note only** — record domain→application inversions (`ZarCanonicalCustomerBalance`, `ZarCanonicalCashProjector`); full invert is E1-B, not required to close E1-A.

## Explicit exclusions

- Enabling foundation in production or deleting legacy writers.  
- Industry engines (E2), bank/check (TX-17/18), biometric E2E (UX-16).  
- Visual redesign; report page Flutter build-out (RPT-14).  
- Accounting-engine rewrite; PB hook redesign beyond documentation.  
- Destructive data migration.

## Acceptance criteria (proposed)

1. Inventory tables committed with path:symbol for each write/read.  
2. At least two failing-then-green tests against **application ports** with independent Expected.  
3. Documented dual-path matrix; shell KPI account-code hardcoding listed as debt (may remain behind flag).  
4. `canPostManualJournal` negative test referenced for ACC-11.  
5. Corrected coverage matrix rows for in-scope IDs updated with new test paths — still not ACCEPTED.  
6. Five CI checks green; no production flag flip.  
7. Fresh code+security review vs this proposal.

## Exit

Owner go/no-go. Critical dual-authority findings unresolved ⇒ E1-A not closed; foundation still off in prod.
