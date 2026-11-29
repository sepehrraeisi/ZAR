# Offline cold-start + outbox (slice 1–2) — Evidence

تاریخ UTC: 2026-11-30  
مرجع: `OFFLINE-COLD-START-OUTBOX-ADR-2026-11-30.md` (Accepted)  
شاخه: `feature/offline-cold-start-outbox`

## Scope shipped

1. **Auth hydrate offline** — `restoreSession` keeps Keystore tokens on
   transport/5xx and emits `currentUser` from cached email/id (no forced
   sign-out on network blip). Sign-out clears workspace pin.
2. **Workspace pin** — `ZarWorkspacePinStore` persists last workspace id;
   bootstrapper falls back to pin on transport/5xx (`fromPin: true`).
3. **Hybrid cloud mount** — `ZarCloudShell` requires Drift
   `ZarLocalDatabase`; mounts `ZarCloudOfflineRepository` (remote + local
   mirror + durable outbox). Offline cold-start uses pin + local snapshot;
   Persian recovery copy when neither network nor pin exists.
4. **Outbox (people/deals/settlements)** — Drift schema v10 table
   `ZarSyncOutboxEntries`; enqueue on transport failure; `syncCasUpsert`
   replays fixed idempotency key + expected revision; park on write
   conflict / too many attempts.
5. **Sync banner** — `RepositoryZarPlusAppV2` shows
   «آفلاین — بعداً همگام می‌شود» / degraded queue copy via
   `ZarCloudSyncStatus`.

## Out of scope (later slices)

- Catalog + cash append durable outbox (today: local-only on transport)
- Device QA airplane cold-start / dual-phone conflict with outbox drain
- Production server changes (none; reuse existing write CAS)

## Verification

- `flutter analyze --no-fatal-infos` — clean (pre-existing info only in
  `zar_pocketbase_repository_test.dart`)
- `flutter test` — **428** All tests passed
- Unit/widget coverage added/updated:
  - `test/zar_cloud_shell_test.dart` (pin fallback + new shell API)
  - `test/zar_pocketbase_auth_service_test.dart` (503 + transport hydrate)
  - `test/zar_workspace_pin_store_test.dart`
  - `test/zar_sync_outbox_test.dart`
  - `test/zar_cloud_offline_repository_test.dart` (mirror, fallback,
    enqueue, drain)

## Production

No production mutate. Client-only + local Drift schema bump (v10).
