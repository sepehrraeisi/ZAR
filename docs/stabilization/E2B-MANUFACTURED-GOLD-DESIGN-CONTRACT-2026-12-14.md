# E2-B — Manufactured Gold Design Contract

**Status:** **E2-B — DESIGN ACCEPTED — BOUNDED DEV SCOPE ONLY**  
**Independent disposition:** DESIGN ACCEPTED (2026-12-14).  
**Reviewed design HEAD:** `fd8f9e675263ea8f4629420e7c73258a442ddc74`  
**Numerical-final content:** `ee932d5261339bcc377362507e3ccbf4eb228bbf`  
**Depends on:** E2-A **ACCEPTED — DEV SCOPE ONLY**; E1-A…E1-C5 DEV accepted.  
**Draft PR #198:** preserved / Draft / unmerged (design tip on that history).  
**Primary IDs:** GLD-01…04 (TX-14 coordinated; B1 does **not** complete any GLD ID).

**Limitations of design acceptance:** ≠ product acceptance; ≠ B2–B5 authorization; ≠ readiness promotion; ACC-20/21 OPEN; GATE-05/06 OPEN; PB industry config remains E3; SKU-WAC deferred.

**Authorized next slice (separate):** E2-B1 identity/piece foundation only — implementation status tracked outside this design doc.

---

## Residual-by-residual closure evidence

| ID | Status |
| --- | --- |
| R1 indivisible pieces | **Satisfactory** — preserved |
| R3 GP terminology | **Satisfactory** — preserved |
| R6 policy boundaries | **Satisfactory** — preserved |
| R7 B1–B5 cost-before-sale | **Satisfactory** — preserved |
| **N1** Fixture D2 vs E1 `payablePayment` | **Closed here** — two explicit `obligationId` payments (7.8M + 19.2M); A–D = **7 events / 7 outbox** |
| **N2** Outbox cardinality | **Closed here** — **+1 pending outbox per fresh AccountingEvent** (not per atomic txn); replay/rollback → +0 |
| **N3** Canonical sale journals | **Closed here** — agreement + delivery (COGS+AR+Revenue) + collection; no net cash/revenue shortcut |
| **N4** K/L return & cancel | **Closed here** — E1-C3 literals; unpaid vs paid purchase return separated |
| **N5** E–Q placeholders | **Closed here** — explicit snapshots only |
| **N6** Pricing precision | **Closed here** — single money-round; `F≠F_ref` literals; residual; invalid discount |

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

### 4.2 Material reference (commercial) — single money-round

1. Compute pure metal exactly: `P = N × F / 1000` as a rational / ExactDecimal (no money round).  
2. Normalize to reference fineness exactly: `N_ref = P × 1000 / F_ref` (= `N × F / F_ref`). **Do not** round `N_ref` to toman scale.  
3. **One** money rounding only:  
   `M_ref = round_half_up_toman(N_ref × R_ref)` where `R_ref` is integer toman per 1.000 g at `F_ref`.

**Forbidden:** rounding `N_ref` to a money unit then multiplying by `R_ref` (double rounding).

**Zero labour / zero tax:** `L=0`, `T=0` allowed; omit lines; `I` still well-defined.

#### Independent pricing literals (oracle)

| Case | Inputs | Expected |
| --- | --- | --- |
| `F ≠ F_ref` | `N=10.000`, `F=740`, `F_ref=750`, `R_ref=3000000` | `N_ref = 10×740/750 = 9.8666…`; `M_ref = round_half_up(9.8666…×3000000) = 29600000` |
| Half-toman boundary | `N_ref×R_ref = 10000000.5` | `M_ref = 10000001` (half-up) |
| Multi-line residual | header `I=10000001`; two equal commercial lines before residual | line1 `5000000`; line2 `5000001` (residual on last) |
| Seller markup | `B_U=M_ref=20000000`, `pct_U=5` | `U=1000000` |
| Non-metal commercial | `V_stone=500000` added in `I_pre_tax` | increases invoice; **does not** enter metal COGS |
| Zero L & T | `L=0`, `T=0` | `I = M_ref + V_stone + U − D` |
| Invalid discount | `D > I_pre_discount` | **reject**; no event |
| Full piece invoice fulfillment | unique piece sale | entire sealed snapshot applies once |
| Return of sold piece | commercial | restore/reverse using **immutable snapshot**; not live market |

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

