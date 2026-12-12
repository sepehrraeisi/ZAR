# E1-A — Application contracts & financial authority (evidence)

**Status:** FINAL INTEGRITY GATE corrections on `feature/e1a-application-contracts` — **NOT ACCEPTED** until independent review.  
**Base HEAD:** `076654289074abed690d1e7a3e90a9b09676f124` (PR #189 preserved).  
**Prior closure tip:** `56d00f8e83ea0484afd199df78df220173acbfaa` (five CI SUCCESS; 696 PASS / 2 SKIP).  
**E1-A integrity tip:** `996510d98e88ee8d8156f308a3d65bea003319f8`  
**Branch tip (docs + CI):** `609a233937f9fc995f3396a91fa39b8b331bc87c`  
**CI (exact tip `609a233`):** five checks SUCCESS — `flutter-checks`, `pocketbase-authorization`, `secrets-scan`, `dependency-sbom`, `GitGuardian Security Checks` (GitHub Actions: **700 PASS / 2 SKIP**).  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/190 → `feature/p6-ui-implementation`  
**Requirement IDs:** PRD-03, ACC-22, TX-19, UX-22, ACC-11.  
**ECC:** FALLBACK (native ECC Task enum unavailable).  
**Reviews:** `docs/stabilization/E1A-ECC-FALLBACK-REVIEW-2026-12-11.md`

## 0. Final integrity gate (independent review of tip `56d00f8`)

| # | Defect | Fix |
|---|--------|-----|
| 1 | Partial fulfilment rows marked COMPLETE (e.g. 100→40 persisted, only 20 recorded → 80) | `ZarObligationScope`: durable ack+prov history must explain `original−remaining` (current); scope rem not compared across scopes |
| 2 | Closed obligation without history → historically confirmed zero | as-of / current: INCOMPLETE; never auto-COMPLETE zero |
| 3 | Control journal ≠ unsafe fallback upgraded to COMPLETE | `_scopedObligationRemainingAsOf` keeps INCOMPLETE; control is not obligation-specific evidence |
| 4 | Incomplete person balance still allowed Quick Add / allocation | Shell blocks incomplete for Quick Add + `_openAllocation`; exports already blocked |

**Preserved:** P1–P5 fixtures; application architecture; production `foundationEnabled=false`; p3c shell E2E limitation; two snapshot SKIPs.  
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
| A–I | prior e1a groups | prior independent amounts | PASS |
| J1 | partial history 100/40/20 → rem 80 incomplete | incomplete | PASS |
| J2 | closed without fulfilment history | not complete confirmed zero | PASS |
| J3 | multi-obligation same person; one incomplete | person balance incomplete | PASS |
| J4 | control recovers 60M without obligation evidence | subsidiary incomplete | PASS |
| p3c | source + command/SQLite/outbox; shell E2E limitation | documented | PASS |

**p3c shell E2E limitation:** full `repository_phase_a2_app_v2` + ConfirmedQuickAddSheet widget pump remains brittle (Persian formatters / catalog). Coverage = source wiring of real shell path + exact command boundary with SQLite/outbox — not claimed as full shell UI E2E.

Source: `test/accounting/zar_e1a_application_contracts_test.dart` (group `J. fulfilment history integrity gate`), `test/accounting/zar_accounting_p3c_ui_bridge_test.dart`

### Local verification

| Check | Result |
|-------|--------|
| `flutter analyze --no-fatal-infos` | 0 errors (infos only) |
| `flutter test` | **700 PASS / 2 SKIP** |
| Production defaults | `foundationEnabled=false` |

## 3. Snapshot SKIPs (preserved)

1. `test/zar_backup_v11_live_drain_test.dart` — live drain snapshot.  
2. `test/accounting/zar_accounting_sync_acceptance_test.dart` — requires `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE`.

## 4. Dart ↔ PocketBase parity gaps (unchanged)

See `docs/stabilization/E1A-DART-PB-PARITY-GAPS-2026-12-11.md`. Not expanded in this gate.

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
| ACC-22 | Scoped obligation + durable history integrity | IN_PROGRESS |
| TX-19 | Gated Quick Add / trade commands + outbox evidence | IN_PROGRESS |
| UX-22 | No silent zero/legacy; blocked exports/allocations when incomplete | IN_PROGRESS |
| ACC-11 | Permission gate + denial zero-mutation | IN_PROGRESS (surface) |

## 7. Exact final SHA

**Integrity implementation:** `996510d98e88ee8d8156f308a3d65bea003319f8`  
**Verified CI tip:** `609a233937f9fc995f3396a91fa39b8b331bc87c`  
Expected: analyze clean; 700 PASS / 2 SKIP; five CI SUCCESS.  
Actual: analyze clean (infos only); local + GitHub Actions **700 PASS / 2 SKIP**; five CI SUCCESS on `609a233`.

E1-A remains **NOT ACCEPTED**. GATE-06 open. P6-I1 OPEN / NOT ACCEPTED.
