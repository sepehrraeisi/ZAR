# Device QA — cash till transfer (2026-12-03)

## Goal

Smoke «انتقال بین صندوق‌ها» on device after prod hooks
(`PROD-DEPLOY-CASH-TRANSFER-EVIDENCE-2026-12-02.md`).

## Blocker found + remediation

Prod `zar_cashboxes.id` is a **global PRIMARY KEY**. Default seed id
`cashbox-main` could exist in only one workspace. Active shop **زر پلاس**
(`ixe0vpcgevkcdr3`) had **zero** server cashbox rows (client used local
seed only); transfer UI gated on `cashboxes.length > 1` never appeared.

Ops seed (additive, no secrets):

| Workspace | ids |
|---|---|
| زر پلاس `ixe0vpcgevkcdr3` | `cashbox-main` (صندوق اصلی), `cboxixe0qa0001` (صندوق شعبه QA); epoch **49** |
| چناران `ws25716v19s7im6nf` | renamed former `cashbox-main` → `cboxws25716main01`; + `cashbox-branch-qa`; epoch **2** |

Side effect: pushing default `cashbox-main` while it belonged to چناران caused
client error `Record belongs to another workspace` on زر پلاس — fixed by the
rename/reassign above. Samsung app data cleared → phone-first login again.

## Device smoke (remaining for next session / owner)

APK **20116** · Samsung `R5CN70SG2BF` · after re-login to زر پلاس:

1. صندوق → **گزینه‌های بیشتر** (نه «سایر عملیات»)
2. باید «انتقال بین صندوق‌ها» دیده شود
3. مبلغ کم تومان از صندوق اصلی → شعبه QA → ثبت انتقال
4. Journal: دو ردیف kind transfer با `transferId` مشترک
5. Screencap → attach here

## Server / unit

- Transfer route live; unauth 401 previously evidenced
- `pocketbase_cash_transfer_test.py` Pass in CI

## Follow-up product

Ship in-app **افزودن صندوق** (no UI today) so QA/prod does not need sqlite seeds.
Consider migration: cashbox domain id scoped per workspace (not global PK).
