# E1-C1 — Event / obligation / settlement integrity (evidence)

**Status:** **NOT ACCEPTED** — pending independent review (DEV SCOPE draft only).  
**Branch:** `feature/e1-core-c1-integrity`  
**Tip SHA (CI):** `25769374108dfe6897f14b51cbc6bbb7ea5fa476`  
**Implementation commit:** `85126161b25bf77f25540120a04ae573f95edb7a`  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/192 → `feature/e1b-layer-boundaries`  
**Base:** `feature/e1b-layer-boundaries` @ `6de204bad2bad9d74720863393ee4ba869484e13`  
**Prior accepted gates:** E1-A @ `d70521ffd8595e15a9889ae0c00908a96cb4b994`; E1-B @ `7b33d05fb1dcebbc8b8ed472f0ddbcc9922353e1`  
**Requirement IDs (integrity gaps only; remain PARTIAL):** ACC-01, ACC-02, ACC-06, ACC-07, ACC-08, ACC-22, ACC-23, ACC-24  
**ECC:** FALLBACK — `docs/stabilization/E1-CORE-C1-ECC-FALLBACK-REVIEW-2026-12-12.md`

## 0. Scope

Bounded integrity slice on application contracts + existing domain/persistence:

- Economic effects trace to `AccountingEvent`; journals balanced (ACC-01/02).
- Agreement / delivery / recognition / settlement separation; advances ≠ AP; custody ≠ owned (ACC-06/07/22).
- Allocation boundaries: explicit obligation, reject over/foreign/ambiguous (ACC-08).
- Confirmed vs operational vs rejected scope (ACC-23); incomplete history not definitive (ACC-24 honesty via prior E1-A + deny→no mutation).
- Denied permission / domain rejection: SQLite + outbox unchanged.

**Excluded:** E1-C2..C5, WAC/COGS redesign, E2, visual, foundation production, merge/prod.

## 1. Paths traced (preserve)

| Path | Implementation |
|------|----------------|
| Commands | `lib/application/accounting/zar_financial_commands.dart` |
| Queries | `lib/application/accounting/zar_financial_queries.dart` |
| Domain post | `lib/domain/accounting/zar_post_accounting_event.dart` |
| Live writer | `lib/domain/accounting/zar_canonical_live_writer.dart` |
| Persistence / outbox | `lib/data/local/zar_persistent_accounting_repository.dart` |

## 2. Gaps closed in this slice

| Gap | Change |
|-----|--------|
| Domain `FormatException` escaped as throw | `_captureDomainWrite` → `domain_rejected` denial (delivery/collection/payment/prepay/trade) |
| Custody not exposed on app delivery | `postDelivery(transferControl:)` |
| Supplier prepay not on app port | `postSupplierPrepayment` |
| Remaining payment ignored open supplier advances | `projectPurchasePosition` nets `recognizedAp + executory − supplierAdvance` |

## 3. Independent fixtures (expected = actual)

| Fixture | Test | Expected | Actual |
|---------|------|----------|--------|
| A partial purchase | `A. partial purchase…` | inv40, carry400M, AP100M, exec600M, remain700M, profit0 | PASS |
| B prepay | `B. prepay before delivery…` | inv0, advance300M, no AP, remain700M | PASS |
| C scopes | `C. confirmed vs operational…` | conf100M / ops60M; rejected ignored | PASS |
| D allocation | `D. multi-obligation…` | explicit only; over/foreign/ambiguous denied; state frozen | PASS |
| E custody | `E. physical ownership…` | owned100 / physical150 | PASS |
| F deny durability | `F. denied writes…` | before==after snapshot; rehydrate qty4 | PASS |

Source: `test/accounting/zar_e1_core_c1_integrity_test.dart`

## 4. Verification

Local pre-push (workspace tip before CI SHA stamp):

| Check | Expected | Actual |
|-------|----------|--------|
| `flutter analyze --no-fatal-infos` | 0 errors | **PASS** (25 info-only pre-existing) |
| `flutter test` (local) | green + 2 SKIP | **710 PASS / 2 SKIP** |
| Five CI on tip `2576937` | SUCCESS | **SUCCESS** (pocketbase-authorization, flutter-checks, secrets-scan, dependency-sbom, GitGuardian) |

## 5. Honest limitations

- E1-C1 is **NOT ACCEPTED** until independent review.
- Product ACC-* IDs stay PARTIAL — architecture slice ≠ product acceptance.
- Presentation adapters remain identity maps (E1-B limitation retained).
- Full app/domain/persistence isolation incomplete.
- Two snapshot SKIPs remain open.
- C2–C5 not started.
