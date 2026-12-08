# P5 Targeted Financial Reporting Corrections — Evidence

Date: 2026-12-09  
Branch: `feature/p5-financial-reporting`  
PR: #187  
HEAD: `d3e2779c6197c6c642799bd107fdcf75877e2c3c`

## CI (PR #187)

All required checks PASS on HEAD:

- flutter-checks
- pocketbase-authorization
- secrets-scan
- dependency-sbom
- GitGuardian Security Checks  

## Scope

Corrections to review findings 1–9 on existing P5 reporting engine.  
No parallel accounting engine. No production deploy. No merge.

## Reproduction

```bash
flutter analyze --no-fatal-infos
flutter test test/accounting/zar_accounting_p5_acceptance_scenario_test.dart
flutter test test/accounting/zar_accounting_p5_corrections_test.dart
flutter test test/accounting/zar_accounting_p5_capital_revenue_test.dart
flutter test test/features/financial_reports_hub_screen_test.dart
flutter test
flutter test test/accounting/zar_accounting_sync_acceptance_test.dart
```

## Local results

- Analyze: clean (`--no-fatal-infos`)
- P5 acceptance Expected Values: PASS (unchanged fixture)
- P5 corrections counterexamples (findings 1–9): PASS
- Capital / FX revenue (`acct-4400`): PASS
- Hub widget asserts formatted numbers + P6 deferral note: PASS
- Full suite: **657 PASS / 1 SKIP**
- Sync acceptance (incl. live snapshot when env present): PASS

## Code contracts fixed

1. **Confirmed vs operational scopes** — `isDefinitiveEvent` == acknowledged only; reports default `confirmed`; operational balances keep provisional offline.
2. **Permissions** — membership/role via `ZarUserPermissionSnapshot.fromMembership`; sensitive ≠ professional.
3. **BS equity** — RE balance + unclosed P&L coexist (125M = 100+20+5).
4. **COGS** — affirmative `cogs:validZero` stamp required; silence ≠ valid zero.
5. **Market** — missing quotes → partial/unavailable; no artificial market total from carrying.
6. **Conversion** — distinct g750 / g999 / USD / IRR; TOMAN preserved.
7. **Historical** — fulfilment history + as-of reconstruction; settlement after cutoff tested.
8. **Cash flow** — opening excluded from financing; `opening + net = closing`.
9. **Hub honesty** — P6 visual views deferred; models ready; widget number asserts.

## P6 UI remainder (owner approval required)

- Full journal view
- General ledger view
- Subsidiary ledger view
- Six-column trial balance view
- Inventory report view