Order lines = complete pieces or integer SKU qty. Agreement consideration **immutable**. Prepay allocation **explicit** to line/tradeId. Receive = full piece / integer count. When **multiple** recognized AP obligations are open, settle with **one `payablePayment` per `obligationId`** (E1: multi-AP without explicit id is rejected). May share one atomic `runAtomic` txn; still **one AccountingEvent + one outbox row per payment**.

### Path 4 — Sale

Sell only owned complete pieces / integer SKU at location. Specific COGS from piece layer. Duplicate sale / wrong location / wrong ownership / attribute change → reject. Invoice worksheet ≠ GP.

### Path 5 — Reports

Inventory/P&L by `mgold` vs `gold`. GP per §3. Completeness flags when subledger/GL unexplained. Sensitive reports need financial poster/read scope as today.

---

## 7. Implementation sequence (R7)

| Slice | Scope | Must include | Depends | Authorization |
| --- | --- | --- | --- | --- |
| **B1** | Identity + product/piece model + eligibility fix | Authz, persistence, hydration, fail-closed | E2-A | **Authorized** (implementation pending independent review) |
| **B2** | Pricing equations + versioned snapshots | Authz, persist snapshots, replay | B1 | **Not authorized** |
| **B3** | Purchase, receiving, **cost layers** | Authz, persist, hydrate, replay, outbox, regressions | B1–B2 | **Not authorized** |
| **B4** | Sale, specific COGS, settlement, returns | Same evidence pack | **B3** (cost before sale) | **Not authorized** |
| **B5** | Reporting + parity integration | Completeness, permissions, C5 addenda | B3–B4 | **Not authorized** |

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

## 8. Numerical oracle matrix (final closure)

### 8.0 Rules (locked)

| Rule | Literal contract |
| --- | --- |
| Outbox | When `enqueueOutbox=true` and unified local DB exists: **exactly +1 pending accounting outbox row per fresh (non-replayed) AccountingEvent**. Atomic `runAtomic` with N fresh posts ⇒ **N** outbox rows. Replay / rollback ⇒ **+0**. |
| `payablePayment` | Targets **one** recognized AP `obligationId`. Multiple open APs ⇒ multiple commands (E1 rejects ambiguous multi-AP without id). |
| Sale recognition | Canonical: `tradeAgreement`(sell) → `delivery` posts **Dr COGS/Cr inventory_gold** + **Dr AR/Cr revenue**; then `collection` **Dr cash/Cr AR**. Optional `settleAmountToman` on delivery still posts AR then cash-against-AR in the **same delivery journal** — never a net-only Dr cash/Cr revenue substitute that omits AR lines. |
| SKU-WAC / custody depth | **Deferred** — not in day-1 A–Q oracles. |

### 8.1 Shared witness baseline

| Item | Literal |
| --- | --- |
| Workspace / poster | `ws-gld` / financial poster |
| Persons | `sup-1`, `cust-1` |
| Cashbox | `main` |
| Opening cash | `50000000` |
| Melted `gold:750` | qty `100.000`; carrying `200000000`; location `main`; owned |
| Manufactured | empty |
| `F_ref` | `750` |

---

### Fixture A — Dual complete-piece purchase agreements

| Line | Identity | C | G | S | N | F | P | Consideration |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| L1 | `mgold:piece:pA` | 1 | `5.000` | `1.000` | `4.000` | `750` | `3.000` | `12800000` |
| L2 | `mgold:piece:pB` | 1 | `7.500` | `1.500` | `6.000` | `750` | `4.500` | `19200000` |
| Total | | | | | | | | `32000000` |

**Commands/events:** 2× `tradeAgreement` buy. **Journals:** 0. **Movements:** 0.  
**Obligations:** L1 executory receive `pA` rem `4.000`/`C=1` + executory deliver TOMAN `12800000`; L2 same for `pB`/`19200000`.  
**Closing:** cash `50000000`; mgold inv `0`; AP/AR `0`; advances `0`; rev/COGS/GP `0/0/0`; melted `200000000`.  
**Outbox:** +2. **Cumulative events after A:** 2.

