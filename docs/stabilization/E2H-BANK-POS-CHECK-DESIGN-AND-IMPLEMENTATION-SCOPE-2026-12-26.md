# E2-H — Bank / POS / Check Design and Proposed Bounded DEV Implementation Scope

**Package status:** **E2-H — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW AND EXPLICIT OWNER IMPLEMENTATION AUTHORIZATION.**  
**Engineering status:** **E2-H ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**Date:** 2026-12-26  
**This document:** proposed design and bounded DEV implementation-scope contract only. It is **not** independent scope acceptance, **not** owner implementation authorization, **not** product acceptance, and **not** a merge/production authorization.  
**Predecessor:** E2-G **ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY** (accepted engineering `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb`; tree `1479814da3224ef7e1bd498dc958dfa08191093b`; reviewed evidence `029fc76d8eee03a687fcac0080146c9780b2f31f`; reviewed pointer `4cc86df6c577d90f3f044ddc94986ea14e2642ca`; acceptance review [`6516278225`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6516278225)).  
**Accepted engineering baseline:** unchanged `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb`. Documentation-only closure/scope work must not modify this engineering tree.  
**Formal E2-G closure documentation SHA:** `349c7001ed38b08028f6d5b62d01b4e719402a2a` — docs-only; not a recursive CI pin. This scope file blob is recorded by the following documentation pointer.  
**Requirements registry blob:** `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` — 153 unique IDs; InitialStatus unchanged.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **TX-17**, **TX-18**.  
**Directly applicable dependencies (registry IDs only):** **ACC-01/02/03/04/06/07/08/09/10/12**, **ACC-22/23/24**, **TX-01/02/03/04/05/06/07/09/10/11/12/13/19**, **RPT-01/13**, **CAP-01/02**, **PRD-02/03/05**, **MIX-01**, **SYS-03/04/05/07/08/11/12/13/14/15/17**, **GATE-07**.  
**Remain product-incomplete / open:** **TX-17** and **TX-18** stay PLANNED. This proposal does **not** change those statuses. **JWL-01** DESIGN; **JWL-02/03/04** PLANNED. **TX-14/15/16** PLANNED. **SLV-01** DESIGN; **SLV-02** PARTIAL; **SLV-03** PLANNED. **GATE-06** OPEN. **GATE-07** PLANNED. **RPT-13** remains PARTIAL.

**Proposed bounded implementation label:** Toman bank accounts, cash/bank transfers with funds in transit, POS sale versus later bank settlement, and receivable/payable check lifecycle. Hardware POS drivers, installment plans, FX bank accounts, check discounting, and professional UI redesign are **not** included by default.

---

## 1. Purpose and boundary

E2-H, if later independently accepted as scope **and** separately authorized by the owner, would add bounded DEV bank/POS/check accounting on the existing canonical ledger, writer, obligation engine, `ZarReportingEngine`, SQLite authority, PocketBase counterpart, and outbox/idempotency path.

This proposal does **not**:

- implement bank, POS, or check posting;
- create accounts, migrate schema, add a writer, or activate a new feature flag;
- treat gold, silver, coin, or jewelry DEV approval as implicit bank/check policy;
- treat an unsettled POS amount, an in-transit transfer, or an uncollected received check as spendable cash;
- authorize E2-H engineering, E2-TX-core, E3, merge, production, Rial migration, or GATE-06 closure.

One ledger. One writer. One reporting engine. No second source of truth.

Master Handoff already requires: bank/check matrices need approved policy and effect before activation; received/issued checks must not become cash before collection; bank/POS/check scenarios must be approved before execution.

---

## 2. Current implementation inventory

Inspected on accepted engineering `5b40c134…` / tree `1479814…`. No E2-H engineering change was made.

