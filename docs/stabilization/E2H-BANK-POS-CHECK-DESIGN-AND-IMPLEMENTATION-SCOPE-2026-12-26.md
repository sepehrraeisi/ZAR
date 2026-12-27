# E2-H — Bank / POS / Check Corrected Design and Proposed Bounded DEV Implementation Scope

**Package status:** **E2-H DESIGN/SCOPE — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.**  
**Engineering status:** **E2-H IMPLEMENTATION — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.** Independent acceptance [`6521852428`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521852428).  
**Date:** 2026-12-26  
**This document:** independently accepted corrected design/scope contract. Accounting policy text below is preserved and is **not** rewritten to match implementation. Status/cross-references only were updated after independent acceptance `6516408994`, owner implementation authorization, independent implementation review `6516989977`, the subsequent H-R1 through H-R6 material correction, independent residual review `6517399071`, the subsequent H-R2a/H-R4a/H-R5a/H-R5b/H-R6a residual correction, independent review `6521054069`, the subsequent H-R2b/H-R5c narrow residual correction, independent review `6521463845`, the subsequent narrow closure correction of repeated-presentation chronology and actual cloud-pull freeze evidence, and independent implementation acceptance `6521852428`. Accounting policy body is unchanged. It is **not** product acceptance and **not** a merge/production authorization.  
**Independent corrected-scope acceptance:** [`6516408994`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6516408994) on pointer `803334e7baab1d2a1c5e9799e151c0859f7e6346`. Accepted scope blob at independent review: `8401207a501068aa5f226231872387b71ec9773a`.  
**Predecessor:** E2-G **ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY** (accepted engineering `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb`; tree `1479814da3224ef7e1bd498dc958dfa08191093b`; reviewed evidence `029fc76d8eee03a687fcac0080146c9780b2f31f`; reviewed pointer `4cc86df6c577d90f3f044ddc94986ea14e2642ca`; acceptance review [`6516278225`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6516278225)). E2-G formal closure is independently verified and is **not** reopened.  
**Accepted engineering baseline:** unchanged `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb`. Documentation-only correction must not modify this engineering tree.  
**Formal E2-G closure documentation SHA:** `349c7001ed38b08028f6d5b62d01b4e719402a2a`.  
**Historical uncorrected E2-H review:** [`6516359487`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6516359487) — **E2-H SCOPE — NOT ACCEPTED YET — DOCUMENTATION CORRECTIONS H-S1–H-S5 REQUIRED** on pointer `17434a40e3e17b48679347daad554a13ce8a2762` / blob `cffe696e620a398854abe2955c77b2e32ad3e7cf`. That historical outcome is preserved and not rewritten.  
**Requirements registry blob:** `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` — 153 unique IDs; InitialStatus unchanged.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **TX-17**, **TX-18**.  
**Directly applicable dependencies (registry IDs only):** **ACC-01/02/03/04/06/07/08/09/10/12**, **ACC-22/23/24**, **TX-01/02/03/04/05/06/07/09/10/11/12/13/19**, **RPT-01/13**, **CAP-01/02**, **PRD-02/03/05**, **MIX-01**, **SYS-03/04/05/07/08/11/12/13/14/15/17**, **GATE-07**.  
**Remain product-incomplete / open:** **TX-17** and **TX-18** stay PLANNED. This correction does **not** change those statuses. **JWL-01** DESIGN; **JWL-02/03/04** PLANNED. **TX-14/15/16** PLANNED. **GATE-06** OPEN. **GATE-07** PLANNED. **RPT-13** remains PARTIAL.

Historical sentence preserved: at the independently reviewed snapshot, no recommendation in this document was yet owner-approved. Independent review `6516408994` later accepted the corrected bounded DEV scope. The owner then approved H-D1 through H-D22, selected H-D7-R, and authorized bounded DEV implementation. That later authorization does not rewrite the accounting policy body and is not product acceptance.

---

## 1. Purpose and boundary

If later independently accepted as corrected scope **and** separately authorized by the owner, E2-H would add bounded DEV bank/POS/check accounting on the existing canonical ledger, writer, obligation engine, `ZarReportingEngine`, SQLite authority, PocketBase counterpart, and outbox/idempotency path.

This proposal does **not**:

- implement bank, POS, or check posting;
- create accounts, migrate schema, add a writer, or activate a new feature flag;
- treat gold, silver, coin, or jewelry DEV approval as implicit bank/check policy;
- treat an unsettled POS amount, an in-transit transfer, or an uncollected received check as spendable cash;
- authorize E2-H engineering, E2-TX-core, E3, merge, production, Rial migration, or GATE-06 closure;
- claim legal, accountant, or production approval.

One ledger. One writer. One reporting engine. No second source of truth.