---

### Fixture B — Prepay 5,000,000 → L1 only

**Command/event:** 1× `supplierPrepayment` `5000000`, `tradeId=L1`, person `sup-1`, cashbox `main`.  
**Journal:** Dr `supplier_advances` `5000000` / Cr `cashbox:main` `5000000`.  
**Movement:** TOMAN `−5000000` @ `main`.  
**Obligations:** + prepay rem `5000000` linked L1; executory L1/L2 unchanged.  
**Closing:** cash `45000000`; inv `0`; AP `0`; advance `5000000`; rev/COGS/GP `0`.  
**Outbox:** +1. **Cumulative events:** 3.

---

### Fixture C — Complete receive pA

**Command/event:** 1× `delivery` asset obl L1; qty `4.000`; C=`1`; `transferControl=true`.  
**Single delivery journal lines:**  
1. Dr `inventory_gold` `12800000` / Cr `ap_control` `12800000`  
2. Dr `ap_control` `5000000` / Cr `supplier_advances` `5000000` (apply L1 prepay)  
**Movement:** +`pA` owned `4.000`/`C=1` @ `main`.  
**Obligations:** L1 asset+money executory closed; prepay `0`; **recognized AP-A** rem **`7800000`** (`obligationId=apA`); L2 executory open.  
**Closing:** cash `45000000`; mgold carrying `12800000`; AP `7800000`; advances `0`; rev/COGS/GP `0`.  
**Outbox:** +1. **Cumulative events:** 4.

---

### Fixture D — Complete receive pB + two AP payments

**D1 — delivery pB (1 event)**  
Journal: Dr `inventory_gold` `19200000` / Cr `ap_control` `19200000`.  
Movement: +`pB` owned `6.000`/`C=1` @ `main`.  
**Recognized AP-B** rem `19200000` (`obligationId=apB`).  
AP total open: `7800000+19200000=27000000`. Inventory total carrying `32000000`. Cash `45000000`.

**D2 — two `payablePayment` commands in one `runAtomic` (2 events):**  
1. `payablePayment` `7800000`, `obligationId=apA`, person `sup-1`, cashbox `main`  
   - Journal: Dr `ap_control` `7800000` / Cr `cashbox:main` `7800000`  
   - Movement: TOMAN `−7800000`  
2. `payablePayment` `19200000`, `obligationId=apB`, …  
   - Journal: Dr `ap_control` `19200000` / Cr `cashbox:main` `19200000`  
   - Movement: TOMAN `−19200000`

**Forbidden:** one `payablePayment` `27000000` without id while both APs open (E1: «چند بدهی باز؛ obligationId صریح الزامی است»).

**A–D totals (locked):**

| Metric | Literal |
| --- | ---: |
| AccountingEvents | **7** (2 agr + 1 prepay + 2 dlv + 2 pay) |
| Pending outbox | **7** |
| Final cash | **18000000** |
| Manufactured inventory carrying | **32000000** (`pA` 12800000 + `pB` 19200000) |
| Recognized AP | **0** |
| Executory L1/L2 | **closed** |
| Advances | **0** |
| Revenue / COGS / GP | **0 / 0 / 0** |
| Melted carrying | **200000000** |

---

### Canonical sale pattern (used by E–K)

For piece sale with consideration `R` and attributable COGS `C`:

| # | Command | Journal lines (exact structure) |
| ---: | --- | --- |
| 1 | `tradeAgreement` sell | none (executory asset deliver + TOMAN receive) |
| 2 | `delivery` (no settleAmount) | Dr `cogs` `C` / Cr `inventory_gold` `C`; Dr `ar_control` `R` / Cr `revenue_sales` `R` |
| 3 | `collection` `R` on AR obl | Dr `cashbox:main` `R` / Cr `ar_control` `R` |

**GP = R − C.** Event count per such sale path: **3**. Outbox: **+3**.  
If delivery includes `settleAmountToman=R`, event count becomes **2** (agreement+delivery) but delivery journal **still contains AR and cash-against-AR lines** (not a net-only cash/revenue journal). Fixtures below use the **3-event** form unless stated.

