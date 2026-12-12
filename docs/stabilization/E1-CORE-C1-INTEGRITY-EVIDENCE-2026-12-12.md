# E1-C1 — Event / obligation / settlement integrity (evidence)

**Status:** **NOT ACCEPTED** — bounded closure corrections under independent review (DEV SCOPE draft only).  
**Branch:** `feature/e1-core-c1-integrity`  
**Correction tip (CI):** `ca655041f19b04a8eea90ecd2e885e4198554245`  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/192 → `feature/e1b-layer-boundaries`  
**Base:** `feature/e1b-layer-boundaries` @ `6de204bad2bad9d74720863393ee4ba869484e13`  
**Prior accepted gates:** E1-A @ `d70521ffd8595e15a9889ae0c00908a96cb4b994`; E1-B @ `7b33d05fb1dcebbc8b8ed472f0ddbcc9922353e1`  
**Prior reviewed tip (pre-correction):** `80eb85e30fcca6f2bf3c7d98e0fb72739f5a05e9` (710 PASS / 2 SKIP; five CI SUCCESS)  
**Requirement IDs (integrity gaps only; remain PARTIAL):** ACC-01, ACC-02, ACC-06, ACC-07, ACC-08, ACC-22, ACC-23, ACC-24  
**ECC:** FALLBACK — `docs/stabilization/E1-CORE-C1-ECC-FALLBACK-REVIEW-2026-12-12.md`

## 0. Scope

Bounded integrity slice on application contracts + existing domain/persistence:

- Economic effects trace to `AccountingEvent`; journals balanced (ACC-01/02).
- Agreement / delivery / recognition / settlement separation; advances ≠ AP; custody ≠ owned (ACC-06/07/22).
- Allocation boundaries: explicit obligation, reject over/foreign/ambiguous (ACC-08).
- Confirmed vs operational vs rejected scope (ACC-23); incomplete history not definitive (ACC-24).
- Direct delivery validates obligation scoped integrity even without cash settle.
- Denied operations: durable SQLite financial **contents** + outbox unchanged (not mere counts).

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
| Domain `FormatException` escaped as throw | `_captureDomainWrite` → `domain_rejected` |
| Custody not exposed on app delivery | `postDelivery(transferControl:)` |
| Supplier prepay not on app port | `postSupplierPrepayment` |
| Remaining payment ignored open supplier advances | `projectPurchasePosition` nets advances |
| Direct delivery skipped obligation integrity when no settle | `_denyIfDeliveryTargetIneligible` (unsafe/rejected/conflict/closed) |
| Deny evidence used counts only | D/F compare `exportBackup` events/journals/lines/movements/obligations/fulfilments/costBasis/receipts/outbox |
| Prepay lifecycle stopped before delivery | Fixture B: prepay → receive 40g → expected AP/exec/advance |

## 3. Independent fixtures (expected = actual)

| Fixture | Test | Expected | Actual |
|---------|------|----------|--------|
| A partial purchase | `A. partial purchase…` | inv40, carry400M, AP100M, exec600M, remain700M, profit0 | PASS |
| B prepay + partial delivery | `B. prepay then partial delivery…` | after 40g: inv40, carry400M, advance0, AP100M, exec600M, remain700M, profit0 | PASS |
| C scopes | `C. confirmed vs operational…` | conf100M / ops60M; rejected ignored | PASS |
| D allocation + durable deny | `D. multi-obligation…` | explicit only; over/foreign/conflict replay deny; SQLite JSON equal; identical replayed | PASS |
| E custody | `E. physical ownership…` | owned100 / physical150 | PASS |
| F deny durability | `F. denied writes…` | content equal on deny; rehydrate qty4; identical replay no extra rows | PASS |
| G delivery integrity | `G. direct delivery…` | safe no-settle OK; unsafe/rejected denied + SQLite equal | PASS |

Source: `test/accounting/zar_e1_core_c1_integrity_test.dart`

## 4. Verification

| Check | Expected | Actual |
|-------|----------|--------|
| `flutter analyze --no-fatal-infos` | 0 errors | **PASS** (info-only pre-existing) |
| `flutter test` (local) | green + 2 SKIP | **712 PASS / 2 SKIP** |
| Five CI on tip `ca65504` | SUCCESS | **SUCCESS** (pocketbase-authorization, flutter-checks, secrets-scan, dependency-sbom, GitGuardian) |

## 5. Honest limitations

- E1-C1 remains **NOT ACCEPTED** until independent review closes this correction.
- Product ACC-* IDs stay PARTIAL.
- Presentation adapters remain identity maps (E1-B).
- Full app/domain/persistence isolation incomplete.
- Two snapshot SKIPs remain open.
- C2–C5 not started; ACC-20/21 policy decisions remain open.
