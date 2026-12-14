# E2-A — Industry Profiles, Capabilities and Enabled Asset Integrity

**Package status:** NOT ACCEPTED pending independent review.  
**Scope:** Bounded DEV evidence for PRD-04, PRD-08, PRD-09, PRD-10, PRD-11, MIX-01 only.  
**Not:** product acceptance, six-industry transaction completion, final UI, production, server-enforced industry policy.

**Baseline (governance tip):** `26d98b400d633ec4c19608af7661372ce32b273b`  
**Immutable reviewed documentation HEAD:** `628df8c9ca78d9f638781d7fc09c72ee6891db1b`  
**Accepted C5 reviewed HEAD:** `7e68311653c24545f5bea643696b6a63f45f71e7`  
**Prior reviewed E2-A tip (NOT ACCEPTED):** `a187c6b13fe898ac9bd1f69398194372b3f7f0d3`  
**Prior compound key-presence implementation:** `fe2474aad2b6ccc91528fda6ff28369b7d46c6c6`  
**Exact compound identity implementation:** `b5b5ed73e92ae232903c6b7b0348ba88cd94b0df`  
**Exact compound identity evidence HEAD:** `975553d3e23d6396981141fe8d6fa6ea825bc4cd` (docs pin of impl `b5b5ed7…`; tip may advance with CI notes)  
**Branch:** `feature/e2a-industry-capabilities` (base `docs/project-memory-sync`)  
**Draft PR:** [#198](https://github.com/sepehrraeisi/ZAR/pull/198) — open, Draft, **NOT ACCEPTED**

## Exact compound replay identity (final residual)

Independent review of `a187c6b…` / `fe2474a…` found that `allPresent` (requested keys ⊆ persisted keys) falsely classified **subset** replays as identical compound replays.

### Correction

1. Shared planner `ZarQuickAddCompoundPlanner` / `ZarQuickAddCompoundPlan` is the single shape authority for the Quick Add bridge and the application industry gate.
2. Exact identical replay requires:
   - key-set **equality** against authoritative persisted keys under `qa:<opsDocumentId>:`;
   - per-command canonical payload **fingerprint** equality (domain fingerprint protections preserved).
3. Under asset restriction, reject subset, superset, substituted-child, and changed-child-payload requests with `industry_compound_conflict`.
4. Unrelated idempotency keys are not replay authorization; only the ops-root compound identity is compared.
5. Permission, workspace, readiness, and balance-completeness controls remain; explicit fulfillment / settlement of existing obligations remains permitted; re-enable → fresh trade remains permitted.
6. Enabled-asset amendment semantics are unchanged (not silently expanded).

### Regression matrix (BUY and SELL)

Outbox-enabled unified **file** SQLite fixtures assert for every rejection and identical replay:

- no new AccountingEvent / JournalEntry / physical movement / obligation mutation;
- no additional pending outbox entries;
- no `opsWriter` invocation;
- durable canonical equality (`e1c5DurableCanonical`);
- real operational persistence: `zar_deals` row count + canonical deal dump unchanged (not only a Boolean callback flag);
- SQLite close/reopen durable replay (not claimed as full OS/device restart).

Covered cases per side: agreement-only identical; agreement→added delivery; agreement→added prepay/advance; full compound identical; full→agreement-only subset; money→agreement-only subset; delivery→substituted money child; same child key changed quantity; same child key changed settlement; explicit fulfillment after disable; re-enable fresh trade; reopen exact replay + subset reject.

## Preserved work

Quick Add industry gate; shared `assetFromDraft`; `disableAsset` authoritative authz; Fixtures A/B; SQLite durable comparisons; C5 parity; prior compound extension bypass fix.

## Shared PB industry config (E3 — incomplete)

No multi-device enforcement. Device/process restart unclaimed. No server-side industry enforcement claim.

## Verification (local; tip after push)

| Suite | Result | Notes |
| --- | ---: | --- |
| Focused exact-identity cases | 2 PASS | BUY + SELL matrices |
| `test/industry/` directory | 29 PASS | includes adaptive |
| Full `flutter test` | 816 PASS / 1 SKIP | SKIP != PASS |
| Analyze | exit 0 / 25 infos | pre-existing |
| C5 Dart agg/sem/hydrate | 34 / 34 / 34 | `rejectionChecks=19` |
| Durable rejection (`denied writes leave durable`) | 1 PASS | C1 integrity |
| Shared PB industry config | incomplete | E3 |
| Five CI @ exact HEAD | record after push | — |

## Non-claims

InitialStatus unchanged (153). ACC-20/21 open. GATE-05 product open. GATE-06 open. P6-I1 OPEN. C5 at/effectiveAt → E3/E5. ECC FALLBACK. No server-side industry enforcement. No product/production acceptance. No merge / force push / production / automatic E2-B.