---

### Fixture E — Sale pA, weight labour on invoice

**Opening (after D):** cash `18000000`; inv `pA 12800000` + `pB 19200000`; AP0; AR0.  
**Commercial:** `M_ref=12000000`, `L_w=800000`, `I=12800000` (=R). COGS `C=12800000`. **GP=0**.  
**Events 3:** agreement + delivery + collection `12800000`.  
**After:** cash `30800000`; inv only `pB 19200000`; AR0; piece `pA` sold (duplicate sale blocked). Outbox +3. Melted unchanged.

---

### Fixture F — Fixed labour sale

**Opening (isolated):** cash `50000000`; melted `200000000`; only `mgold:piece:pC` owned @ `main`, `N=5.000`, `C=1`, carrying `15000000`; AP0; AR0; advances0.  
**Commercial:** `M_ref=15000000`, `L_f=1000000`, `U=0`, `D=0`, `T=0`, `I=16000000`.  
**Commands/events 3:** agr + dlv + collection `16000000`. R=`16000000`, C=`15000000`, **GP=`1000000`**.  
**Journals:** canonical sale (§8). Outbox **+3**.  
**Closing:** cash `66000000`; mgold inv `0`; AR0; AP0; melted `200000000`.

---

### Fixture G — Percent labour sale

**Opening (isolated):** cash `50000000`; melted `200000000`; only `mgold:piece:pD` owned @ `main`, `N=5.000`, `C=1`, carrying `18000000`.  
**Commercial:** `M_ref=20000000`, `pct_L=10`, `B_L=M_ref`, `L_p=2000000`, `I=22000000`.  
**Commands/events 3:** agr + dlv + collection `22000000`. R=`22000000`, C=`18000000`, **GP=`4000000`**. Outbox **+3**.  
**Closing:** cash `72000000`; mgold inv `0`; AR0; melted `200000000`.

---

### Fixture H — Discount + hypothetical tax (versioned; ACC-21 OPEN)

**Opening (isolated):** cash `50000000`; melted `200000000`; only `mgold:piece:pE` owned @ `main`, carrying `10000000`, `N=4.000`, `C=1`.  
**Commercial snapshot vH1 (persisted, non-posted tax):** `M_ref=20000000`, `L=0`, `U=0`, `D=2000000` → `I_pre_tax=18000000`; `pct_T=10`, `B_T=I_pre_tax` → commercial `T=1800000`; commercial `I=19800000`.

**Day-1 accounting (deferred tax GL — no `tax_payable` role in accepted E1):**  
Recognized revenue R=`18000000` (= `I_pre_tax`); collect `18000000`; tax **not** posted to GL.  
Commands/events **3:** agr + dlv + collection `18000000`. C=`10000000`, **GP=`8000000`**. Outbox **+3**.  
**Closing:** cash `68000000`; mgold inv `0`; AR0; tax GL `0`; commercial snapshot still shows `T=1800000`.  
**Deferred:** posting `T` to a tax liability account requires separate B2/B4 + ACC-21 authorization — **not invented here**.

---

### Fixture I — Specific ID unequal costs

**Opening:** `pI1` `N=8.000` F=`750` carrying `10000000`; `pI2` same N/F carrying `14000000`; cash `50000000`; melted `200000000`.  
**Sell `pI1` only:** R=`10000000`, C=`10000000`, GP=`0`; events **3**; outbox **+3**.  
**Closing:** cash `60000000`; inv only `pI2` carrying **`14000000`**; melted `200000000`.

---

### Fixture J — Credit sale then collection

**Opening:** `pJ` `N=6.000` carrying `9000000`; cash `50000000`; melted `200000000`.  
**J1 agreement+delivery (no settle):** R=`11000000`, C=`9000000`, **GP=`2000000`**.  
Journals delivery only: Dr COGS `9000000`/Cr Inv `9000000`; Dr AR `11000000`/Cr Revenue `11000000`.  
Closing after J1: cash `50000000`; AR `11000000`; inv `0`; events **2**; outbox **+2**.  
**J2 `collection` `11000000` on AR:** Dr Cash `11000000`/Cr AR `11000000`.  
Closing: cash `61000000`; AR `0`; **revenue events still 1** (delivery); total events **3**; outbox **+3** cumulative for J.

