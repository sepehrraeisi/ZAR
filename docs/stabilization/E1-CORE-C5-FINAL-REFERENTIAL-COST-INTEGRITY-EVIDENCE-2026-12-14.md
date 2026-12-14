# E1-C5 — Final referential evidence and missing cost integrity

**Status: NOT ACCEPTED.** Pending independent review.  
**Not** product acceptance or production activation.  
Preserves verified residual semantic/cost corrections at `8a2b8fc` / tip `7181103`. Does not reopen C3 temporal-return or manual-role corrections.

| | |
|---|---|
| Exact tip HEAD | `9bbe061eda07c97ba76656048821c1303a62e5e0` |
| Implementation SHA | `171b0754740adcc0237ebc1b1b73aa80ba2fe67c` |
| Prior tip HEAD (preserved) | `71811032842c76edb248f75dd9c729c37345e7b8` |
| Residual integrity SHA (preserved) | `8a2b8fc4c85cf649ba6cf89c05493f38fed50fa1` |
| Branch | `feature/e1-core-c5-cross-engine-parity` |
| Draft PR | #196 |
| Requirement IDs | GATE-05 (+ parity evidence for ACC-01–ACC-19, ACC-22–ACC-24, RPT-01–RPT-13, CAP-01–CAP-06). InitialStatus unchanged. ACC-20/21 open. RPT-14 DESIGN. |
| CI on tip HEAD | All five required checks **SUCCESS** (runs `49316655631`, `49316655719`) |

## Corrections in this package

### 1. Fulfilment event existence (PB ↔ Dart operational contract)

`server/pb_hooks/zar_accounting_corrections.js` `zarCorrRequireExplainedHistory` now requires:

- Obligation creation `eventId` exists in the same workspace.
- Each fulfilment `eventId` exists in the same workspace (nonempty dangling ids fail closed).
- Foreign workspace attribution on fulfilment rows/data fails closed.
- Fulfilment quantity present, positive, normalized.
- Fulfilment `at` present/valid, not before obligation `openedAt`, and not after the correction cutoff.
- Persisted remaining explained only by usable fulfilment history.

Dart `ZarObligationScope` now also treats fulfilment `at` before `openedAt` as unusable evidence (skipped for durable counts; marks reconstruction incomplete), matching the fail-closed correction path.

Independent fixture: AR original `300,000,000`, fulfilment `100,000,000`, remaining `200,000,000`, fulfilment `eventId` nonempty but missing → return rejected on Dart and disposable PocketBase; durable rows unchanged.

Also covered: foreign-workspace event reference; fulfilment effective date before obligation openedAt.

### 2. Missing carrying cost ≠ zero

Ordinary owned-sale delivery and shared `zarCorrRequireLayerReconciled` / acquireOnto / purchase-return layer reads use `requireCarryingCost` — missing/null/empty rejected; malformed rejected by `zarAcctNormalizeIntString`; explicit `"0"` preserved.

Dart structural boundary: `ZarCostBasisLayer.carryingCostToman` is `BigInt`; missing field cannot be represented in-memory. Ingestion `fromMap` without the field throws `FormatException`. Documented and tested. Opening inventory still requires positive toman on both engines; explicit zero is verified by setting the authoritative layer field to `0` after create, then selling (zero COGS).

### 3. Inject gate closed

Disposable server without `zar_accounting_test_inject.enabled` / `ZAR_ACCOUNTING_TEST_INJECT` rejects `/api/zar/accounting/test/inject-corruption` and leaves durable rows unchanged. Auth + workspace membership still required when the gate is open. Injection remains synthetic corruption, not recovery/repair.

## Counts

Local verification on implementation `171b075` (docs tip `9bbe061`):

| Measure | Result |
|---|---|
| Dart scenarios / steps | 34 / 108 |
| Dart aggregate / semantic | 34 / 34 |
| PocketBase aggregate / semantic | 34 / 34 |
| Cross-engine aggregate / semantic | 34 / 34 |
| Exact hydration semantic | 34 |
| Durable rejection checks | 19 |
| Server corruption-injection cases | **9 / 9** |
| Live outbox sync (local disposable) | PASS |
| Flutter | **799 PASS / 1 SKIP** |
| Analyze | exit 0, 25 pre-existing infos |
| Policy-blocked | 9, not PASS |

GitHub Actions on tip `76424df` (docs pin of this package):

| Check | Result | Run |
|---|---|---|
| flutter-checks | SUCCESS — 799 passed, 1 skipped; **sync=PASS** (job `151753654862`) | [49318139727](https://github.com/sepehrraeisi/ZAR/actions/runs/49318139727) |
| pocketbase-authorization | SUCCESS — pb 34/108; agg/sem 34; rejection 19; corruption **9/9**; sync=NOT EXECUTED *(this job does not run Dart round trip)* | same run |
| secrets-scan | SUCCESS | [49318140087](https://github.com/sepehrraeisi/ZAR/actions/runs/49318140087) |
| dependency-sbom | SUCCESS | same run |
| GitGuardian Security Checks | SUCCESS | dashboard |

Remaining SKIP: `zar_backup_v11_live_drain_test.dart` without lab credentials. CI live sync is PASS in flutter-checks; pocketbase-authorization correctly reports sync=NOT EXECUTED for its own invocation. Later strict-decimal package: `docs/stabilization/E1-CORE-C5-STRICT-DECIMAL-VALIDATION-EVIDENCE-2026-12-14.md`.

## Source paths

- `server/pb_hooks/zar_accounting_corrections.js`
- `server/pb_hooks/zar_accounting.js`
- `lib/domain/accounting/zar_obligation_scope.dart`
- `server/tests/pocketbase_accounting_e1_c5_corruption_test.py`
- `test/accounting/zar_e1_c5_residual_integrity_test.dart`

## ECC

FALLBACK. No independent agent execution claimed.

## Exclusions honored

No second engine, no historical WAC policy, no automatic repair, no E2, no master-register rewrite, no merge/deploy/force-push. All 153 Requirement IDs and InitialStatus preserved.
