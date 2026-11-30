# Multi-cashbox slice 1 — Evidence

Date: 2026-11-30  
ADR: `MULTI-CASHBOX-ADR-2026-11-30.md`  
Branch: `feature/multi-cashbox-slice1`

## Shipped

- Domain `ZarCashbox` + stable default id `cashbox-main` / name `صندوق اصلی`
- Required `cashboxId` on `ZarCashEntry`; optional on `ZarDeal` / `ZarSettlement`
- Local Drift schema **10 → 11**: `zar_cashboxes` table, `cashbox_id` columns, journal JSON backfill
- Backup codec **v9** with `cashboxes` collection; v8 import backfills default cashbox
- Local `ensureReady` + cloud offline `ensureDefaultCatalogs` seed missing cashbox ids only
- PocketBase collection `zar_cashboxes` (CAS upsert), snapshot read, restore validate
- Cash append validates `cashboxId` on write path
- UI: cashbox screen shows active till name + picker when multiple cashboxes exist
- Projector supports per-cashbox filter + composite opening scope keys

## Migration

- Server: `server/pb_migrations/1793604705_zar_cashboxes.js` (below lineage top `1793604800`)

## Tests

- `flutter analyze --no-fatal-infos` clean (pre-existing infos only)
- `flutter test`: **441** passed (includes `test/zar_multi_cashbox_test.dart`)

## Deferred (slice 2+)

- Append-only transfer between tills (two mirrored entries)
- Deal/settlement cashbox attribution in primary editor flows
- Per-cashbox daily report sheet + workspace total rollup screen
- ACL per cashbox (membership admin slice)

## Device QA

Not run in this slice (owner device QA after merge).