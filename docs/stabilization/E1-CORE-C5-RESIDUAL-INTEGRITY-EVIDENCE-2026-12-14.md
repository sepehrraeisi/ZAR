# E1-C5 — Residual referential and cost integrity

**Status: NOT ACCEPTED.** Pending independent review.  
**Not** product acceptance, production authorization, or activation of the canonical engine.  
**Requirement IDs in scope:** GATE-05, with continued parity evidence for ACC-01–ACC-19, ACC-22–ACC-24, RPT-01–RPT-13, CAP-01–CAP-06. InitialStatus values are unchanged. RPT-14 stays DESIGN. ACC-20 and ACC-21 stay open.

Preserves accepted P1–P5, E1-A, E1-B and C1–C4. Does not reopen the verified C3 temporal-return or manual-role-account-mismatch corrections.

| | |
|---|---|
| Residual integrity SHA | `8a2b8fc4c85cf649ba6cf89c05493f38fed50fa1` |
| Evidence tip HEAD | `5fa40859d668d3d5910415fff27b6998e036c2ea` |
| Prior verified semantic HEAD | `0614a397d567b4947aae8015e9045ef4a0d1c5d5` |
| Implementation base | `8d7b6deb6b5fbe35a88f9417476d29cbc50defef` |
| Branch | `feature/e1-core-c5-cross-engine-parity` |
| Draft PR | #196 |
| PocketBase | 0.40.4. Local Windows zip SHA256 `81C30964508FA7DF15FE4571A6EE39E059859C566DAD03EBF181AEBE07366C3E`. CI Linux pin unchanged: `9042ec818570e79c3628dadcd0a756c1496d9e1173918ec409d133c02f82e5fa` |

## What this residual package corrects

### 1. Server cost and obligation integrity

Ordinary owned-sale delivery in `zar_accounting.js` now calls the shared `zarCorrRequireLayerReconciled` guard before COGS allocation. Workspace-owned quantity must reconcile to the cost layer. Valid WAC, legitimate zero COGS, clean provisional operations and existing valid sales are preserved. No production repair logic was added.

C3 history guards now fail closed on missing fulfilment quantity, missing fulfilment event reference, missing persisted remaining, and original fulfilments that point at a missing obligation. Missing fields are not treated as zero. Orphan fulfilment rows are not treated as valid evidence.

Focused disposable PocketBase corruption-injection cases (`pocketbase_accounting_e1_c5_corruption_test.py`):

1. Authoritative owned inventory 100g with inconsistent cost layer 150g / 1.6B TOMAN → ordinary 10g sale delivery rejected; durable rows unchanged.
2. Return with inconsistent original asset fulfilment quantity → rejected; durable rows unchanged.
3. Return with unexplained obligation remaining → rejected; durable rows unchanged.

Injection uses the existing disposable lab gate (`zar_accounting_test_inject.enabled` / `ZAR_ACCOUNTING_TEST_INJECT`) through `/api/zar/accounting/test/inject-corruption`. This is synthetic corruption for integrity tests, not database recovery and not a repair workflow. Accounting Record API remains denied.

### 2. Semantic reference contract through hydration

Obligation semantic identity is now `creationStep|kind|direction|asset|person|tradeId|original`, with a deterministic `#n` suffix when one fixture step creates multiple similar obligations. Fulfilments reference that stable `obligationRef`. Orphan / unresolved fulfilments are retained in the document and fail the invariant. Exact return and reversal links are checked against the fixture-intended original step, not merely against event type. Aggregate projections A–E and the existing numerical fixtures are unchanged.

Hydration now compares the complete normalized semantic document from the actual PocketBase run (`build/e1-c5/semantics/<id>.json`) to the semantic document produced from the hydrated SQLite/Dart store. The expected document is not regenerated from the hydrated store alone.

Negative comparator contracts that must fail:

- Swapped fulfilment obligation refs with unchanged AR totals
- Orphan fulfilment evidence
- Return linked to another valid delivery instead of the intended one
- Semantic relationship lost during hydration while aggregates stay equal

## Counts (residual verification)

| Measure | Count |
|---|---|
| Dart scenarios / steps | 34 / 108 |
| Dart aggregate matches | 34 |
| Dart detailed semantic matches | 34 |
| PocketBase aggregate matches | 34 |
| PocketBase detailed semantic matches | 34 |
| Cross-engine aggregate matches | 34 |
| Cross-engine detailed semantic matches | 34 |
| Exact hydration semantic matches | 34 |
| Durable rejection checks | 19 per engine |
| Server corruption-injection cases | 3 / 3 PASS |
| Live outbox synchronization | PASS |
| Flutter regression | **794 PASS / 1 SKIP** |
| Analyze | exit 0, 25 pre-existing infos |
| Policy-blocked rows | 9, printed BLOCKED, not matched |

The remaining skip is `zar_backup_v11_live_drain_test.dart` without `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`. No shared lab or production credentials were used.

## Local prints

- Dart: `E1-C5 dartScenarios=34 dartSteps=108 dartAggregate=34 dartSemantic=34 rejectionChecks=19 dartMatched=34`
- PocketBase: `E1-C5 pbScenarios=34 pbSteps=108 pbAggregate=34 pbSemantic=34 crossAggregate=34 crossSemantic=34 rejectionChecks=19 pbMatched=34 sync=PASS`
- Hydration: `E1-C5 hydratedSnapshots=34 exactHydrationSemanticMatches=34`
- Corruption: `E1-C5 serverCorruptionInjectionCases=3/3`

## CI wiring

`phase_a2_ci.yml` now also runs `pocketbase_accounting_e1_c5_corruption_test.py` in both the authorization job and the Flutter parity job after the main parity runner.

## ECC / review

ECC remains **FALLBACK**. No independent agent execution is claimed. Fresh review of this residual package is still required before any acceptance claim.

## Still out of scope

No broader architecture rewrite, second accounting engine, reopening accepted packages, invented historical WAC, automatic financial repair, E2 expansion, production activation, merge, force-push or deployment. ACC-20 and ACC-21 remain open. RPT-14 remains DESIGN.
