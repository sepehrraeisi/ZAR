# E1-C1 — Event / obligation / settlement integrity (evidence)

**Status:** **ACCEPTED — DEV SCOPE ONLY** (independent review 2026-12-12).  
**Not:** full accounting acceptance, production authorization, or product-ID ACCEPTED.  
**Accepted tip:** `7f7fd1b357cf59a44180708d5226fa5daba23ce0`  
**Branch:** `feature/e1-core-c1-integrity`  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/192 → `feature/e1b-layer-boundaries`  
**CI on accepted tip:** five checks SUCCESS; GitHub Actions **712 PASS / 2 SKIP**.  
**Correction implementation:** `ca655041f19b04a8eea90ecd2e885e4198554245`  
**Prior accepted gates:** E1-A @ `d70521ffd8595e15a9889ae0c00908a96cb4b994`; E1-B @ `7b33d05fb1dcebbc8b8ed472f0ddbcc9922353e1`  
**Requirement IDs (remain PARTIAL):** ACC-01, ACC-02, ACC-06, ACC-07, ACC-08, ACC-22, ACC-23, ACC-24  
**ECC:** FALLBACK — `docs/stabilization/E1-CORE-C1-ECC-FALLBACK-REVIEW-2026-12-12.md`  
**Next package:** E1-C2 (`feature/e1-core-c2-cost-integrity`)

## 0. Independent acceptance (bounded)

Reviewer verdict: fixtures A–G PASS; delivery target integrity gate; durable `exportBackup` content compare; idempotent replay + rehydration; supplier-prepayment lifecycle; E1 Core ID mappings corrected. Acceptance is **development scope only**.

Do **not** reopen E1-C1 for unrelated work.

## 1. Honest limitations (retained)

| Limitation | Status |
|------------|--------|
| Delivery reject coverage includes incomplete + rejected targets; full conflict/missing-status + server-side matrix deferred to subsequent engineering acceptance | Open |
| Presentation adapters identity-map (E1-B) | Retained |
| Full application/domain/persistence isolation incomplete | Open |
| Two snapshot-dependent SKIPs | Open |
| Product requirement IDs ACCEPTED | **No** — IDs stay PARTIAL |

## 2. Delivered integrity

| Item | Path |
|------|------|
| Commands + delivery gate | `zar_financial_commands.dart` |
| Purchase remaining nets advances | `zar_financial_queries.dart` |
| Fixtures A–G | `test/accounting/zar_e1_core_c1_integrity_test.dart` |

## 3. Verification at acceptance tip

| Check | Expected | Actual |
|-------|----------|--------|
| analyze | 0 errors | PASS |
| flutter test | green + 2 SKIP | **712 PASS / 2 SKIP** |
| five CI | SUCCESS | SUCCESS on `7f7fd1b` |

GATE-06 open. P6-I1 OPEN / NOT ACCEPTED. No production / merge authorization.
