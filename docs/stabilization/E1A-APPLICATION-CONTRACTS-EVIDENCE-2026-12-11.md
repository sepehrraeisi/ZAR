# E1-A — Application contracts & financial authority (evidence)

**Status:** BOUNDED CLOSURE corrections on `feature/e1a-application-contracts` — **NOT ACCEPTED** until independent review.  
**Base HEAD:** `076654289074abed690d1e7a3e90a9b09676f124` (PR #189 preserved).  
**Prior correction tip:** `1df731fe5d39e6d71fee80b70a222ec67ede9815` (five CI SUCCESS; 691 PASS / 2 SKIP).  
**E1-A closure tip:** `e9638bd9c4d15ef3d149efe952c491c5da2eaba4`  
**CI (exact tip):** five checks SUCCESS — `flutter-checks`, `pocketbase-authorization`, `secrets-scan`, `dependency-sbom`, `GitGuardian Security Checks`.  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/190 → `feature/p6-ui-implementation`  
**Requirement IDs:** PRD-03, ACC-22, TX-19, UX-22, ACC-11.  
**ECC:** FALLBACK (native ECC Task enum unavailable).  
**Reviews:** `docs/stabilization/E1A-ECC-FALLBACK-REVIEW-2026-12-11.md`

## 0. Bounded closure (independent review of tip `1df731f`)

| # | Defect | Fix |
|---|--------|-----|
| 1 | Obligation asOf / workspace / exact decimal / unsafe→complete | `ZarObligationScope`; completeness to BS off-sheet + subsidiary |
| 2 | Weak role/actor/repo workspace binding; optional query perms | `ZarFinancialPermissionGate` + required perms on queries/commands |
| 3 | `balUnavailable` required null∧authority; empty export fallback | Person detail uses `projectPersonBalance` denial; no empty balance export |
| 4 | Gold quote nonempty unit / future dates | `ZarMarketQuoteSelection` (gram only; ≤ asOf; no mithqal) |
| 5 | Incomplete profit → `BigInt.zero` | `periodProfitToman` nullable; confirmed-scope P&L |
| 6 | p3c synthetic only | Documented shell E2E limitation; source + command/SQLite/outbox retained |

**Preserved:** P1–P5 fixtures; application architecture; production `foundationEnabled=false`.  
**Excluded:** E1 Core, E2, UI redesign, foundation prod, legacy delete, merge, force-push, deploy.

## 1. Write / read authority (unchanged rules)

1. `!foundationEnabled` → **legacy**.  
2. `foundationEnabled && ready` → **canonical**.  
3. `foundationEnabled && !ready` → **unavailable**.  
4. Permission deny → **unavailable** (no financial disclosure).  
5. Supported roles: `owner` / `member` only; actor required; repo workspace must match.

## 2. Fixtures (Expected → Actual)

| ID | Test | Expected | Actual |
|----|------|----------|--------|
| A–F | prior e1a groups | prior independent amounts | PASS |
| G1 | obligation opened after asOf | rem 0 | PASS |
| G2 | `10` vs `10.0` not mutated | complete | PASS |
| G3 | workspace mismatch | incomplete | PASS |
| H | invalid role / missing actor / repo mismatch | denial; zero writes; null reads | PASS |
| I | mithqal / future / gram quote | reject / reject / select 3000 | PASS |
| p3c source | shell `postQuickAdd` + `opsWriter` | contains | PASS |
| p3c behavioral | commands → SQLite + outbox | PASS | PASS |

**p3c shell E2E limitation:** full `repository_phase_a2_app_v2` + ConfirmedQuickAddSheet widget pump remains brittle (Persian formatters / catalog). Coverage = source wiring of real shell path + exact command boundary with SQLite/outbox — not claimed as full shell UI E2E.

Source: `test/accounting/zar_e1a_application_contracts_test.dart`, `test/accounting/zar_accounting_p3c_ui_bridge_test.dart`

### Local verification

| Check | Result |
|-------|--------|
| `flutter analyze --no-fatal-infos` | 0 errors |
| `flutter test` | **696 PASS / 2 SKIP** |
| Production defaults | `foundationEnabled=false` |

## 3. Snapshot SKIPs (preserved)

Two snapshot-dependent SKIPs remain unresolved (unchanged policy).

## 4. Dart ↔ PocketBase parity gaps (unchanged)

See `docs/stabilization/E1A-DART-PB-PARITY-GAPS-2026-12-11.md`. Not expanded in this closure.

## 5. E1 Core backlog (not this slice)

- Manufactured-gold distinct identity; coin canonical projection.  
- Max-age market quote freshness policy (DECISION).  
- Cashbox-partitioned cost layers.  
- Full manual JE product; reports hub full query envelope.  
- Full Dart↔PB line/movement parity.  
- Production foundation activation.

## 6. Requirement coverage

| ID | Evidence | Status |
|----|----------|--------|
| PRD-03 | Authority + unavailable/denied presentation | IN_PROGRESS |
| ACC-22 | Scoped obligation + completeness propagation | IN_PROGRESS |
| TX-19 | Gated Quick Add / trade commands + outbox evidence | IN_PROGRESS |
| UX-22 | No silent zero/legacy; blocked exports | IN_PROGRESS |
| ACC-11 | Permission gate + denial zero-mutation | IN_PROGRESS (surface) |

E1-A remains **NOT ACCEPTED**. GATE-06 open. P6-I1 OPEN / NOT ACCEPTED.
