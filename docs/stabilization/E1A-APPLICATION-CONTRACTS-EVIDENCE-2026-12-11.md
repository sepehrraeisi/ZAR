# E1-A — Application contracts & financial authority (evidence)

**Status:** CORRECTION GATE implemented on `feature/e1a-application-contracts` — **NOT ACCEPTED** until independent review.  
**Base HEAD:** `076654289074abed690d1e7a3e90a9b09676f124` (PR #189 preserved).  
**Prior Draft tip (CI fail):** `909e6596aa89ae4fbd94859c34430545ae652e6c` (p3c wiring).  
**Prior tip after wiring fix:** `ae2a77f231323d53f16f06acd142468784e75bc5`.  
**E1-A correction implementation:** `742aa65c4c774e66057d189501b06ea62b2c6fb6`  
**Draft PR tip (CI):** `a1a8416f7c53ab010ed6d52120879725f80300cf`  
**CI (exact tip):** five checks SUCCESS — `flutter-checks`, `pocketbase-authorization`, `secrets-scan`, `dependency-sbom`, `GitGuardian Security Checks`.  
**Draft PR:** https://github.com/sepehrraeisi/ZAR/pull/190 → `feature/p6-ui-implementation`  
**Requirement IDs:** PRD-03, ACC-22, TX-19, UX-22, ACC-11 (permission surface).  
**ECC:** FALLBACK role contexts (native ECC Task enum unavailable in this Cursor build).  
**Reviews:** `docs/stabilization/E1A-ECC-FALLBACK-REVIEW-2026-12-11.md`

## 0. Correction gate (independent review of Draft #190)

| Defect | Fix | Source / test |
|--------|-----|---------------|
| p3c CI: obsolete `postFromQuickAddDraft` shell assert | Shell → `ZarFinancialCommands.postQuickAdd`; source assert + behavioral SQLite+outbox | `zar_accounting_p3c_ui_bridge_test.dart` |
| Obligation scope used present `remaining` / `isOpen` | Shared `ZarObligationScope` (original − in-scope fulfilments); confirmed vs operational | `zar_obligation_scope.dart`; E fixtures |
| Unavailable → empty buckets look zero | Nullable balance + `financialUnavailable` through People / Person detail / Quick Add / statement / Cashbox / Home | shell + screens |
| Mixed FX/coin/silver under operational inventory | Canonical FX/silver/gold summaries; coin + manufactured → `ناموجود` | Home foundation path |
| Thin permission gates | `ZarFinancialPermissionGate` on all commands + summary/person queries | commands/queries + D/F tests |
| AR/AP missing roles → silent zero | `null` + incomplete completeness | F fixture |
| Purchase position / carrying honesty | Current WAC layer flag + note; scoped obligations | A + queries |

**Preserved:** application architecture; accounting engine; A–D + P5 acceptance; snapshot SKIPs; production `foundationEnabled=false`.  
**Excluded:** E1 Core expansion, E2, visual redesign, foundation prod activation, legacy deletion, merge, force-push, production deploy.

## 1. Write-path inventory (actual call paths)

| Path | Symbol / entry | Classification |
|------|----------------|----------------|
| Quick Add (foundation) | Shell `_financialCommands.postQuickAdd` → bridge → `ZarCanonicalLiveWriter` (+ outbox when unified DB) | `canonical-bridge` |
| Purchase / sale / delivery / collection / payment | `ZarFinancialCommands.*` gated | `canonical-bridge` |
| Manual JE reversal | `postManualJournalReversal` + gate | gated surface (ACC-11) |
| Legacy writers | when `foundationEnabled=false` | `legacy-only` (production default) |

## 2. Read-path inventory

| Consumer | Authority rule |
|----------|----------------|
| Home KPIs | `getFinancialSummary` (roles, permission-gated workspace) |
| Home inventory | Canonical gold/FX/silver; coin+manufactured `ناموجود` under foundation |
| Cashbox | `projectCashbox` + `financialUnavailable` |
| People / Person detail | `projectPersonBalance`; null ≠ zero; share/Quick Add blocked when unavailable |
| Reports hub | Opens only when ready + sensitive permission; AR/AP via roles |

## 3. Shared obligation reconstruction

`ZarObligationScope.remaining` is the single algorithm for:

- `ZarCanonicalCustomerBalance`
- `ZarReportingEngine._obligationRemainingAsOf`
- `ZarFinancialQueries.projectPurchasePosition`

Rules:

1. Opening event must be in-scope.  
2. With fulfilment history: `original − Σ in-scope fulfilments` (`includesEvent`). Rejected/conflict/missing sync excluded.  
3. Without history + mutated remaining: **incomplete**; confirmed uses original (no silent provisional nets); operational uses live remaining but still incomplete.  
4. Full provisional settlement: confirmed remains open; operational may close.

## 4. Authority rules

1. `!foundationEnabled` → **legacy** (production).  
2. `foundationEnabled && canonicalReady` → **canonical**.  
3. `foundationEnabled && !canonicalReady` → **unavailable** (no silent legacy).  
4. Permission gate: missing workspace / invalid role / cross-workspace / revoked / actor mismatch → deny (zero mutations).  
5. Simple/Professional / industry profile never elevate privileges.  
6. Missing AR/AP system roles → `null` balances + incomplete (not zero).

## 5. Independent fixtures (Expected → Actual)

| ID | Test name (abbrev.) | Expected | Actual |
|----|---------------------|----------|--------|
| A | partial purchase via contracts | inv 40, carry 400M, AP 100M, exec 600M, remain 700M, profit 0 | PASS |
| B | confirmed AR 100M + provisional 40M; rejected ignored | conf 100 / ops 60 | PASS |
| C | foundation on, repo null | unavailable, value null | PASS |
| D | member/cross-workspace / mode no elevate; denied writes zero change | denials; journals/movements/obligations unchanged | PASS |
| E1 | fulfilment history AR/AP/gold scopes | conf original; ops net provisional only | PASS |
| E2 | full provisional settlement | confirmed open 100; ops 0 | PASS |
| E3 | missing fulfilment history | incomplete / unsafe | PASS |
| F | missing AR/AP roles; summary permission deny | null / unavailable | PASS |
| p3c source | shell wires `ZarFinancialCommands` / `postQuickAdd` | contains | PASS |
| p3c behavioral | commands → SQLite revenue/COGS/qty + outbox↑ | PASS | PASS |
| defaults | production → legacy | legacy | PASS |

Source: `test/accounting/zar_e1a_application_contracts_test.dart`, `test/accounting/zar_accounting_p3c_ui_bridge_test.dart`  
P5 preserved: `test/accounting/zar_accounting_p5_acceptance_scenario_test.dart`.

### Local verification

| Check | Result |
|-------|--------|
| `flutter analyze --no-fatal-infos` | 0 errors (infos only) |
| `flutter test` | **691 PASS / 2 SKIP** (snapshot SKIPs preserved) |
| Production flag defaults | `foundationEnabled=false` unchanged |

## 6. Dart ↔ PocketBase parity (unchanged open gaps)

See `docs/stabilization/E1A-DART-PB-PARITY-GAPS-2026-12-11.md`. Snapshot-dependent SKIPs preserved.

## 7. E1 Core limitations (not fabricated in E1-A)

- Cost layers are workspace-wide WAC, not cashbox-partitioned confirmed historical cost.  
- Manufactured gold distinct identity → E2.  
- Coin canonical identity projection → unsupported (`ناموجود` under foundation).  
- Full manual JE product beyond ACC-11 gate surface.  
- Reports hub not fully wrapped in `ZarFinancialQueries` envelope.

## 8. Requirement coverage (slice)

| ID | Evidence | Status |
|----|----------|--------|
| PRD-03 | Authority + unavailable path | IN_PROGRESS (E1-A) |
| ACC-22 | Scopes + fulfilment reconstruction | IN_PROGRESS |
| TX-19 | Gated purchase/sale/collection/payment/Quick Add | IN_PROGRESS |
| UX-22 | No silent legacy; ناموجود / blocked exports | IN_PROGRESS |
| ACC-11 | Permission gate + denial zero-mutation | IN_PROGRESS (surface only) |

E1-A remains **NOT ACCEPTED**. GATE-06 open. P6-I1 OPEN / NOT ACCEPTED.

## 9. Deferred

- Full E1 Core; E2; manufactured-gold identity.  
- Broader Dart↔PB parity.  
- Snapshot SKIP resolution.  
- Production foundation activation.  
- Merge / release.
