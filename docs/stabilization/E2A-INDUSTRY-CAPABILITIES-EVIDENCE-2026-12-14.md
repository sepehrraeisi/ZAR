# E2-A — Industry Profiles, Capabilities and Enabled Asset Integrity

**Package status:** NOT ACCEPTED pending independent review.  
**Scope:** Bounded DEV evidence for PRD-04, PRD-08, PRD-09, PRD-10, PRD-11, MIX-01 only.  
**Not:** product acceptance, six-industry transaction completion, final UI, production.  

**Baseline (governance tip):** `26d98b400d633ec4c19608af7661372ce32b273b`  
**Implementation tip (this package):** `5e9db91f9c1dfb525fee030423914acd29c39275`  
**Immutable reviewed documentation HEAD:** `628df8c9ca78d9f638781d7fc09c72ee6891db1b`  
**Accepted C5 reviewed HEAD:** `7e68311653c24545f5bea643696b6a63f45f71e7`  
**Branch:** `feature/e2a-industry-capabilities` (base `docs/project-memory-sync`)  
**Local verification:** `flutter analyze --no-fatal-infos` exit 0 (25 infos); `flutter test` **811 PASS / 1 SKIP**. 

## Architecture reused

- `ZarBusinessActivity` / `ZarFeatureRegistry` readiness map (unchanged readiness enums).
- `ZarEnabledTradingAssets` enable/disable + display order.
- `ZarBusinessProfile`, `ZarUserExperiencePreferences`, `ZarUserPermissionSnapshot`.
- `ZarAdaptiveExperience` / `ZarReportConfiguration`.
- `ZarCanonicalLiveWriter.postOpeningInventory` / `postTradeAgreement` / `postDelivery`.
- SharedPreferences persistence pattern (appearance/lab).

## What E2-A added

| Component | Path |
| --- | --- |
| Configured vs operational activities | `lib/domain/industry/zar_workspace_capabilities.dart` |
| 63-combination helper | `ZarBusinessActivityCore.nonemptyCombinations` |
| Typed configuration authority | `lib/domain/industry/zar_industry_configuration_authority.dart` |
| Operational capability query | `lib/domain/industry/zar_operational_capability_query.dart` |
| Durable repository | `lib/features/industry/zar_industry_configuration_repository.dart` |
| Fixtures A–E | `test/industry/zar_e2a_industry_capabilities_test.dart` |

## Independent expected vs observed (fixtures)

### Fixture A
Expected book 122,000,000 TOMAN (EUR 60M + USD 12M + Gold 50M); L=0; Equity=122M; Rev/COGS/Profit=0.  
After disable EUR, activity/order/UX changes, prefs restart, re-enable EUR: financial fingerprint unchanged; EUR remains in inventory visibility while disabled.

### Fixture B
Sell EUR 50 / amount 3,500,000; partial delivery 20 → remaining 30; disable EUR; remaining still 30; new trading gated; settle remaining 30 via `postDelivery`.

### Fixture C
Two workspaces/users isolated; unauthorized / revoked mutations fail closed.

### Fixture D
63 combinations; undeveloped/roadmap never `fullyOperational`; readiness enums unchanged.

### Fixture E
SharedPreferences dispose/recreate exact roundtrip; malformed JSON fails closed (no silent gold).

## Limitations (honest)

- Multi-device shared workspace industry config via PocketBase **not implemented** (no CAS field on `zar_workspaces`).
- No final dashboard / Quick Add redesign / RPT-14 pages.
- E2-B…G industry transaction paths not implemented.
- Device tests not claimed.
- ECC FALLBACK.

## Non-claims

InitialStatus unchanged for all 153 IDs. ACC-20/21 open. GATE-05 product open. GATE-06 open. P6-I1 OPEN/NOT ACCEPTED. C5 `at`/`effectiveAt` follow-up remains for E3/E5.
