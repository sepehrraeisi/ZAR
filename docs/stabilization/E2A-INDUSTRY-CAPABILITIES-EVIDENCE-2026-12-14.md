# E2-A — Industry Profiles, Capabilities and Enabled Asset Integrity

**Package status:** NOT ACCEPTED pending independent bounded DEV review.  
**Scope:** Bounded DEV evidence for PRD-04, PRD-08, PRD-09, PRD-10, PRD-11, MIX-01 only.  
**Not:** product acceptance, six-industry transaction completion, final UI, production, server-enforced industry policy.

**Baseline (governance tip):** `26d98b400d633ec4c19608af7661372ce32b273b`  
**Immutable reviewed documentation HEAD:** `628df8c9ca78d9f638781d7fc09c72ee6891db1b`  
**Accepted C5 reviewed HEAD:** `7e68311653c24545f5bea643696b6a63f45f71e7`  
**Prior reviewed E2-A tip (subset defect):** `a187c6b13fe898ac9bd1f69398194372b3f7f0d3` / impl `fe2474aad2b6ccc91528fda6ff28369b7d46c6c6`  
**Exact compound identity implementation:** `b5b5ed73e92ae232903c6b7b0348ba88cd94b0df`  
**Exact compound identity docs pin:** `975553d3e23d6396981141fe8d6fa6ea825bc4cd`  
**Exact branch tip (CI / final evidence):** `932c8d3484b6e697179c4a04b01a86a583cdc0e0`  
**Branch:** `feature/e2a-industry-capabilities` (base `docs/project-memory-sync`)  
**Draft PR:** [#198](https://github.com/sepehrraeisi/ZAR/pull/198) — open, Draft, **NOT ACCEPTED**

Independent source review of tip `932c8d3…` confirmed the subset-replay defect is addressed at code level. This document closes **final evidence recording** only (no further implementation in this step).

## Exact compound replay identity

1. Shared planner `ZarQuickAddCompoundPlanner` / `ZarQuickAddCompoundPlan` is the single shape authority for the Quick Add bridge and the application industry gate.
2. Exact identical replay requires:
   - key-set **equality** against authoritative persisted keys under the ops-document namespace;
   - per-command canonical payload **fingerprint** equality (domain fingerprint protections preserved).
3. Under asset restriction, reject subset, superset, substituted-child, and changed-child-payload requests with `industry_compound_conflict`.
4. Unrelated idempotency keys are not replay authorization.
5. Permission, workspace, readiness, and balance-completeness controls remain; explicit fulfillment / settlement of existing obligations remains permitted; re-enable → fresh trade remains permitted.
6. Enabled-asset amendment semantics are unchanged (not silently expanded).

### `opsDocumentId` namespace invariant (`persistedKeys`)

Compound identity discovery uses a **strict prefixed namespace**, not a loose substring search:

| Piece | Form |
| --- | --- |
| Root | `qa:<opsDocumentId>` via `ZarQuickAddCompoundPlanner.rootFor` |
| Child keys | `qa:<opsDocumentId>:trade` \| `:delivery` \| `:prepay` \| `:advance` |
| Discovery prefix | `qa:<opsDocumentId>:` (**trailing colon required**) |

`persistedKeys(store, opsDocumentId)` returns every `idempotencyToEventId` key that `startsWith(prefix)` where `prefix = root + ':'`.

**Invariant consequences:**

- Only keys belonging to **this** ops document’s Quick Add compound are collected.
- A different `opsDocumentId` that shares a string prefix with another id does **not** collide, because the delimiter after the full id is `:`. Example: prefix `qa:cmp-full:` matches `qa:cmp-full:trade` and does **not** match `qa:cmp-full-extra:trade`.
- Non-`qa:` keys and keys for other ops documents are excluded; they never authorize replay.
- Exact identical replay still additionally requires key-set **equality** with the **intended** plan keys and per-key fingerprint equality — presence under the prefix alone is insufficient.

## Regression matrix (BUY and SELL)

Outbox-enabled unified **file** SQLite fixtures assert for every rejection and identical replay:

- no new AccountingEvent / JournalEntry / physical movement / obligation mutation;
- no additional pending outbox entries;
- no `opsWriter` invocation;
- durable canonical equality (`e1c5DurableCanonical`);
- real operational persistence: `zar_deals` row count + canonical deal dump unchanged;
- SQLite close/reopen durable replay (**not** claimed as full OS/device restart).

## Preserved work

Quick Add industry gate; shared `assetFromDraft`; `disableAsset` authoritative authz; Fixtures A/B; SQLite durable comparisons; C5 parity; prior compound extension bypass fix.

## Shared PB industry config (E3 — incomplete)

No multi-device enforcement. Device/process restart unclaimed. No server-side industry enforcement claim.

## Verification

### Local (pre-push)

| Suite | Result | Notes |
| --- | ---: | --- |
| Focused exact-identity cases | 2 PASS | BUY + SELL matrices |
| `test/industry/` directory | 29 PASS | includes adaptive |
| Full `flutter test` | 816 PASS / 1 SKIP | SKIP != PASS |
| Analyze | exit 0 / 25 infos | pre-existing |
| C5 Dart agg/sem/hydrate | 34 / 34 / 34 | `rejectionChecks=19` |
| Durable rejection (`denied writes leave durable`) | 1 PASS | C1 integrity |
| Shared PB industry config | incomplete | E3 |

### CI on exact tip `932c8d3484b6e697179c4a04b01a86a583cdc0e0`

| Check name | Conclusion | Job / check-run ID | Workflow run ID |
| --- | --- | ---: | ---: |
| `flutter-checks` | **SUCCESS** | `151938950224` | Phase A2 `49369720706` |
| `pocketbase-authorization` | **SUCCESS** | `151938950031` | Phase A2 `49369720706` |
| `secrets-scan` | **SUCCESS** | `151938948900` | Supply Chain `49369720467` |
| `dependency-sbom` | **SUCCESS** | `151938949373` | Supply Chain `49369720467` |
| `GitGuardian Security Checks` | **SUCCESS** | `151939173863` | GitGuardian |

**`flutter-checks` job log confirmation (same tip):**

- Full Flutter tests: **816 tests passed, 1 skipped** (`zar_backup_v11_live_drain_test` — SKIP ≠ PASS).
- Web build: `flutter build web --debug` → **`✓ Built build/web`**.

## InitialStatus integrity

`docs/product/TITAN-GOLD-REQUIREMENTS.csv`: **153** rows; **unchanged** vs base `docs/project-memory-sync`.  
InitialStatus distribution (immutable): BASELINE 45, PARTIAL 48, DESIGN 30, PLANNED 22, DECISION 7, REJECTED 1.

## Memory consistency

| Artifact | Alignment |
| --- | --- |
| Project State | E2-A exact compound identity tip / Draft #198 / **NOT ACCEPTED** |
| Coverage matrix (+ CSV) | PRD-04/08/09/10/11, MIX-01 → DRAFT exact compound identity — **NOT ACCEPTED**; PB shared config E3 |
| Current blockers | Industry readiness + shared PB config E3; ACC-20/21, GATE-05 product, GATE-06, P6-I1 open |
| This evidence | Tip `932c8d3…`, impl `b5b5ed7…`, five CI SUCCESS |

## Non-claims

InitialStatus unchanged (153). ACC-20/21 open. GATE-05 product open. GATE-06 open. P6-I1 OPEN. C5 at/effectiveAt → E3/E5. ECC FALLBACK. No server-side industry enforcement. No product/production acceptance. No merge / force push / production / automatic E2-B. DEV evidence ≠ product acceptance ≠ production readiness.
