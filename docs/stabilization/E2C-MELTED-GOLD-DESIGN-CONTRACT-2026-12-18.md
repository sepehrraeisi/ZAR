# E2-C — Melted Gold Design Contract

**Status:** **E2-C — DESIGN PROPOSED — NOT ACCEPTED — PENDING INDEPENDENT DESIGN REVIEW**  
**Authorization:** Owner-authorized **DESIGN ONLY** (2026-12-18).  
**Implementation:** **NOT AUTHORIZED.** No Flutter UI, migrations, financial-engine changes, FeatureRegistry readiness promotion, production, merge, or E2-D…H.

**Primary IDs:** MLT-01, MLT-02, MLT-03, MLT-04  
**Coordination (not closure):** ACC-12…19, ACC-22…24, TX-15, TX-16, PRD-04/08/09/10/11, MIX-01, relevant RPT/CAP  
**Explicitly outside:** **RPT-14**; ACC-20/21; GATE-05/06 product; P6-I1; shared PocketBase industry config (**E3**)

---

## 1. Exact baseline SHAs

| Role | Exact SHA / ref |
| --- | --- |
| **E2-B5 accepted engineering (frozen)** | `e7ffd9474bdab27fa5bb3e6eea3b312fe1fd0e6a` |
| **E2-B5 final accepted documentation HEAD** | `af47819cdaf432a40bb8f2c7fdf5e475d7c1e1bb` |
| Design branch base | `af47819…` (stacked; does **not** modify B5 branch history) |
| Draft PR #203 (B5) | Draft/unmerged — do not rewrite |
| Independent B5 verification | 925 Flutter PASS / 0 FAIL / 1 SKIP; E1-C5 34/34; manufactured 13/13; negatives 6/6 |

**ECC:** FALLBACK unless independently evidenced. No invented agent execution.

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
| **1. Economic asset identity** | `gold:<fineness>` (3–4 digit per-mille) | Unchanged historical key; WAC and obligation asset key |
| **2. Homogeneous WAC cost pool** | One MWA layer per `(workspaceId, gold:<fineness>)` | **Not** per physical lot; **not** per cashbox (current engine is workspace-wide) |
| **3. Physical lot / piece identity** | Proposed durable `mlot:<lotId>` (or opaque lotId) | Metadata + custody qty; **never** a second ledger engine |
| **4. Assay / purity provenance** | Assay record linked to lot (and optionally economic fineness) | Pending vs confirmed; append-only history |
| **5. Ownership / location** | `owned` \| `custody` + `cashboxId` / location | Same semantics as manufactured ownership |

**Coexistence rule:** Physical lots may reference economic identity `gold:740` without creating `gold:lot:…` WAC pools. Moving a lot between cashboxes does not create a new WAC pool. Changing assayed fineness does **not** silently rewrite historical `gold:740` postings.

### 4.2 Proposed lot / assay fields

| Field | Required for financial post? | Notes |
| --- | --- | --- |
| `lotId` | Required when lot-tracked receive/hold | Opaque; no `:` |
| `economicAssetKey` | Required | Must be `gold:<digits>` |
| `physicalAlloyGrams` | Required for physical hold | Exact decimal string |
| `declaredFineness` | Required for economic post | Digits; **never** invent 750 for unknown |
| `assayedFineness` | Optional until confirmed | Confirmed assay may **differ** from declared |
| `assayCode` / انگ | Optional market docs | Documentation |
| `assayLab` / source | Optional | Documentation |
| `assayAt` | Required if assay confirmed | UTC |
| `assayStatus` | Required if assay present | `pending` \| `confirmed` \| `rejected` |
| `ownership` | Required | `owned` \| `custody` |
| `cashboxId` / location | Required for physical hold | |
| `derivedFromLotId` / `originalLotId` | Optional | Transformation lineage |
| `effectiveAt` / `createdAt` | Required on posts | ACC-18 |
| `actorId` | Required on posts | Audit |

**Unknown fineness:** `gold:unknown` must **fail closed** for inventory cost recognition and sale COGS (align PB digit validation). UI may capture “عیار نامشخص” as **non-posting** draft only.

**New assay:** Append provenance; may mark lot `assayedFineness`; **must not** mutate prior journals, cost layers, or obligation asset keys. If a **transformation** to a new economic fineness is required, that is §9 (explicit event), not an assay overwrite.

### 4.3 Legacy / collisions / mixed workspace

