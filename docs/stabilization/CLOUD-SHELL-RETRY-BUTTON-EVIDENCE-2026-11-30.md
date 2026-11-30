# Cloud-shell cold-fail retry button — evidence (2026-11-30)

## Problem

After #147, moto e13 no longer crashes on hydrate failure, but the RTL error
scaffold had no way to remount bootstrap without force-stopping the app.
Handset LTE to `app.titangold.ir` is flaky; a one-tap retry is operationally
useful once a local snapshot is still missing.

## Fix

- `_mountRetry` counter on `ZarCloudShell` state
- FutureBuilder key includes the counter so tap remounts resolve
- Gold `FilledButton` «تلاش دوباره» on the cold-fail scaffold (DESIGN accent)

## Tests

`test/zar_cloud_shell_test.dart` — failure message + retry remount without
outer MaterialApp; attempt count increases after tap.
