# CSV cash journal export — evidence (2026-11-30)

## Scope

Report-only UTF-8 BOM CSV of append-only cash journal entries for Excel.
Not a restore path; JSON backup remains the full restore format.

## Surfaces

| Export | Builder | Manager | UI |
|---|---|---|---|
| Cash journal | `zar_cash_journal_csv.dart` | `createCashJournalCsv()` | Backup settings |

File I/O: `BackupFileService.saveCsv` / `shareCsv`.

## Columns

`شناسه, صندوق, نام صندوق, نوع ثبت, جهت, نوع دارایی, کلید دارایی, مقدار,
زمان, شناسه معامله, برگشت از, یادداشت`

- نوع ثبت via shared `cashEntryLabel` (موجودی آغازین / آورده / …)
- جهت: `ورود` / `خروج` (`receive` / `deliver`)
- Sorted by `occurredAt` descending; coin bundles may span multiple rows
- Empty workspace emits placeholder `بدون ثبت صندوق`

## Tests

- `test/zar_cash_journal_csv_test.dart` — BOM, labels, empty placeholder
- `test/backup_screen_export_coverage_test.dart` — cash journal save tap

## Follow-ups

P2 Excel long-list exports for people/deals/settlements/cash now covered.
Prod migrate gates unchanged (`PROD-DEPLOY-PENDING-2026-11-30.md`).