Existing accepted recognition: revenue and COGS follow **control transfer / delivery**, not cash (`revenueRecognition = control_transfer_not_cash`). Collection of recognized AR is Dr cash / Cr AR and does **not** recognize revenue or COGS again. Master Handoff: sale with control transfer Dr AR/cash / Cr revenue and Dr COGS / Cr inventory; later collection Dr cash / Cr AR.

---

## 2. Current implementation inventory

Inspected on accepted engineering `5b40c134…` / tree `1479814…`. No E2-H engineering change was made.

| Surface | Observed current behavior | Gap versus TX-17 / TX-18 |
| --- | --- | --- |
| Default CoA `zar_default_coa.dart` | `1100` cash **control**, `posting: false`, children `acct-cashbox-<id>`. `1200` «بانک» is a **single posting** asset, logical ID `acct-1200`, **no** system role, **no** control flag, parent `acct-1000`. `1500` AR control. `2100` AP control. `2400` «اسناد پرداختنی» posting liability, logical ID `acct-2400`, **no** system role. `6100` operating expense, role `expense_operating`. Codes `1250`/`1260`/`1510`/`6110` are unused in the default chart, **not** assumed free in every workspace | Bank children, transit, POS clearing, notes receivable, and typed notes payable absent |
| Canonical transfer `_transfer` | Cashbox-to-cashbox; source cash headroom checked; insufficient source cash rejected | Bank endpoints and in-transit absent |
| Collection / payable payment | Cashbox role; recognized AR/AP; over-collection rejected; duplicate allocation rules ACC-08 | Bank/check settlement absent |
| Sale / delivery | `_physicalDelivery`: sell deliver + transferControl → COGS + revenue + AR | POS is not a substitute sale engine |
| Quick Add / Buy / Sell / Cashbox / Home / Person / Reports | Cash settlement and cashbox transfer only | No bank register, POS batch, or check register |
| History legend | «پرداخت وجه / چک» label only | Not a check lifecycle |
| PocketBase | Canonical POST path; `1200`/`2400` appear in default CoA bootstrap | TX-17/TX-18 server counterpart absent |
| Coverage | TX-17 / TX-18 **MISSING / PLANNED / NOT_IMPLEMENTED** | Matches source |

Existing accepted behavior reused, not replaced: ACC-08 allocation; ACC-09 linked reversal; ACC-10 CoA roles; ACC-12 integer Toman; ACC-22/23/24 confirmed/cutoff; SYS-04 idempotency; SYS-13/17 isolation/permissions; TX-19 canonical path. Cashbox transfer already rejects insufficient source cash. Bank overdraft is **not** an accepted rule and is proposed separately.

---

## 3. H-S1 — POS recognition and AR allocation

### 3.1 Recommended canonical sequence (not owner-approved)

For an **existing delivered sale**:

1. The accepted sale/delivery engine recognizes revenue and COGS **exactly once**, and recognizes original customer AR as appropriate.
2. Accepted POS capture **reclassifies** the allocated AR into POS clearing: Dr POS-clearing / Cr AR. Gross allocated amount. Merchant fee is **not** deducted from AR.
3. Confirmed bank settlement clears the POS asset: Dr Bank net, Dr fee expense, Cr POS-clearing gross.
4. Settlement must **not** recognize revenue or COGS again.
5. Settlement must **not** reduce the same AR again.

Atomic combined sale/capture is acceptable **only** if the exact same financial effects occur once: Dr POS-clearing / Cr Sales, Dr COGS / Cr Inventory, no AR remainder, no second revenue/COGS at settlement. Combined atomic posting is an allowed implementation shape, not a second recognition policy.

POS capture is not cash and not confirmed bank. Unsettled POS is excluded from spendable cash and confirmed bank.

### 3.2 H-D7 recommendation and alternatives

| Option | Capture | Settlement | Recommendation |
| --- | --- | --- | --- |
| **H-D7-R recommended** | Accepted POS capture Dr POS-clearing / Cr allocated AR | Dr Bank net + Dr Fee / Cr POS-clearing; AR unchanged | Recommended for review |
| H-D7-A | Capture records operational POS only; no GL | Settlement Dr Bank + Fee / Cr AR; no POS-clearing asset | Deferred alternative; weaker TX-17 clearing bucket |
| H-D7-B | Capture Dr POS-clearing / Cr AR **and** settlement Cr AR again | Forbidden | Explicit exclusion; double AR reduction |
| H-D7-C | Capture Dr POS-clearing / Cr Sales while delivery already credited Sales | Forbidden | Explicit exclusion; double revenue |

None of these options is owner-approved.

### 3.3 Failure, cancellation, chargeback

