# CSV long-list export (people + deals) — evidence (2026-11-30)

## Scope

Report-only UTF-8 BOM CSV exports for external reporting (Excel). Not restore
paths; JSON backup remains the full restore format.

## Surfaces

| Export | Builder | Manager | UI |
|---|---|---|---|
| Active people | `zar_people_list_csv.dart` | `createPeopleListCsv()` | Backup settings |
| All deals | `zar_deals_list_csv.dart` | `createDealsListCsv()` | Backup settings |

File I/O: `BackupFileService.saveCsv` / `shareCsv` (same as balance CSV).

## Columns

**People:** `شناسه, نام, تلفن, یادداشت` — active only (`archived=false`), sorted
by name.

**Deals:** `شناسه, نوع, شناسه طرف, نام طرف, نوع دارایی, کلید دارایی, مقدار,
وضعیت, تاریخ معامله, یادداشت` — sorted by `dealAt` descending; coin bundles
may span multiple rows (one per quantity key).

## Tests

- `test/zar_people_list_csv_test.dart` — BOM, archive filter, sort, quoting
- `test/zar_deals_list_csv_test.dart` — BOM, labels, asset keys
- `test/backup_screen_export_coverage_test.dart` — people list save tap

## Follow-ups (backlog P2)

RTL PDF share for single deal/statement; remaining Excel slices per
`PRODUCT-BACKLOG-POST-RC2-2026-11-30.md`.