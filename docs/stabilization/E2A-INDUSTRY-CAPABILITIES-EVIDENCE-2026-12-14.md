# E2-A — Industry Profiles, Capabilities and Enabled Asset Integrity

**Package status:** NOT ACCEPTED pending independent review.  
**Scope:** Bounded DEV evidence for PRD-04, PRD-08, PRD-09, PRD-10, PRD-11, MIX-01 only.  
**Not:** product acceptance, six-industry transaction completion, final UI, production, server-enforced industry policy.

**Baseline (governance tip):** `26d98b400d633ec4c19608af7661372ce32b273b`  
**Immutable reviewed documentation HEAD:** `628df8c9ca78d9f638781d7fc09c72ee6891db1b`  
**Accepted C5 reviewed HEAD:** `7e68311653c24545f5bea643696b6a63f45f71e7`  
**Prior reviewed E2-A tip (NOT ACCEPTED):** `28bf6edc21fde9fab11bececbb5ffd56f45448bb`  
**Residual implementation HEAD (NOT ACCEPTED):** `4e13998e555c207f8659a17f8bb0baa38836f4a3`  
**Residual tip with five CI SUCCESS (NOT ACCEPTED):** `395a300ae5b2d4ead3f30aa37be816b603bb483e`  
**CI:** Phase A2 `49343843426`; Supply Chain `49343843469` (flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian)  
**Branch:** `feature/e2a-industry-capabilities` (base `docs/project-memory-sync`)  
**Draft PR:** [#198](https://github.com/sepehrraeisi/ZAR/pull/198)

## Residual corrections (this revision)

1. **Durable persistence:** `ZarSqliteIndustryConfigurationRepository` reuses existing `zar_acct_industry_config` / `zar_acct_user_prefs` SQLite tables. Real file open → close → reopen verified. Mock SharedPreferences retained as **unit-only** (`ZarMockSharedPreferencesIndustryConfigurationRepository`).
2. **Application command gating:** `ZarFinancialCommands.postPurchaseAgreement` / `postSaleAgreement` honor `industryProfile` via `ZarOperationalCapabilityQuery` (Fixture B attempts real denied trades).
3. **Authority:** trusted membership snapshot required; prefs bound to `boundUserId`; member/foreign/revoked/wrong-user denied.
4. **Forms/query consistency:** eligible candidates drive prefill/picker/fields; unimplemented industries → `unavailable` form.
5. **Validation/history:** strict fromMap; display-order scrub on disable; historical visibility merges accounting-observed asset keys.
6. **Fixtures A/B strengthened** with durable fingerprints + inventory valuation / P&L literals.

## Shared workspace configuration (E3 follow-up — incomplete)

**Missing server contract:** no PocketBase CAS/versioned industry-profile field on `zar_workspaces` and no authenticated write route for shared industry config.

**Acceptance criteria for later E3 (not authorized here):**
- Owner-authorized workspace industry config upsert with CAS/revision.
- Multi-device read of the same authoritative config without device-local divergence.
- Fail-closed unauthorized mutation.
- No accounting policy / financial mutation via config sync.

Until then: **no claim of server-side industry enforcement or shared multi-device parity.** User prefs remain separate from workspace settings.

## Independent expected vs observed

### Fixture A
EUR 1000/60M + USD 200/12M + Gold750 10g/50M → book 122M; L/Rev/COGS/Profit 0. Config churn + SQLite save leave durable fingerprint and inventory valuation unchanged; EUR remains in inventory report while disabled.

### Fixture B
Open EUR 500/30M; sale 50/3.5M; deliver 20 → rem 30; disable; **application** buy/sell denied (no mutation); deliver rem 30 (no cash settle). Observed: owned 450, carrying 27M, revenue 3.5M, COGS 3M, gross profit 500k, obligation rem 0. Delivery ≠ payment without explicit settle.

## Architecture reused

Existing SQLite industry tables (P2), `ZarFinancialCommands`, permission gate, registry readiness, opening inventory / trade / delivery paths. No second accounting engine.

## Local verification (residual; pre-CI tip)

| Suite | Result | Evidence class |
| --- | ---: | --- |
| `test/industry/` | 23 PASS | unit + real-disk SQLite reopen + fixtures |
| Full `flutter test` | 810 PASS / 1 SKIP | client regression (SKIP ≠ PASS) |
| `flutter analyze --no-fatal-infos` | exit 0 / 25 infos | pre-existing infos only |
| C5 Dart parity (`zar_e1_c5_cross_engine_parity_test`) | scenarios 34, aggregate 34, semantic 34, matched 34, rejection 19 | disposable SQLite |
| Shared PB industry config | incomplete | E3 follow-up |
| Device/OS process restart | not executed | distinguish from disk reopen |

CI five required checks on tip `395a300…`: **SUCCESS** (Draft PR #198; base `docs/project-memory-sync` allowlisted).

## Non-claims

InitialStatus unchanged (153 IDs). ACC-20/21 open. GATE-05 product open. GATE-06 open. P6-I1 OPEN. C5 `at`/`effectiveAt` for E3/E5. ECC FALLBACK. Device process-restart acceptance not claimed (disk reopen ≠ OS process QA). No server-side industry enforcement. No product / production acceptance.