- Rejected or failed capture before acceptance: zero durable mutation. AR, POS clearing, bank, revenue, and COGS unchanged.
- Cancellation of an accepted but unsettled capture: linked reversal Dr AR / Cr POS-clearing. Restores original AR allocation. No bank movement.
- Bank settlement failure before confirmed credit: POS clearing remains; bank unchanged; fee not posted.
- Full or partial **chargeback** after confirmed settlement is **deferred and guarded**. The bounded DEV proposal does **not** invent a bank refund, cash plug, or automatic AR restoration. A later chargeback requires separate owner policy and verified bank evidence. Until then, chargeback commands fail closed.

---

## 4. H-S2 — Check lifecycle and person obligations

### 4.1 Separation of balances

Keep distinct:

1. Original recognized AR/AP.
2. Reclassification into an outstanding check.
3. Actual confirmed bank collection/payment.
4. Counterparty-specific instrument exposure.
5. Final clearance.

Recommended bounded journals, **not owner-approved**:

Received check against recognized AR:

- Receive: Dr Notes receivable / Cr AR. Cash and bank unchanged. Original person and allocation linkage preserved. Recognized AR decreases; **check exposure** of the same person increases by the same amount. This is reclassification, not cash collection.
- Collection after confirmed bank credit: Dr Bank / Cr Notes receivable. Check exposure decreases. AR is **not** reduced again. No revenue or expense.

Issued check against recognized AP:

- Issue: Dr AP / Cr Notes payable. Cash and bank unchanged. Recognized AP decreases; **check exposure** of the same supplier increases. Reclassification, not payment.
- Confirmed payment: Dr Notes payable / Cr Bank. Check exposure decreases. AP is **not** reduced again. No revenue or expense.

H-D14 is corrected: a collected/paid check does **not** settle AR/AP a second time. Uncollected checks are never cash.

### 4.2 Identity, amount, allocation

- Immutable workspace-scoped check identity.
- Collision-resistant issuer identity: drawer/account or equivalent, plus bank, series, and number.
- Optional identifiers such as sayad id are private operational data if later used; they are not a second posting identity.
- Direction (`receivable` / `payable`) is classification, **not** permission to duplicate the same physical instrument.
- Amount: positive exact integer Toman.
- Bounded DEV allocation: **whole-check** against one eligible same-workspace original recognized AR or AP.
- Reject wrong person, wrong workspace, over-allocation, foreign obligation, duplicate instrument identity, and reuse of a still-outstanding instrument.
- Partial settlement, advance-against-check, and multi-obligation split are excluded unless separately scoped and approved.

### 4.3 Dates, deposit, cancellation, return

- Due date and maturity are informational. They do **not** post automatically.
- Deposit / presentation is a lifecycle mark. It is **not** clearance and does **not** change cash or confirmed bank.
- Cancellation before collection/payment: linked reversal of receive/issue; restore original AR/AP and zero instrument exposure.
- Return **before** actual clearance: linked return; restore original AR/AP; cash and bank unchanged.
- Return **after** clearance only with legitimate linked bank reversal/correction evidence. Without that evidence, reject. Never fabricate restored bank or cash.
- Duplicate collection/payment, same key + same payload: zero additional effect. Same key + changed payload: reject.

### 4.4 Endorsement / assignment — recommended deferral

H-D11 previously proposed inclusion. A complete bounded return policy after endorsement **cannot** be closed in this correction without additional owner policy:

- Return after endorsement but before endorsee collection can reverse AP and restore notes receivable.
- Return after the endorsee has collected requires verified evidence of who lost bank funds. Inventing a shop bank debit or cash plug is forbidden.

**Recommendation:** defer endorsement/assignment from the first bounded DEV slice. TX-18 «واگذاری» remains a coverage gap. Owner decision H-D11 is required. This is **not** full TX-18 product coverage. No legal claim.

If the owner later includes endorsement, the later scope must define full-value endorsement only: immutable original identity, supplier AP allocation, original customer linkage, post-endorsement states, complete return/dishonor, exact journals, and no duplicate notes/AP/AR/cash.

---

## 5. H-S3 — Proposed GL mapping (proposals only)

Existing `1200`, `2400`, and `6100` are **not** automatically compatible. Suggested new codes are proposals only. Do not assume they are free in every workspace. No silent CoA mutation, historical journal change, data migration, or legacy rewrite.

| Proposed code | Logical ID | System role | Type | Normal | Parent | Control / posting | Workspace / instrument linkage |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `1200` only if compatible | `acct-1200` | `bank_control` | asset | debit | `acct-1000` | control, **not** posting | workspace CoA; no instrument balance on control |
| per bank | `acct-bank-<bankAccountId>` | `bank:<bankAccountId>` | asset | debit | bank control | posting | workspace + `bank:<bankAccountId>` |
| `1250` proposed | `acct-1250` | `funds_in_transit` | asset | debit | `acct-1000` | posting | workspace; transfer event reference |
| `1260` proposed | `acct-1260` | `pos_clearing` | asset | debit | `acct-1000` | posting | workspace; POS batch / capture reference |
| `6110` proposed | `acct-6110` | `merchant_fee_expense` | expense | debit | `acct-6000` | posting | workspace; settlement reference |
| `1510` proposed | `acct-1510` | `notes_receivable` | asset | debit | `acct-1000` | posting | workspace; check identity; **not** `1500` AR control |
| `2400` only if compatible | `acct-2400` | `notes_payable` | liability | credit | `acct-2000` | posting | workspace; check identity |