| Case | Behavior |
| --- | --- |
| Legacy rows `gold:750` | Remain economic identity; lots optional overlay |
| Collision `lotId` | Reject create |
| Disabled trading asset | Eligibility reject (E2-A) |
| Malformed `gold:abc` | Fail closed |
| Mixed melted+manufactured | Separate identities; shared `inventory_gold` GL must reconcile **both** with completeness |
| Manufactured intent via fineness hint | Keep B5 PB reject-before-`gold:` fallback |

---

## 5. Exact weight, fineness and quotation model

### 5.1 Precision (hard)

- Physical weights: ExactDecimal strings  
- Money: integer Toman (BigInt)  
- Wire: canonical decimal strings  
- **No** binary float  
- Mithqal→grams **once** (`4.6083`); never convert twice  

### 5.2 Physical vs commercial quote (hard)

Physical conversion ≠ مظنه. Quotation contract (immutable on accepted trade):

| Field | Required |
| --- | --- |
| `quoteCurrency` / monetary unit | Yes (TOMAN) |
| `quoteAmount` | Yes (integer Toman per reference) |
| `referenceWeightUnit` + magnitude | Yes (e.g. 1.000 g) |
| `referenceFineness` | Yes (digits) |
| `quoteSource` + `quotedAt` | Yes |
| `actualTradeFineness` + `actualQuantity` | Yes |
| `agreedConsiderationToman` | Yes (immutable after accept) |
| `roundingPolicyVersion` | Yes (E1 half-up toman) |

**Conversion (design):**  
`N_ref = actualAlloyGrams × actualFineness / referenceFineness` (exact, scale-12 intermediate)  
`M = round_half_up_toman(N_ref × quoteAmountPerRefUnit)` — **single** money round (same spirit as E2-B §4).  
If `agreedConsiderationToman` is user-entered, quote preview is informational; stored consideration is authoritative.

Market conventions for مظنه not in SoT → **owner/specialist confirmation** (decision register). Never invent live gold prices.

### 5.3 Independent numerical oracles (design fixtures)

| # | Inputs | Expected |
| --- | ---: | --- |
| O1 | 1 mithqal | `4.6083` g |
| O2 | 100 g @ 740 | pure `74` g |
| O3 | 100 g @ 740 → equiv @ 750 | `98.666666666667` g (scale-12) |
| O4 | Hypothetical 3,000,000 Toman / g @ ref 750; 100 g @ 740 | consideration `296,000,000` Toman |
| O5 | Pools | `gold:740` and `gold:750` remain distinct layers |
| O6 | Gram input | No double mithqal conversion |
| O7 | Missing/invalid fineness or quote params | Fail closed |

O4 rate is a **fixture**, not a market claim.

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

### 9.1 Mass conservation (pure metal)

| Example | Pure metal |
| --- | ---: |
| 100 g @ 740 | 74 g |
| Theoretical no-loss @ 750 | same 74 g ⇒ alloy out = `74 × 1000 / 750` |
| Actual out 98 g @ 750 | 73.5 g |
| Loss | **0.5 g pure** |

Record physical alloy **and** pure-metal; treat rounding residual **separately** from physical loss.

### 9.2 Cost handling

| Case | Stance |
| --- | --- |
| No-loss conversion 740→750 | Transfer carrying so pure conserved; destination layer `gold:750`; source depleted — **proposed DEV** after authorization |
| Recognized loss / processing cost / rejected assay | **Alternatives listed; no policy selection in this package** |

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

## 12. Migration / legacy compatibility

| Topic | Assessment |
| --- | --- |
| Economic `gold:*` history | Keep; no silent migrate |
| Optional lot overlay | Additive tables/metadata only when implementation authorized |
| Assay history | Append-only |
| Schema | **No migration in this design PR** |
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
| Quote envelope fields | **Proposed DEV** |
| No-loss conversion cost transfer | **Proposed DEV** after slice auth |
| Loss expensing vs capitalize | **Accountant + owner** |
| مظنه market convention details beyond SoT | **Owner / specialist** |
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

**Justification for this sequence:** economic WAC and T02/T04 already exist — prioritize provenance (C1) and quote honesty (C2) before UX/report packaging (C5); keep transformation (C4) behind policy because TX-15/MLT-03 are PLANNED and loss treatment is undecided.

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

**Final stop:**

**E2-C — DESIGN PROPOSED — NOT ACCEPTED — PENDING INDEPENDENT DESIGN REVIEW**

**Implementation is NOT AUTHORIZED.**
