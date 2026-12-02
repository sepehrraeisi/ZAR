# Period lock + owner void — slice evidence (2026-12-02)

Branch: `feat/period-lock-owner-void`  
ADR: `PERIOD-LOCK-REVERSAL-ADR-2026-11-25.md` (Owner Accepted)

## Delivered

### Phase 1 — period lock + owner cancel
- Migration `1793604711_zar_periods.js` (below tip `1793604800`)
- `POST /api/zar/period/lock` owner-only (`zar_period.js` + routes)
- Snapshot emits `periods` (load + JSON); restore validates periods
- Upsert / cash append / transfer → `409 period_locked` for in-range timestamps
  (note-only terminal + `reversesId` / cash `kind=reversal` exempt)
- Period JSON decode uses `JSON.parse(toString(...))` for PocketBase JSONRaw
- Status → `cancelled` requires workspace owner
- Flutter: settings «قفل دوره», `period_locked` conflict, owner-only cancel UX
- Backup codec **exportVersion 10** + `ZarPeriod`

### Phase 2 — posted void = reversal
- Optional `reversesId` on deals/settlements (domain + codec + server validate + restore)
- Owner-only create of completed reverse rows (opposite type/direction)
- Flutter: «پاک کردن / برگشت» on completed deal/settlement for owners
- Store helpers `reverseDeal` / `reverseSettlement`
- Projectors net out reversal pairs (`zarDealReversalNetOutIds` /
  `zarSettlementReversalNetOutIds`)

## Tests (local, 2026-12-02)

```text
python server/tests/pocketbase_period_lock_test.py --pocketbase .tools/pocketbase.exe
# PASS: member lock 403, owner lock 200, in-range upsert 409 period_locked,
#       member cancel 403, owner cancel open 200, member reversal 403,
#       owner reversal 200, snapshot periods present

flutter test test/zar_period_lock_conflict_test.dart test/zar_reversal_netting_test.dart
# PASS: period_locked conflict + ZarPeriod + inventory/daily netting
```

## Not in this slice
- Prod deploy / Melipayamak
- Shopkeeper unlock
- Hard-delete
