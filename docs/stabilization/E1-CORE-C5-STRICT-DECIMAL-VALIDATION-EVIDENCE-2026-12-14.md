# E1-C5 — Strict persisted decimal validation and evidence closure

> **Later decision (2026-12-14):** E1-C5 package is **ACCEPTED — DEV SCOPE ONLY** at reviewed HEAD `7e68311653c24545f5bea643696b6a63f45f71e7` / implementation `08281918b17bcd344ccaf3ea487cee3a73ca1fd7`. This evidence file remains the technical record for the strict-decimal slice. **Not** product/commercial/production acceptance. Resume: `docs/product/TITAN-GOLD-PROJECT-STATE.md`.

**Historical status line at authorship:** NOT ACCEPTED pending independent review (superseded for *package* acceptance by the decision above; product acceptance still open).  
**Not** product acceptance or production activation.  
Preserves verified referential/cost integrity at implementation `171b075` / prior tip `76424df`. Does not reopen C3 temporal-return or manual-role corrections.

| | |
|---|---|
| Exact tip HEAD | `04dfc9cf4cc69267b0af03f3f36e7e5bb32514be` |
| Implementation SHA | `08281918b17bcd344ccaf3ea487cee3a73ca1fd7` |
| Prior tip HEAD (preserved) | `76424dfcbb4740b6fe35386c1b697f352f2bc31d` |
| Prior implementation (preserved) | `171b0754740adcc0237ebc1b1b73aa80ba2fe67c` |
| Residual integrity SHA (preserved) | `8a2b8fc4c85cf649ba6cf89c05493f38fed50fa1` |
| Branch | `feature/e1-core-c5-cross-engine-parity` |
| Draft PR | #196 |
| Requirement IDs | GATE-05 (+ parity evidence for ACC-01–ACC-19, ACC-22–ACC-24, RPT-01–RPT-13, CAP-01–CAP-06). InitialStatus unchanged. ACC-20/21 open. RPT-14 DESIGN. |

## Evidence correction — live sync in CI

GitHub Actions run [`49318139727`](https://github.com/sepehrraeisi/ZAR/actions/runs/49318139727), job `151753654862` (**flutter-checks**) reports:

`sync=PASS`

The live Dart `_live` round trip executed against disposable PocketBase and passed.

Job `151753655469` (**pocketbase-authorization**) reports `sync=NOT EXECUTED` because that job does not run the Dart round trip. CI live sync is therefore **PASS in flutter-checks**, not globally NOT EXECUTED.

## Correction in this package

### Strict validate-before-normalize for persisted decimals

`server/pb_hooks/zar_accounting_corrections.js` `zarCorrNormDecimal` previously joined multi-dot fractional fragments (`100000000.0.0` → `100000000`, `1.2.3` → `1.23`), allowing invalid fulfilment history to become mathematically plausible after unsafe normalization.

Now the existing exact magnitude contract (`/^(0|[1-9]\d*)(\.\d+)?$/`, same family as `zarAcctRequirePositiveDecimal` / `zarAcctMulDecimal`) is enforced **before** canonicalization. Malformed, missing or empty persisted evidence fails closed. Legitimate explicit zero and valid fractional forms remain accepted after validation.

Applied on:

- Original obligation quantity (`openedQuantity`)
- Persisted remaining quantity
- Fulfilment quantity
- Original asset fulfilment vs delivered movement comparison (`zarCorrAbsDecimal`)
- Authoritative cost-layer remaining quantity (missing no longer coerced via `|| '0'`)

Dart already rejects multi-dot strings at `normalizeDecimal` / `ZarExactDecimal.parse` (`^\d+(\.\d+)?$`).

Independent fixture: AR `300,000,000` / fulfilment `100,000,000` / remaining `200,000,000` with fulfilment quantity `100000000.0.0` → return rejected on Dart and disposable PocketBase; durable rows unchanged. Focused coverage also for malformed opened/remaining and malformed cost-layer remaining.

Effective-date evidence remains under the existing posting/correction contract (event existence + workspace + `at` vs `openedAt`/cutoff). No new correction policy.

## Counts (local on implementation `0828191`)

| Measure | Result |
|---|---|
| Dart scenarios / steps | 34 / 108 |
| Dart aggregate / semantic | 34 / 34 |
| PocketBase aggregate / semantic | 34 / 34 |
| Cross-engine aggregate / semantic | 34 / 34 |
| Exact hydration semantic | 34 |
| Durable rejection checks | 19 |
| Server corruption-injection cases | **13 / 13** |
| Live outbox sync | PASS |
| Flutter | **802 PASS / 1 SKIP** |
| Analyze | exit 0, 25 pre-existing infos |
| Policy-blocked | 9, not PASS |

Remaining SKIP: `zar_backup_v11_live_drain_test.dart` without lab credentials.

## Source paths

- `server/pb_hooks/zar_accounting_corrections.js`
- `server/pb_hooks/zar_accounting.js` (lab inject: optional `openedQuantity`)
- `server/tests/pocketbase_accounting_e1_c5_corruption_test.py`
- `test/accounting/zar_e1_c5_residual_integrity_test.dart`
- Evidence: `docs/stabilization/E1-CORE-C5-STRICT-DECIMAL-VALIDATION-EVIDENCE-2026-12-14.md`

## ECC

FALLBACK. No independent agent execution claimed.

## Exclusions honored

No second engine, no historical WAC policy, no automatic repair, no E2, no master-register rewrite, no merge/deploy/force-push. All 153 Requirement IDs and InitialStatus preserved.
