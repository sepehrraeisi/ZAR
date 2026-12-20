# E2-C — Melted Gold Design Contract

**Status:** **E2-C — DESIGN ACCEPTED — DEV SCOPE ONLY**  
**Independent design acceptance HEAD (exact):** `2acd182a71ca0fa5a2e110e94428639b17f6e9e8`  
**Limitations:** ≠ product acceptance; ≠ C1–C5 implementation authorization; ≠ readiness promotion; InitialStatus unchanged.  
**Implementation:** Design acceptance ≠ C4–C5 authorization. **E2-C1** **ACCEPTED — DEV SCOPE ONLY** (frozen eng `f1e02ec2a1929ef35a786e4f0d1929a3e49c5cfe`; Draft [#205](https://github.com/sepehrraeisi/ZAR/pull/205)). **E2-C2** **ACCEPTED — DEV SCOPE ONLY** (frozen eng `0d054fba7e4deb76fecb0a13e4b45ba61c02d638`; review `6422767391`; Draft [#206](https://github.com/sepehrraeisi/ZAR/pull/206); evidence `E2C2-EXACT-WEIGHT-QUOTATION-EVIDENCE-2026-12-18.md`). **E2-C3** **ACCEPTED — DEV SCOPE ONLY** (frozen eng `215943626209c6d624f2ee98d7c9bf4a1225faf1`; review `6429365878`; docs boundary `9ef83621d3ef023b005033e50948c963b5ac8088`; Draft [#210](https://github.com/sepehrraeisi/ZAR/pull/210); evidence `E2C3-MELTED-PURCHASE-SALE-LOT-BINDING-EVIDENCE-2026-12-19.md`). **E2-C4** **DESIGN ACCEPTED — DEV SCOPE ONLY**; **owner no-loss candidate scope confirmed** (`7884664291`); **partial owner-transmitted accountant feedback recorded** (`7895483482`); **owner confirmed research-based DEV policy path** (`7895609274`) (reviewed design HEAD `7dd34ffec12a55cc35df0e3166b552babdb9e700`; review `6429515607`; reviewed unaccepted amendment HEAD `8f1eee10f591cab8eb247d02b1a10df9d30f5825`; review `6432855199` NOT ACCEPTED; accepted `v0.2` amendment HEAD `e4a3ba9a67517baaedab6fce6bf9daeb8d95772b`; review `6432882886` ACCEPTED — DEV/LAB POLICY GOVERNANCE ONLY; Draft [#211](https://github.com/sepehrraeisi/ZAR/pull/211); ADR `E2C4-MELTING-TRANSFORMATION-LOSS-POLICY-ADR-2026-12-20.md`; accountant package `E2C4-NO-LOSS-TRANSFORMATION-ACCOUNTANT-POLICY-DECISION-2026-12-20.md`; recording `E2C4-ACCOUNTANT-FEEDBACK-AND-RESEARCH-RECONCILIATION-2026-12-21.md`; accepted amendment `E2C4-RESEARCH-BASED-DEV-POLICY-GOVERNANCE-AMENDMENT-2026-12-21.md` / `C4-NOLOSS-DEV-GOV-v0.2`; independently authenticated specialist approval + implementation unauthorized; waiting for separate owner implementation authorization; D6/D7/D8 blocked; integer Toman preserved). **MLT-01/02/04 partial.**  
**Draft PR:** [#204](https://github.com/sepehrraeisi/ZAR/pull/204) — Draft/unmerged (design acceptance ≠ merge)

### Review disposition trail

| Reviewed HEAD | Disposition |
| --- | --- |
| `4d2cec52f139ab02a8e1f12c6767f7a07cbd97f5` | DESIGN NOT ACCEPTED — FOUR TARGETED REFINEMENTS ONLY |
| `83bd444601c4c64b949a7e594be75b294f0d823a` | R1 **ACCEPTED**; final R2/R3/R4 corrections required |
| `2acd182a71ca0fa5a2e110e94428639b17f6e9e8` | **DESIGN ACCEPTED — DEV SCOPE ONLY** (R1–R4 accepted at design-contract level) |

**Do not reopen R1–R4** without a demonstrated integrity defect.

**Primary IDs:** MLT-01, MLT-02, MLT-03, MLT-04  
**Coordination (not closure):** ACC-12…19, ACC-22…24, TX-15, TX-16, PRD-04/08/09/10/11, MIX-01, relevant RPT/CAP  
**Explicitly outside / still open:** **RPT-14**; ACC-20/21; GATE-05/06 product; P6-I1; shared PocketBase industry config (**E3**); deferred loss/conditional-trading policies

### Residual-by-residual closure

| ID | Status |
| --- | --- |
| **R1** Quotation + exact rounding | **ACCEPTED** (design) — do not reopen |
| **R2** Lot lifecycle consistency | **ACCEPTED** (design) — do not reopen |
| **R3** Canonical fineness compatibility | **ACCEPTED** (design) — do not reopen |
| **R4** Fixture oracle strength (F1/F4/F8/F9) | **ACCEPTED** (design) — do not reopen; T02/T04/E1-C5/B5 unchanged |

### Independent verification recorded at acceptance (reviewed tip `2acd182…`)

| Evidence | Result |
| --- | --- |
| Five required CI checks | SUCCESS |
| Phase A2 | [50317411318](https://github.com/sepehrraeisi/ZAR/actions/runs/50317411318) |
| Supply Chain | [50317411365](https://github.com/sepehrraeisi/ZAR/actions/runs/50317411365) |
| Raw Flutter CI | **925 PASS / 0 FAIL / 1 SKIP** |
| E1-C5 PB/cross aggregate + semantic | **34/34** |
| Web release | SUCCESS |
| Diff vs accepted B5 | documentation only |
| Requirement register / InitialStatus | unchanged (153 IDs) |
| R1, T02, T04 | unchanged |
| Frozen B5 engineering | `e7ffd9474bdab27fa5bb3e6eea3b312fe1fd0e6a` |
| Accepted B5 documentation | `af47819cdaf432a40bb8f2c7fdf5e475d7c1e1bb` |

**ECC:** FALLBACK. No invented agent execution.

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

### 4.3 C1 vs C3 quantity authority (hard)

| Slice | Quantity meaning | Authority |
| --- | --- | --- |
| **C1** | Observational / provenance grams on a lot row (documentation of physical hold intent) | **Non-authoritative** for inventory, COGS, WAC, obligations |
| **C3** | Movement-bound `remaining` grams linked to canonical event/movement ids | **Authoritative** lot remaining; must conserve with ledger |

**Hard:** Do **not** sum C1 observational grams into the inventory equation alongside C3 remaining or legacy unattributed stock (no double-count). Until C3 bind is authorized, inventory authority remains the canonical quantity ledger alone; C1 lots are disclosed separately as provenance overlays.

| Slice | May store / do | Must **not** do |
| --- | --- | --- |
| **C1** | Lot registry; assay append-only; declared/assayed; location/ownership metadata; disclose unattributed qty | Bind lots to COGS/WAC; mutate journals; count C1 grams as owned inventory; promote conditional stock |
| **C3** | Allocate lot remaining against canonical movements; enforce conservation with inventory | Second stock ledger; silent reprice; merge fineness aliases |

### 4.4 Lot lifecycle vs canonical events (R2)

| Lifecycle step | C3 lot overlay (when authorized) | Canonical engine |
| --- | --- | --- |
| Receive (full) | Create/increase **movement-bound** remaining; bind `delivery` eventId | `delivery` on gold receive obligation |
| Partial receive | +partial grams only on bound lot | Same grams off gold receive obligation |
| Allocation / partial sale | Explicit lotId + grams ≤ remaining; reduce remaining | Sale `delivery` + **pool** WAC COGS (not lot-unit cost) |
| Full depletion | Remaining `0`; history immutable | — |
| `saleReturn` | **Increase** owned lot remaining (restore to original lotId when bound); pool restoring original COGS | Canonical `saleReturn`; original event linkage; E1 return valuation / WAC rules |
| `purchaseReturn` | **Decrease** owned lot remaining (return goods to counterparty); pool reduces carrying by original attributed cost | Canonical `purchaseReturn`; original event linkage; E1 return valuation / WAC rules |
| Custody | `ownership=custody`; not COGS-eligible | Custody control qty; owned inventory unchanged |
| Cashbox transfer | See §4.4.1 | No new WAC pool |

**Conservation (C3 authoritative only):**  
`sum(C3_lot.remaining where owned ∧ economicAssetKey=K) + disclosedLegacyUnattributed(K) = authoritative owned inventory(K)`.  
C1 observational grams are **excluded** from the left-hand sum. Negative remaining → reject. Duplicate allocation → reject. No second independently mutable stock ledger.

#### 4.4.1 Partial cashbox transfer (explicit deferral)

**Deferred** for E2-C design closure: partial transfer of one lot across cashboxes is **not** specified as an authorized DEV behavior in this package.

When a later package authorizes it, it must use **one** of:

1. Explicit location allocations (same `lotId`, multiple location legs summing to remaining), or  
2. Lineage-preserving lot splits (`derivedFromLotId` / child lotIds; grams conserved).

Until then: only **whole-lot** cashbox relocation (entire remaining qty, same `lotId`, change `cashboxId`) may be proposed under separate authorization — still **no** new WAC pool.

**Durability:** Restart/restore/hydration reloads C1 provenance + (when present) C3 remaining and assay history from authoritative snapshot; idempotent retry → **+0** lot delta. C3 bind + journals commit atomically with the accounting event (+1 pending outbox per fresh accepted AccountingEvent).

### 4.5 Assay state machine (R2)

| From → To | Allowed? | Effect |
| --- | --- | --- |
| (none) → `pending` | Yes | Append observation |
| `pending` → `confirmed` | Yes | Append; set `assayedFineness`; **no** economic key / journal change |
| `pending` → `rejected` | Yes | Append rejection |
| `confirmed` → `superseded` | Yes | Append; prior confirmed retained |
| In-place rewrite of prior assay | **No** | Append-only |
| Confirmed assay alone → change WAC / reopen COGS | **No** | Needs §9 + policy |

#### Declared 750, later assayed 740 (explicit)

| Aspect | Rule |
| --- | --- |
| Append-only | Confirmed assay row assayedFineness=740 |
| Historical postings | Journals / cost layers / obligations on `gold:750` **unchanged** |
| Economic key on lot | Remains `gold:750` until explicit transformation |
| Fresh unsafe COGS | While confirmed assay ≠ economic fineness remains **unresolved**, **reject** new sale COGS allocation against that lot/qty (fail closed). Preserve historical postings and **authorized reversal** paths only |
| Conditional-trading recognition | **POLICY-BLOCKED** unless an approved E1 policy exists — not invented here |
| Reclass 750→740 | Explicit §9 transformation + owner/accountant approval |

Do **not** silently reprice, reclassify, overwrite, or release unresolved mismatch inventory into fresh COGS.

### 4.6 Legacy unattributed quantity

Pre-lot inventory on `gold:<F>` remains valid. With C3 lots:  
`sum(C3 remaining) + legacyUnattributed = inventoryOwned`.  
C1-only observational grams are disclosed separately and **must not** be added again into `legacyUnattributed` or inventory. Missing attribution → completeness incomplete; **not** zero.

### 4.7 Canonical fineness identity (R3) — compatible with existing validators

**Existing accepted validation contract (do not modify in this design):** Dart `_parseFineness` / PocketBase melted metal checks use **`^\d{3,4}$`** with numeric range **1…1000**. This design **must not** reopen E1, change validators, migrate keys, or silently merge aliases.

**Deterministic compatible canonical form for NEW melted identities:**

`gold:` + fineness rendered as a **decimal integer in `[1,1000]` using the minimum width that satisfies `^\d{3,4}$`**:

| Numeric fineness | Canonical key | Digits |
| ---: | --- | ---: |
| 1 | `gold:001` | 3 (left zero-pad) |
| 75 | `gold:075` | 3 (left zero-pad) |
| 99 | `gold:099` | 3 |
| 100 | `gold:100` | 3 |
| 740 | `gold:740` | 3 |
| 750 | `gold:750` | 3 |
| 1000 | `gold:1000` | 4 |

| Key / input | Handling |
| --- | --- |
| `gold:740` | Canonical |
| `gold:0740` | **4-digit alias of numeric 740** — **not** the canonical write form for new posts (**reject new writes** that would create this key). If already persisted historically: preserve **byte-for-byte**; detect as ambiguous vs `gold:740`; **no** automatic alias merge / silent migration |
| `gold:001` / `gold:075` | Canonical for values &lt; 100 |
| `gold:1` / `gold:75` | Fail existing `^\d{3,4}$` — reject (not writable under current validators) |
| `gold:1000` | Canonical |
| `gold:000` | Invalid (0) — reject |
| `gold:unknown` | Non-digit suffix — fail closed for cost/COGS/financial receive |
| Malformed / nonnumeric | Reject |

**Compatibility plan:** New posts emit only the table above. Historical keys remain byte-stable on read/hydrate. Alias pairs (e.g. `gold:0740` vs `gold:740`) are **detected and reported**; owner-approved reconciliation is required before any rewrite — **out of this design package**. **No validator modification in this revision.**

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
| New posts use compatible `^\d{3,4}$` canonical pad (`gold:075`, `gold:740`, `gold:1000`) | **Hard invariant** (R3 correction) |
| Historical keys byte-stable; no auto alias merge / no validator change | **Hard invariant** (R3) |
| `saleReturn` increases owned qty; `purchaseReturn` decreases | **Hard invariant** (R2) |
| C1 observational ≠ C3 authoritative remaining (no double-count) | **Hard invariant** (R2) |
| Partial cashbox transfer | **Deferred** |
| Unresolved assay≠economic fineness → reject fresh COGS | **Hard invariant** (R2) |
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

**Deterministic path (only):** full cash purchase per lot (`tradeAgreement` → `delivery` → `payablePayment`), then credit sale (`tradeAgreement` → `delivery`) with **no** collection. Asset `gold:750`. Opening cash **1000000000**. C3 lot bind authorized for this oracle.

| Step | Events (exact) | Outbox Δ | Lot A | Lot B | Pool qty | Pool carrying | Obligations after step | Journals (balanced Toman) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| Buy A agree 60 g / 540000000 | 1 | +1 | — | — | 0 | 0 | gold recv **60**; toman deliver exec **540000000** | none |
| Buy A deliver 60 g → lot A | 1 | +1 | **60** | 0 | **60** | **540000000** | gold recv 0; AP recognized **540000000** | Dr inventory_gold **540000000** / Cr AP **540000000** |
| Buy A pay 540000000 | 1 | +1 | 60 | 0 | 60 | 540000000 | AP **0** | Dr AP **540000000** / Cr cash **540000000** |
| Buy B agree 40 g / 460000000 | 1 | +1 | 60 | — | 60 | 540000000 | gold recv **40**; toman exec **460000000** | none |
| Buy B deliver 40 g → lot B | 1 | +1 | 60 | **40** | **100** | **1000000000** | gold recv 0; AP **460000000** | Dr inventory_gold **460000000** / Cr AP **460000000** |
| Buy B pay 460000000 | 1 | +1 | 60 | 40 | 100 | 1000000000 | AP **0**; cash **0** | Dr AP **460000000** / Cr cash **460000000** |
| Sell agree 30 g / 390000000 | 1 | +1 | 60 | 40 | 100 | 1000000000 | gold deliver exec **30**; toman recv exec **390000000** | none |
| Sell deliver 30 g from lot A | 1 | +1 | **30** | 40 | **70** | **700000000** | gold deliver **0**; AR recognized **390000000** | Dr COGS **300000000** / Cr inventory_gold **300000000**; Dr AR **390000000** / Cr revenue **390000000** |

**Totals:** events **8**; pending outbox after accepts **+8** then **0** after sync/ack. GP **90000000**. Replay any step payload → **+0** events/outbox; state unchanged.

**Explicit negative:** asserting lot-specific COGS **270000000** (= 30/60 × 540000000) → **FAIL** / reject as incorrect oracle. Pooled WAC COGS must be **300000000**.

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

### F4 — Partial delivery on larger agreement + partial collection

Opening: owned `gold:750` **100** g; carrying **1000000000**; cash **0**.

**Deterministic path:** `tradeAgreement` sell **60** g for **780000000** → `delivery` **30** g → `receivableCollection` **150000000**.

| After step | Events cum. | Outbox Δ cum. | Owned g | Carrying | Gold deliver obl | Executory Toman recv | Recognized AR | Cash | Revenue | COGS | GP |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Agree 60 g / 780000000 | 1 | +1 | 100 | 1000000000 | **60** | **780000000** | 0 | 0 | 0 | 0 | 0 |
| Deliver 30 g | 2 | +2 | **70** | **700000000** | **30** | **390000000** | **390000000** | 0 | **390000000** | **300000000** | **90000000** |
| Collect 150000000 | 3 | +3 | 70 | 700000000 | **30** | **390000000** | **240000000** | **150000000** | 390000000 | 300000000 | 90000000 |

Journals on deliver: Dr COGS **300000000** / Cr inventory **300000000**; Dr AR **390000000** / Cr revenue **390000000**.  
Collect: Dr cash **150000000** / Cr AR **150000000**.  
Replay → **+0**; no double-count of executory **390000000** with recognized AR **240000000**.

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

### F8 — Display normalization vs exact no-loss vs verified loss

| Case | Alloy / pure | Movements / journals / outbox | Notes |
| --- | --- | ---: | --- |
| **Display-only** (preserve) | 100 g @740 → labeled equiv @750 **`98.666666666667`** (scale-12); pure **74** | events **0**; outbox **0**; movements **0**; journals **0** | Must **not** become physical movement qty |
| **Exact no-loss transformation** | **75** g @740 → **74** g @750; pure **55.5** both sides | When C4 authorized: **1** transformation event; outbox **+1**; source −75; dest +74 | Mass conservation math finalized; cost transfer still **proposed DEV** (not auto-approved) |
| **Verified physical loss** | e.g. 100 g @740 (pure 74) → 98 g @750 (pure 73.5); pure loss **0.5** | Physical+pure loss recordable as design intent | **Financial** loss treatment **POLICY-BLOCKED** (not an approved financial oracle) |

### F9 — Real-HTTP compound + H2-style recovery checkpoints

**Design-level recovery oracle — ACCEPTED as design only.** Before any future implementation of F9, require distinct **executable** fault-injection witnesses, intermediate outbox assertions, dependency ordering, and canonical native-gold obligation identity verification. **These tests are not implemented or executed by this design acceptance.**

**Deterministic compound (4 fresh events):**  
1. `tradeAgreement` buy 100 g `gold:750` / **1000000000**  
2. `delivery` 100 g (full receive)  
3. `payablePayment` **1000000000**  
4. `tradeAgreement` sell 10 g `gold:750` / **100000000** (leaves native gold deliver obligation **10** g + toman receive exec **100000000**)

After local accept (pre-sync): server events **0**; pending outbox **4**; owned **100** / carrying **1000000000**; cash **0**; gold deliver obl **10** (local id `L-gold-obl`).

| Checkpoint | Server events | Pending outbox | Gold deliver obl remaining | Obl identity | Owned / carrying / cash / exec Toman | Duplicate effects |
| --- | ---: | ---: | ---: | --- | --- | --- |
| **Interrupted acknowledgement** (posted on server; local ack incomplete → recover) | **4** | **0** | **10** | Remap to server id; `remapCorrelation` / `localObligationIdPrior` retained | 100 / 1000000000 / 0 / **100000000** | **0** |
| **Durable pre-snapshot recovery** | **4** | **0** | **10** | Stable after remap | same | **0** |
| **Post-snapshot recovery** (authoritative hydrate) | **4** | **0** | **10** | Same server id; fingerprint match | same | **0** |
| **Post-committed-remap recovery** | **4** | **0** | **10** | Already-authoritative via prior+fp+fulfilment (B5 H2 contract) | same | **0** |
| SQLite reopen after any above | **4** | **0** | **10** | Unchanged | same | **0** |
| Replay identical 4 payloads | **4** | **0** | **10** | Unchanged | same | **0** |

Preserve accepted B5 H2 pre-snapshot / post-snapshot / post-committed remap contracts; extend to native melted `gold:*` obligation identity survival.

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

**E2-C — DESIGN ACCEPTED — DEV SCOPE ONLY**

**E2-C1 — ACCEPTED — DEV SCOPE ONLY** (frozen eng `f1e02ec…`; review `6416591210`).  
**E2-C2 — ACCEPTED — DEV SCOPE ONLY** (frozen eng `0d054fb…`; review `6422767391`). **MLT-02 partial.**  
**E2-C3 — ACCEPTED — DEV SCOPE ONLY** (frozen eng `2159436…`; review `6429365878`). **MLT-01/02/04 partial.**  
**E2-C4 — DESIGN ACCEPTED — DEV SCOPE ONLY** (reviewed design HEAD `7dd34ff…`; review `6429515607`). Owner no-loss candidate scope confirmed (`7884664291`). Partial owner-transmitted accountant feedback recorded (`7895483482`). Owner confirmed research-based DEV policy path (`7895609274`). Research-based DEV policy governance accepted — DEV/LAB scope only (`6432882886` @ `e4a3ba9…`).  
**STOP: E2-C4 — RESEARCH-BASED DEV POLICY GOVERNANCE ACCEPTED — DEV/LAB SCOPE ONLY — WAITING FOR SEPARATE OWNER IMPLEMENTATION AUTHORIZATION.**

**Implementation is NOT AUTHORIZED** by this design acceptance alone.