`6100` remains ordinary operating expense unless the owner explicitly maps merchant fees to it. Recommended mapping is dedicated `6110`.

### 5.1 Fail-closed activation conditions

Fail closed, with zero silent rewrite, if any of the following is true:

- existing historical posting on `1200`;
- conflicting code or logical ID;
- incompatible account type or normal balance;
- duplicate or incompatible system role;
- incompatible parent / control / postability;
- occupied or customized account;
- `2400` already used with a different meaning;
- proposed new code already occupied.

Compatible repeated bootstrap, if later implemented, must be idempotent: existing compatible accounts reused; incompatible state rejected. Workspace-safe logical/physical mapping is mandatory. Account codes are workspace-scoped and are not assumed free.

### 5.2 Same-PocketBase two-workspace isolation witness (proposed, not executed)

Workspace W1 and W2 on one disposable PocketBase:

- W1 bank `bank:A` and W2 bank `bank:A` are distinct instruments.
- A W1 transfer, POS capture, or check identity must not change W2 cash, bank, transit, POS, notes, AR/AP, or journals.
- Cross-workspace obligation or instrument IDs reject with zero durable mutation.
- Restricted reader in W1 does not see W2 amounts.

---

## 6. H-S4 — Business lifecycle versus sync status

### 6.1 Two independent layers

**Business states:** `initiated`, `pending_settlement`, `confirmed_settlement`, `failed`, `reversed`.

**Sync / acknowledgment states:** local provisional/pending; server-confirmed; rejected.

A server-confirmed initiation may still be a **pending bank settlement**. Example: confirmed initiation of `10,000,000` cash-to-bank:

- Source cash decreased `10,000,000`.
- Transit increased `10,000,000`.
- Destination bank unchanged.

Unacknowledged local provisional posting must **not** change confirmed-scope reporting.

### 6.2 Allowed business transitions

| From | To | Evidence required |
| --- | --- | --- |
| (none) | initiated | accepted canonical command; source identity; destination identity; positive amount; sufficient confirmed source funds |
| initiated | pending_settlement | same transfer identity; initiation journal already posted |
| pending_settlement | confirmed_settlement | verified destination credit / clearance evidence; matching amount and identities |
| initiated or pending | failed | only branch A or verified branch C; see below |
| confirmed_settlement | reversed | verified return or authorized correcting event linked to the original transfer |

Illegal: confirmed → failed without reversal evidence; failed restoring cash without source-return evidence; destination credit on initiation.

Mandatory references: workspace, transfer/instrument ID, source account, destination account, amount, idempotency key, original event ID for confirm/fail/reverse.

### 6.3 Duplicate, concurrent, independent instruments

- Same key + same payload: replay, zero additional effect.
- Same key + different payload: reject.
- Duplicate settlement of the same instrument with a **different** key: reject after first confirmed settlement.
- Concurrent settlement of the same instrument: one success; the other rejects with zero additional mutation.
- Independent instruments and independent workspaces may succeed separately.

### 6.4 Insufficient balance / overdraft — H-D21

Existing accepted cashbox rule: insufficient source cash is rejected. Recommended bank rule: insufficient **confirmed** bank funds reject; transit and unsettled POS are not spendable. Overdraft is **excluded** unless the owner separately approves it.

### 6.5 Failure branches — do not restore cash by status label

Opening: Cash `100,000,000`; Bank A `50,000,000`; Transit `0`.

**A. Failure before source funds leave.** Reject. No journal. Cash `100,000,000`; Bank A `50,000,000`; Transit `0`.

**B. Source funds debited, still in transit.** After confirmed initiation of cash→bank `10,000,000`: Cash `90,000,000`; Transit `10,000,000`; Bank A `50,000,000`. Marking the business state `failed` without return evidence is illegal and must not restore cash.

**C. Funds returned to source with verified evidence.** Linked reverse of initiation: Dr Cash `10,000,000` / Cr Transit `10,000,000`. Cash `100,000,000`; Transit `0`; Bank A `50,000,000`.

**D. Confirmed transfer later reversed by verified return or authorized correction.** After confirm, Bank A `60,000,000`. Verified return: Dr Transit / Cr Bank A, then Dr Cash / Cr Transit, or equivalent linked reversing journals. Result: Cash `100,000,000`; Bank A `50,000,000`; Transit `0`. Without verified evidence, reject.

---

