# Ops accounting — open multi-asset balance + market glossary (2026-12-05)

## Trigger

Shopkeeper report: مهیار had an open `USD ۱۰٬۰۰۰` دریافت visible on Home / «تعهدات باز», but people list «وضعیت مالی» omitted it. Operator language: «باید بدهکار باشد» (market colloquial).

## Market check

Gold-shop person balance practice (e.g. okane Excel):

`مانده = فروش − خرید − دریافتی + پرداختی`

- Positive → **بدهکار (طلب شما)** — they owe the shop  
- Negative → **طلبکار (بدهی شما)** — shop owes them  

Asset columns stay separate (ریالی / طلایی / سکه); do not smash into one toman number.

## Bugs fixed in client

1. **Open non-TOMAN omitted from person live buckets**  
   `ZarCustomerOperationalBalanceProjector` now folds open FX/metal/coin obligations into receivable/payable buckets (open keeps face direction; completed still reverses in the ledger).

2. **Standalone open TOMAN omitted**  
   Open TOMAN with `dealId == null` now folds into TOMAN buckets. Open TOMAN linked to a deal is skipped to avoid double-count with priced-deal ledger postings.

3. **Glossary vs market**  
   Badges / filters / quick-add tags flipped to market colloquial:  
   - receivable → **بدهکار** / filter **بدهکاران**  
   - payable → **طلبکار** / filter **طلبکاران**  
   Amount side labels remain **طلب** / **بدهی** (our claim / our debt).

## Follow-up from audit ([Audit](a10cd28e-8cbd-4e46-9b13-38af18a67d0e))

- Unified live person model: `ZarCustomerLedgerProjector.project(includeOpenObligations: true)` now feeds both buckets and «منشأ مانده» / `ledgerFor`.
- Person detail copy: تعهدات باز notes amounts are already in مانده above.
- Allocation-target duplication (deal + open TOMAN) left as P1 backlog.

## Build

- Target: `--build-number=18128` → versionCode **20128** (rebuild after provenance unify)  
- APK: `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`

## Device install

Pending reconnect: moto e13 `ZY22HS8MV4` offline at last attempt. Re-run after USB:

```powershell
adb -s ZY22HS8MV4 install -r --user 0 build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
```

Then verify مهیار under **بدهکاران** shows live USD طلب; tap bucket → منشأ includes «تعهد دریافت».

## Tests

`customer_balance_asset_breakdown_test`, `customer_operational_balance_projector_test`, `customer_operational_balance_netting_test`, `people_operational_ui_test` — Pass.
