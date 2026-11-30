# CSV people-balance export — evidence (2026-11-30)

## Scope

Report-only UTF-8 BOM CSV of operational people balances (asset buckets from
`ZarCustomerOperationalBalanceProjector`). Not a restore path; JSON backup
remains the only full restore format.

## Surface

- Builder: `lib/application/zar_people_balance_csv.dart`
- Manager: `ZarBackupManager.createPeopleBalanceCsv()`
- UI: Settings / Backup — «ذخیره گزارش مانده اشخاص (CSV)» + share
- File I/O: `BackupFileService.saveCsv` / `shareCsv`

## Columns

`شناسه, نام, تلفن, جهت, نوع دارایی, کلید دارایی, مقدار, برچسب`

Direction labels: `طلب از مشتری` / `بدهی به مشتری`. People without buckets get
one zero row with `بدون مانده`. Archived people are omitted.

## Tests

- `test/zar_people_balance_csv_test.dart` — BOM, quoting, bucket rows
- `test/backup_screen_export_coverage_test.dart` — save CSV snackbar + `.csv`

## Follow-ups (backlog P2)

Daily report CSV (same PR: AppBar on گزارش روزانه), long list exports, RTL PDF
share for a single deal/invoice.
