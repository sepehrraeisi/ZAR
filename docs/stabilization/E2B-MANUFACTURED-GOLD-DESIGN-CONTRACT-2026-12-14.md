# E2-B — Manufactured Gold Design Contract

**Status:** **E2-B — DESIGN REVIEW — IMPLEMENTATION NOT AUTHORIZED**  
**Independent design disposition (prior):** DESIGN NOT ACCEPTED — residuals R1–R7 addressed in this revision (documentation only).  
**Reviewed design commits (prior not-accepted tip):** `25a061676ed40d861bdd563c2cebf6e10c6778d1`, `6f3034d7ea16e9bbc257b0da57f5a8329ece8458`  
**This residual-closure docs tip:** `b071c73ddad640b45b4a0920c96bfe7e7de45a09`  
**Depends on:** E2-A **ACCEPTED — DEV SCOPE ONLY**; E1-A…E1-C5 DEV accepted.  
**Draft PR #198:** Draft / unmerged.  
**Primary IDs:** GLD-01, GLD-02, GLD-03, GLD-04 (coordinate TX-14; do not expand TX-14 / ACC-* acceptance).  
**Pointer sketch:** `E2B-MANUFACTURED-GOLD-PROPOSAL-2026-12-14.md`  
**Umbrella:** `E2-INDUSTRY-SPECIALIZATION-PROPOSAL-2026-12-14.md`.

**No implementation. Do not mark design accepted automatically.**

---

## Residual-by-residual closure evidence

| ID | Defect | Closure in this revision |
| --- | --- | --- |
| **R1** | A–D partially delivered 4g/6g of one 10g unique piece | Unique piece `C≡1`; **no** partial weight fulfillment; A–D rebuilt as **complete-piece** lines; cut/split/melt/convert **out of E2-B** |
| **R2** | 30M agreement vs 32M acquisition without event | Contractual consideration **32,000,000** across two lines (12.8M + 19.2M); labour not silently added; full event/journal/obligation oracle |
| **R3** | GP deducted selling expenses | **GP = net recognized revenue − COGS only**; operating/net profit separated; E1-C4 semantics preserved |
| **R4** | Unspecified `f(N,F,rate_ref)` | Explicit equations, scales, rounding, residual, snapshots (§4) |
| **R5** | Incomplete A–Q oracles / placeholders | Full independent literals; H–M completed; cancel≠return; rejection set; SKU-WAC **deferred** |
| **R6** | Policy boundary blur | Hard / DEV / owner / accountant / deferred register (§6) |
| **R7** | Cost layers after sale in sequence | B1→B5 with cost layers **before** sale; Dart+PB file map; `inventory_gold` subledger reconciliation (§7) |

---

## 0. Governance non-claims (preserved)

InitialStatus ×153 + requirements CSV byte-stable · one engine · E1-C5 parity · PB industry config **E3** · ACC-20/21 **OPEN** · GATE-05 product **OPEN** · GATE-06 / P6-I1 **OPEN** · ECC **FALLBACK** · no merge/force/prod · no registry readiness promotion · no historical reclassification · no E2-C…H · no second ledger.

---

## 1. Architecture gaps (unchanged direction; summary)

`gold:<fineness>` collapses manufactured into melted MWA pools; eligibility treats all `gold:` as melted∨manufactured; Home can copy melted into manufactured; `inventory_gold` is shared GL; labour stub without metal/labour split.  
**Principle:** distinct `mgold:sku:` / `mgold:piece:` identities on the **same** `ZarPostAccountingEvent` engine — never overload `gold:`.

---

## 2. Identity & piece lifecycle (R1)

### 2.1 Keys

| Kind | Key | Count rule |
| --- | --- | --- |
| Unique piece | `mgold:piece:<pieceId>` | **`C = 1` always**; indivisible |
| Fungible SKU | `mgold:sku:<skuId>` | Integer `C ≥ 1` only; **no fractional pieces** |
| Melted (legacy) | `gold:<fineness>` | Unchanged; never target of manufactured posts |

`<pieceId>` / `<skuId>` must not contain `:`. No silent migrate of historical `gold:*` rows.

### 2.2 Linked dimensions (same engine)

