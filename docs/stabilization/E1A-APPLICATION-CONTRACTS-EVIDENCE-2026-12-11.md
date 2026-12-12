# E1-A — Application contracts & financial authority (evidence)

**Status:** **ACCEPTED — DEV SCOPE ONLY** (independent review 2026-12-12).  
**Not:** full accounting acceptance, production authorization, or release approval.  
**Accepted implementation SHA:** `d70521ffd8595e15a9889ae0c00908a96cb4b994`  
**Branch:** `feature/e1a-application-contracts`  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/190 → `feature/p6-ui-implementation`  
**CI on accepted tip:** five checks SUCCESS; GitHub Actions **701 PASS / 2 SKIP** (J1–J4, K1 PASS).  
**Requirement IDs (slice touchpoints only — IDs remain PARTIAL / not product-ACCEPTED):** PRD-03, ACC-22, TX-19, UX-22, ACC-11.  
**ECC:** FALLBACK throughout.  
**Reviews:** `docs/stabilization/E1A-ECC-FALLBACK-REVIEW-2026-12-11.md`

## 0. Independent acceptance (bounded)

Reviewer verdict against tip `d70521f`: application-contract authority, scoped obligation integrity, permission binding, quote honesty, residual historical/durable integrity, and command-boundary settlement gates are accepted for **development scope only**.

Do **not** reopen E1-A for unrelated future requirements. Follow-on layer work is **E1-B** (`feature/e1b-layer-boundaries`).

## 1. Retained limitations (honest)

| Limitation | Status |
|------------|--------|
| Two snapshot-dependent SKIPs | Retained |
| Full shell Quick Add widget E2E | Documented limitation (p3c) |
| Complete Dart↔PocketBase parity | Open — see parity gaps doc |
| Direct asset-delivery boundary verification | Open / deferred |
| Direct outbox zero-mutation assertions for all denied settlement ops | Partial (K1 covers command deny; broader outbox matrix open) |
| Historical WAC and reporting completeness | Open (E1 Core) |
| Biometric and hydration blockers | Open (P6-I1 / E3) |
| `foundationEnabled` production | Still **false** |
| GATE-06 / UX-01 visual acceptance | OPEN / REJECTED as before |

## 2. Authority rules (unchanged)

1. `!foundationEnabled` → **legacy**.  
2. `foundationEnabled && ready` → **canonical**.  
3. `foundationEnabled && !ready` → **unavailable**.  
4. Permission deny → **unavailable** (no financial disclosure).  
5. Roles `owner`/`member`; actor required; repo workspace bind.  
6. Balance-dependent writes may deny `person_balance_incomplete` (zero mutations).

## 3. Requirement coverage (slice — not ID ACCEPTED)

| ID | E1-A evidence | Product ID status |
|----|---------------|-------------------|
| PRD-03 | Authority envelope + unavailable honesty | PARTIAL / LAB_ONLY — **not** product ACCEPTED |
| ACC-22 | Scoped obligation + durable history | PARTIAL — **not** product ACCEPTED |
| TX-19 | Gated Quick Add / commands + outbox path | PARTIAL — **not** product ACCEPTED |
| UX-22 | No silent zero/legacy substitution | PARTIAL — **not** product ACCEPTED |
| ACC-11 | Permission gate surface | PARTIAL — **not** product ACCEPTED |

## 4. Verification at acceptance tip

| Check | Expected | Actual |
|-------|----------|--------|
| `flutter analyze --no-fatal-infos` | 0 errors | PASS (infos only) |
| `flutter test` | green + 2 SKIP | **701 PASS / 2 SKIP** |
| Five CI | SUCCESS | SUCCESS on `d70521f` |

## 5. E1 Core / next package backlog (not E1-A)

- E1-B layer boundaries (domain↛application DTO invert).  
- Manufactured-gold identity; coin projection; cashbox-partitioned WAC.  
- Market quote max-age policy (DECISION).  
- Full Dart↔PB parity; foundation production activation.  
- Historical WAC/reporting completeness; biometric/hydration.

## 6. Snapshot SKIPs

1. `test/zar_backup_v11_live_drain_test.dart`  
2. `test/accounting/zar_accounting_sync_acceptance_test.dart` (`ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE`)

**p3c shell E2E limitation:** source wiring + command/SQLite/outbox — not full shell UI E2E.

E1-A closed for reopen of this slice. GATE-06 open. P6-I1 OPEN / NOT ACCEPTED. No production / merge authorization from this acceptance.
