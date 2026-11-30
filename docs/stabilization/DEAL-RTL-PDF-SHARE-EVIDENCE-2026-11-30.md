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

Optional cashbox/device stamp lines when presentation bridge exposes them on
`AppRecord`; prettier multi-page invoices later.
