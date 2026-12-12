# E1-B — Layer boundaries (evidence)

**Status:** **ACCEPTED — DEV SCOPE ONLY** (independent review 2026-12-12).  
**Not:** full accounting acceptance, production authorization, or release approval.  
**Accepted implementation / HEAD:** `7b33d05fb1dcebbc8b8ed472f0ddbcc9922353e1`  
**Branch:** `feature/e1b-layer-boundaries`  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/191 → `feature/e1a-application-contracts`  
**CI on accepted tip:** five checks SUCCESS; GitHub Actions **704 PASS / 2 SKIP**.  
**Requirement touchpoints (remain PARTIAL):** PRD-03, ACC-22, UX-22.  
**ECC:** FALLBACK — `docs/stabilization/E1B-ECC-FALLBACK-REVIEW-2026-12-12.md`  
**Prior gate:** E1-A ACCEPTED DEV-SCOPE ONLY @ `d70521ffd8595e15a9889ae0c00908a96cb4b994`.

## 0. Independent acceptance (bounded)

Reviewer verdict: canonical person/cash dependency inversions removed; domain DTO ownership established; application adapters wired to actual queries; existing domain calculations preserved. Acceptance is **development scope only**.

Do **not** reopen E1-B for unrelated work. Next package: **E1-C1** (`feature/e1-core-c1-integrity`).

## 1. Honest limitations (retained)

| Limitation | Status |
|------------|--------|
| Presentation adapters currently identity-map domain models | Retained / honest |
| E1-B scope test used equal confirmed/operational balances; differing-scope covered by E1-A fixtures | Retained |
| Full application/domain/persistence isolation not yet complete | Open |
| Two snapshot-dependent SKIPs | Open |
| Full shell Quick Add E2E; Dart↔PB parity; WAC/reporting; biometric/hydration | Open (prior gates) |
| Product requirement IDs ACCEPTED | **No** — IDs stay PARTIAL |

## 2. Delivered architecture

| Item | Path |
|------|------|
| Person balance models | `lib/domain/accounting/zar_person_balance_models.dart` |
| Cash projection models | `lib/domain/accounting/zar_cash_projection_models.dart` |
| Canonical projectors (no application import) | `zar_canonical_customer_balance.dart`, `zar_canonical_cash_projector.dart` |
| Adapters | `lib/application/accounting/zar_financial_presentation_adapters.dart` |
| Authority consumers | `ZarFinancialQueries` |
| Boundary tests | `test/accounting/zar_e1b_layer_boundaries_test.dart` |

## 3. Verification at acceptance tip

| Check | Expected | Actual |
|-------|----------|--------|
| analyze | 0 errors | PASS |
| flutter test | green + 2 SKIP | **704 PASS / 2 SKIP** |
| five CI | SUCCESS | SUCCESS on `7b33d05` |

E1-B closed for reopen of this slice. GATE-06 open. P6-I1 OPEN / NOT ACCEPTED. No production / merge authorization.
