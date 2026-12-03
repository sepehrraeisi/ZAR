# Device QA — cash till transfer (2026-12-03 / close 2026-12-04)

## Goal

Smoke «انتقال بین صندوق‌ها» on device after prod hooks
(`PROD-DEPLOY-CASH-TRANSFER-EVIDENCE-2026-12-02.md`).

## Blocker found + remediation (earlier)

Prod `zar_cashboxes.id` is a **global PRIMARY KEY**. Default seed id
`cashbox-main` could exist in only one workspace. Active shop **زر پلاس**
(`ixe0vpcgevkcdr3`) had **zero** server cashbox rows (client used local
seed only); transfer UI gated on `cashboxes.length > 1` never appeared.

Ops seed (additive, no secrets):

| Workspace | ids |
|---|---|
| زر پلاس `ixe0vpcgevkcdr3` | `cashbox-main` (صندوق اصلی), `cboxixe0qa0001` (صندوق شعبه QA) |
| چناران `ws25716v19s7im6nf` | `cboxws25716main01` + `cashbox-branch-qa` |

Client follow-up (PR #181 / APK **20119**): stop pushing legacy `cashbox-main`
into workspaces that already have tills; clear outbox on workspace switch.

## Device smoke — Pass (2026-12-03 ~21:21Z)

| Item | Value |
|---|---|
| Device | Samsung `R5CN70SG2BF` |
| APK | **20119** (arm64) |
| Workspace | زر پلاس |
| Path | صندوق → گزینه‌های بیشتر → انتقال بین صندوق‌ها |
| Transfer | وجه نقد **۱۰٬۰۰۰** تومان · از **صندوق شعبه QA** → **صندوق اصلی** · ۰۰:۵۱ |

### Observed

- Transfer sheet closed after **ثبت انتقال**
- Till **شعبه QA**: journal line `−۱۰٬۰۰۰` kind/note انتقال؛ خروجی روز `۱۰٬۰۰۰`
- Till **صندوق اصلی**: journal line `+۱۰٬۰۰۰` همان زمان؛ ورودی روز `۱۰٬۰۰۰`

### Screenshots

- `DEVICE-QA-CASH-TRANSFER-SAMSUNG-FORM-20119.png` — filled sheet
- `DEVICE-QA-CASH-TRANSFER-SAMSUNG-OUT-20119.png` — QA till after out
- `DEVICE-QA-CASH-TRANSFER-SAMSUNG-IN-20119.png` — main till after in

## Server / unit

- Transfer route live; unauth 401 previously evidenced
- `pocketbase_cash_transfer_test.py` Pass in CI

## Follow-up product

- In-app cashbox catalog shipped on PR #181 (add/rename/archive)
- Consider migration: cashbox domain id scoped per workspace (not global PK)