Each manufactured inventory position stores **both**:

| Dimension | Rule |
| --- | --- |
| `pieceCount` (`C`) | Integer; unique piece ⇒ 1 |
| `netAlloyGrams` (`N`) | ExactDecimal > 0; sealed on the piece/SKU lot |
| `grossGrams` (`G`), `nonMetalGrams` (`S`) | `N = G − S`, `G > S ≥ 0` |
| `fineness` (`F`) | ExactDecimal, `0 < F ≤ 1000` (per-mille) |
| `pureMetalGrams` (`P`) | `P = N × F / 1000` (exact; scale §4) |
| `cashboxId` / location | Required on owned physical hold |
| `ownership` | `owned` \| `custody` |

**Reject** inconsistent combinations, e.g. `C=1` with delivery qty not equal to sealed `N`; `C=2` delivery with weight ≠ `2 × N_unit` for SKU; weight-only partial of a unique piece; `C` fractional.

### 2.3 Lifecycle (unique piece)

| State | Allowed |
| --- | --- |
| Ordered (executory) | Agreement open; not in owned inventory |
| Owned @ location | After complete receive (`C=1`, full sealed `N`) |
| Sold | After complete sell delivery; **duplicate sale rejected** |
| Returned to owned | Via `saleReturn` / `purchaseReturn` with original cost |
| Custody | Control qty allowed; **not** COGS-eligible owned layer |

**Out of E2-B:** cutting, splitting, melting, manufactured↔melted conversion.

### 2.4 Partial fulfillment (allowed forms only)

| Allowed | Forbidden |
| --- | --- |
| Receive/sell **complete** unique pieces one-by-one | Deliver 4g of a sealed 10g unique piece |
| Receive/sell **integer** SKU counts | Fractional SKU count |
| Multi-line PO: line1 piece A full, line2 piece B full later | Weight-slice one piece across receipts |

---

## 3. Financial terminology (R3)

| Term | Definition |
| --- | --- |
| Invoice seller markup | Commercial add-on on the invoice worksheet |
| Net recognized revenue | Accounting revenue recognized (E1 sale/delivery semantics) |
| Actual COGS | Depletion of **owned** `mgold` attributable cost |
| **Gross profit** | **Net recognized revenue − Actual COGS** |
| Operating selling expense | Period expense **outside** COGS; **not** in GP |
| Operating profit | GP − operating expenses (+ other operating) |
| Net profit | After non-operating / tax lines per report pack |

Keep **E1-C4** report pack semantics; do not invent a parallel P&L engine.

---

## 4. Exact pricing equations (R4)

### 4.1 Symbols

| Symbol | Meaning | Type |
| --- | --- | --- |
| `F_ref` | Reference fineness (per-mille) | ExactDecimal; default fixture `750` |
| `U_ref` | Reference weight unit | `gram` net-alloy |
| `F` | Actual piece fineness | ExactDecimal |
| `N` | Net alloy weight (grams) | ExactDecimal |
| `P` | Pure-metal equivalent grams | `P = N × F / 1000` |
| `N_ref` | Net weight normalized to `F_ref` | `N_ref = N × F / F_ref` (= `P × 1000 / F_ref`) |
| `R_ref` | Material reference rate | Integer toman per **1.000 g at `F_ref`** |
| `V_stone` | Commercial stone/non-metal value | Integer toman ≥ 0 (invoice only unless policy says otherwise) |
| `L_*` | Labour components | Integer toman |
| `U` | Seller markup | Integer toman |
| `D` | Discount | Integer toman |
| `T` | Tax | Integer toman |
| `I` | Final invoice value | Integer toman |

### 4.2 Material reference (commercial)

\[
M_\mathrm{ref} = \mathrm{round\_half\_up\_toman}(N_\mathrm{ref} \times R_\mathrm{ref})
\]

With `N_ref` computed at **18 decimal places** intermediate (ZarExactDecimal), then money round.

**Zero labour / zero tax:** `L=0`, `T=0` allowed; omit lines; `I` still well-defined.

### 4.3 Labour

