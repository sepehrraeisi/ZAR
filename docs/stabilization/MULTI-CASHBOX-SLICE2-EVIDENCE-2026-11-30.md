# Multi-cashbox slice 2 — Evidence

Date: 2026-11-30  
ADR: `MULTI-CASHBOX-ADR-2026-11-30.md`  
Branch: `feature/multi-cashbox-slice2-ui`  
Depends on: slice 1 (#109)

## Shipped

- `zarResolveCashboxName` / `zarCashboxAttributionLabel` helpers
- `AppRecord.cashboxId` bridged from `ZarDeal` / `ZarSettlement` for display
- Cashbox screen: till filter chips when multiple cashboxes; journal rows show «از صندوق …»
- History: cashbox dropdown filter; list cards show attribution when `cashboxId` set
- Deal detail + settlement sheets: صندوق meta row when attributed
- `ZarCashLine.cashboxId` for journal label wiring

## Not in scope

- Cross-till transfer (ADR)
- Deal/settlement editor cashbox picker (slice 3)
- Per-cashbox daily report rollup
- Production deploy of `1793604705` (still pending from slice 1)

## Tests

- `flutter analyze --no-fatal-infos` clean
- `flutter test` (includes `zar_multi_cashbox_test.dart`, `operational_history_screen_test.dart` cashbox cases)

## Device QA

Pending owner QA with two named tills after merge.