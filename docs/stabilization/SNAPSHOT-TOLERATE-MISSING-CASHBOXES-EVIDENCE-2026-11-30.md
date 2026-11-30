# Snapshot tolerates missing cashboxes — evidence (2026-11-30)

## Problem

APK **20093** (post multi-cashbox client) failed online workspace load against
production with «بارگذاری اطلاعات انجام نشد» while phone network reached
`https://app.titangold.ir/api/health` **200**. Production has **not** deployed
`1793604705` yet (`PROD-DEPLOY-PENDING-2026-11-30.md`), so
`GET /api/zar/read/snapshot` does not emit a `cashboxes` array. Client treated
that as a hard protocol error and blocked the shell.

Offline cold-start on the same build still mounted home with banner
«آفلاین — بعداً همگام می‌شود» (ADR slice 4 A — Pass on Samsung).

## Fix

`ZarPocketBaseRepository.loadCompleteSnapshot` treats missing `cashboxes` as
`[]` (optional) so `ZarPhaseA2Store` can seed `zarInitialCashboxes()`. Required
collections stay strict. Load-error Scaffold also wraps explicit RTL
`Directionality` to avoid a secondary null-check crash in Scaffold.

## Tests

- `test/zar_pocketbase_repository_test.dart` —
  `loadCompleteSnapshot tolerates missing cashboxes before prod migrate`

## Follow-up

Prod migrate `1793604705` / `1793604706` / silver restore hooks still gated on
owner backup. Airplane outbox/drain QA continues on APK ≥**20094**.

## Related (same airplane QA session)

`loadCompleteSnapshot` previously fired `drainOutbox()` with `unawaited`, so a
cloud mirror replace could refresh the UI before offline upserts landed
(person count 8→7 after airplane create `AirOffQA1805`). Fix: **await** drain
before replace (and again after catalog seed). Covered by
`zar_cloud_offline_repository_test.dart`.
