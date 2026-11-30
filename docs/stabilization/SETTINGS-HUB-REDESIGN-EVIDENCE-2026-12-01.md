# Settings hub redesign — evidence (2026-12-01)

## Change

[`lib/features/backup/backup_screen.dart`](../../lib/features/backup/backup_screen.dart)
is now a sectioned **تنظیمات و داده‌ها** hub:

- حساب / فضای کاری / این دستگاه / فهرست‌ها / پشتیبان و بازیابی / گزارش‌ها
- CSV exports moved to child page **خروجی CSV / Excel** (one card per report)
- Material section cards (ink-safe) + RTL chevron nav tiles

## Tests

```text
flutter test test/backup_screen_export_coverage_test.dart \
  test/backup_screen_restore_guard_test.dart
→ All tests passed (13)
```
