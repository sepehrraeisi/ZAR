# Silver asset slice 1 — Dart exhaustiveness + domain tests

Date: 2026-11-30 (Asia/Tehran)  
Branch: `feature/silver-asset-slice1`

## Scope

Parallel silver handling across projectors, cash, legacy bridge, Firestore/local mappers, and Persian UI labels (نقره / گرم نقره). Silver buckets use keys `silver:{fineness}`; default fineness **925** when missing. Weight conversion reuses `zarGoldWeightInGrams` (gram/mesghal).

## Verification

| Check | Result |
|-------|--------|
| `flutter analyze --no-fatal-infos` | Clean (pre-existing `_emptySnapshot` info only) |
| `flutter test test/test/zar_silver_asset_test.dart` | Pass |
| `server/pb_hooks/zar_domain_validate.js` silver amount + pricing | Already accepts `assetType: silver` and `kind: silver` (no hook change this slice) |

## Notes

- `ZarSilverInventoryItem` + `silverInventory` added alongside gold in operational inventory projection and screen section.
- Local Drift rows reuse weight columns with `assetType: silver` (same pattern as gold weight storage).
- UI deal editors / cloud codec silver end-to-end remain follow-up slices per ADR.