| Surface | Observed current behavior | Gap versus TX-17 / TX-18 |
| --- | --- | --- |
| Default CoA `zar_default_coa.dart` | `1100` «صندوق‌های نقدی» is cash **control**, `posting: false`, with per-cashbox posting children `acct-cashbox-<id>`. `1200` «بانک» is a **single posting** asset with **no** system role, **no** control flag, and **no** children. `1500` AR is control. `2400` «اسناد پرداختنی» is a posting liability with **no** system role. `6100` «هزینه عملیاتی» exists. No funds-in-transit, POS clearing, or notes-receivable account | Bank identity, in-transit, POS unsettled, and receivable-check assets are absent. `1200`/`2400` names exist without lifecycle |
| Canonical transfer `_transfer` | Requires `fromCashboxId` / `toCashboxId`. Toman transfer is cashbox-to-cashbox. Physical asset transfer is cashbox location only. Same cashbox rejected | Cash-to-bank, bank-to-cash, bank-to-bank, pending/failed/reversed bank transfer absent |
| Collection / payable payment | `_collection` and `_payablePayment` require `cashboxId` and move cash | Person settlement by bank or check absent |
| Quick Add | Settlement start defaults to «وجه نقد». Asset list is cash/gold/silver/jewelry/coin/FX. Canonical Toman settlement rejects non-cash assets | No bank, POS, or check instrument |
| Buy / Sell | `repository_phase_a2_app_v2.dart` posts buy/sell through canonical commands; settlement remains cash/asset, not bank/POS/check | No POS capture or check settlement on trade path |
| Cashbox UI | `cashbox_screen.dart` «انتقال بین صندوق‌ها» | No bank register, POS batch, or check register |
| Home | `zar_home_widget_dashboard.dart` and Home projectors consume cash/obligation views | No confirmed-bank / in-transit / unsettled-POS / outstanding-check buckets |
| Person | `operational_people_screen.dart` and person cards show cash settlement effects | No bank/check instrument settlement |
| Reports | `financial_reports_hub_screen.dart` uses existing `ZarReportingEngine` | Bank/check subledgers and discrepancy freeze absent |
| History legend | `app_core.dart` shows «پرداخت وجه / چک» as a legend label only | Label is not a check lifecycle |
| PocketBase | Canonical accounting POST path exists; Dart/JS search finds `1200`/`2400` only in default CoA bootstrap | Server counterpart for TX-17/TX-18 absent |
| Coverage matrix | TX-17 and TX-18 **MISSING / PLANNED / NOT_IMPLEMENTED** | Matches source inventory |

Existing accepted behavior that E2-H must reuse, not replace:

- Integer Toman; exact arithmetic (**ACC-12**).
- One app / one ledger (**PRD-03**); Simple/Professional preference without financial effect (**PRD-05**).
- Cashbox identity and multi-cashbox totals (**ACC-04**, **TX-09**).
- Agreement / control / payment separation (**ACC-06**, **TX-01/02/03**).
- AR/AP separate from executory obligations and advances (**ACC-07**, **TX-04/05/06**).
- Collection allocation and duplicate/over-collection rejection (**ACC-08**).
- Immutable posted events and linked reversal (**ACC-09**, **TX-13**).
- CoA role integrity (**ACC-10**).
- Expense posting when a real fee exists (**TX-10**).
- Opening balances (**TX-11**); owner contribution/draw if a later opening bank witness uses capital (**TX-12**).
- Canonical Quick Add / person / trade / settlement path (**TX-19**).
- Confirmed versus operational scope and historical cutoff (**ACC-22/23/24**, **RPT-01**).
- Workspace isolation and permissions (**SYS-13**, **SYS-17**).
- Outbox, idempotency, snapshot, H2, backup/restore, encryption/lab segregation, cutover (**SYS-03/04/07/08/11/12/14/15**).
- Mixed workspace ledger unchanged (**MIX-01**).

---

## 3. Proposed TX-17 bounded DEV rules

These rules are **proposals**. They require independent scope review and explicit owner approval before any engineering.

### 3.1 Distinctions that must remain visible

