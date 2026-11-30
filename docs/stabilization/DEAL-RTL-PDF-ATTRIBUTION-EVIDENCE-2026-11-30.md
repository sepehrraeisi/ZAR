# Deal/settlement RTL PDF — cashbox + device attribution (2026-11-30)

## Scope

Share-only PDF slice 2: optional **صندوق** and **دستگاه** rows on the RTL
share card when `AppRecord.cashboxId` is set (with resolved till name) and/or
`deviceLabel` is present from domain `createdFromDevice`.

## Changes

- `lib/application/zar_record_pdf.dart` — optional `cashboxName` + `deviceLabel`
  on `build()`; Persian row labels «صندوق» / «دستگاه»; gold-on-paper palette unchanged
- `AppRecord.deviceLabel` bridged in `zar_legacy_presentation_bridge.dart`
- `RecordShareButton` / `_shareRecordPdf` — pass resolved cashbox name from V2 shell
- `HistoryDealDetailSheet` + `RepositorySettlementActionSheet` wire `cashboxName`

## Tests

- `flutter test test/zar_record_pdf_test.dart` — attribution fields on fixture record

## Related

- Slice 1: `DEAL-RTL-PDF-SHARE-EVIDENCE-2026-11-30.md`