## 7. H-S5 — Independent numerical oracles

Design-level witnesses only. **Not executed. Not PASS.** Amounts integer Toman. None of these oracles is owner-approved policy.

**Common opening (unless a fixture overrides):**

- Physical cash main: `100,000,000`
- Bank A confirmed: `50,000,000`
- Bank B confirmed: `20,000,000`
- Funds in transit: `0`
- POS clearing: `0`
- Notes receivable / payable: `0`
- Customer C1 AR: `0` unless fixture states otherwise
- Supplier S1 AP: `0` unless fixture states otherwise
- Fee expense: `0`

Each fixture below is independent and restarts from the stated opening.

### Oracle A — Cash-to-bank `10,000,000`

Times: T0 open; T1 initiate; T2 cutoff; T3 confirm.

| Step | Cash | Bank A | Transit | Confirmed spendable cash | Journals |
| --- | --- | --- | --- | --- | --- |
| T0 open | 100,000,000 | 50,000,000 | 0 | 100,000,000 | none |
| T1 initiate confirmed-to-ledger | 90,000,000 | 50,000,000 | 10,000,000 | 90,000,000 | Dr Transit 10,000,000 / Cr Cash 10,000,000 |
| T2 cutoff before confirm | 90,000,000 | 50,000,000 | 10,000,000 | 90,000,000 | confirmation absent |
| Unacknowledged provisional initiate | confirmed scope unchanged | unchanged | unchanged | unchanged | confirmed reports ignore provisional |
| T3 confirm | 90,000,000 | 60,000,000 | 0 | 90,000,000 | Dr Bank A 10,000,000 / Cr Transit 10,000,000 |
| Replay confirm same key | unchanged | unchanged | unchanged | unchanged | zero additional effect |
| Branch A fail before source debit | 100,000,000 | 50,000,000 | 0 | 100,000,000 | no journal |
| Branch C verified return while in transit | 100,000,000 | 50,000,000 | 0 | 100,000,000 | Dr Cash 10,000,000 / Cr Transit 10,000,000 |
| Branch D verified reverse after confirm | 100,000,000 | 50,000,000 | 0 | 100,000,000 | linked reverse of confirm and initiate |

### Oracle A2 — Bank-to-cash `8,000,000`

| Step | Cash | Bank A | Transit | Journals |
| --- | --- | --- | --- | --- |
| Initiate | 100,000,000 | 42,000,000 | 8,000,000 | Dr Transit 8,000,000 / Cr Bank A 8,000,000 |
| Confirm | 108,000,000 | 42,000,000 | 0 | Dr Cash 8,000,000 / Cr Transit 8,000,000 |
| Insufficient confirmed bank `60,000,000` | rejected | unchanged | unchanged | no journal |

### Oracle A3 — Bank A → Bank B `5,000,000`

| Step | Bank A | Bank B | Transit | Cash | Journals |
| --- | --- | --- | --- | --- | --- |
| Initiate | 45,000,000 | 20,000,000 | 5,000,000 | 100,000,000 | Dr Transit / Cr Bank A |
| Confirm | 45,000,000 | 25,000,000 | 0 | 100,000,000 | Dr Bank B / Cr Transit |
| Same-account A→A | rejected | unchanged | unchanged | unchanged | no journal |
| Concurrent confirm of same transfer | one success | other reject | — | unchanged extra | zero second effect |

### Oracle B — Delivered sale `5,000,000`, POS fee `50,000`, net `4,950,000`

Independent fixture: customer C1; delivered goods; existing COGS `3,200,000`; inventory carrying decreases by `3,200,000`. Gross revenue `5,000,000`.

| Step | Cash | Bank A | POS clearing | C1 AR | Revenue | COGS | Fee | Journals |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| T1 delivery / control transfer | 100,000,000 | 50,000,000 | 0 | 5,000,000 | 5,000,000 | 3,200,000 | 0 | Dr AR 5,000,000 / Cr Sales 5,000,000; Dr COGS 3,200,000 / Cr Inventory 3,200,000 |
| T2 accepted POS capture | 100,000,000 | 50,000,000 | 5,000,000 | 0 | 5,000,000 | 3,200,000 | 0 | Dr POS-clearing 5,000,000 / Cr AR 5,000,000 |
| T3 before settlement | unchanged | unchanged | 5,000,000 | 0 | 5,000,000 | 3,200,000 | 0 | no bank receipt |
| T4 confirmed settlement | 100,000,000 | 54,950,000 | 0 | 0 | 5,000,000 | 3,200,000 | 50,000 | Dr Bank A 4,950,000; Dr Fee 50,000 / Cr POS-clearing 5,000,000 |
| Replay settlement | unchanged | unchanged | unchanged | unchanged | unchanged | unchanged | unchanged | zero additional effect |
| Failed capture before acceptance | after T1 values | unchanged | 0 | 5,000,000 | 5,000,000 | 3,200,000 | 0 | zero durable mutation |
| Cancel accepted unsettled capture | cash/bank unchanged | unchanged | 0 | 5,000,000 | 5,000,000 | 3,200,000 | 0 | Dr AR 5,000,000 / Cr POS-clearing 5,000,000 |
| Chargeback after settlement | guarded reject | unchanged | unchanged | unchanged | unchanged | unchanged | unchanged | no fabricated bank refund |