| Bucket | Meaning | Spendable as cash? |
| --- | --- | --- |
| Physical cash | Confirmed cashbox Toman under `1100` children | Yes, within that cashbox |
| Confirmed bank funds | Bank account after confirmed credit | Yes, as bank funds, not as cashbox cash |
| Funds in transit | Transfer initiated, destination not confirmed | No |
| Unsettled POS | POS sale captured, bank settlement not confirmed | No |
| Fees | Confirmed POS/bank fee expense | Not an asset |
| Reconciliation difference | Statement versus book | Not silently posted as cash |

### 3.2 Bank identity and balances

- Proposed identity: workspace-scoped `bank:<bankAccountId>`.
- Proposed mapping, **not owner-approved**: convert `1200` into a bank **control**; create posting children per bank account, analogous to `1100` cashboxes. If live `1200` already has journals or an incompatible role, fail closed. Do not silently reuse a posting `1200` as both control and unidentified bank.
- Opening bank balance is an opening/capital witness, not revenue (**TX-11**, **TX-12**).
- Home / Bank / Reports must show confirmed bank separately from cashbox cash.

### 3.3 Transfers

Supported proposed directions:

- cash → bank
- bank → cash
- bank → bank

Proposed statuses: `initiated`, `pending`, `confirmed`, `failed`, `reversed`.

Proposed two-step journal, using placeholder roles until mapping is approved:

1. Initiate cash → bank `10,000,000`: Dr Funds-in-transit `10,000,000` / Cr Cashbox `10,000,000`. Cash decreases immediately. Destination bank does **not** increase. In-transit increases.
2. Confirm: Dr Bank `10,000,000` / Cr Funds-in-transit `10,000,000`.
3. Fail before confirm: reverse step 1. Cash restored. Bank unchanged.
4. Reverse after confirm: linked reversal restores both sides. No silent delete.

Bank-to-bank uses the same in-transit bridge. Same-account transfer is rejected.

### 3.4 POS versus bank settlement

- POS capture is not cash and not confirmed bank.
- Proposed paid POS sale: Dr POS-clearing / Cr sales. Owner must separately decide POS collection of existing AR — see H-D7.
- Settlement posts only when bank credit is confirmed: Dr Bank net, Dr fee expense, Cr POS-clearing gross.
- Unsettled POS remains visible and is excluded from spendable cash and confirmed bank.

### 3.5 Reconciliation

- Statement import may later compare book confirmed bank to statement.
- A discrepancy is labeled incomplete / difference. It is not auto-posted to cash, revenue, or expense without an approved correcting event.
- **RPT-13** remains the reconciliation requirement; E2-H would contribute a bounded bank witness only.

### 3.6 Person settlement, cutoff, workspace, permissions

- Bank collection of AR: only after confirmed bank credit, unless owner later approves a different recognition point.
- Historical cutoff before confirmation hides later bank confirmation.
- Confirmed scope excludes pending in-transit and unsettled POS from confirmed spendable totals.
- Cross-workspace bank IDs fail closed.
- Restricted reader hides amounts; does not invent zeros.

---

## 4. Proposed TX-18 bounded DEV rules

### 4.1 Identity and lifecycle

- Unique workspace-scoped check identity: bank + series + number, plus optional sayad id if later approved.
- Duplicate identity rejected.
- Receivable check and payable check are distinct instruments.

Receivable proposed states: `received`, `due`, `deposited`, `collected`, `returned`, `endorsed`, `cancelled`.  
Payable proposed states: `issued`, `due`, `presented`, `paid`, `returned`, `cancelled`.

### 4.2 Recognition

- An uncollected received check is **not** cash and **not** confirmed bank.
- Proposed receive against AR: Dr Notes-receivable / Cr AR. Cash and bank unchanged.
- Collection only after confirmed bank credit: Dr Bank / Cr Notes-receivable.
- Payable issue against AP: Dr AP / Cr Notes-payable `2400` (existing name; mapping still needs owner confirmation if `2400` is occupied or incompatible). Cash and bank unchanged until the check is paid/cleared.
- Payment/clear: Dr Notes-payable / Cr Bank.
- Return/dishonor restores the original AR or AP through a linked reversal. No silent cash plug.

### 4.3 Endorsement, partial settlement, cancel/reverse