---

### Fixture K — Sale return after full collection (E1-C3)

**Prior state = end of J:** `pJ` sold; cash `61000000`; AR `0`; inv `0`; original sale consideration `11000000`; original COGS `9000000`; original identity `mgold:piece:pJ`, `N=6.000`, `C=1`.

**K1 `saleReturn` full piece** (chronological after collection):  
Journal (E1-C3):  
- Dr `inventory_gold` `9000000` / Cr `cogs` `9000000`  
- Dr `sales_returns` `11000000`  
- Cr `ap_control` `11000000` (refund payable; AR already 0)  
Movement: +`pJ` owned `6.000`/`C=1` @ `main` carrying restore **`9000000`**.  
Obligations: + recognized payable rem **`11000000`** (`apRefund`); AR remains `0`.  
Cash unchanged `61000000`. Events **+1**; outbox **+1**.

**K2 `payablePayment` `11000000` on `apRefund`:**  
Dr AP `11000000` / Cr Cash `11000000`; movement TOMAN `−11000000`.  
**Closing:** cash **`50000000`**; AP `0`; inv carrying **`9000000`**; GP reversed via sales_returns (net revenue impact `−11000000`, COGS reverse `−9000000`).  
Events **+1**; outbox **+1**. **K total events 2** beyond J.

---

### Fixture L — Cancel vs purchase return

**L-cancel (executory only — E1 blocks cancel after prepay/delivery):**  
**Opening:** 1 prior `tradeAgreement` buy `mgold:piece:pL0`, `N=3.000`, `C=1`, consideration `5000000`; no prepay; no delivery; cash `50000000`; melted `200000000`; events `1`; outbox `1`.  
**Command:** 1× `agreementCancellation` on that trade. Journals **0**. Movements **0**. Both executory legs closed.  
**Closing:** cash `50000000`; inv `0`; AP0; events **2**; outbox **2**.  
**Reject path (explicit deferral of alternate cancel):** cancel after prepay or after delivery → E1 FormatException; durable equality with opening of that attempt; **do not invent** reverse-prepay-via-cancel.

**L-unpaid return (AP still open):**  
**Opening:** `mgold:piece:pL1` owned @ `main`, `N=4.000`, `C=1`, carrying `7000000`; recognized AP `7000000`; cash `50000000`; melted `200000000`.  
**Command:** 1× `purchaseReturn` full qty. Journal: Cr `inventory_gold` `7000000`; Dr `ap_control` `7000000`. Movement: `−pL1`.  
**Closing:** inv `0`; AP `0`; cash `50000000`; events **+1**; outbox **+1**.

**L-paid return (AP already zero → supplier receivable):**  
**Opening:** `mgold:piece:pL2` owned @ `main`, carrying `7000000`; AP `0` (fully paid earlier); cash `43000000`; melted `200000000`.  
**L-paid-1 `purchaseReturn`:** Cr Inv `7000000`; Dr `ar_control` `7000000`; movement `−pL2`; + recognized AR rem `7000000`. Cash still `43000000`. Events **+1**; outbox **+1**.  
**L-paid-2 `collection` `7000000` on that AR:** Dr Cash `7000000` / Cr AR `7000000`.  
**Closing:** cash `50000000`; AR `0`; inv `0`; events **+2** total for L-paid; outbox **+2**.

---

### Fixture M — Multi-piece sales + profitability + GL

**Opening = after D:** cash `18000000`; `pA 12800000` + `pB 19200000`; melted `200000000`; GL inv gold = `232000000`.

**M1 sell pA:** R=`15000000`, C=`12800000`, GP=`2200000`; events 3; cash → `33000000`; inv → only pB `19200000`; GL inv = `200000000+19200000=219200000`.  
**M2 sell pB:** R=`20000000`, C=`19200000`, GP=`800000`; events 3; cash → `53000000`; inv mgold `0`; GL inv = `200000000`.

**Reconciliation:**  
- Σ accounting GP = `2200000+800000=3000000`  
- Σ revenue = `35000000`; Σ COGS = `32000000`  
- Commercial invoice markups may differ; report must show both commercial worksheet and accounting GP  
- `GL inventory_gold = melted carrying + mgold carrying` at each step