Settlement does not credit Sales and does not debit COGS. AR allocation is gross `5,000,000`, not net of fee. Conservation: `4,950,000 + 50,000 = 5,000,000`.

Atomic combined sale/capture alternative, same effects once: Dr POS-clearing `5,000,000` / Cr Sales `5,000,000`; Dr COGS `3,200,000` / Cr Inventory `3,200,000`; AR remains `0`. Settlement identical to T4.

### Oracle B2 — Collection of existing AR `20,000,000` by POS `5,000,000`

Opening C1 AR `20,000,000`. No new sale.

| Step | Bank A | POS clearing | C1 AR | Revenue/COGS | Fee | Journals |
| --- | --- | --- | --- | --- | --- | --- |
| Open | 50,000,000 | 0 | 20,000,000 | 0 / 0 | 0 | none |
| Accepted POS capture 5,000,000 | 50,000,000 | 5,000,000 | 15,000,000 | 0 / 0 | 0 | Dr POS-clearing 5,000,000 / Cr AR 5,000,000 |
| Before settlement | unchanged | 5,000,000 | 15,000,000 | 0 | 0 | confirmed bank unchanged |
| Confirmed settlement | 54,950,000 | 0 | 15,000,000 | 0 / 0 | 50,000 | Dr Bank A 4,950,000; Dr Fee 50,000 / Cr POS-clearing 5,000,000 |
| Over-allocation capture 21,000,000 | rejected | 0 | 20,000,000 | 0 | 0 | zero durable mutation |
| Wrong person / wrong workspace | rejected | 0 | 20,000,000 | 0 | 0 | zero durable mutation |

### Oracle C — Received check `20,000,000`

Opening C1 AR `20,000,000`. Whole-check allocation.

| Step | Cash | Bank A | Notes receivable | C1 AR | C1 check exposure | Journals |
| --- | --- | --- | --- | --- | --- | --- |
| Open | 100,000,000 | 50,000,000 | 0 | 20,000,000 | 0 | existing AR |
| Receive check | 100,000,000 | 50,000,000 | 20,000,000 | 0 | 20,000,000 | Dr Notes receivable 20,000,000 / Cr AR 20,000,000 |
| Deposit/present | unchanged | unchanged | 20,000,000 | 0 | 20,000,000 | no bank journal |
| Cutoff while outstanding | unchanged | unchanged | 20,000,000 | 0 | 20,000,000 | collection absent |
| Confirmed collection | 100,000,000 | 70,000,000 | 0 | 0 | 0 | Dr Bank A 20,000,000 / Cr Notes receivable 20,000,000 |
| Return before clearance | 100,000,000 | 50,000,000 | 0 | 20,000,000 | 0 | linked reverse of receive |
| Return after clearance without bank evidence | rejected | 70,000,000 | 0 | 0 | 0 | no fabricated reversal |
| Return after clearance with verified bank reversal | 100,000,000 | 50,000,000 | 0 | 20,000,000 | 0 | Dr Notes receivable / Cr Bank A, then Dr AR / Cr Notes receivable |
| Duplicate collection | rejected | unchanged | unchanged | unchanged | unchanged | zero additional effect |
| Wrong person / workspace / conflicting identity | rejected | unchanged | unchanged | unchanged | unchanged | zero durable mutation |

Recognized AR is reclassified at receive. Collection does not reduce AR again. Person exposure moves from AR to outstanding check, then to zero at confirmed collection.

### Oracle D — Payable check `15,000,000`

Opening S1 AP `15,000,000`.

| Step | Cash | Bank A | Notes payable | S1 AP | S1 check exposure | Journals |
| --- | --- | --- | --- | --- | --- | --- |
| Issue | 100,000,000 | 50,000,000 | 15,000,000 | 0 | 15,000,000 | Dr AP 15,000,000 / Cr Notes payable 15,000,000 |
| Present | unchanged | unchanged | 15,000,000 | 0 | 15,000,000 | no bank journal |
| Confirmed payment | 100,000,000 | 35,000,000 | 0 | 0 | 0 | Dr Notes payable 15,000,000 / Cr Bank A 15,000,000 |
| Return after issue, before payment | 100,000,000 | 50,000,000 | 0 | 15,000,000 | 0 | linked reverse of issue |
| Return after payment without bank evidence | rejected | 35,000,000 | 0 | 0 | 0 | no fabricated bank restore |
| Return after payment with verified bank reversal | 100,000,000 | 50,000,000 | 0 | 15,000,000 | 0 | linked reverse of payment then issue |
| Duplicate payment | rejected / replay | unchanged | unchanged | unchanged | unchanged | zero additional effect |