- Endorsement of a receivable check to a supplier is proposed as Dr AP / Cr Notes-receivable, with the original check identity retained. Owner must approve.
- Partial check settlement is **deferred** unless separately approved.
- Cancellation before collection/payment reverses the issue/receive event. After collection/payment, only linked reversal is allowed.

### 4.4 Duplicate processing, cutoff, reconciliation

- Same idempotency key + same payload replays with zero additional effect (**SYS-04**).
- Same key + changed payload is rejected.
- Second collection of the same check is rejected.
- Cutoff before collection shows the check outstanding and cash/bank unchanged.
- Bank reconciliation includes collected checks and excludes uncollected checks from confirmed bank.

---

## 5. Proposed independent numerical oracles

These fixtures are design-level witnesses for later executable tests. They are **not** new owner-approved accounting policy. Amounts are integer Toman. **No oracle in this document was executed.**

**Common opening fixture (proposed):**

- Cash main: `100,000,000`
- Bank A confirmed: `50,000,000`
- Bank B confirmed: `20,000,000`
- Funds in transit: `0`
- Unsettled POS: `0`
- Notes receivable: `0`
- Notes payable: `0`

### Oracle A — Cash-to-bank transfer `10,000,000`

| Step | Cash main | Bank A | In transit | Spendable cash | Journals |
| --- | --- | --- | --- | --- | --- |
| Open | 100,000,000 | 50,000,000 | 0 | 100,000,000 | none |
| Initiate | 90,000,000 | 50,000,000 | 10,000,000 | 90,000,000 | Dr Transit 10,000,000 / Cr Cash 10,000,000 |
| Cutoff after initiate, before confirm | 90,000,000 | 50,000,000 | 10,000,000 | 90,000,000 | confirmation absent |
| Confirm | 90,000,000 | 60,000,000 | 0 | 90,000,000 | Dr Bank A 10,000,000 / Cr Transit 10,000,000 |
| Duplicate confirm replay | unchanged | unchanged | unchanged | unchanged | zero additional effect |
| Fail before confirm | 100,000,000 | 50,000,000 | 0 | 100,000,000 | linked reverse of initiate |
| Reverse after confirm | 100,000,000 | 50,000,000 | 0 | 100,000,000 | linked reverse of confirm then initiate |

### Oracle A2 — Bank-to-cash transfer `8,000,000` from opening

| Step | Cash main | Bank A | In transit | Journals |
| --- | --- | --- | --- | --- |
| Initiate | 100,000,000 | 42,000,000 | 8,000,000 | Dr Transit 8,000,000 / Cr Bank A 8,000,000 |
| Confirm | 108,000,000 | 42,000,000 | 0 | Dr Cash 8,000,000 / Cr Transit 8,000,000 |
| Fail before confirm | 100,000,000 | 50,000,000 | 0 | linked reverse of initiate |

### Oracle A3 — Bank-to-bank transfer `5,000,000` Bank A → Bank B from opening

| Step | Bank A | Bank B | In transit | Cash | Journals |
| --- | --- | --- | --- | --- | --- |
| Initiate | 45,000,000 | 20,000,000 | 5,000,000 | 100,000,000 | Dr Transit 5,000,000 / Cr Bank A 5,000,000 |
| Confirm | 45,000,000 | 25,000,000 | 0 | 100,000,000 | Dr Bank B 5,000,000 / Cr Transit 5,000,000 |
| Same-account A → A | rejected | unchanged | unchanged | unchanged | no journal |

### Oracle B — POS sale `5,000,000`, fee `50,000`, net `4,950,000`

Assumes a paid POS sale of goods already delivered under existing sale rules; E2-H adds only the instrument path. This oracle does **not** decide H-D7 AR-collection timing.

