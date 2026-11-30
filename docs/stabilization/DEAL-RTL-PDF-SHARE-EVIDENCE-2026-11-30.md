# Deal/settlement RTL PDF share — evidence (2026-11-30)

## Scope

Share-only single-page RTL PDF for one deal or settlement, using Vazirmatn and
the same field set as text share (`recordShareText`). Not a restore path.

## Surface

- Builder: `lib/application/zar_record_pdf.dart` (`pdf` package)
- Entry: `showRecordShareOptions` → «ارسال PDF»
- Fonts: `assets/fonts/Vazirmatn-Regular.ttf` + Bold

## Tests

- `test/zar_record_pdf_test.dart` — bytes start with `%PDF-`

## Follow-ups

Cashbox/device stamp lines shipped in slice 2
(`DEAL-RTL-PDF-ATTRIBUTION-EVIDENCE-2026-11-30.md`). Prettier multi-page invoices later.