| Mode | Formula | Base must be explicit |
| --- | --- | --- |
| Weight | `L_w = round_half_up_toman(N × R_w)` | `R_w` toman/gram net |
| Fixed | `L_f` integer > 0 or 0 | — |
| Percent | `L_p = round_half_up_toman(B_L × pct_L / 100)` | `B_L ∈ {M_ref, M_ref+V_stone, M_ref+L_other, custom}` |

### 4.4 Markup, discount, tax

\[
U = \mathrm{round\_half\_up\_toman}(B_U \times pct_U / 100)\quad \text{or fixed}
\]
\[
D \le I_\mathrm{pre\_discount},\quad D \ge 0
\]
\[
I_\mathrm{pre\_tax} = M_\mathrm{ref} + V_\mathrm{stone} + \sum L + U - D
\]
\[
T = \mathrm{round\_half\_up\_toman}(B_T \times pct_T / 100)
\]
\[
I = I_\mathrm{pre\_tax} + T
\]

Tax **configurable / hypothetical** in fixtures — **not** ACC-21 closure, **not** legal compliance.

**Discount limits:** reject `D > I_pre_discount` before tax; reject negative.

### 4.5 Multi-line residual

Compute each line independently; if header `I` is authoritative, assign **rounding residual to the last line** so Σ lines = header (deterministic).

### 4.6 Partial delivery / returns (allocation)

- Unique piece: commercial & accounting allocation is **all-or-nothing** per piece (R1).
- Integer SKU: allocate consideration **pro-rata by count** with residual toman on last unit of the receipt batch.
- Returns: restore **original attributable cost** snapshot; commercial invoice prices use **immutable pricing snapshot** stored on the originating agreement/invoice (`pricingPolicyVersion`, rates, bases, `I` components).

### 4.7 Immutable snapshots

On agreement confirm and on invoice confirm, persist: `F_ref,R_ref,F,N,P,V_stone,L modes/bases,U,D,T,I,policyVersion,roundedAt`. Later market moves do not rewrite snapshots.

---

## 5. Policy decision register (R6)

| # | Item | Class | Decision |
| --- | --- | --- | --- |
| H1 | No silent `mgold`↔`gold` pool merge | **Hard invariant** | Reject |
| H2 | Unique piece `C=1`; no weight-partial unique piece | **Hard invariant** | Reject |
| H3 | Integer SKU counts only | **Hard invariant** | Reject fractions |
| H4 | One canonical engine | **Hard invariant** | — |
| H5 | No historical `gold:*` silent reclass | **Hard invariant** | — |
| D1 | Day-1 cost method = **specific identification** on `mgold:piece:*` | **Proposed DEV** | |
| D2 | Net-weight tracking sealed on piece | **Proposed DEV** | |
| D3 | Acquisition cost = **contractual line consideration** (no silent labour inflate) | **Proposed DEV** | |
| D4 | Hypothetical tax fixtures only | **Proposed DEV** | |
| D5 | Custody ≠ owned COGS | **Proposed DEV** | |
| D6 | Weight-denominated money obligations not silently converted to toman | **Proposed DEV** | |
| O1 | Whether fungible SKU-WAC is ever enabled | **Owner** | Default **deferred** |
| O2 | Day-1 custody accounting depth | **Owner** | Default reject owned-sale from custody |
| A1 | Capitalize vs expense post-contract acquisition labour | **Accountant** | If labour later: separate event + counterparty; never rewrite agreement |
| A2 | Tax base/rate/legal treatment | **Accountant/legal** | ACC-21 OPEN |
| A3 | Versioned cost/recognition policy catalog | **Accountant** | ACC-20 OPEN |
| X1 | Cut/split/melt/convert | **Deferred** | Out of E2-B |
| X2 | SKU-WAC numerical package | **Deferred** | Separate authorization; **no** day-1 oracle |
| X3 | Full امانت P&L | **Deferred** | |

**Do not close ACC-20/21.**

---

## 6. Five-path contracts (updated for indivisible pieces)

### Path 1 — Home/dashboard

Read-only. Show `mgold` owned counts/carrying **separately** from `gold:*`. Never copy melted text into manufactured. Unknown → **incomplete/ناموجود**, never silent `0` money when data missing. Permissions: member read; sensitive totals follow existing financial permission gates.