### Oracle R — Manual DEV statement reconciliation

Manual fixtures only. No production bank API. No automatic plug.

Bank A book confirmed `50,000,000`.

| Fixture | Statement | Expected |
| --- | --- | --- |
| Matched | one credit/debit pair matching book items; statement `50,000,000` | matched; discrepancy `0` |
| Unmatched | statement `49,800,000` | per-bank discrepancy `200,000`; books unchanged |
| Item-level mismatch, aggregate unchanged | book items `30,000,000` + `20,000,000`; statement items `25,000,000` + `25,000,000`; total still `50,000,000` | item mismatch labeled; aggregate match is not completeness |
| Missing evidence | statement absent or cutoff incomplete | incomplete / degraded; unknown is not zero |
| Historical cutoff | later unmatched item after cutoff | cutoff view excludes later item |
| Restricted reader | amounts hidden | no invented zeros |

Cash, Bank A book, AR/AP, and P&L remain unchanged until an approved correcting event.

Aggregate trial-balance equality is not sufficient. Later reconciliation must remain person-level for AR/AP and check exposure, and per-bank / per-instrument for bank, transit, POS clearing, notes receivable, and notes payable.

---

## 8. Product path and future executable evidence

Later witnesses, **NOT EXECUTED** in this documentation task:

| Path | Required later witness |
| --- | --- |
| Local canonical Dart posting | Oracles A–D, B2, R; rejection with zero durable mutation |
| Disposable PocketBase HTTP | Same oracles; two-workspace isolation |
| Quick Add / Buy / Sell | Canonical writer; POS capture is not a second sale |
| Home / Cashbox / Bank / Person / Reports | Separate cash, confirmed bank, transit, POS, outstanding checks |
| Simple/Professional | Identical posted events |
| Cross-workspace | W1/W2 isolation |
| Same-instrument concurrency | One settlement success |
| Lost acknowledgment and exact replay | Zero additional effect |
| Three distinct H2 checkpoints | before snapshot; after snapshot; after committed remap — reuse accepted recovery evidence where nonconflicting |
| Snapshot validation / corruption freeze | Fail closed |
| Backup and restore | Reconstruct instrument identity and balances |

No second writer, ledger, or reporting engine. Device QA remains a separate limitation unless actually executed. E2-G / E2-F regression required later only if implementation is authorized. This correction executed **no** tests.

---

## 9. Corrected owner decision matrix

None of these rows is owner-approved.

