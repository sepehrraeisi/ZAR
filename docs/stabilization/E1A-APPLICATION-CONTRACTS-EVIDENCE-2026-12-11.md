# E1-A — Application contracts & financial authority (evidence)

**Status:** RESIDUAL INTEGRITY corrections on `feature/e1a-application-contracts` — **NOT ACCEPTED** until independent review.  
**Base HEAD:** `076654289074abed690d1e7a3e90a9b09676f124` (PR #189 preserved).  
**Prior integrity tip:** `f0c3395bba58dec045173bd0847a796a635cd507` (five CI SUCCESS; 700 PASS / 2 SKIP; J1–J4 PASS).  
**Residual tip:** `c912c593fff56f6a66229e400f0ddc5c9ee113be`  
**Final HEAD:** `952e5147621bd396497f8591b1f954d1af9e0cba`  
**CI (exact tip `952e514`):** five checks SUCCESS — `flutter-checks`, `pocketbase-authorization`, `secrets-scan`, `dependency-sbom`, `GitGuardian` (GitHub Actions: **701 PASS / 2 SKIP**). 
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/190 → `feature/p6-ui-implementation`  
**Requirement IDs:** PRD-03, ACC-22, TX-19, UX-22, ACC-11.  
**ECC:** FALLBACK (native ECC Task enum unavailable).  
**Reviews:** `docs/stabilization/E1A-ECC-FALLBACK-REVIEW-2026-12-11.md`

## 0. Residual integrity (independent review of tip `f0c3395`)

| # | Defect | Fix |
|---|--------|-----|
| 1 | Durable history check only when `asOf == null` — historical cutoff could COMPLETE partial history | Always validate `durableHistoryExplainsPersistedRemaining` separately from scoped asOf quantity; J1 extended with asOf before/after |
| 2 | Person Detail navigation block insufficient for Quick Add from Home/other entry | `ZarFinancialCommands`: collection/payment/settlement Quick Add / settle-on-delivery require complete person balance; independent buy/sell without settlement not blocked |

**Preserved:** Prior integrity fixes; P1–P5; architecture; `foundationEnabled=false`; p3c shell E2E limitation; two snapshot SKIPs.  
**Excluded:** E0 reopen, E1 Core, redesign, merge, deploy, production defaults.

## 1. Write / read authority (unchanged rules)

1. `!foundationEnabled` → **legacy**.  
2. `foundationEnabled && ready` → **canonical**.  
3. `foundationEnabled && !ready` → **unavailable**.  
4. Permission deny → **unavailable** (no financial disclosure).  
5. Supported roles: `owner` / `member` only; actor required; repo workspace must match.  
6. Balance-dependent writes deny with `person_balance_incomplete` (zero mutations).

## 2. Fixtures (Expected → Actual)

| ID | Test | Expected | Actual |
|----|------|----------|--------|
| A–I | prior e1a groups | prior independent amounts | PASS |
| J1 | partial 100/40/20 → 80 incomplete; **asOf before/after also incomplete** | incomplete | PASS |
| J2–J4 | closed / multi-obl / control | incomplete | PASS |
| K1 | incomplete person: collection + QA settlement denied; buy without settle allowed; zero mutations on deny | deny + buy ok | PASS |
| p3c | source + command/SQLite/outbox; shell E2E limitation | documented | PASS |

**p3c shell E2E limitation:** full `repository_phase_a2_app_v2` + ConfirmedQuickAddSheet widget pump remains brittle. Coverage = source wiring + command boundary with SQLite/outbox — not full shell UI E2E.

Source: `test/accounting/zar_e1a_application_contracts_test.dart` (J, K), `test/accounting/zar_accounting_p3c_ui_bridge_test.dart`

### Local verification

| Check | Result |
|-------|--------|
| `flutter analyze --no-fatal-infos` | 0 errors (infos only) |
| `flutter test` | **701 PASS / 2 SKIP** |
| Production defaults | `foundationEnabled=false` |

## 3. Snapshot SKIPs (preserved)

1. `test/zar_backup_v11_live_drain_test.dart` — live drain snapshot.  
2. `test/accounting/zar_accounting_sync_acceptance_test.dart` — requires `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE`.

## 4. Dart ↔ PocketBase parity gaps (unchanged)

See `docs/stabilization/E1A-DART-PB-PARITY-GAPS-2026-12-11.md`.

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
| ACC-22 | Scoped obligation + durable history under asOf | IN_PROGRESS |
| TX-19 | Command-boundary Quick Add / settlement gates + outbox | IN_PROGRESS |
| UX-22 | No silent zero; blocked exports/allocations/settlements when incomplete | IN_PROGRESS |
| ACC-11 | Permission + person_balance_incomplete zero-mutation | IN_PROGRESS (surface) |

## 7. Exact final SHA

**Residual implementation:** `c912c593fff56f6a66229e400f0ddc5c9ee113be`  
**Final HEAD:** `952e5147621bd396497f8591b1f954d1af9e0cba`  
Expected: analyze clean; 701 PASS / 2 SKIP; five CI SUCCESS.  
Actual: analyze clean (infos only); local + GitHub Actions **701 PASS / 2 SKIP**; five CI SUCCESS on `952e514`.

E1-A remains **NOT ACCEPTED**. GATE-06 open. P6-I1 OPEN / NOT ACCEPTED.