### Path 2 — Cashbox / inventory

Inputs: piece/SKU id, location, ownership. Validation: H1–H3. Commands: opening/delivery only for complete pieces / integer SKU. Output: subledger by `mgold:*` reconciling to `inventory_gold` GL (§7.3). Fail: reject melted key; durable unchanged.

### Path 3 — Purchase

Order lines = complete pieces or integer SKU qty. Agreement consideration **immutable**. Prepay allocation **explicit** to line/tradeId. Receive = full piece / integer count. Settle AP with `payablePayment`. Industry authority + E2-A compound rules apply.

### Path 4 — Sale

Sell only owned complete pieces / integer SKU at location. Specific COGS from piece layer. Duplicate sale / wrong location / wrong ownership / attribute change → reject. Invoice worksheet ≠ GP.

### Path 5 — Reports

Inventory/P&L by `mgold` vs `gold`. GP per §3. Completeness flags when subledger/GL unexplained. Sensitive reports need financial poster/read scope as today.

---

## 7. Implementation sequence (R7) — not authorized

| Slice | Scope | Must include | Depends |
| --- | --- | --- | --- |
| **B1** | Identity + product/piece model + eligibility fix | Authz, persistence, hydration, fail-closed | E2-A |
| **B2** | Pricing equations + versioned snapshots | Authz, persist snapshots, replay | B1 |
| **B3** | Purchase, receiving, **cost layers** | Authz, persist, hydrate, replay, outbox, regressions | B1–B2 |
| **B4** | Sale, specific COGS, settlement, returns | Same evidence pack | **B3** (cost before sale) |
| **B5** | Reporting + parity integration | Completeness, permissions, C5 addenda | B3–B4 |

### 7.1 Dart impact map (expected)

| Area | Files / symbols |
| --- | --- |
| Identity | `zar_asset_identity.dart`, posting validation |
| Eligibility / caps | `zar_industry_trading_eligibility.dart`, `zar_feature_registry.dart` (readiness stays undeveloped until slice evidence), `zar_workspace_capabilities.dart` |
| Posting | `zar_post_accounting_event.dart`, `zar_financial_commands.dart` |
| Cost | `zar_cost_basis.dart`, `zar_cost_layer_reconciliation.dart`, policy fields beyond `meltedGoldCostMethod` |
| Quick Add | `zar_quick_add_canonical_bridge.dart`, `zar_quick_add_compound_planner.dart` |
| Persistence | `zar_persistent_accounting_repository.dart`, `zar_accounting_sqlite_io.dart`, DDL/codec for piece attributes |
| Reports / Home | `zar_reporting_engine.dart`, `zar_accounting_reports.dart`, `repository_phase_a2_app_v2.dart` (remove melted→manufactured copy) |

### 7.2 PocketBase impact map (expected)

| Area | Files |
| --- | --- |
| Effects parity | `server/pb_hooks/zar_accounting.js` (`zarAccountingBuildEffects`) |
| Domain validate | `zar_domain_validate.js` (identity allow-list; no silent `gold` coerce) |
| Tests | Extend C5-style scenarios with `mgold:piece:…` — **not** shared industry config (E3) |

Preserve legacy `gold:*` behavior for melted. No silent reclassification.

### 7.3 Shared `inventory_gold` GL reconciliation

- **GL** `inventory_gold`: single control account (as today).  
- **Subledger**: sum of carrying toman over all **owned** gold-family layers (`gold:*` + `mgold:*`).  
- **Invariant:** `GL inventory_gold balance = Σ subledger carrying` (workspace).  
- Reports must present melted vs manufactured **subtotals**; unexplained difference → completeness **incomplete**, not zero fill.

---

## 8. Fully reconciled numerical oracle matrix (R2 + R5)

### 8.0 Shared witness baseline