| ID | Topic | Existing accepted behavior | Recommended proposed policy | Mandatory bounded DEV inclusion if later authorized | Deferred alternative | Explicit exclusion | Accounting consequences |
| --- | --- | --- | --- | --- | --- | --- | --- |
| H-D1 | Ledger | One ledger/writer/reporting engine | Reuse | Yes | — | Second source of truth | Prevents double counting |
| H-D2 | Bank GL | `1200` posting, no role | Control + children only if compatible; else fail closed | Mapping decision | New control code if `1200` occupied, owner-chosen | Silent mutation of occupied `1200` | CoA shape |
| H-D3 | Transit | No transit account | Dedicated transit; source leaves before destination confirms | Yes | Immediate destination credit | Treating initiate as destination funds | Recognition timing |
| H-D4 | Transfer states | Cashbox transfer immediate | Business initiated/pending/confirmed/failed/reversed, distinct from sync status | Yes | Auto-confirm | Status-only cash restore | Evidence-based lifecycle |
| H-D5 | POS | Sale on delivery; collection cash | Delivery recognizes sale once; accepted capture reclassifies AR to POS clearing | Yes | H-D7-A operational-only capture | POS capture as cash; capture Cr Sales after delivery already posted | No second revenue/COGS |
| H-D6 | Fee | `6100` operating expense exists | Dedicated `6110` proposed; `6100` not automatic | Mapping decision | Owner maps fee to `6100` | Netting fee into sales or AR | Gross vs net |
| H-D7 | AR timing | Cash collection reduces AR | **H-D7-R:** capture Cr AR; settlement does not Cr AR again | Yes if recommended option approved | H-D7-A settle-time AR reduction | H-D7-B/C double reduction or double revenue | AR outstanding period |
| H-D8 | Receivable check | No check asset | Uncollected check is notes receivable, not cash | Yes | — | Cash on receipt | TX-18 no cash before collection |
| H-D9 | Notes receivable GL | No dedicated account | Proposed `1510` / `notes_receivable` | Mapping decision | Owner-chosen free code | Using `1500` as check asset | AR vs instrument |
| H-D10 | Payable check | `2400` unused, no role | Use `2400` only if compatible; issue does not reduce bank | Mapping decision | Owner-chosen compatible liability | Reducing cash/bank on issue | Payment timing |
| H-D11 | Endorsement | Absent | **Defer** from first bounded DEV; TX-18 واگذاری gap remains | No, unless later complete return policy approved | Later full-value endorsement with complete return | Claiming full TX-18 coverage now | Avoids incomplete return accounting |
| H-D12 | Partial check | Absent | Deferred | No | Separate later scope | Partial/advance in default DEV | ACC-08 whole-check only |
| H-D13 | Reconciliation | RPT-13 partial | Manual DEV statement; discrepancy labeled | Yes | — | Auto plug; bank API | Completeness |
| H-D14 | Person settlement | Cash collection/payment | Check receive/issue **reclassifies** AR/AP; bank clearance clears instrument; no second AR/AP reduction | Yes | — | Settling AR/AP again at bank clearance | Person exposure continuity |
| H-D15 | FX/gold bank | Absent | Deferred | No | Later TX-16 | Multi-currency bank now | Separate policy |
| H-D16 | Hardware/API | Absent | Manual/DEV path only | Hardware/API excluded | Later integration | Device drivers now | TX-17 «حسب پشتیبانی» |
| H-D17 | Installments | No registry ID | Deferred; no new ID | No | Later requirement | Invented ID | Registry continuity |
| H-D18 | Permissions | Workspace / restricted reader | Same model; bank/check amounts sensitive | Yes | — | New role system | SYS-13/17 |
| H-D19 | Cutoff / confirmed | ACC-23/24 | Pending instruments excluded from confirmed cash/bank; provisional sync excluded from confirmed scope | Yes | — | Rewriting past cash with later settlement | ACC-24 |
| H-D20 | Prior package approval | Gold/silver/coin/jewelry DEV only | Not implicit E2-H authorization | N/A | — | Policy borrowing | Separate owner decision |
| H-D21 | Insufficient funds | Cashbox transfer rejects insufficient cash | Reject insufficient confirmed bank; transit/POS not spendable | Yes | Owner-approved overdraft later | Silent overdraft | Matches existing cash headroom rule |
| H-D22 | Chargeback | Absent | Defer and guard; no fabricated bank refund | No | Later policy with verified bank evidence | Invented refund/AR restore | Avoids fake cash/bank |

---

## 10. Coverage matrix

| ID | InitialStatus | Current coverage | After this correction |
| --- | --- | --- | --- |
| TX-17 | PLANNED | MISSING | Still PLANNED; corrected design only |
| TX-18 | PLANNED | MISSING | Still PLANNED; endorsement deferred; not full product coverage |
| ACC-08 | BASELINE | cash collection | Later POS/check must keep allocation rules |
| RPT-13 | PARTIAL | cash/person/inventory recon | Later manual bank witness only |
| GATE-07 | PLANNED | bank/check incomplete | Unchanged |
| GATE-06 | DESIGN / OPEN | OPEN | OPEN |
| JWL-01 | DESIGN | E2-G DEV accepted | DESIGN |
| JWL-02/03/04 | PLANNED | E2-G DEV accepted | PLANNED |

---

## 11. Included, deferred, excluded, blockers

**Included in the corrected bounded proposal, pending review and owner authorization:** Toman bank accounts; cash/bank transfers with transit; POS capture/settlement under H-D7-R; receivable/payable whole-check lifecycle; manual reconciliation fixtures; fail-closed CoA mapping.

**Deferred:** endorsement/assignment; partial check settlement; chargeback; H-D7-A; overdraft; installments; FX/gold bank; hardware POS; bank API; professional UI; E2-TX-core; E3.

**Excluded:** second ledger; silent CoA mutation; treating POS/transit/uncollected check as cash; status-only cash restore; fabricated bank refund; automatic reconciliation plug.

**Blockers:** independent corrected-scope review; explicit owner policy and implementation authorization; CoA mapping; H-D7/H-D11/H-D21/H-D22 decisions; accountant confirmation before any commercial claim; GATE-06 OPEN.

This documentation task executed **no** E2-H tests. Unexecuted tests are **NOT EXECUTED**, not PASS.

---

## 12. STOP

**STOP: E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**STOP: E2-G — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**STOP: E2-H DESIGN/SCOPE — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.**  
**STOP: E2-H IMPLEMENTATION — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.**  
**STOP: E2-TX-core — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW AND EXPLICIT OWNER IMPLEMENTATION AUTHORIZATION.**  
**STOP: E2-TX-core ENGINEERING — NOT STARTED.**  
**STOP: E3 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next authorized action: independent E2-TX-core design/scope review. Do not self-accept. Do not start engineering. Do not merge. Accounting policy body above remains the accepted scope contract.