| Step | Cash | Bank A | Unsettled POS | Fee expense | AR | Journals |
| --- | --- | --- | --- | --- | --- | --- |
| POS capture | 100,000,000 | 50,000,000 | 5,000,000 | 0 | 0 | Dr POS-clearing 5,000,000 / Cr Sales 5,000,000 |
| Before settlement | cash unchanged | bank unchanged | 5,000,000 | 0 | 0 | no bank receipt |
| Confirmed settlement | 100,000,000 | 54,950,000 | 0 | 50,000 | 0 | Dr Bank A 4,950,000; Dr Fee 50,000 / Cr POS-clearing 5,000,000 |
| Replay settlement | unchanged | unchanged | unchanged | unchanged | unchanged | zero additional effect |

POS capture must not increase cash or confirmed bank. Fee is not netted silently into sales. Conservation: `4,950,000 + 50,000 = 5,000,000`.

### Oracle C — Received check `20,000,000`, outstanding until collection

Assumes customer AR `20,000,000` already recognized by an unpaid sale.

| Step | Cash | Bank A | Notes receivable | AR | Journals |
| --- | --- | --- | --- | --- | --- |
| Before receipt | 100,000,000 | 50,000,000 | 0 | 20,000,000 | existing AR remains |
| Receive check | 100,000,000 | 50,000,000 | 20,000,000 | 0 | Dr Notes-receivable 20,000,000 / Cr AR 20,000,000 |
| Cutoff while outstanding | cash/bank unchanged | unchanged | 20,000,000 | 0 | collection absent |
| Confirmed collection | 100,000,000 | 70,000,000 | 0 | 0 | Dr Bank A 20,000,000 / Cr Notes-receivable 20,000,000 |
| Return before collection | 100,000,000 | 50,000,000 | 0 | 20,000,000 | linked reverse of receive |
| Duplicate collection | rejected | unchanged | unchanged | unchanged | no second bank debit |

### Oracle D — Payable check `15,000,000`

Assumes supplier AP `15,000,000`.

| Step | Cash | Bank A | Notes payable | AP | Journals |
| --- | --- | --- | --- | --- | --- |
| Issue check | 100,000,000 | 50,000,000 | 15,000,000 | 0 | Dr AP 15,000,000 / Cr Notes-payable 15,000,000 |
| Before payment | cash/bank unchanged | unchanged | 15,000,000 | 0 | no bank reduction |
| Confirmed payment | 100,000,000 | 35,000,000 | 0 | 0 | Dr Notes-payable 15,000,000 / Cr Bank A 15,000,000 |
| Return after issue, before payment | 100,000,000 | 50,000,000 | 0 | 15,000,000 | linked reverse of issue |
| Return after payment | 100,000,000 | 50,000,000 | 0 | 15,000,000 | linked reverse of payment then issue; no silent cash plug |
| Duplicate payment replay | unchanged | unchanged | unchanged | unchanged | zero additional effect |

### Oracle R — Bank reconciliation difference

Opening Bank A book `50,000,000`. Statement shows `49,800,000`. Difference `200,000` is labeled incomplete / discrepancy. Cash, Bank A book, AR/AP, and P&L remain unchanged until an approved correcting event. Unknown is not zero.

---

## 6. Product path and resilience design

Actual current entry points that later E2-H witnesses must use, without claiming they already support bank/POS/check:

| Consumer | Current path | Proposed E2-H witness |
| --- | --- | --- |
| Quick Add | `lib/features/editors/confirmed_quick_add_sheet.dart` + canonical submission / `zar_quick_add_canonical_bridge.dart` | Later: bank/POS/check instrument uses the same canonical writer; Simple and Professional post identical events |
| Buy / Sell | `lib/repository_phase_a2_app_v2.dart` buy/sell drafts | Later: POS sale capture is not cash; check settlement is not cash before collection |
| Home | `lib/features/home/zar_home_widget_dashboard.dart` and Home projectors | Cash, confirmed bank, in-transit, unsettled POS, outstanding checks shown separately |
| Cashbox / Bank | `lib/features/inventory/cashbox_screen.dart` | Cashbox remains cash. Bank register is a distinct consumer, not a renamed cashbox |
| Person | `lib/features/people/operational_people_screen.dart` | Later: bank collection/payment and check receive/issue change AR/AP without treating uncleared instruments as cash |
| Reports | `lib/features/reports/financial_reports_hub_screen.dart` / `ZarReportingEngine` | Same engine; bank/check completeness and discrepancy labels; no second engine |

