# Silver restore parity — transactional restore hooks

Date: 2026-11-30 (Asia/Tehran)  
Branch: `feature/silver-restore-parity`

## Problem

Silver slice 1 (`ZarAssetType.silver`, `zar_domain_validate.js`) shipped Dart + ordinary upsert validation, but `zar_restore.js` still rejected `assetType: silver` and `kind: silver` pricing during cloud transactional restore — a correctness gap for silver backup payloads.

## Change

- `zarRestoreParseAssetAmount`: accept `silver`; parse `silver:{purity}` quantity buckets (default fineness **925**); gram/mesghal conversion mirrors gold.
- `zarRestoreValidateDealPricing`: metal pricing walk includes `kind: silver` (shared with gold).
- Tests: `pocketbase_transactional_restore_test.py` restores a silver buy deal + linked open settlement; `pocketbase_domain_write_invariants_test.py` silver deal upsert smoke.
- `transactional_restore_expected_state.json`: updated `helperHook` SHA256 pin (hooks-only; no migration).

## Verification

| Check | Result |
|-------|--------|
| `python server/tests/transactional_restore_expected_state_test.py` | Pass |
| `python server/tests/pocketbase_transactional_restore_test.py --pocketbase 0.40.4` | Pass (local) |
| Migration lineage / top restore migration | Unchanged |

## Scope notes

- No production deploy in this slice; deploy path unchanged except post-merge hook artifact refresh.
- UI deal editors / codec silver end-to-end remain per `SILVER-ASSET-SLICE1-EVIDENCE-2026-11-30.md`.