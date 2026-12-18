# E2-C — Melted Gold Design Contract

**Status:** **E2-C — DESIGN PROPOSED — NOT ACCEPTED — PENDING INDEPENDENT DESIGN REVIEW**  
**Independent review (prior tip):** **DESIGN NOT ACCEPTED — FOUR TARGETED REFINEMENTS ONLY** on reviewed HEAD `4d2cec52f139ab02a8e1f12c6767f7a07cbd97f5` (Draft [#204](https://github.com/sepehrraeisi/ZAR/pull/204)).  
**This revision:** R1–R4 documentation refinements only; design direction preserved.  
**Authorization:** Owner-authorized **DESIGN ONLY** (2026-12-18).  
**Implementation:** **NOT AUTHORIZED.** No Flutter UI, migrations, financial-engine changes, FeatureRegistry readiness promotion, production, merge, or E2-D…H.

**Primary IDs:** MLT-01, MLT-02, MLT-03, MLT-04  
**Coordination (not closure):** ACC-12…19, ACC-22…24, TX-15, TX-16, PRD-04/08/09/10/11, MIX-01, relevant RPT/CAP  
**Explicitly outside:** **RPT-14**; ACC-20/21; GATE-05/06 product; P6-I1; shared PocketBase industry config (**E3**)

### Residual-by-residual closure (this revision)

| ID | Status |
| --- | --- |
| **R1** Dimensionally correct quotation + exact rounding | **Addressed here** (§5) |
| **R2** Durable lot lifecycle + assay-state contract | **Addressed here** (§4.4–§4.6) |
| **R3** Canonical fineness identity + legacy compatibility | **Addressed here** (§4.7 / §12) |
| **R4** Complete independent melted-gold fixture matrix | **Addressed here** (§16); T02/T04 preserved unchanged |

**ECC:** FALLBACK. Architecture-audit subagent did **not** run (model quota). Design refinements authored in-session; no invented agent execution.

---

## 1. Exact baseline SHAs

| Role | Exact SHA / ref |
| --- | --- |
| **E2-B5 accepted engineering (frozen)** | `e7ffd9474bdab27fa5bb3e6eea3b312fe1fd0e6a` |
| **E2-B5 final accepted documentation HEAD** | `af47819cdaf432a40bb8f2c7fdf5e475d7c1e1bb` |
| Design branch base | `af47819…` (stacked; does **not** modify B5 branch history) |
| Prior reviewed design tip | `4d2cec52f139ab02a8e1f12c6767f7a07cbd97f5` |
| Draft PR #204 (E2-C) | Draft/unmerged — documentation only |
| Draft PR #203 (B5) | Draft/unmerged — do not rewrite |
| Independent review verification (prior tip) | five CI SUCCESS; raw Flutter **925 PASS / 0 FAIL / 1 SKIP**; docs-only vs B5 |

**153 requirements / InitialStatus:** immutable. This design does **not** change InitialStatus or declare any ID implemented.

---

## 2. Current architecture audit (read-only at B5 baseline)

### 2.1 Five-path trace (melted)

| Layer | Primary paths / symbols | Observation |
| --- | --- | --- |
| Flutter / shell | `lib/repository_phase_a2_app_v2.dart` (inventory projections, Quick Add wiring); adaptive prefs | Melted and manufactured projections are separated under foundation; legacy ops may still show melted grams without full accounting provenance |
| Application commands | `lib/application/accounting/zar_financial_commands.dart`; queries in `zar_financial_queries.dart` | Posts through one writer; cashbox WAC honesty notes workspace-wide WAC ≠ cashbox historical cost |
| Industry authority | `zar_industry_trading_eligibility.dart`, `zar_workspace_capabilities.dart`, `zar_feature_registry.dart`, `zar_adaptive_experience.dart` | `gold:*` requires `meltedGold` operational; `mgold:` requires manufactured; FeatureRegistry marks **meltedGold activity `ready`** but melted **report kinds** largely `undeveloped` |
| Asset identity | `lib/domain/accounting/zar_asset_identity.dart` | Melted = `gold:<fineness>` (`ZarAssetType.gold`); manufactured = `mgold:piece:` / `mgold:sku:`; `gold:unknown` constructible |
| Exact arithmetic | `zar_exact_money_and_metal.dart`, `zar_domain_models.dart` (`zarGramsPerMesghal = 4.6083`), `zar_asset_posting_validation.dart` | Mithqal→grams once; pure + equivalent-at-fineness at scale-12; money integer Toman |
| Cost basis | `zar_cost_basis.dart` (`ZarCostBasisLayer`, `ZarMovingWeightedAverage`) | Homogeneous MWA keyed by `assetIdentityKey` (so `gold:740` ≠ `gold:750`) — **workspace-wide**, not location-specific |
| Canonical engine | `zar_post_accounting_event.dart` (`tradeAgreement`, `delivery`, `payablePayment`, …) | T02-style executory vs recognized payable; gold receive/deliver obligations by asset identity |
| Quick Add | `zar_quick_add_canonical_bridge.dart`, `zar_quick_add_compound_planner.dart` | Compound agreement+delivery; B5 Fixture P uses manufactured piece identity — melted Quick Add still primarily `gold:<fineness>` |
| SQLite / outbox | `zar_accounting_sqlite_io.dart`, `zar_cloud_offline_repository.dart` | Authoritative snapshot hydrate; B5 H2 remaps (`remapCorrelation`, `localObligationIdPrior`) — contracts to preserve |
| PocketBase | `server/pb_hooks/zar_accounting.js` (+ manufactured helper) | Validates `gold:` fineness digits; rejects coercing `mgold:` into `gold:`; shared `inventory_gold` GL role |
| Reporting | `zar_reporting_engine.dart`, `zar_manufactured_reports.dart`, `zar_capital_reports.dart`, `zar_market_quote_selection.dart` | Engine exists; melted-specific adaptive report readiness mostly undeveloped; GL reconciliation for gold inventory shared |
| Parity fixtures | `test/fixtures/accounting_e1_c5_scenarios.json`; E1-C5 / B5 manufactured tests | E1-C5 includes melted `gold:750` T02-like paths; B5 scenarios must remain byte-stable |

### 2.2 Capability classification

| Capability | Class | Evidence / gap |
| --- | --- | --- |
| Economic identity `gold:<fineness>` | **Existing + evidenced** | `ZarAssetIdentity.gold`; E1-C2/C5; PB validation |
| Distinct 740 vs 750 WAC pools | **Existing + evidenced** | Layer keyed by identity; ACC-15 / T04 tests |
| Trade agreement / delivery / payment separation | **Existing + evidenced** | T02 in handoff + E1-C1/C5 fixtures |
| Executory vs recognized payable (Toman) | **Existing + evidenced** | `_tradeAgreement` / `_deliveryPurchaseRecognition` |
| Native gold-weight obligations | **Existing + evidenced** | Executory receive/deliver on `gold:*` |
| Mithqal physical conversion 4.6083 g | **Existing + evidenced** | ACC-14 / `ZarExactMoneyAndMetal.weightMithqalToGrams` |
| Pure / 750-equivalent math (display/calc) | **Existing + evidenced** | `pureGoldGrams`, `equivalentFinenessGrams` scale-12 |
| Explicit commercial quote contract (مظنه basis) | **Existing incomplete** | Market quote selection exists; no full immutable quote envelope binding reference fineness/unit/source/timestamp to trade consideration for melted UX |
| Physical lot / piece ID separate from WAC pool | **Missing** | No melted lot registry; only economic `gold:<fineness>` |
| Assay / انگ / lab provenance | **Missing** | No assay entity; no pending/confirmed assay state machine |
| Melting / fineness transformation event (TX-15) | **Missing** + **Policy-blocked** | TX-15/MLT-03 PLANNED; no conversion event; loss policy needs accountant/owner |
| Gold-weight profit distinct from accounting GP | **Existing incomplete** + **Policy-blocked** | Capital/market reports exist; MLT-04 definitions for “سود وزنی” need approved reference basis |
| Melted-only five-path UX (exclude manufactured) | **Existing incomplete** | Adaptive experience helps; FeatureRegistry report kinds undeveloped; GATE-06 open |
| Durable remap of gold obligations over HTTP | **Existing + evidenced** (B5 contracts) | Preserve; extend fixture for native gold obligation identity survival |
| Shared `inventory_gold` GL (melted+manufactured) | **Existing + evidenced** | Must reconcile without hiding incomplete cost |
| Shared PB industry config | **Deferred (E3)** | Explicitly out of scope |
| RPT-14 | **Deferred** | Outside this design package |
| Label/widget-only “melted ready” | **Not financial completion** | Registry `ready` ≠ MLT product acceptance |

---

## 3. Requirement-by-requirement coverage matrix

| ID | InitialStatus (immutable) | Design stance | Product closure |
| --- | --- | --- | --- |
| MLT-01 | PARTIAL | Five-path functional contracts §10; readiness stays honest | Not closed |
| MLT-02 | PARTIAL | Identity + provenance + quote contract §§5–6 | Not closed |
| MLT-03 | PLANNED | Transformation/shortage design §9; policy gates | Not closed |
| MLT-04 | PARTIAL | WAC preserve + gold-weight metrics §8; policy for valuation | Not closed |
| ACC-12…17 | BASELINE/PARTIAL (DEV) | Reuse exact arithmetic / WAC / allocation | Coordinate only |
| ACC-18…19 | PARTIAL | Preserve period lock / effectiveAt | Coordinate only |
| ACC-22…24 | BASELINE/PARTIAL | Same engine readers; completeness | Coordinate only |
| TX-15 | PLANNED | Designed with MLT-03; **not** implemented here | Not closed |
| TX-16 | PLANNED | Explicit multi-asset netting **forbidden** without policy | Out of C default |
| PRD-04/08–11, MIX-01 | (E2-A DEV) | Eligibility / mixed workspace preserved | Coordinate only |
| RPT-14 | — | **Excluded** | Excluded |

---

## 4. Identity, provenance and lifecycle specification

### 4.1 Separated dimensions (hard invariant)

| Dimension | Proposed model | Notes |
| --- | --- | --- |
| **1. Economic asset identity** | Canonical `gold:<fineness>` (§4.7) | WAC and obligation asset key |
| **2. Homogeneous WAC cost pool** | One MWA layer per `(workspaceId, economicAssetKey)` | **Not** per physical lot; **not** per cashbox (workspace-wide today) |
| **3. Physical lot identity** | Workspace-scoped `lotId` (opaque; no `:`) | Overlay qty + provenance; **never** a second independently mutable stock ledger |
| **4. Assay / purity provenance** | Append-only assay records on lot | `pending` \| `confirmed` \| `rejected` \| `superseded` |
| **5. Ownership / location** | `owned` \| `custody` + `cashboxId` | Same ownership semantics as manufactured |

**Coexistence:** Lots reference `economicAssetKey` (e.g. `gold:740`) without creating per-lot WAC pools. Cashbox transfer does not create a new WAC pool. Assay does **not** rewrite historical economic postings.

### 4.2 Proposed lot / assay fields

| Field | Required for financial post? | Notes |
| --- | --- | --- |
| `lotId` | Required when lot-tracked | Opaque; unique per workspace |
| `workspaceId` | Required | Isolation |
| `economicAssetKey` | Required | Canonical `gold:<digits>` only for cost-bearing posts |
| `physicalAlloyGramsRemaining` | Required | Exact decimal; ≥ 0 |
| `declaredFineness` | Required at create | Digits; never invent `750` for unknown |
| `assayedFineness` | Optional until confirmed | May differ from declared |
| `assayCode` / انگ | Optional | Market documentation |
| `assayLab` / source | Optional | Documentation |
| `assayAt` | Required if confirmed/rejected | UTC |
| `assayStatus` | Required if assay present | See §4.5 |
| `ownership` | Required | `owned` \| `custody` |
| `cashboxId` | Required for physical hold | |
| `derivedFromLotId` / `originalLotId` | Optional | Transformation lineage |
| `bindingEventIds` / `movementIds` | C3+ when financial bind authorized | Explicit refs; empty in C1 provenance-only |
| `effectiveAt` / `createdAt` / `actorId` | Required on posts | ACC-18 + audit |

### 4.3 C1 vs C3 authority split (hard)

| Slice | May store / do | Must **not** do |
| --- | --- | --- |
| **C1** (provenance foundation) | Lot registry; assay append-only; declared/assayed fields; location/ownership metadata; disclose unattributed qty | Bind lots to COGS/WAC depletion; mutate journals; promote conditional stock; rewrite economic identity |
| **C3** (financial bind, separate auth) | Allocate lot qty against canonical `delivery` / return / transfer events; enforce lot conservation with inventory | Create a second stock ledger; silent reprice; merge fineness aliases |

### 4.4 Lot lifecycle vs canonical events (R2)

| Lifecycle step | Lot overlay effect | Canonical engine |
| --- | --- | --- |
| Receive (full) | Create/increase lot remaining by received grams; bind `delivery` eventId when C3 authorized | `delivery` on gold receive obligation |
| Partial receive | Increase lot remaining by partial grams only | Same; remaining gold obligation reduced by same grams |
| Allocation (sale/delivery out) | Explicit lotId + grams; reject if grams > remaining | `delivery` sale recognition + COGS from **pool** WAC |
| Partial sale | Reduce lot remaining; pool qty/carrying via WAC | Existing sale journals |
| Full depletion | Lot remaining `0`; retain immutable history | — |
| Transfer (cashbox) | Same lotId; change `cashboxId`; qty unchanged | Transfer event if/when authorized — **no** new WAC pool |
| Return | Restore lot remaining using original-cost return rules at pool; lot attribution to original lotId when bound | `saleReturn` / `purchaseReturn` |
| Custody | `ownership=custody`; physical qty allowed; **not** COGS-eligible | Custody control qty; owned inventory unchanged |

**Conservation (hard):**  
`sum(lot.remaining where owned + economicAssetKey=K) + disclosedLegacyUnattributed(K) = authoritative owned inventory quantity(K)`.  
Negative lot balance → reject. Duplicate allocation of the same grams → reject. No second independently mutable stock ledger: lot rows are projections bound (C3+) to canonical movements, not a parallel writer.

**Durability:** Restart/restore/hydration must reload lot rows + assay history from authoritative snapshot; idempotent retry of the same accepted event → **+0** lot delta. When financial lot integration is authorized, lot bind and journal effects must commit atomically with the accounting event (same outbox cardinality rule: +1 pending outbox per fresh accepted AccountingEvent).

### 4.5 Assay state machine (R2)

| From → To | Allowed? | Effect |
| --- | --- | --- |
| (none) → `pending` | Yes | Append assay observation; lot may carry `assayStatus=pending` |
| `pending` → `confirmed` | Yes | Append confirmed record; set `assayedFineness`; **do not** change `economicAssetKey` or journals |
| `pending` → `rejected` | Yes | Append rejection; lot remains on declared economic key |
| `confirmed` → `superseded` | Yes | New assay appends; prior confirmed retained immutably |
| Any → rewrite prior assay fields in place | **No** | Append-only |
| Confirmed assay alone → change WAC pool / reopen COGS | **No** | Requires §9 transformation + policy |

#### Declared 750, later assayed 740 (explicit)

| Aspect | Rule |
| --- | --- |
| Append-only observations | New assay row: declared was 750; assayedFineness=740; status=confirmed |
| Immutable historical | Prior `tradeAgreement` / `delivery` / journals / cost layers keyed `gold:750` **unchanged** |
| Lot metadata after confirm | `assayedFineness=740`; `economicAssetKey` remains `gold:750` until an **explicit** transformation event |
| Blocked while unresolved | **POLICY-BLOCKED:** releasing pending/conditional inventory as confirmed stock for sale COGS when assayed fineness ≠ economic key **without** approved E1 conditional-trading policy — leave blocked; do not invent recognition |
| Correction / reclassification 750→740 | Explicit transformation (§9) + **owner/accountant policy approval** — not assay overwrite; not silent reprice |

Do **not** silently reprice, reclassify, overwrite, or release unresolved conditional inventory as confirmed stock.

### 4.6 Legacy unattributed quantity

Pre-lot inventory on `gold:<F>` remains valid. Reports must disclose:  
`trackedLotsSum + legacyUnattributed = inventoryOwned`.  
Missing attribution → completeness flag incomplete; **not** zero.

### 4.7 Canonical fineness identity (R3)

**Proposed canonical representation for NEW identities:** `gold:` + fineness as a **decimal-integer string without leading zeros**, range `1…1000` inclusive, matching digit validation (`^\d{1,4}$` after canonicalization; reject values outside 1…1000). Examples of **canonical** keys: `gold:740`, `gold:750`, `gold:1000`.

| Input / legacy key | Proposed handling |
| --- | --- |
| `gold:740` | Canonical; WAC pool key |
| `gold:0740` | **Not** canonical for **new** posts — reject or require explicit normalize-to-`gold:740` at write boundary **without** rewriting history. If already persisted historically, treat as **ambiguous alias** (§12): detect; do **not** silent-merge into `gold:740` pool |
| `gold:750` | Canonical |
| `gold:unknown` | Constructible in current Dart; **fail closed** for cost recognition / COGS / financial receive |
| `gold:000` | Invalid (fineness 0) — reject |
| `gold:1000` | Canonical (pure) |
| `gold:abc` / empty / extra segments | Malformed — reject |
| Nonnumeric / whitespace / `gold:74.0` | Reject |

**Dart/PB consistency (design):** Both sides must (a) accept only canonical form for **new** melted posts, (b) parse legacy keys for read/hydrate without auto-rewrite, (c) refuse creating a second pool when a write attempts an alias of an existing canonical key. **No E1 reopen. No migration in this revision.**

### 4.8 Mixed workspace / collisions

| Case | Behavior |
| --- | --- |
| Collision `lotId` in workspace | Reject create |
| Disabled trading asset | Eligibility reject |
| Mixed melted+manufactured | Separate identities; shared `inventory_gold` reconciles both with completeness |
| Manufactured intent via fineness hint | Keep B5 PB reject-before-`gold:` fallback |

---

## 5. Exact weight, fineness and quotation model (R1)

### 5.1 Precision (hard)

- Physical weights: ExactDecimal strings  
- Money: integer Toman (BigInt)  
- Wire: canonical decimal strings  
- **No** binary float  
- Mithqal→grams **once** (`4.6083`); never convert twice  

### 5.2 Symbols and dimensionally correct formula (hard)

| Symbol | Meaning | Type |
| --- | --- | --- |
| `N` | Actual alloy grams | ExactDecimal > 0 |
| `F` | Actual fineness (per-mille) | Integer 1…1000 |
| `F_ref` | Quotation reference fineness | Integer 1…1000 |
| `W_ref` | Exact reference quotation weight in grams | ExactDecimal > 0 |
| `Q` | Quotation amount in integer Toman per `W_ref` | BigInt > 0 |

**Exact consideration before money rounding:**

\[
C_{\mathrm{exact}} = \frac{N \times F \times Q}{F_{\mathrm{ref}} \times W_{\mathrm{ref}}}
\]

**Posted / preview money (single round):**  
`C_toman = round_half_up_toman(C_exact)`.

**Hard rules:**

1. Perform **one** money rounding only at the final `C_exact → C_toman` step.  
2. Display rounding of normalized weight (e.g. scale-12 `N×F/F_ref`) is **informational only** and must **never** be reused as the monetary pricing input.  
3. Physical mithqal conversion is independent of `(W_ref, Q, F_ref)`.  
4. **Negotiated consideration** (`agreedConsiderationToman`) is authoritative after accept; quotation preview is informational and may differ if the user overrides.

Quotation envelope fields: `Q`, `W_ref`, `F_ref`, `quoteCurrency=TOMAN`, `quoteSource`, `quotedAt`, `F`, `N`, `agreedConsiderationToman`, `roundingPolicyVersion`.

Hypothetical fixtures below are **not** approved Iranian market quotation conventions.

### 5.3 Independent quotation oracles (R1)

| # | Inputs | Exact `C_exact` | `C_toman` (half-up) |
| --- | --- | ---: | ---: |
| Q1 | `N=100`, `F=740`, `F_ref=750`, `W_ref=1`, `Q=3000000` | `296000000` | **296000000** |
| Q2 | Same trade; `W_ref=4.6083`, `Q=13824900` (hypothetical per physical mithqal-gram ref at 750) | `296000000` | **296000000** |
| Q3 | `N=2.5`, `F=250`, `F_ref=750`, `W_ref=1`, `Q=3` | `2.5` | **3** |
| Q3-neg | Premature: round scale-12 of `N×F/F_ref` then ×`Q` as money path | Forbidden | Must **not** yield **2** |
| Q4 | Missing / zero / negative `W_ref` or `Q` | — | **Reject** (fail closed) |
| Q5 | Invalid `F` / `F_ref` (0, >1000, nonnumeric, unknown) | — | **Reject** |
| Q6 | Contradictory quotation units (e.g. unit label mithqal but `W_ref` claims 1.000 g without conversion) | — | **Reject** |
| Q7 | Preview `C_toman=296000000` but user sets `agreedConsiderationToman=295000000` | Preview informational | Posted **295000000** |

Also preserve metal oracles: O1 mithqal→`4.6083` g; O2 pure `74` g; O3 equiv@750 `98.666666666667` g (display only).

---

## 6. Purchase, sale and settlement lifecycle

### 6.1 Separations (hard)

Trade agreement ≠ physical receive/delivery ≠ advance ≠ recognized AR/AP ≠ executory ≠ payment/collection ≠ gold-weight obligation ≠ returns/reversals.

- Payment does **not** prove delivery.  
- Delivery does **not** prove payment.  
- Gold-weight debt ≠ Toman debt.  
- Settling a `gold:740` obligation with `gold:750` quantity requires **explicit approved conversion** (§9) — never silent.

### 6.2 T02 independent oracle (must remain)

Purchase 100 g @ 750 for 1,000,000,000 Toman; opening cash 1B.

| Step | Owned gold | Cash | Carrying | Recognized AP | Executory Toman | Gold receive obl. |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Agreement only | 0 | 1B | 0 | 0 | 1B | 100 g |
| Deliver 40 g (control) | 40 | 1B | 400M | 400M | 600M | 60 g |
| Pay 300M | 40 | 700M | 400M | **100M** | **600M** | 60 g |
| Deliver 60 g | 100 | 700M | 1B | 700M | 0 | 0 |
| Pay 700M | 100 | 0 | 1B | 0 | 0 | 0 |

**No double-count:** After pay 300M on 40 g delivered, **recognized AP = 100M** and **executory undelivered consideration = 600M** are **different** liability concepts — reports must show both, never sum as “total AP 700M” without labeling.

Event types (existing engine): `tradeAgreement` → executory gold receive + executory Toman deliver; `delivery` with obligationId → inventory + recognize AP slice; `payablePayment` against recognized payable (and/or advance paths as in E1).

### 6.3 Scenario matrix (expected durable behavior)

| Scenario | Expected |
| --- | --- |
| Full cash buy/sell | Zero residual obligations; inventory/cost match |
| Fully deferred | Executory legs remain; no inventory until delivery |
| Partial receipt/delivery | Proportional recognition per E1 rules |
| Partial payment | Reduces recognized AP / AR only |
| Prepay before delivery | Advance; consume on recognition |
| Explicit allocation | Fingerprint + obligationId bind |
| Multiple obligations | No cross-settlement without link |
| Wrong asset/cashbox/person/workspace | Reject |
| Duplicate fulfilment | Idempotent / reject second effect |
| Over-delivery / overpayment | Reject |
| Disabled asset | Reject |
| Custody vs owned | Custody not COGS-eligible |
| Replay same payload | No second effect |
| Changed payload | Conflict / reject |

---

## 7. Financial-event and journal tables (T02 sketch)

| Event | Inventory | Cash | Cost layer | Obligations | Journals (roles) |
| --- | --- | --- | --- | --- | --- |
| `tradeAgreement` buy 100g/1B | — | — | — | +exec gold receive 100; +exec Toman deliver 1B | None (executory only) |
| `delivery` 40g | +40g owned | — | +400M carrying | −40 gold exec; −400M Toman exec; +400M recognized AP | Dr inventory_gold / Cr AP (recognized) per engine |
| `payablePayment` 300M | — | −300M | — | −300M recognized AP | Dr AP / Cr cash |
| … | … | … | … | … | Preserve E1 posting shapes |

Exact journal account IDs remain those of the canonical engine — **no second chart**.

---

## 8. WAC, transaction cost and gold-weight profit

### 8.1 Preserve E1-C2

Pool scope: **homogeneous melted** `gold:<fineness>` **workspace-wide** MWA (`ZarCostBasisLayer`).  
Do **not** silently invent location-specific WAC in E2-C without a separate ADR.

### 8.2 T04 independent oracle

| Step | Expected |
| --- | ---: |
| Buy 100 g / 1,000,000,000 | qty 100; carrying 1B |
| Buy 50 g / 600,000,000 | qty 150; carrying **1,600,000,000** |
| Sell 30 g / 390,000,000 | COGS **320,000,000**; GP **70,000,000** |
| Remaining | qty **120**; carrying **1,280,000,000** |

Also: final depletion residual, original-cost returns, no-cost → incomplete/reject (not zero profit claim).

### 8.3 Separated metrics (reporting)

| Metric | Definition stance |
| --- | --- |
| Accounting gross profit (Toman) | Revenue − COGS (existing) |
| Physical alloy qty | Owned grams by `gold:<F>` |
| Pure-metal equivalent | `pureGoldGrams` |
| 750-equivalent weight | `equivalentFinenessGrams` — **labeled** |
| Gold-weight profit | **Proposed** — requires explicit reference basis + owner/accountant approval before DEV claim |
| Net gold position | Owned ± gold obligations (separately identified) |
| Carrying value | MWA layers |
| Market value / unrealized | Existing market quote path; **unavailable ≠ 0** |

Do **not** redefine accounting profit as physical gold-weight gain. Do **not** use market quote as COGS.

---

## 9. Assay, conversion, melting and shortage (MLT-03 / TX-15)

**Design only. Not authorized to implement.**

| Kind | Financial effects? |
| --- | --- |
| **A. Display-only normalization** to ref fineness | **Never** stock/cost/journal |
| **B. New assay** (provenance) | Metadata only; no history rewrite |
| **C. Physical transformation** to new economic identity | Explicit linked movements + canonical event; reason, actor, dates, source/dest assets |
| **D. Genuine shortage / verified loss** | Explicit event; **policy-blocked** until owner/accountant choose expense vs capitalize vs other |

### 9.1 Mass conservation (pure metal) — mathematical oracles finalized

| Example | Alloy in | Pure in | Alloy out | Pure out | Pure delta |
| --- | ---: | ---: | ---: | ---: | ---: |
| No-loss 740→750 | 100 g @ 740 | **74** | **98.666666666667** g @ 750 (scale-12 display of `74×1000/750`) | **74** | **0** |
| Verified physical loss | 100 g @ 740 | **74** | **98** g @ 750 | **73.5** | **−0.5** |

Record physical alloy **and** pure-metal; treat scale-12 display residual **separately** from physical loss.

### 9.2 Cost handling

| Case | Stance |
| --- | --- |
| No-loss conversion 740→750 | Mathematical mass conservation above; cost **transfer** of full source carrying to destination — **proposed DEV** after C4 auth (not approved by this design alone) |
| Verified 0.5 g pure loss | Mass math finalized; **financial** loss expensing / capitalization / inventory write-down — **POLICY-BLOCKED** (not an approved financial oracle) |
| Rejected assay / processing costs | **POLICY-BLOCKED** alternatives only |

**Forbidden:** historical edit; manufactured↔melted reclass without authorized package; formal FX; implicit multi-asset netting; unsupported production conversion.

---

## 10. Five functional paths (screen/workflow specs — not Flutter)

### A. Home / dashboard
Owned weight by fineness; **labeled** 750-eq and pure; native person balances; unfulfilled trade obligations; pending assays; quote source/basis/timestamp; restricted P&L by permission. **Exclude** manufactured fields in melted-only mode.

### B. Cashbox / inventory
Lot id, physical weight, fineness, location, ownership, assay refs, carrying + historical availability honesty, physical/custody/owned views, mixed assets identifiable.

### C. Purchase
Person, enabled asset, weight/unit, fineness, quote basis, consideration; received qty; payment; obligations; assay uncertainty; preview of inventory/financial effects; fail-closed validation.

### D. Sale
Available owned at location; correct asset/fineness; consideration; delivery/collection; allocated historical COGS; remaining balance; original-return attribution.

### E. Reports
Existing `ZarReportingEngine` (+ capital/market helpers): native weights, WAC, purchases/sales, realized profit, gold-equivalent positions, carrying vs market, person balances, GL reconciliation, completeness. Reconcile owned melted **+** manufactured carrying to shared `inventory_gold` without hiding missing cost/ownership.

**Simple vs Professional:** same ledger/numbers; Simple = trader Persian terms + previews; Professional = obligations, GL, WAC, audit, cutoff/completeness. Mode/industry switch must not change figures, permissions, or posted history. **No** final visual acceptance; **GATE-06 open**.

---

## 11. Authorization, durability and cross-engine parity

Preserve for every eventual posting:

- Workspace isolation + authorization  
- Trading-asset eligibility (E2-A)  
- Local-first durability  
- Idempotency + fingerprint  
- One outbox row per fresh accepted accounting event  
- Atomic rollback; rejected ⇒ no effects  
- Real PocketBase authz  
- Exact snapshot hydration  
- Restart / restore / interrupted ack recovery (**B5 H2 pre / post-snapshot / post-committed**)  
- Period-lock  
- Immutable events + linked reversals  

**New fixture (design):** native gold obligation id survives HTTP sync + SQLite reopen (extend B5 compound pattern to melted `gold:*` when implementation authorized).

**Parity plan:** aggregate + identity-preserving semantic for new melted scenarios; negatives for identity, fineness, person, cashbox, dates, assay refs, quote basis, amounts, missing cost. **Do not** alter E1-C5 or B5 expected values.

---

## 12. Migration / legacy compatibility (R3)

| Topic | Assessment |
| --- | --- |
| Economic `gold:*` history | Keep byte-stable keys; **no** silent migrate / merge |
| Alias detection | Reads may flag `gold:0740` as ambiguous relative to `gold:740`; reconciliation plan = detect + report completeness gap; **owner decision** before any rewrite |
| Optional lot overlay | Additive when implementation authorized |
| Assay history | Append-only |
| Schema | **No migration in this design revision**; **no E1 reopen** |
| FeatureRegistry | Do **not** promote melted report readiness here |

---

## 13. Decision register

| Item | Class |
| --- | --- |
| One engine; no second ledger/outbox | **Hard invariant** |
| Economic id = `gold:<fineness>`; WAC by that key | **Hard invariant** |
| Physical lot ≠ WAC pool | **Hard invariant** |
| Unknown fineness fail-closed for posts | **Hard invariant** |
| Assay never rewrites posted history | **Hard invariant** |
| Display normalization never posts | **Hard invariant** |
| Mithqal 4.6083; exact/scale-12; integer Toman | **Hard invariant** |
| Preserve B5 H2 remap contracts | **Hard invariant** |
| Lot overlay + assay registry shape | **Proposed DEV** (needs impl auth) |
| Quotation formula `N×F×Q/(F_ref×W_ref)` + single money round | **Hard invariant** (R1) |
| Display scale-12 weight never feeds money path | **Hard invariant** (R1) |
| Lot overlay ≠ second stock ledger; conservation equation | **Hard invariant** (R2) |
| Assay append-only; declared≠assayed does not rewrite economy | **Hard invariant** (R2) |
| Conditional trading when assayed ≠ economic key | **POLICY-BLOCKED** until E1/owner policy |
| New posts use canonical `gold:<no-leading-zero>` | **Proposed DEV** (R3) |
| Historical alias merge (`0740`→`740`) | **Owner decision**; no silent merge |
| Quote envelope fields | **Proposed DEV** |
| No-loss conversion cost transfer | **Proposed DEV** after slice auth |
| Loss expensing vs capitalize | **Accountant + owner** (**POLICY-BLOCKED** financial oracle) |
| مظنه market convention details beyond SoT | **Owner / specialist** (fixtures ≠ market approval) |
| Gold-weight profit formal definition | **Owner / accountant** |
| Location-specific WAC | **Deferred** (ADR) |
| TX-16 multi-asset netting | **Deferred / policy** |
| RPT-14; PB industry config E3 | **Deferred / excluded** |
| Visual GATE-06 | **Open** |

---

## 14. Proposed implementation slices (proposal only)

| Slice | Primary IDs | Focus | Expected tests (when authorized) | Dependencies | Exclusions | Gate |
| --- | --- | --- | --- | --- | --- | --- |
| **C1** | MLT-02 | Lot + assay provenance foundation (no financial policy change) | Lot CRUD fail-closed; assay append-only; unknown fineness reject | E2-A; E2-B5 frozen | Conversion; UI acceptance | Separate impl auth |
| **C2** | MLT-02, ACC-14 | Exact weight + quotation contract | O1–O7 oracles; no double convert | C1 or parallel if quote-only | Melting | Separate |
| **C3** | MLT-01/04, ACC-15…17 | Purchase/sale/settlement on existing WAC | T02/T04; obligation negatives | C2; E1 engine | TX-15 loss | Separate |
| **C4** | MLT-03, TX-15 | Bounded transformation/shortage | Pure-metal conservation; display-only no posts | C3 + **policy ADR** | Policy selection without approval | **Policy + impl auth** |
| **C5** | MLT-01, ACC-22…24 | Five-path integration, reports, parity, durable gold-obligation recovery | Negatives; PB/Dart parity; H2-style remap for gold | C3 (C4 if authorized) | RPT-14; E3; readiness promo | Separate |

**Justification for this sequence:** economic WAC and T02/T04 already exist — prioritize provenance (C1) and quote honesty (C2) before UX/report packaging (C5); keep transformation (C4) behind policy because TX-15/MLT-03 are PLANNED and loss treatment is undecided. C1–C5 remain **separately authorized** future slices.

---

## 16. Independent melted-gold fixture matrix (R4)

**Preserve T02 (§6.2) and T04 (§8.2) unchanged.**  
Below fixtures are design oracles for future authorized tests. **POLICY-BLOCKED** rows are not approved financial oracles.

### F1 — Two lots, one homogeneous pool, partial sale

Workspace W; asset `gold:750`; opening cash irrelevant.

| Step | Events | Outbox Δ | Lot A rem | Lot B rem | Pool qty | Pool carrying | Journals (Toman) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Receive bind lot A 60 g cost 600000000 | 1 `delivery` (or compound agree+deliver per planner) | +1 per fresh event | **60** | 0 | **60** | **600000000** | Dr inventory_gold 600000000 / Cr AP or cash per path |
| Receive bind lot B 40 g cost 400000000 | +1 | +1 | 60 | **40** | **100** | **1000000000** | Dr inventory_gold 400000000 |
| Sell+deliver 30 g from lot A @ 390000000 | `tradeAgreement`+`delivery` (+ collection if cash) | +1 each fresh | **30** | 40 | **70** | **700000000** | Dr COGS **300000000** / Cr inventory; Dr AR or cash **390000000** / Cr revenue **390000000**; GP **90000000** |

Replay same delivery payload → **+0** events, **+0** outbox, lots unchanged.

### F2 — Distinct 740 vs 750 pools

| Step | `gold:740` qty/carry | `gold:750` qty/carry |
| --- | ---: | ---: |
| Buy 100 g @740 / 1000000000 | **100** / **1000000000** | 0 / 0 |
| Buy 50 g @750 / 600000000 | 100 / 1000000000 | **50** / **600000000** |
| Sell+deliver 30 g from `gold:750` @ revenue 390000000 | 100 / 1000000000 | **20** / **240000000**; COGS **360000000**; GP **30000000** |

Cross-pool depletion attempt (deliver `gold:740` obligation using `gold:750` qty) → **Reject**; inventories unchanged; outbox **+0**.

### F3 — Pending assay then differing confirmed fineness

| Step | Lot meta | Economic key | Inventory/journals |
| --- | --- | --- | --- |
| Create lot L1 10 g declared 750, assay `pending` | assayStatus=`pending` | `gold:750` | No journal from assay alone; events **0**; outbox **0** |
| Confirm assayedFineness=740 | append confirmed; assayed=740 | **still `gold:750`** | Journals **0**; carrying unchanged |
| Silent reclass to `gold:740` | — | — | **Reject** |
| Sale COGS treating pending/conditional as confirmed when policy absent | — | — | **POLICY-BLOCKED** (not approved) |

### F4 — Partial sale, recognized AR, partial collection

Opening: owned `gold:750` **100** g carrying **1000000000**; cash **0** (or ignore).

| Step | Events | Outbox | Owned g | Carrying | AR | Cash | Revenue | COGS | GP |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Agree sell 30 g @ 390000000 | 1 | +1 | 100 | 1000000000 | 0 | — | 0 | 0 | 0 |
| Deliver 30 g | 1 | +1 | **70** | **700000000** | **390000000** | — | **390000000** | **300000000** | **90000000** |
| Collect 150000000 | 1 | +1 | 70 | 700000000 | **240000000** | **+150000000** | 390000000 | 300000000 | 90000000 |

### F5 — Native gold-weight obligation

| Step | Gold deliver obl (`gold:740`) | Toman AR | Notes |
| --- | ---: | ---: | --- |
| Agree sell 50 g `gold:740` @ 500000000 | **50** | 0 executory receive 500000000 | Events 1; outbox +1 |
| Deliver 20 g `gold:740` | **30** | recognize AR **200000000** | Events +1; outbox +1; owned −20 on `gold:740` |
| Attempt fulfil 10 g as `gold:750` | 30 unchanged | AR unchanged | **Reject**; outbox +0 |
| Implicit convert gold obl → Toman | — | — | **Reject** |

### F6 — Original-cost return + final WAC depletion

After T04 end state: qty **120**, carrying **1280000000**.

| Step | Qty | Carrying | COGS / notes |
| --- | ---: | ---: | --- |
| Sale return 30 g original cost | **150** | **1600000000** | Restore carrying **320000000** (original COGS); revenue reversal per E1-C3 literals when wired |
| Sell remaining 150 g final exit | **0** | **0** | COGS **1600000000** exactly; residual carrying **0** |

### F7 — Display-only normalization

Compute display equiv of 100 g @740 → 750 = `98.666666666667`.  

| Metric | Expected |
| --- | ---: |
| Accounting events | **0** |
| Outbox | **0** |
| Inventory movements | **0** |
| Journals | **0** |
| Lot remaining | unchanged |

### F8 — No-loss transformation vs verified loss

| Case | Alloy/pure | Events (when C4 authorized) | Financial cost treatment |
| --- | --- | --- | --- |
| No-loss | in 100@740 (pure 74) → out **98.666666666667**@750 (pure 74) | 1 transformation event; outbox +1; source qty 0; dest qty as out | Carrying transfer **proposed DEV** (full source carrying → dest) — not auto-approved |
| Verified loss | out **98**@750 (pure 73.5); pure loss **0.5** | 1 event recording physical+pure loss | **POLICY-BLOCKED** (expense vs capitalize vs write-down not selected) |

### F9 — Real-HTTP compound + SQLite reopen + interrupt recovery

Compound melted purchase: agreement + delivery 100 g `gold:750` + payment full consideration **1000000000**.

| Checkpoint | Server accounting events | Pending outbox | Local obligations after remap | Owned g / carrying |
| --- | ---: | ---: | ---: | ---: |
| After local accept (pre-sync) | 0 on server | **3** (one per fresh event) | 0 residual gold/Toman obl if fully settled | **100** / **1000000000** |
| After successful HTTP sync + ack | **3** | **0** | durable ids remapped (B5 H2 contracts) | 100 / 1000000000 |
| SQLite reopen | 3 | 0 | same | 100 / 1000000000 |
| Replay identical payloads | 3 | 0 | same | 100 / 1000000000 |
| Interrupt mid-ack then recover | 3 | 0 (no duplicate) | remapCorrelation / prior id retained | 100 / 1000000000 |

### F10 — Negative controls (each: reject; durable state unchanged; outbox +0)

| Control | Expected |
| --- | --- |
| Wrong lotId allocation | Reject; lot remaining unchanged |
| Wrong workspace | Reject |
| Duplicate lot allocation of same grams | Reject |
| Invalid assay (empty fineness, status skip) | Reject |
| Changed quote basis on replay (Q or W_ref or F_ref) | Conflict/reject; no second effect |
| Over-delivery | Reject |
| Overpayment | Reject |
| Missing cost evidence on sale | Incomplete/reject; **not** GP 0 claim |

---

## 15. Explicit non-claims

- ≠ product acceptance; ≠ readiness promotion  
- ≠ implementation authorization  
- ≠ Flutter screens / GATE-06 closure  
- ≠ RPT-14; ≠ E3 PB industry config  
- ≠ reopen E1 or E2-A/B1–B5 without integrity defect  
- ≠ E2-D…H  
- ≠ merge / force-push / production / release  
- ≠ invent market prices, tax law, or agent verification  
- ≠ approve Iranian market مظنه conventions via hypothetical fixtures  
- ≠ select loss-accounting policy  

**Final stop:**

**E2-C — DESIGN PROPOSED — NOT ACCEPTED — PENDING INDEPENDENT DESIGN REVIEW**

**Implementation is NOT AUTHORIZED.**
