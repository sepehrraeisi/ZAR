# Daily report per-cashbox filter — evidence (2026-11-30)

Status: **coded** (PR)  
Scope: read-only filter + CSV column on گزارش روزانه; no transfer; no domain
schema change.

## What shipped

- `OperationalDailyReportScreen` accepts `cashboxes` (+ optional builder) and
  shows till chips when more than one active cashbox exists.
- Section metrics/lists and CSV export honor the selected till via the same
  `historyRecordMatchesCashboxFilter` rule as تاریخچه (unset → صندوق اصلی).
- Daily CSV gains a `صندوق` column; attribution label appears on row titles
  when multi-till.

## Tests

- `test/zar_daily_report_csv_test.dart` — column + include filter
- `test/operational_daily_report_screen_test.dart` — chip filter widget

## Out of scope

- Till→till transfer (owner: not day-1)
- Prod migrate `1793604705` (still backup-gated)