Proposed later witnesses, **not executed in this documentation task**:

- Simple/Professional canonical parity
- Restricted-reader confidentiality
- Cross-workspace isolation
- Historical cutoff
- Native and monetary obligation consistency
- Double-entry conservation
- Duplicate transaction prevention
- Concurrent settlement of the same check or POS batch
- Lost acknowledgment and exact replay
- Three distinct H2 checkpoints
- Snapshot validation and corruption freeze
- Backup and restore

Required later test coverage if implementation is authorized: local canonical Dart tests, disposable PocketBase HTTP, E2-G and E2-F regression, full Flutter with mandatory sync flags. Device QA remains a separate limitation unless actually executed.

Exclusions from the first bounded DEV slice, unless owner expands scope: hardware POS drivers, SMS/bank-API import, installment schedules, FX/gold bank accounts, check discounting/factoring, partial check settlement, professional visual redesign, production bank credentials.

---

## 7. Owner decision matrix

| ID | Topic | Existing accepted behavior | Proposed E2-H policy | Bounded DEV inclusion if later authorized | Deferred / excluded | Reason / accounting impact |
| --- | --- | --- | --- | --- | --- | --- |
| H-D1 | Ledger architecture | One canonical ledger/writer/reporting engine | Reuse; no parallel bank ledger | Mandatory if implemented | Second source of truth excluded | Prevents silent double counting |
| H-D2 | Bank GL mapping | `1200` is a single posting «بانک» account with no system role; cash uses `1100` control + cashbox children | `1200` control + per-account children; fail closed on conflict | Mandatory mapping decision | Silent reuse of occupied `1200` excluded | Changes CoA shape; needs owner approval |
| H-D3 | Funds in transit | No in-transit account | Dedicated transit asset; cash/bank leaves source before destination confirms | Mandatory | Immediate destination credit on initiate excluded | Stops treating unconfirmed transfer as destination cash/bank |
| H-D4 | Transfer statuses | Cashbox transfer is immediate | initiated/pending/confirmed/failed/reversed | Mandatory | Implicit auto-confirm excluded unless owner explicitly chooses immediate bank credit | Recognition timing |
| H-D5 | POS recognition | Sales/collection currently cashbox cash | POS clearing until confirmed bank settlement; fee separate | Mandatory | Treating POS capture as cash excluded | Unsettled POS is not spendable cash |
| H-D6 | POS fee account | `6100` operating expense exists | Fee posts to approved expense role; mapping proposed as `6100` or dedicated child | Mandatory mapping decision | Netting fee into sales excluded | Gross versus net |
| H-D7 | POS as AR collection vs cash sale | Collection currently cash | Owner must choose whether POS capture of AR credits AR immediately or only at bank settlement | Open decision | Implicit choice excluded | Changes AR outstanding period |
| H-D8 | Receivable check | No check asset | Uncollected check is notes receivable, not cash/bank | Mandatory | Cash recognition on receipt excluded | TX-18 acceptance: no cash before collection |
| H-D9 | Notes receivable GL | No dedicated account | Propose new asset role; code to be approved; fail closed if conflict | Mandatory mapping decision | Using `1500` AR control as the check asset excluded | AR versus instrument |
| H-D10 | Payable check | `2400` اسناد پرداختنی exists unused, no system role | Issue credits `2400` only if role/compatibility confirmed | Mandatory mapping decision | Reducing cash/bank on issue excluded | TX-18 payment timing |
| H-D11 | Check endorsement | Absent | Endorsement transfers instrument, retains identity | Proposed include | Discounting/factoring deferred | Person obligation transfer |
| H-D12 | Partial check settlement | Absent | Deferred unless separately approved | Excluded from default bounded DEV | Partial allocation policy | ACC-08 style allocation would need its own oracle |
| H-D13 | Bank reconciliation | RPT-13 partial; cash/GL recon exists | Discrepancy labeled; no silent plug | Mandatory witness | Auto-posting difference to expense/cash excluded | Completeness |
| H-D14 | Person settlement | Cashbox collection/payment only | Confirmed bank or collected check may settle AR/AP | Mandatory | Unconfirmed instrument settlement excluded | ACC-08 |
| H-D15 | FX/gold bank accounts | Absent | Deferred | Excluded | Multi-currency bank | TX-16 remains separate |
| H-D16 | Hardware POS / bank API | Absent | Manual/DEV instrument path only | Hardware excluded | Device drivers | TX-17 says «حسب پشتیبانی» |
| H-D17 | Installments | Market research mentions اقساط; no registry ID invented | Deferred; no new ID | Excluded | New requirement | Registry continuity |
| H-D18 | Permissions | Existing workspace/restricted reader | Same permission model; bank/check amounts sensitive | Mandatory | New role system excluded | SYS-13/SYS-17 |
| H-D19 | Historical cutoff / confirmed scope | ACC-23/24 accepted DEV machinery | Same cutoff; pending instruments excluded from confirmed cash/bank | Mandatory | Rewriting past cash with later settlement excluded | ACC-24 |
| H-D20 | Gold/silver/coin/jewelry approval | Accepted only for those bounded DEV packages | Not implicit E2-H authorization | N/A | Policy borrowing excluded | Separate owner decision required |

