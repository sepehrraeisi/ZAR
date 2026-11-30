# CSV settlements list export — evidence (2026-11-30)

## Scope

Report-only UTF-8 BOM CSV of settlements/commitments for Excel. Not a restore
path; JSON backup remains the full restore format.

## Surfaces

| Export | Builder | Manager | UI |
|---|---|---|---|
| All settlements | `zar_settlements_list_csv.dart` | `createSettlementsListCsv()` | Backup settings |

File I/O: `BackupFileService.saveCsv` / `shareCsv` (same as people/deals CSV).

## Columns

`شناسه, جهت, شناسه طرف, نام طرف, شناسه معامله, نوع دارایی, کلید دارایی, مقدار,
وضعیت, موعد, تکمیل در, صندوق, یادداشت`

- جهت: `دریافت` / `تحویل` (`receive` / `deliver`)
- وضعیت: `باز` / `تکمیل‌شده` / `لغو‌شده` (`open` / `completed` / `cancelled`)
- Sorted by `scheduledAt` descending; coin bundles may span multiple rows
- Empty workspace emits a placeholder row with `بدون تعهد`

## Tests

- `test/zar_settlements_list_csv_test.dart` — BOM, labels, empty placeholder
- `test/backup_screen_export_coverage_test.dart` — settlements list save tap

## Follow-ups

Remaining Excel long reports per `PRODUCT-BACKLOG-POST-RC2-2026-11-30.md`
(optional cash-journal CSV later). Prod migrate gates unchanged.