| Item | Literal |
| --- | --- |
| Workspace | `ws-gld` |
| Supplier / customer | `sup-1` / `cust-1` |
| Cashbox | `main` |
| Opening cash | `50000000` |
| Melted witness `gold:750` | qty `100.000` g; carrying `200000000` |
| Manufactured opening | empty |
| `F_ref` | `750` |
| Money | integer toman; round half-up |
| Outbox (accept paths) | +1 pending accounting outbox per committed atomic post when `enqueueOutbox=true` |
| Melted witness | **unchanged** unless fixture says otherwise |
| Revenue/COGS | `0` until sale fixtures |

**SKU-WAC:** not used in A–Q day-1 oracles (deferred O1/X2).

---

### Fixture A — Dual complete-piece purchase agreement (no inventory)

**Order architecture**

| Line | Piece id | `C` | `G` | `S` | `N` | `F` | `P` | Contract consideration |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| L1 | `mgold:piece:pA` | 1 | `5.000` | `1.000` | `4.000` | `750` | `3.000` | **12800000** |
| L2 | `mgold:piece:pB` | 1 | `7.500` | `1.500` | `6.000` | `750` | `4.500` | **19200000** |
| **Total** | | | | | | | | **32000000** |

**Commands / events (2)**

1. `tradeAgreement` buy L1 — payload consideration `12800000`, piece attrs sealed.  
2. `tradeAgreement` buy L2 — `19200000`.

**Journals:** none (executory; no inventory/AP recognition).  
**Movements:** none.  
**Obligations created:**  
- L1: executory receive `pA` rem qty `4.000` (unit g), rem count `1`; executory deliver TOMAN `12800000`.  
- L2: same pattern for `pB` / `19200000`.  
**Inventory mgold carrying:** `0`. **Cash:** `50000000`. **AP/AR recognized:** `0`. **Person:** executory only.  
**Revenue/COGS/GP:** `0/0/0`.  
**Trial balance:** unchanged from opening (plus equity/cash opening).  
**Durable/outbox:** 2 events persisted; +2 outbox entries; melted carrying `200000000`.

---

### Fixture B — Supplier prepayment 5,000,000 allocated to piece A

**Command (1):** `supplierPrepayment` amount `5000000`, `tradeId`/`linkedTradeId` = L1 trade, person `sup-1`, cashbox `main`.

**Journal:**  
- Dr `supplier_advances` `5000000` (person `sup-1`)  
- Cr `cashbox:main` `5000000`

**Movement:** TOMAN `−5000000` @ `main`.  
**Obligations:** +1 `supplierPrepayment` receive TOMAN rem `5000000` linked to L1. Executory L1/L2 unchanged.  
**Cash:** `45000000`. **Inventory:** `0`. **AP recognized:** `0`.  
**Revenue/COGS/GP:** `0`.  
**Outbox:** +1. Melted unchanged.

---

### Fixture C — Complete receipt of piece A only

**Command (1):** `delivery` on L1 asset obligation; `quantity` = sealed `4.000`; `pieceCount` = `1`; `transferControl=true`; apply prepayment against recognized AP.

**Journal (recognition):**  
- Dr `inventory_gold` `12800000`  
- Cr `ap_control` `12800000`  
**Apply prepayment (same atomic or chained per engine rules; net effect):**  
- Dr `ap_control` `5000000`  
- Cr `supplier_advances` `5000000`

**Net GL effect:** Dr Inventory `12800000`; Cr AP `7800000`; Cr Cash already done in B; advances cleared `0`.

**Movements:** +`mgold:piece:pA` owned qty `4.000` / count `1` @ `main`.  
**Obligations:** L1 asset executory rem `0`/`C=0`; L1 money executory closed/consumed per engine; prepayment rem `0`; **recognized AP** rem **`7800000`**. L2 still executory.  
**Inventory carrying:** `12800000` (layer specific to `pA`).  
**Cash:** `45000000`.  
**Revenue/COGS/GP:** `0`.  
**Outbox:** +1. Melted unchanged.

---

### Fixture D — Complete receipt of piece B + settle AP

**D1 — delivery pB (1 event)**  
- Dr `inventory_gold` `19200000` / Cr `ap_control` `19200000`  
- Movement: `pB` owned `6.000`/`C=1`  
- AP rem after D1: `7800000+19200000 = 27000000`  
- Inventory carrying total: `32000000`  
- Cash: `45000000`