**M events:** 6; outbox +6 (from M sales only).

---

### Fixture N — Isolation rejects

**Opening:** after D totals (cash `18000000`, mgold `32000000`, melted `200000000`, events 7, outbox 7).  
**Attempt N1:** tradeAgreement buy using asset `gold:750` under manufactured-only capability → **deny**; frozen: events 7, outbox 7, cash `18000000`, mgold `32000000`, melted `200000000`.  
**Attempt N2:** post melted delivery identity `mgold:piece:pA` → **deny**; same frozen totals.

---

### Fixture O — Disable manufactured

**O-deny (opening = after D):** cash `18000000`; mgold carrying `32000000`; melted `200000000`; events `7`; outbox `7`; manufactured trading disabled.  
**Attempt:** new Quick Add / new `tradeAgreement` buy `mgold:piece:pNew` → **deny**; opsWriter **not** invoked; frozen: events `7`, outbox `7`, cash `18000000`, mgold `32000000`, melted `200000000`.

**O-allow-existing (opening = after A only):** cash `50000000`; mgold inv `0`; events `2`; outbox `2`; L1/L2 executory open; manufactured **new-trade** disabled.  
**Allowed:** explicit `delivery` of L1 (`pA` full) still succeeds (+1 event) per E2-A existing-obligation rule.  
**Closing after that delivery alone (no prepay):** cash `50000000`; mgold carrying `12800000`; AP `12800000`; events `3`; outbox `3`. New buys still denied.

---

### Fixture P — Compound replay

**Opening P0:** successful manufactured Quick Add compound for `mgold:piece:pP`, `N=3.000`, `C=1`, consideration/carrying `5000000` unpaid receive: events **2** (agreement + delivery); outbox **2**; cash `50000000`; mgold carrying `5000000`; AP `5000000`; melted `200000000`; `zar_deals` row present for trade.  
**Identical replay** (same `opsDocumentId`, exact key-set, identical fingerprints): all receipts `replayed=true`; events **2**; outbox **2** (+0); cash `50000000`; carrying `5000000`; AP `5000000`; durable canonical equality; opsWriter not re-run.  
**Subset / changed fingerprint under restriction:** deny; frozen at P0 literals.

---

### Fixture Q — Validation rejects

**Opening Q0:** cash `50000000`; melted `200000000`; owned `mgold:piece:pQ` @ `main`, `N=5.000`, `C=1`, `F=750`, carrying `8000000`; AP0; AR0; events `0` (seeded inventory); outbox `0`.

| Attempt | Frozen assert |
| --- | --- |
| Create piece with `G=5,S=5` (`N≤0`) | reject; cash/inv/melted unchanged; events `0` |
| Deliver unique piece qty `2.000` of sealed `5.000` | reject; events `0` |
| Sell `pQ` twice | first sale: events `3`, cash `58000000` if R=`8000000`, inv `0`; second: reject; events stay `3`; no double COGS |
| Sell with `C=0.5` | reject; Q0 frozen |
| Sell from cashbox `other` while piece @ `main` | reject; `pQ` remains @ `main`; Q0 frozen |
| Sell custody hold | **Opening Q-cust:** `pQ` custody (not owned) @ `main` qty `5.000`; owned carrying `0`; attempt owned sale → reject; custody qty unchanged; cash `50000000` |
| Fulfill with changed sealed `F` | reject; Q0 frozen |
| Insert duplicate `mgold:piece:pQ` | reject; Q0 frozen |

---

## 9. Checklist

- [x] N1 D2 dual payablePayment; A–D = 7/7  
- [x] N2 outbox per fresh event  
- [x] N3 canonical sale journals  
- [x] N4 K/L with E1-C3; unpaid vs paid purchase return  
- [x] N5 E–Q explicit snapshots  
- [x] N6 pricing single-round + literals  
- [x] R1/R3/R6/R7 preserved  

**Final design status:** **E2-B — DESIGN ACCEPTED — BOUNDED DEV SCOPE ONLY**  
**Implementation:** only separately authorized B1…B5 slices; B1 remains **NOT ACCEPTED** until independent review.
