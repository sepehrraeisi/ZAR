# Cloud shell Directionality — evidence (2026-11-30)

## Problem

Airplane QA logcat on APK 20094/20095 showed:

`Null check operator used on a null value` at `Directionality.of` /
`ScaffoldState.build` during cloud hydrate failure/loading frames.

Root cause: `ZarAuthGate` mounts signed-in `ZarCloudShell` **without** an
outer `MaterialApp` (MaterialApp starts inside `RepositoryZarPlusAppV2` after
a successful workspace mount). Loading/error `Scaffold`s in the shell had no
`Directionality`/`Material` ancestors.

## Fix

Wrap those two scaffolds in `Directionality(rtl)` + `Material`.

## Tests

`test/zar_cloud_shell_test.dart` —
`bootstrap failure scaffold is self-sufficient without MaterialApp`

## Device QA

APK **20096** (build-number `18096`): moto e13 blank gray reproduced on
20095 via `Directionality.of` → after install, RTL Persian error scaffold
renders without crash. Evidence:
`DEVICE-QA-APK-20096-EVIDENCE-2026-11-30.md`.

## Related

Offline airplane QA Pass still stands (`OFFLINE-AIRPLANE-DEVICE-QA-EVIDENCE-2026-11-30.md`).