**D2 — payablePayment `27000000` (1 event)**  
- Dr `ap_control` `27000000` / Cr `cashbox:main` `27000000`  
- Movement: TOMAN `−27000000`  
- **Cash final: `18000000`** · **AP: `0`**  
- Inventory: `32000000` · Revenue/COGS/GP: `0`

**Events in D:** 2. Outbox +2. Melted unchanged.  
**Person balance:** no open AP/AR; no open executory on L1/L2.

**Acquisition labour note (A1):** if labour incurred **after** contract, post a **separate** capitalized or expense event with explicit counterparty; **never** rewrite A’s 32,000,000 consideration. Not part of A–D literals.

---

### Fixture E — Sale piece A with weight-based labour (invoice ≠ GP)

**Opening:** after D; sell `pA` only (carrying `12800000`).

**Commercial snapshot:**  
`R_ref=3000000`, `F=750`, `N=4.000`, `N_ref=4.000`, `M_ref=12000000`, `R_w=200000`, `L_w=800000`, `U=0`, `D=0`, `T=0`, **`I=12800000`**.

**Accounting (delivery+control):**  
- Net recognized revenue: `12800000`  
- COGS: `12800000`  
- **GP: `0`**  
- Operating expense: `0` (labour is in invoice price, not operating expense)

**Journals (sale delivery):** Dr COGS `12800000` / Cr Inventory `12800000`; Dr AR or Cash `12800000` / Cr Revenue `12800000` (if fully collected in-event, use cash).  
**This fixture:** collect immediately → Dr Cash `12800000` / Cr Revenue `12800000` (+ COGS entry).  
**Cash after:** `18000000+12800000=30800000`.  
**Inventory:** only `pB` carrying `19200000`.  
**Events:** ≥1 sale delivery (agreement+delivery per product rules; oracle counts **1 delivery + 0 extra revenue events**).

---

### Fixture F — Sale with fixed toman labour

**Setup:** piece `pC` acquired carrying **`15000000`**, `N=5.000`, `C=1` (separate prior purchase oracle; witness melted untouched).

**Commercial:** `M_ref=15000000`, `L_f=1000000`, `I=16000000`.  
**Accounting:** revenue `16000000`; COGS `15000000`; **GP `1000000`**.  
**Cash if immediate collect:** +`16000000`. Inventory `pC` → `0`.

---

### Fixture G — Sale with percentage labour

**Setup:** piece `pD` carrying **`18000000`**, `N=5.000`.  
**Commercial:** `M_ref=20000000`, `pct_L=10`, `B_L=M_ref`, `L_p=2000000`, `I=22000000`.  
**Accounting:** revenue `22000000`; COGS `18000000`; **GP `4000000`**.

---

### Fixture H — Discount + hypothetical tax (complete)

**Setup:** piece `pE` carrying **`10000000`**.  
**Commercial:** `M_ref=20000000`, `L=0`, `U=0`, `D=2000000` → pre-tax `18000000`; `pct_T=10`, `B_T=pre-tax` → `T=1800000`; **`I=19800000`**.

**Accounting Option (DEV assumption D4 — tax agency liability):**  
- Dr Cash/AR `19800000`  
- Cr Revenue `18000000`  
- Cr Tax payable (liability role) `1800000`  
- Dr COGS `10000000` / Cr Inventory `10000000`  
- **GP = 18000000 − 10000000 = 8000000**  
- Tax is **not** deducted in GP  
**Label:** hypothetical; **ACC-21 OPEN**.

---

### Fixture I — Two equal weight/fineness pieces, different costs

| Piece | N | F | Carrying |
| --- | ---: | ---: | ---: |
| `pI1` | `8.000` | `750` | **10000000** |
| `pI2` | `8.000` | `750` | **14000000** |

Sell `pI1` only @ revenue `10000000` (for simplicity `I=COGS`).  
**COGS `10000000`** · remaining `pI2` carrying **`14000000`** · melted `200000000` unchanged · **no averaging**.

---

### Fixture J — Sale then collection (no duplicate revenue)

