# Multi-cashbox till-to-till transfer — evidence (2026-12-02)

## Scope

Atomic transfer between named cashboxes (post-RC2 slice). No PB schema
migration — `kind: transfer` + `transferId` live in cash entry JSON.

## Shape

- `POST /api/zar/write/cash/transfer` — one txn, two rows (deliver from /
  receive to), shared `transferId`, idempotency receipt on `transferId`
- Flutter: `zarBuildCashTransferPair` + offline outbox `cash_transfer`
- UI: CashboxScreen «سایر عملیات» → «انتقال بین صندوق‌ها» when >1 till;
  day-1 asset = TOMAN

## Tests

| Suite | Result |
|---|---|
| `flutter test test/cashbox_test.dart` | 9/9 Pass |
| `python server/tests/pocketbase_cash_transfer_test.py` | Pass (create/replay/mismatch/immutable) |

## Deploy note

Hooks-only change (`zar_write*` + `zar_restore.js`). Production still needs
owner-authorized guarded deploy (backup → off-site → stop/start) — **not
deployed in this evidence**.
