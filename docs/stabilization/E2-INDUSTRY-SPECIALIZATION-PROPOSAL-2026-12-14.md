# E2 — Six-industry specialization (PROPOSAL ONLY — refined)

**Status:** E2-A **ACCEPTED — DEV SCOPE ONLY** (reviewed HEAD `932c8d3…`; Draft #198 unmerged). E2-B…H remain proposal-only.  
**Do not implement** E2-B…H from this document alone. E2-B detail: `E2B-MANUFACTURED-GOLD-PROPOSAL-2026-12-14.md`.

**Depends on:** Accepted E1-A…E1-C5 DEV SCOPE ONLY; E0 planning baseline; open GATE-06 for visual specialization (functional industry engines may proceed under engineering-first ADR only if separately authorized).

---

## Goal

Deliver bounded, testable specialization for **all six industries** plus **mixed-industry workspaces**, without a second accounting engine and without claiming product acceptance from green CI.

Industries (preserve all): manufactured gold, melted gold, FX, coins/bars, silver, jewelry, mixed.

Specialization must change **real** functional workflows, validation, asset identity, reporting and inventory behavior where required — **not merely labels**.

---

## Existing architecture inspected (proposal inputs — not acceptance)

Current lab/adaptive surfaces (incomplete product readiness):

- `lib/domain/industry/zar_industry_types.dart` — `ZarBusinessActivity`, `ZarCapabilityReadiness`, adaptive trade/report kinds.
- `lib/domain/industry/zar_feature_registry.dart` — activity/report readiness map (many industries still `undeveloped`/`roadmap`).
- `lib/domain/industry/zar_workspace_capabilities.dart` — enabled activities, FX/gold focus helpers, `mixedCurrencyAndGold` factory.
- `lib/domain/industry/zar_adaptive_experience.dart` — adaptive terminology/fields from capabilities (label-level today).
- `lib/domain/industry/zar_business_profile.dart` / `zar_onboarding_draft.dart` — profile + selectable activities (mixed auto-derived).
- `lib/features/industry/zar_industry_prefs_store.dart` — preference persistence for lab profile.
- Tests: `test/industry/zar_industry_adaptive_test.dart`, P6-I1 lab industry profile tests.

**Implication for E2-A:** extend capability registry, readiness gating, enabled asset catalog and mixed-workspace selection **without** forking the ledger. Change real validation/workflows/inventory/reporting where required — not terminology alone. Undeveloped/roadmap capabilities must not present as finished product surfaces (PRD-08/PRD-11 semantics).

---

## Proposed subpackages (exact IDs)

| Subpackage | Focus | Primary Requirement IDs | Explicit dependencies | Notes |
| --- | --- | --- | --- | --- |
| **E2-A** | Industry profile registry, capability readiness, enabled asset catalog, mixed workspace selection **without** ledger fork | PRD-04, PRD-08, PRD-09, PRD-10, PRD-11, MIX-01 | E1-A authority; no foundation prod enable | **ACCEPTED — DEV SCOPE ONLY** (not product-ready) |
| **E2-B** | Manufactured gold five-path workflows + fixtures | GLD-01…04 (+ TX-14 coordination) | E2-A DEV; ACC cost/obligation from E1-C* | **DESIGN REVIEW** — `E2B-MANUFACTURED-GOLD-DESIGN-CONTRACT-2026-12-14.md`; implementation not authorized |
| **E2-C** | Melted gold identity, purity provenance, weight quotes | MLT-* | E2-A; ACC-13/14 | Exact conversion; no silent identity change |
| **E2-D** | FX multi-currency catalogs, separate cost pools, reject missing currency | FX-01, FX-02, FX-03 | E1-C2 | **FX-04 remains POLICY open** — not closed by E2-D |
| **E2-E** | Coins/bars counts, types, no silent gold default | COIN-* | E2-A | Count identity ≠ weight-gold path |
| **E2-F** | Silver ≠ gold, independent cost pool | SLV-* | E1-C2 | Fail closed on cross-asset merge |
| **E2-G** | Jewelry piece catalog, stone/metal split, no fabricated average | JWL-* | E2-A; ACC cost rules | Piece-cost trace |
| **E2-TX-core** | Discount / melt / purity conversion ops | **TX-14**, **TX-15**, **TX-16** | E2-B/C + ACC cost/movement rules | Allocate explicitly to E2 wave; may ship after E2-A |
| **E2-H** (deferred track) | Bank/POS/check instruments | **TX-17**, **TX-18** | Design + policy | Tracked even if deferred; not dropped |

Each subpackage requires its own TDD fixtures, Draft PR, ECC FALLBACK honesty, and independent review. Do not reopen E1-C* for unrelated industry UI.

---

## Independent numerical fixtures

Exact expected values are **finalized in each separately authorized implementation package** (not invented here). Fixture sketches remain directional only (see prior proposal revision).

---

## Acceptance criteria (package-level, still ≠ product acceptance)

1. All six industries selectable independently and in combination (PRD-04).
2. No second financial engine; one canonical accounting engine.
3. Do not regress E1-C5 parity counts for overlapping accounting commands.
4. Coverage matrix updated per ID with SHA/tests/runtime — InitialStatus unchanged.
5. Policy IDs (ACC-20/21, FX-04, etc.) remain open unless owner ADR says otherwise.
6. GATE-06 / UX-01 not claimed closed by industry functional work.
7. Separate authorization task before coding.