**J1 sale on credit:** piece `pJ` carrying `9000000`; revenue `11000000`; COGS `9000000`; **GP `2000000`**; AR `11000000`; cash unchanged. **Revenue events: 1.**  
**J2 collection `11000000`:** Dr Cash / Cr AR; **revenue events still 1**; GP unchanged `2000000`.

---

### Fixture K — Sales return restores attributable cost

After J: `saleReturn` restores inventory `pJ` qty `N` count `1` carrying **`9000000`**; reverse revenue `11000000` via `sales_returns` / revenue reversal per E1-C3 shapes; reverse COGS `9000000`.  
**GP impact of return:** reverses the `2000000`.  
**Must not** restore at market `M_ref`.

---

### Fixture L — Purchase cancel before delivery vs return after receipt

**L-cancel (before receive):** `agreementCancellation` on open executory L2-like agreement with consideration `5000000`, no inventory ever.  
- Events: 1 cancel  
- Journals: none affecting inventory/P&L  
- Obligations closed; cash unchanged  
- Distinct from return  

**L-return (after receive):** piece `pL` was received carrying `7000000`; `purchaseReturn` removes inventory `7000000`, restores supplier position per E1 purchaseReturn (AP decrease or receivable).  
- Inventory carrying −`7000000`  
- Not an `agreementCancellation`

---

### Fixture M — Multi-piece inventory + invoice profitability reconciliation

After D (before sales):  
- Subledger: `pA 12800000 + pB 19200000 = 32000000`  
- Report inventory manufactured total `32000000`  
- GL `inventory_gold` = melted `200000000` + manufactured `32000000` = **`232000000`**  
- Commercial invoice GP display may show markup; **accounting GP** only after sales using §3  
- Reconciliation line: `GL = Σ melted layers + Σ mgold layers`

---

### Fixture N — Manufactured vs melted isolation

| Attempt | Result |
| --- | --- |
| Post manufactured economics under `gold:750` | **Reject**; durable equality; melted carrying stays `200000000` |
| Post melted under `mgold:piece:*` | **Reject** |
| Mixed workspace both activities on | Each family only on its keys |

---

### Fixture O — Disabled manufactured asset

Disable `mgold` / manufactured trading. New purchase/sale/Quick Add **denied**. Explicit delivery of **existing** open obligation **allowed** (E2-A). Deny path: 0 new events/journals/movements/obligation mutations; opsWriter not invoked; outbox unchanged; durable canonical equality.

---

### Fixture P — Exact compound replay

Same `opsDocumentId` + identical compound key-set + fingerprints → replay; subset/superset/changed payload under restriction → `industry_compound_conflict` / domain reject. Colon in ops id rejected. Assert frozen events/journals/movements/obligations/outbox/`zar_deals`/durable canonical.

---

### Fixture Q — Validation & sale rejects (explicit)

| Case | Expected |
| --- | --- |
| `G ≤ S` / `N ≤ 0` | reject; zero mutation |
| Bad fineness | reject |
| `C ≠ 1` on `mgold:piece:*` | reject |
| Fractional SKU `C` | reject |
| Weight-partial unique piece delivery | reject |
| Missing identity | reject |
| Insufficient owned count/weight | reject |
| **Sell unique piece twice** | second reject; inventory/COGS unchanged after first |
| **Sell fractional piece** | reject |
| **Wrong location/cashbox** | reject |
| **Wrong ownership (custody as owned sale)** | reject |
| **Changed sealed piece attrs on replay/fulfill** | reject (fingerprint / seal) |
| **Duplicate piece identity create** | reject |

---

## 9. Deliverable checklist

- [x] R1–R7 residual closures  
- [x] Indivisible piece model + linked count/weight  
- [x] Reconciled A–D contractual 32M oracle  
- [x] GP terminology corrected  
- [x] Explicit pricing equations  
- [x] Complete A–Q independent literals (incl. H–M, cancel≠return, rejects)  
- [x] Policy register Hard/DEV/Owner/Accountant/Deferred  
- [x] Five-path + B1–B5 with cost-before-sale + Dart/PB map + `inventory_gold` reconciliation  

**Final status:** **E2-B — DESIGN REVIEW — IMPLEMENTATION NOT AUTHORIZED**  
**(Not design-accepted automatically.)**
