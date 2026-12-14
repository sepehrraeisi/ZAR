# E2-A — Industry Profiles, Capabilities and Enabled Asset Integrity

**Package status:** NOT ACCEPTED pending independent review.  
**Scope:** Bounded DEV evidence for PRD-04, PRD-08, PRD-09, PRD-10, PRD-11, MIX-01 only.  
**Not:** product acceptance, six-industry transaction completion, final UI, production, server-enforced industry policy.

**Baseline (governance tip):** `26d98b400d633ec4c19608af7661372ce32b273b`  
**Immutable reviewed documentation HEAD:** `628df8c9ca78d9f638781d7fc09c72ee6891db1b`  
**Accepted C5 reviewed HEAD:** `7e68311653c24545f5bea643696b6a63f45f71e7`  
**Prior reviewed E2-A tip (NOT ACCEPTED):** `12da84cb97870f5600ce6f404695ebd189835d03`  
**Prior residual implementation:** `4e13998e555c207f8659a17f8bb0baa38836f4a3`  
**Final residual tip:** record after push on Draft [#198](https://github.com/sepehrraeisi/ZAR/pull/198)  
**Branch:** `feature/e2a-industry-capabilities` (base `docs/project-memory-sync`)

## Final residual corrections

1. **Non-bypassable local authority:** `ZarLocalIndustryTradingAuthority` resolves authoritative SQLite config for the command workspace. Caller-supplied `industryProfile` is ignored for trading permission. Omitted/stale/foreign profiles cannot bypass. Unconfigured workspaces remain legacy-compatible; malformed config fails closed. Wired into `repository_phase_a2_app_v2` financial commands.
2. **Authorized mutation path:** `ZarIndustryConfigurationCommands` binds trusted membership → validation → persistence. Direct repository saves remain data-layer only.
3. **Strict validation:** `ZarEnabledTradingAssets` rejects duplicate identities, duplicate/unknown display-order keys, invalid defaults/identifiers at construct/fromMap.
4. **Durable evidence:** Fixtures A/B use file-backed SQLite + `e1c5DurableCanonical` (events/journals/lines/movements/obligations/fulfilments/costBasis/receipts/audits/outbox). Memory fingerprint retained as semantic aid only — not claimed as complete DB-row evidence. Storage-write failure after closed DB returns `false`.
5. **Fixture B numbers:** owned EUR 450 / carrying 27M / revenue 3.5M / COGS 3M / gross+net profit 500k / AR 3.5M / assets+equity 30.5M / liabilities 0; nonempty sister workspace unchanged.

## Shared workspace configuration (E3 — incomplete)

Missing PocketBase CAS/versioned industry-profile field + authenticated write route. No multi-device parity claim. User prefs remain separate.

## Test inventory

| Suite | Result | Class |
| --- | ---: | --- |
| `test/industry/` (9 consolidated) | 9 PASS | unit mock + real-disk + authz + bypass + Fixtures A/B |
| Full `flutter test` | 811 PASS / 1 SKIP | client regression (SKIP ≠ PASS) |
| Analyze | exit 0 / 25 infos | pre-existing |
| C5 Dart aggregate/semantic/hydration | 34 / 34 / 34 | disposable SQLite |
| Durable rejection | 19 | C5 |
| Shared PB industry config | incomplete | E3 |
| Device/OS process restart | not claimed | disk reopen ≠ process QA |

**Replaced prior ~23 industry cases:** coverage folded into 9 focused tests (mock unit; strict validation+63 combos; authorized mutation+isolation; disk reopen+semantics; storage-write failure; non-bypassable purchase/sale matrix; Fixture A durable; Fixture B durable+AR+isolation). Equivalent behaviors retained.

## Non-claims

InitialStatus unchanged (153). ACC-20/21 open. GATE-05 product open. GATE-06 open. P6-I1 OPEN. C5 `at`/`effectiveAt` → E3/E5. ECC FALLBACK. No server-side industry enforcement. No product/production acceptance.
