# Period lock — reversal slice 2 evidence (2026-12-02)

Branch: `feat/period-lock-owner-void`  
Follows: `PERIOD-LOCK-SLICE1-EVIDENCE-2026-12-02.md`

## Delivered
- Deal/settlement optional `reversesId` (Flutter domain + backup codec v10 +
  `zar_write.js` owner gate + restore cross-ref)
- Owner UI «پاک کردن / برگشت» → `reverseDeal` / `reverseSettlement`
  (opposite type/direction, completed, keeps original)
- Net-out helpers in inventory, daily report, cash settlement lines,
  customer position/ledger/obligations, dashboard activity
- PB: member reversal → 403; owner reversal → 200 (covered in
  `pocketbase_period_lock_test.py`)
- Flutter: `test/zar_reversal_netting_test.dart`

## Explicit non-goals
- Hard-delete, shopkeeper unlock, prod deploy in this PR
