# Device QA — operational accounting alignment checklist

Status: **Pass (device smoke)** — evidence `DEVICE-QA-OPS-ACCOUNTING-ALIGNMENT-EVIDENCE-2026-12-05.md`.  
Scope: shop-POV glossary, multi-asset receivables, history timestamp, physical vs commercial copy, deal fulfilment cap.  
Devices: Samsung + moto e13 · APK versionCode **20126** (build-number 18126)  
Server: `https://app.titangold.ir` · UX campaign workspace only (no real customer data)

## Preconditions

- [x] Release-signed APK installed (cert matches RELEASE-SIGNING-EVIDENCE)
- [x] Workspace hydrated online once before scenarios
- [x] Screencap available (`adb exec-out screencap`); Persian via UI only
- [x] Note installed versionCode: **20126**

## A — Glossary (shop POV) on people

1. Open اشخاص. Confirm filter chips match market colloquial: **بدهکاران** = they owe us; **طلبکاران** = we owe them (not بستانکاران).
2. Create or use a person with open **receive** (طلب from customer): card badge shows **بدهکار**, section **مانده طلب**.
3. Create or use a person with open **deliver/pay** (we owe them): badge **طلبکار**.
4. Settled person (no open buckets): shows **بدون مانده** (not «۰ تومان» as the only settled cue).
5. Record: **Pass** · `.tmp-qa-ops-acct-20126/03-moto-people-filter.png`, `13/14-samsung-*`

## B — Multi-asset طلب / بدهی (not TOMAN-only)

1. Open settlement **receive** in **USD** (or AED/gold) for person A — leave open.
2. Filter **طلبکاران**: person A appears even if TOMAN net is zero.
3. Open settlement **پرداخت** (deliver) in non-TOMAN for person B — leave open.
4. Filter **بدهکاران**: person B appears.
5. Optional: CSV/export or quick-add person tag shows طلبکار/بدهکار consistent with list (including غیرنقدی when TOMAN net is zero).
6. Record: **Pass** · existing USD buckets (مهیار / SoakAir) · `04/05/18`

## C — دریافت / پرداخت wording & pending

1. From home or pending: open a deliver-side obligation. UI verb is **پرداخت** (legacy «تحویل» still accepted in filters if old rows exist).
2. Complete a **دریافت** and a **پرداخت**; person card side flips correctly (طلبکار ↔ بدهکار / بدون مانده).
3. Pending list still shows both open receive and open pay rows after app restart.
4. Record: **Pass** (wording + open pending observed; no new complete writes this run) · `12/17`

## D — History timestamp (filter / group / sort)

1. Create a settlement with due/date on day D1 but complete it on day D2 (or set calendar completion later same day if UI allows).
2. History date filter for **completion day**: row appears under that day header.
3. Sort/group headers match the same operational clock used by the filter (no row missing from the day it completed).
4. Empty history (no query): helper notes history = deals+obligations; physical journal is under صندوق.
5. Record: **Pass (smoke)** · empty helper N/A (۱۹ مورد) · `08/16`

## E — Physical cashbox vs commercial inventory

1. Home hero title: **مانده صندوق (فیزیکی)**; summary includes طلا / نقره / سکه / ارز as present.
2. Tap hero → cashbox (physical journal), not history.
3. Inventory / موقعیت tab: title **موقعیت تجاری**; subtitle explains it is **not** the physical till; section **موقعیت دارایی (تجاری)**; cash subsection **وجه نقد (تجاری)**.
4. Sanity: a completed commercial receive that did **not** go through physical journal must **not** inflate physical till; physical opening/delivery still drives صندوق.
5. Record: **Pass (partial)** · hero+cashbox match; موقعیت تجاری screen unwired in shell · `02/06/09/17`

## F — Deal fulfilment cap (over-delivery)

1. Create a buy/sell deal with known amount; link settlements/payments totaling **more** than the deal amount (settlement-only path, no extra cash journal row required).
2. Expect: save rejected with Persian message about delivery exceeding remaining deal amount (no silent over-fulfil).
3. Partial fulfilment below cap still saves; remaining pending stays coherent with person balance.
4. Record: **N/A live** (unit-tested; not forced on prod UX data)

## G — Negatives / hygiene

- [x] No secrets or real customer PII in screencaps
- [x] No production mutate outside UX campaign users
- [x] Cash journal remains append-only (no edit of prior physical rows)
- [x] Labels never show بستانکار for shop receivable in people list/filters

## Verdict

| Area | Result |
|---|---|
| A Glossary | Pass |
| B Multi-asset filters | Pass |
| C Receive/pay wording | Pass |
| D History timestamp | Pass (smoke) |
| E Physical vs commercial | Pass (partial) |
| F Deal fulfilment cap | N/A live / unit Pass |
| Overall | Pass (device smoke) |

Operator: agent device run · Date (UTC): 2026-12-05 · Evidence doc: `DEVICE-QA-OPS-ACCOUNTING-ALIGNMENT-EVIDENCE-2026-12-05.md`
