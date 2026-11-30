# Multi-cashbox editor picker — Evidence

Date: 2026-11-30  
ADR: `MULTI-CASHBOX-ADR-2026-11-30.md`  
Branch: `feature/multi-cashbox-editor-picker`  
Depends on: slice 1 (#109), slice 2 UI (#120)

## Shipped

- `ZarCashboxPickerField` + helpers (`zarShowsCashboxPicker`, default selection)
- Quick Entry (`confirmed_quick_add_sheet`): till chips for currency/وجه نقد when
  multiple cashboxes; `QuickAddDraft.cashboxId` → `AppRecord` / coin paths
- Settlement record editor (`ConfirmedRecordEditorSheet`): till chips for ارز/وجه
  نقد; persists via `AppRecord.cashboxId`
- Bridge fix: `dealFromUi` / `settlementFromUi` round-trip `cashboxId` (create +
  edit preserve existing)

## Not in scope

- Cross-till transfer (ADR)
- Per-cashbox daily report rollup
- Production deploy of `1793604705` (still pending from slice 1)
- Gold/coin deal attribution (cash-related assets only)

## Tests

- `flutter test` (includes `zar_cashbox_editor_picker_test.dart`,
  `zar_typed_presentation_path_test.dart` cashbox case)

## Device QA

Pending owner QA: two named tills, currency deal + cash settlement via Quick Entry
and settlement editor; verify history attribution label.