---

## 8. TX-17 / TX-18 coverage matrix (design inventory)

| ID | InitialStatus | Current product/coverage | Current implementation | Proposed E2-H contribution | After this docs task |
| --- | --- | --- | --- | --- | --- |
| TX-17 | PLANNED | PLANNED / MISSING | CoA name only; cash transfer only | Design/scope prepared | Still PLANNED; not implemented |
| TX-18 | PLANNED | PLANNED / MISSING | `2400` name only; no check lifecycle | Design/scope prepared | Still PLANNED; not implemented |
| ACC-04 | BASELINE | cashbox accepted DEV | Multi-cashbox cash under `1100` | Preserve; bank is not a cashbox alias | Unchanged |
| ACC-08 | BASELINE | collection accepted DEV | Cash collection | Later bank/check collection must keep allocation rules | Unchanged |
| ACC-10 | BASELINE | CoA roles | `1200`/`2400` unnamed roles | Later mapping must preserve role integrity | Unchanged |
| ACC-22/23/24 | BASELINE/PARTIAL | reporting DEV | Canonical readers, confirmed/cutoff | Later consumers must reuse same engine | Unchanged |
| TX-19 | PARTIAL | Quick Add / person / trade path | Canonical cash settlement | Later bank/check must not bypass canonical writer | Unchanged |
| RPT-13 | PARTIAL | recon partial | Cash/person/inventory recon | Later bank recon witness only | Remains PARTIAL |
| GATE-07 | PLANNED | PLANNED | Bank/check product incomplete | No product completion | Unchanged |
| GATE-06 | DESIGN / OPEN | OPEN | Design gate | No closure | OPEN |

No product-status promotion. DEV evidence later would still not complete TX-17/TX-18.

---

## 9. Deferred, excluded, blockers

Deferred unless separately approved: partial check settlement, installments, FX/gold bank accounts, hardware POS, bank-statement API, check discounting, professional Bank/Check UI, E2-TX-core TX-14/15/16, E3 shared industry config.

Open blockers: independent E2-H scope review; explicit owner policy and implementation authorization; CoA mapping decisions H-D2/H-D6/H-D9/H-D10; POS AR-timing decision H-D7; accountant confirmation before any commercial claim; GATE-06 remains OPEN.

This documentation task executed **no** E2-H tests. Unexecuted tests are not PASS.

---

## 10. STOP

**STOP: E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**STOP: E2-G — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**STOP: E2-H — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW AND EXPLICIT OWNER IMPLEMENTATION AUTHORIZATION.**  
**STOP: E2-H ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next authorized action: independent review of this E2-H design/scope document. Do not implement. Do not self-accept. Do not merge.
