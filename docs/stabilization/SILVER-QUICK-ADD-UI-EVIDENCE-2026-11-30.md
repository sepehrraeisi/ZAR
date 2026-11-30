# Silver quick-add / editor bridge UI — evidence (2026-11-30)

Status: **coded** (PR)  
ADR: `SILVER-ASSET-ADR-2026-11-30.md`  
Depends on slice 1 domain + restore parity.

## Scope

- Quick Entry asset chip **نقره** (deal + settlement) with weight/mesghal,
  fineness chips **۹۲۵ / ۹۹۹** (default ۹۲۵).
- Bridge maps `گرم نقره` ↔ `ZarSilverAssetAmount` / `ZarSilverDealPricing`
  (reuse AppRecord gold* weight fields for purity/weight).
- Repository quick-add save uses silver pricing + `گرم نقره` label.

## Tests

- `test/zar_silver_quick_add_bridge_test.dart`

## Out of scope

- Jewelry SKU / ساخت
- History asset filter chip polish (optional follow-up)
- Prod hooks already accept silver validate/restore
