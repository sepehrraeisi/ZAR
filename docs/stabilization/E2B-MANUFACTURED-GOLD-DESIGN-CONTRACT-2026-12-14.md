# E2-B — Manufactured Gold Design Contract

**Status:** **E2-B — DESIGN REVIEW — IMPLEMENTATION NOT AUTHORIZED**  
**Authorization:** Design and proposal refinement only (owner task 2026-12-14).  
**Branch tip at authorization:** `db31f5be941b868ce1eb25eaad62306aee6726f3`  
**Depends on:** E2-A **ACCEPTED — DEV SCOPE ONLY** (reviewed HEAD `932c8d3…`); E1-A…E1-C5 DEV accepted.  
**Draft PR #198:** remains Draft / unmerged; do not reopen E2-A or E1 packages without a concrete integrity defect.  
**Primary IDs:** GLD-01, GLD-02, GLD-03, GLD-04 (coordinate TX-14; do not silently expand TX-14 / ACC-* acceptance).  
**Supersedes directional sketch:** `E2B-MANUFACTURED-GOLD-PROPOSAL-2026-12-14.md` (kept as pointer).  
**Umbrella:** `E2-INDUSTRY-SPECIALIZATION-PROPOSAL-2026-12-14.md`.

This document is the reviewable design package: architecture impact, identity & pricing contracts, cost policy decision register, five-path functional design, exact numerical fixture matrix, and proposed implementation sequence. **No implementation code is authorized by this file.**

---

## 0. Non-claims (governance, preserved)

| Rule | Disposition |
| --- | --- |
| InitialStatus ×153 | Unchanged; requirements CSV must stay byte-stable |
| One canonical accounting engine | Mandatory — no second ledger |
| E1-C5 parity / regression | Must remain green for overlapping commands |
| Shared PB industry config | **E3** |
| ACC-20 / ACC-21 | **OPEN** |
| GATE-05 product | **OPEN** |
| GATE-06 / P6-I1 | **OPEN** |
| ECC | **FALLBACK** |
| E2-C…H / other industries | Out of scope |
| Merge / force / production / readiness promotion | Forbidden |
| “Enable `manufacturedGold` in registry” alone | **Insufficient and rejected as a ship path** |

---

## 1. Architecture impact map (current → gaps)

### 1.1 Reusable contracts (keep)

| Concern | Path / symbols | Reuse role |
| --- | --- | --- |
| Asset identity base | `lib/domain/accounting/zar_asset_identity.dart` — `ZarAssetIdentity`, `parse`, factories | Extend with **new key namespace**; do not overload `gold:` |
| Canonical commands | `ZarPostAccountingCommand`, `ZarCanonicalAccountingCommand.fingerprint` | Same envelope; manufactured payloads add structured fields |
| Economic types | `ZarSettlementEconomicType` — `tradeAgreement`, `delivery`, `supplierPrepayment`, `customerAdvance`, settlement/collection/payment, `saleReturn`, `purchaseReturn` | Reuse; labour/discount as **payload structure / TX-14 coordination**, not a second engine |
| Posting engine | `ZarPostAccountingEvent` | Extend recognition rules for manufactured identities only |
| Cost layers | `ZarCostBasisLayer`, `ZarMovingWeightedAverage`, `store.costLayerForAsset(key)` | Reuse layer math; **key isolation** is the critical control |
| Quantity / exact math | `ZarExactDecimal`, `ZarAmountParser`, integer `BigInt` toman | Mandatory for all fixtures |
| Obligations | `ZarTradeObligation`, directions receive/deliver | Agreement → delivery lifecycle unchanged in shape |
| Live writer / atomicity | `ZarCanonicalLiveWriter`, `ZarPersistentAccountingRepository.runAtomic` | Ops+acct+outbox boundary |
| Quick Add compound | `ZarQuickAddCompoundPlanner`, `qa:<opsDocumentId>:` namespace | Extend asset resolution; preserve exact compound identity |
| Industry authority | `ZarLocalIndustryTradingAuthority`, `ZarFinancialCommands` gates | Gate manufactured keys; never treat melted `gold:` as manufactured |
| Eligibility | `ZarIndustryTradingEligibility.assetCompatibleWithOperational` | **Must stop** mapping all `gold:` to manufactured |
| Capabilities / registry | `ZarWorkspaceCapabilities`, `ZarFeatureRegistry` | Readiness stays honest (`undeveloped` until real paths exist) |
| Adaptive UX | `ZarAdaptiveExperience` | Label-only today; not acceptance |
| Reports | `ZarAccountingReports`, `ZarReportingEngine` inventory valuation / P&L | Add manufactured filters; no melted-pool bleed |
| SQLite | `zar_acct_*`, `zar_deals` gold columns, unified openers | Persist manufactured attributes without collapsing to melted gold fields alone |
| PB / C5 parity | E1-C5 scenario harness + domain validate | New identities need explicit parity fixtures when authorized — do not claim PB industry config |

### 1.2 Exact gaps (blocking GLD-01…04)

1. **Identity collapse:** only `gold:<fineness>` exists for gold metal. Manufactured and melted share the same key space.
2. **Eligibility bleed:** `assetCompatibleWithOperational` returns true for `gold:*` if **either** `meltedGold` **or** `manufacturedGold` is operational — so enabling manufactured without new keys still trades melted identity.
3. **Homogeneous WAC pool:** `costLayerForAsset(assetIdentityKey)` merges all acquisitions of the same key. Two rings of equal weight/fineness with different acquisition costs **cannot** be traced; melted scrap at 750 would merge with manufactured 750 if keys collide.
4. **No piece/SKU/catalog model** in accounting identity: no gross/non-metal/net/pure-metal fields on the quantity ledger identity.
5. **Ops presentation (`zar_deals`)** gold columns assume weight-metal deals — insufficient for piece count + stone weight + SKU without an explicit manufactured shape (codec / columns / JSON `data` — design choice in B1).
6. **Feature registry:** `manufacturedGold → undeveloped` is correct today; flipping to ready without the above is a **false product claim** (PRD-11).
7. **Pricing / TX-14:** no first-class labour modes (weight / fixed toman / percent), discount allocation, or tax basis separation in canonical sale recognition.
8. **Custody vs owned:** inventory movements exist, but manufactured custody (امانت) is not a distinct control plane in current cost-layer ownership assumptions.
9. **Reporting:** inventory/P&L rows key off asset identity — without manufactured keys, GLD-04 piece/invoice profitability cannot be truthful.
10. **Quick Add bridge** `_assetFromDraft` maps «طلا» / «طلای آب‌شده» → `ZarAssetIdentity.gold(fineness:…)` — manufactured Quick Add would silently enter melted pools unless redesigned.
11. **Policy method always melted:** gold delivery COGS uses `store.policy.meltedGoldCostMethod` (default MWA); `jewelryCostMethod = specific_identification` exists but is unused for manufactured gold.
12. **Missing-key default:** posting path can default missing gold identity toward fineness **`750`** — unsafe for manufactured piece identity.
13. **Home / dashboard honesty gap:** canonical Home sets manufactured inventory to **`ناموجود`**; legacy ops summary path can **copy melted inventory text into manufactured** (`repository_phase_a2_app_v2.dart` ~2703–2764) — must be eliminated in B5/reporting, not papered over with labels.
14. **Shared inventory GL role:** `inventory_gold` can be shared across gold asset keys; valuation helpers that assume one inventory account per asset family need manufactured-aware splitting (`_sharesInventoryAccount` class of issues).
15. **Labour CoA stub:** account labels such as اجرت income exist; Quick Add may show labour UI stubs, but **no** manufactured metal-vs-labour COGS split is posted today (aligns with TX-14 / §3 — still not acceptance of TX-14).

### 1.3 Design principle

> Manufactured gold is a **distinct asset-identity family** on the **same** posting engine and SQLite ledger. Distinction is enforced by **keys + validation + cost-layer isolation**, not by UI labels or registry flags alone.

---

## 2. Manufactured-gold identity contract (GLD-01 / GLD-02)

### 2.1 Identity kinds

| Kind | Stable key form (proposed) | Fungibility | Cost method default (see §4) |
| --- | --- | --- | --- |
| **SKU / catalog product** | `mgold:sku:<skuId>` | Homogeneous within SKU+attribute seal | Optional **SKU-WAC** only if owner elects fungible SKU |
| **Unique piece** | `mgold:piece:<pieceId>` | Non-fungible | **Specific identification** (recommended default) |
| **Melted (existing)** | `gold:<fineness>` | Homogeneous by fineness | Existing MWA — **never** target of manufactured posts |

Parse rules:

- `ZarAssetIdentity.parse` accepts `mgold:sku:…` and `mgold:piece:…` only after authorized implementation.
- Keys are opaque after the second colon segment; `<skuId>` / `<pieceId>` themselves **must not contain `:`** (same delimiter discipline as E2-A `opsDocumentId`).
- Forbidden: posting manufactured economics under `gold:*`, or “upgrading” a melted layer into manufactured by rename.

### 2.2 Catalog / SKU relationship

| Field | Required | Notes |
| --- | --- | --- |
| `skuId` | yes | Stable catalog id; maps to `mgold:sku:<skuId>` when fungible |
| `displayNameFa` | yes | Presentation only |
| `defaultFineness` | yes | Exact decimal string, e.g. `750` |
| `defaultLabourPolicyId` | optional | References pricing policy template |
| `active` | yes | Inactive SKU cannot start **new** trades (E2-A disable semantics analog) |

A **piece** may reference `skuId` (catalog relationship) while keeping its own `mgold:piece:<pieceId>` ledger identity.

### 2.3 Quantitative attributes (exact)

All weights are **exact decimal strings** (ZarExactDecimal). Piece counts are **positive integers** (`BigInt` / int ≥ 1).

| Attribute | Symbol | Invariant |
| --- | --- | --- |
| Gross weight | `G` | `G > 0` |
| Non-metal component weight | `S` | `S ≥ 0` |
| Net alloy weight | `N` | `N = G − S` and `N > 0` |
| Fineness | `F` | `0 < F ≤ 1000` (per-mille), exact decimal |
| Pure-metal equivalent | `P` | `P = N × F / 1000` (exact decimal division with defined scale policy) |
| Piece count | `C` | integer ≥ 1; for unique piece identity usually `C = 1` |
| Cashbox / location | `cashboxId` | Required on physical receipt/delivery (existing cashbox model) |
| Ownership | `owned` \| `custody` | Custody does **not** enter COGS-eligible owned layers |

**Validation failures (fixture Q):** reject if `G ≤ S`, `N ≤ 0`, non-integer `C`, missing identity, fineness out of range, or custody marked as owned sale source.

### 2.4 Pure-metal scale policy (proposed; needs accountant confirm)

- Compute `P` with exact rational arithmetic; persist `N`, `F`, and `P` all as normalized decimal strings.
- Quantity ledger **unit for manufactured SKU/piece owned layers:** **net alloy grams `N`** (not pure metal), so COGS depletes the same unit merchants weigh — with `P` stored as analytic attribute for reports.
- Alternative (DECISION): ledger in pure-metal grams — **not recommended** for Iranian shop UX without owner approval.

### 2.5 Persistence / hydration / compatibility

| Layer | Requirement |
| --- | --- |
| In-memory ledger | Movements, obligations, cost layers keyed by `mgold:…` only |
| SQLite `zar_acct_*` | Persist identity key as today; attributes in event payload + optional side table / JSON extension (**B1 design choice**) |
| Ops `zar_deals` | Must carry manufactured discriminator; must not round-trip as melted-only gold columns without `mgold` identity |
| Hydration | Unknown `mgold:` keys fail closed (no silent coerce to `gold:`) |
| Backup / restore | Include manufactured attributes; reject restore that would merge into `gold:` |
| PB parity | When authorized: scenario packs include `mgold` identities; **shared industry config still E3** |

### 2.6 Owned vs custody

| State | Inventory quantity | Cost layer | Sale COGS | Person obligation |
| --- | --- | --- | --- | --- |
| Owned | Yes | Yes | Yes | Normal trade AP/AR |
| Custody | Yes (control) | **No carrying COGS** | Sale of custody without ownership transfer **rejected** unless explicit policy later | Custody liability / memo — **DECISION** if full امانت accounting is day-1 |

**E2-B bounded recommendation:** day-1 engineering implements **owned** manufactured inventory end-to-end; custody is modeled as **reject-or-flag** unless a separately approved custody ADR lands. Do not pretend custody P&L.

---

## 3. Pricing contract (GLD-03 / TX-14 coordination)

### 3.1 Two ledgers of meaning (mandatory separation)

| Plane | Purpose | May use market reference? |
| --- | --- | --- |
| **Commercial invoice calculation** | What the customer is charged | Yes — material reference, markup, labour quotes |
| **Accounting recognition** | What hits revenue, COGS, inventory, cash, AP/AR | Inventory at **acquisition carrying cost**; revenue per recognition policy; **never** treat invoice markup as “accounting profit” by itself |

**Gross profit (accounting)** = Recognized net revenue − Actual COGS (from manufactured cost layers) − sale-side costs recognized as expense (if any).  
**Invoice “سود” display** is managerial and must be labeled as such until GATE-05 product accepts a definition.

### 3.2 Commercial building blocks (exact toman integers for money)

| Component | Definition |
| --- | --- |
| Gold material reference value | `M_ref = f(N, F, rate_ref)` using exact decimal weight × integer/decimal rate policy |
| Purchase labour / acquisition add-on | `L_buy` — may capitalize into inventory (**§4**) |
| Sale labour | `L_sell` — commercial add-on; accounting treatment per §3.4 |
| Weight-based labour | `L_w = round_money(N × rate_per_gram)` |
| Fixed toman labour | `L_f` integer toman > 0 |
| Percentage labour | `L_p = round_money(base × pct / 100)` with **explicit base** ∈ {`M_ref`, `M_ref+L_other`, custom} |
| Seller markup | `U = round_money(markup_base × pct / 100)` or fixed; **markup_base must be explicit** |
| Discount | `D` allocated per §4 policy |
| Tax | `T = round_money(tax_base × rate)` — **rate/base configurable; legally sensitive → unresolved without accountant** |
| Final invoice value | `I = M_ref + L_sell + U − D + T` (order fixed in policy version) |
| Recognized net revenue | Accounting amount recognized on delivery/sale event (often cash+AR portion of economic sale — align E1 sell recognition) |
| Actual COGS | From `mgold` cost layer depletion only |
| Actual gross profit | Recognized net revenue − Actual COGS (− explicit sale expenses if recognized) |

### 3.3 Rounding and residual (proposed)

- All money outputs are **integer toman** (`BigInt`).
- Intermediate weight×rate products use exact decimals; **final money round half-up to toman** unless accountant mandates another mode (DECISION).
- Multi-line invoices: compute lines independently; **final residual** from percentage allocations applied to the **last line** so Σ lines = invoice header (document residual allocation rule in fixtures H/M).

### 3.4 Sale labour — commercial vs accounting

| Mode | Invoice | Accounting (proposed default) |
| --- | --- | --- |
| Included in selling price | Part of `I` | Entire recognized sale amount is revenue; COGS remains metal/piece carrying only |
| Separate labour line | Separate line on invoice | **DECISION:** (a) additional revenue line, or (b) deferred until TX-14 package — **do not expense inventory** for sale labour |

Purchase-side labour: see §4 capitalization.

### 3.5 Tax

Tax rates, exemptions, and whether tax is included in revenue are **ACC-21-adjacent / legal**. Fixtures use a **hypothetical configurable rate** clearly marked **NOT legal advice** and **not closing ACC-21**.

---

## 4. Cost policy decision register (GLD-04 / ACC-15 coordination)

| # | Topic | Recommended (design) | Alternatives | Consequence | Approval |
| --- | --- | --- | --- | --- | --- |
| P1 | Unique piece cost | **Specific identification** on `mgold:piece:*` | Force into SKU-WAC | Enables fixture I (equal weight, unequal cost) | Owner OK for DEV default |
| P2 | Fungible SKU pool | Optional **SKU-WAC** on `mgold:sku:*` only when SKU sealed fungible | Always specific | Loses piece trace | Owner elects per SKU |
| P3 | Merge with melted `gold:*` | **Forbidden** | Soft warning | Silent P&L corruption | Hard engineering rule |
| P4 | WAC appropriateness | Only within sealed homogeneous `mgold:sku` | Global gold WAC | Violates GLD-04 | Aligns ACC-15 “homogeneous pool” spirit without claiming ACC-20 closed |
| P5 | Acquisition labour | **Capitalize** `L_buy` into carrying cost when labour is required to bring piece to sellable state | Expense immediately | Changes COGS timing | **Accountant** |
| P6 | Sale labour | **Not** in inventory; revenue/expense per §3.4 | Capitalize (reject) | Would inflate inventory on sale | Accountant if contested |
| P7 | Discount allocation | Allocate to **commercial invoice only** first; accounting revenue = net consideration; do not rewrite historical layers | Push discount into COGS | Distorts gross margin | Accountant |
| P8 | Sales return cost restore | Restore **original attributable layer cost** (specific or SKU-WAC slice) — E1 return patterns | Current market | Matches ACC integrity | Reuse E1-C3; historical WAC gaps remain open |
| P9 | Purchase return | Reverse receipt; restore supplier obligation; remove/attenuate layer by original cost | Market | Trace required | E1 purchaseReturn coordination |
| P10 | Historical vs market | Reports may show market **reference** columns; carrying = historical cost | NRV write-downs | ACC-21 / valuation | **OPEN** — do not implement write-downs in E2-B |
| P11 | Obligation denomination | Default **toman** money legs; asset legs in **net grams** | Weight-denominated money | Rare in IR retail | Owner if needed |
| P12 | Custody | Out of day-1 COGS | Full امانت | Scope control | Separate ADR |

**Do not close ACC-20 or ACC-21.** Policy version string on manufactured posts must be explicit (`policyVersion`) for future ACC-20.

---

## 5. Five-path functional design (GLD-01)

Bounded **engineering** paths vs **final UI** (GATE-06): engineering may use existing harness/screens; final manufactured UX is not accepted here.

### Path 1 — Home / dashboard

| Item | Contract |
| --- | --- |
| Inputs | Workspace capabilities; operational activities; inventory summaries |
| Validation | If `manufacturedGold` not ready/operational → do not show “آماده” manufactured KPIs |
| Canonical command | None (read) |
| Economic event | None |
| Ledger effects | None |
| Output | Counts/value of `mgold:*` owned layers **separate** from `gold:*` |
| Permissions | Member read |
| Readiness | Registry + operational capability |
| Failure | Empty state; no fabricated averages |

### Path 2 — Cashbox and inventory

| Item | Contract |
| --- | --- |
| Inputs | `mgold` identity, cashboxId, ownership |
| Validation | Identity parse; custody≠owned sale; qty exact |
| Canonical command | Opening inventory / delivery receipt / adjustments (existing types only where applicable) |
| Economic event | Opening / delivery as today |
| Ledger effects | Movements + cost layers on `mgold:*` only |
| Output | Inventory rows by SKU/piece; carrying toman |
| Permissions | Financial poster |
| Failure | Reject melted key; durable unchanged |

### Path 3 — Purchase

| Item | Contract |
| --- | --- |
| Inputs | Supplier, `mgold` identity attrs, C, prices, labour, cashbox, opsDocumentId |
| Validation | Namespace-safe ids; G/N/S/F; industry authority; balance completeness |
| Canonical command | `tradeAgreement` (buy) → optional `supplierPrepayment` → `delivery` (+ settle) |
| Economic event | Same types; payloads carry manufactured attributes |
| Ledger effects | Agreement: executory obligations only; delivery: inventory+AP recognition+layers |
| Output | Receipts; ops deal row |
| Permissions | Financial poster + industry allow |
| Failure | Deny new trade if disabled; compound conflict rules (E2-A) |

### Path 4 — Sale

| Item | Contract |
| --- | --- |
| Inputs | Customer, piece/SKU identity, labour mode, discount, tax config, delivery qty |
| Validation | Sufficient **owned** `mgold` inventory; no melted substitution |
| Canonical command | `tradeAgreement` (sell) → `delivery` (COGS) → collection/advance as applicable |
| Economic event | Sale recognition on delivery per E1; COGS from manufactured layer |
| Ledger effects | Inventory↓, COGS↑, revenue/AR per policy; **not** melted layers |
| Output | Invoice commercial breakdown + accounting receipt |
| Failure | Insufficient inventory; wrong identity; tax unresolved flags |

### Path 5 — Reports

| Item | Contract |
| --- | --- |
| Inputs | As-of / period; filters manufactured vs melted |
| Validation | Fail closed on unknown identity |
| Canonical command | None |
| Output | Inventory carrying by `mgold`; sales COGS; piece/invoice gross profit (**accounting**); optional market reference column |
| Failure | Omit/ error — never blend pools |

---

## 6. Mandatory numerical fixture matrix

### 6.1 Shared opening baseline (unless a fixture overrides)

| Account / state | Literal |
| --- | --- |
| Workspace | `ws-gld` |
| Cashbox `main` cash (TOMAN) | `50000000` |
| Melted inventory `gold:750` | `100.000` g carrying `200000000` (isolation witness) |
| Manufactured inventory | empty |
| Actor | financial poster |
| Material reference rate (commercial) | `3000000` toman / gram **net @ stated fineness** (managerial) |
| Money rounding | half-up to integer toman |
| Tax | fixture-local hypothetical; **not** ACC-21 closure |

**Already approved vs proposed:** E1 agreement/delivery/prepay/COGS mechanics = approved DEV. Capitalization of `L_buy`, tax, custody, percent bases = **proposed** until accountant/owner ticks §4.

Invariant for all fixtures: Σ debits = Σ credits per event; trial balance holds; melted `gold:750` carrying stays `200000000` unless fixture explicitly touches melted.

### 6.2 Fixtures A–Q (independent expected literals)

#### A — Agreement-only purchase (no premature inventory/AP recognition)

| | |
| --- | --- |
| Opening | Baseline |
| Operation | Buy agreement: `mgold:piece:p1`, G=12, S=2, N=10, F=750, C=1, amountToman material consideration `30000000`, no delivery |
| Events | +1 `tradeAgreement` |
| Journals | Off-balance / executory per E1 agreement pattern (no inventory debit; no AP recognized expense) — **match E1 buy-agreement semantics** |
| Movements | 0 physical |
| Obligations | +1 receive asset `mgold:piece:p1` rem `10.000`; +1 deliver TOMAN rem `30000000` |
| Inventory carrying mgold | `0` |
| Cash | `50000000` |
| Melted carrying | unchanged `200000000` |
| Revenue/COGS/GP | `0` |

#### B — Supplier prepayment (no premature inventory)

| | |
| --- | --- |
| Opening | After A |
| Operation | Prepay `5000000` toman |
| Events | +1 `supplierPrepayment` |
| Journals | Dr Prepayments `5000000` / Cr Cash `5000000` (roles per CoA) |
| Movements | Cash −`5000000` |
| Obligations | Prepayment obligation created/updated per E1 |
| Inventory | still `0` |
| Cash | `45000000` |
| Expense/Inventory | **not** increased |

#### C — Partial receipt with allocated cost + applied prepayment

| | |
| --- | --- |
| Opening | After B |
| Operation | Deliver `4.000` g net of `p1` with purchase labour capitalize `L_buy=2000000` **proposed**; apply prepay against AP on recognition |
| **Proposed** acquisition cost for full piece | material `30000000` + labour `2000000` = `32000000` for `10.000` g → unit `3200000` / g |
| Partial carrying added | `4.000 × 3200000 = 12800000` |
| Events | +1 `delivery` (+ settlement lines as designed) |
| Inventory mgold qty | `4.000`; carrying `12800000` |
| Asset obligation rem | `6.000` |
| Money obligation | reduced by delivered share + prepay application per E1 allocation rules (document exact AP remainder in implementation tests from independent calc) |
| Cash | `45000000` if no extra cash settle |
| Melted | unchanged |

> Implementation package must publish the exact AP remainder literal from E1 allocation formulas once labour capitalization decision is locked; design locks **inventory carrying `12800000`** and **qty `4.000`** under P5 capitalize.

#### D — Remaining delivery + full settlement

| | |
| --- | --- |
| Operation | Deliver remaining `6.000` g; settle remaining TOMAN |
| Inventory qty | `10.000`; carrying `32000000` |
| Asset obligation rem | `0` |
| Money obligation rem | `0` |
| Cash | decreases by remaining cash settlement amount (independent calc from AP after C) |
| Melted | unchanged |

#### E — Sale with weight-based labour (commercial)

| | |
| --- | --- |
| Opening | Owned `p1` `10.000` g carrying `32000000` |
| Commercial | `M_ref = 10 × 3000000 = 30000000`; `L_w = 10 × 200000 = 2000000`; `U=0`; `D=0`; `T=0`; `I = 32000000` |
| Accounting | Deliver all; revenue recognized `32000000` (if full sale amount); COGS `32000000`; **GP `0`** |
| Events | agreement + delivery (+ collection if any) |
| Inventory | `0` carrying `0` |
| Note | Invoice labour did not create inventory; GP uses accounting COGS |

#### F — Sale with fixed toman labour

| | |
| --- | --- |
| Setup | New piece `p2` acquired carrying `15000000` for `5.000` g (specific) |
| Commercial | `M_ref=15000000`; `L_f=1000000`; `I=16000000` |
| Accounting | Revenue `16000000`; COGS `15000000`; **GP `1000000`** |

#### G — Sale with percentage labour

| | |
| --- | --- |
| Base policy | `L_p` base = `M_ref` at `10%` |
| `M_ref` | `20000000` |
| `L_p` | `2000000` |
| `I` | `22000000` |
| Carrying COGS | `18000000` (independent acquisition) |
| **GP** | `22000000 − 18000000 = 4000000` |

#### H — Discount + hypothetical tax

| | |
| --- | --- |
| `M_ref+L` | `22000000` |
| Discount `D` | `2000000` → net before tax `20000000` |
| Hypothetical tax `10%` on net before tax | `T=2000000` → `I=22000000` |
| Accounting revenue (proposed) | Net consideration excluding tax if tax agency liability — **DECISION**; fixture dual-records **Option Tax-liability:** revenue `20000000`, tax payable `2000000`, cash/AR `22000000` |
| COGS | per layer |
| Label | **NOT ACC-21 closure** |

#### I — Two pieces equal weight/fineness, different costs

| | |
| --- | --- |
| `pA` | N=8.000 F=750 carrying `10000000` |
| `pB` | N=8.000 F=750 carrying `14000000` |
| Sell `pA` only | COGS **`10000000`** not averaged |
| Remaining | `pB` carrying `14000000` |
| Melted `gold:750` | untouched |
| Proves | Specific ID; no merge into `gold:750` or cross-piece WAC |

#### J — Sale then cash collection (no duplicate revenue)

| | |
| --- | --- |
| Sale on credit | Revenue once on delivery recognition |
| Later collection | Cash↑ AR↓; **revenue event count does not increase** |
| GP | Unchanged by collection |

#### K — Sales return restores attributable cost

| | |
| --- | --- |
| After selling `pA` | Return restores inventory `8.000` carrying **`10000000`** |
| Revenue reversal / COGS reversal | Per E1 `saleReturn` semantics |
| Must not | Restore at market `M_ref` |

#### L — Purchase return + original cost trace

| | |
| --- | --- |
| Return undelivered or delivered portion | `purchaseReturn` removes/attenuates `mgold` layer by **original** carrying slice |
| Supplier obligation | Restored/settled per E1 |
| Melted | unchanged |

#### M — Multi-piece inventory + invoice profitability reconciliation

| | |
| --- | --- |
| Inventory Σ carrying | Equals sum of piece layers |
| Invoice commercial GP display | May differ from accounting GP — both printed in fixture expected block |
| Reconciliation | Σ piece carrying = inventory report; Σ accounting GP lines = P&L gross profit |

#### N — Manufactured vs melted isolation (mixed workspace)

| | |
| --- | --- |
| Capabilities | melted + manufactured both operational |
| Post manufactured under `gold:750` | **Reject**; durable equality |
| Post melted under `mgold:*` | **Reject** |
| Witness | Melted carrying stays `200000000` through manufactured purchase/sale |

#### O — Disabled manufactured asset

| | |
| --- | --- |
| Disable | New `mgold` trade Quick Add / purchase/sale **denied** |
| Explicit delivery | Existing obligation fulfillment **allowed** (E2-A) |
| Assertions | No new events/journals/movements/obligation mutation on deny; no opsWriter; durable canonical + outbox unchanged |

#### P — Exact compound replay integrity

| | |
| --- | --- |
| Same as E2-A | Key-set equality + fingerprint; subset/superset/changed payload reject under restriction |
| opsDocumentId | Colon rejected; `zarNewId` hyphen-only |
| Assert | Events/journals/movements/obligations/outbox/opsWriter/durable/`zar_deals` frozen on identical replay |

#### Q — Validation rejects

| Case | Expected |
| --- | --- |
| `G < S` / `N ≤ 0` | `domain_rejected`; zero mutation |
| Bad fineness | reject |
| `C` non-positive | reject |
| Missing identity | reject |
| Sell qty > owned | reject; inventory unchanged |
| Custody as owned sale source | reject |

### 6.3 Per-fixture assertion checklist (all)

For every accept path: expected event count; journal Dr/Cr literals; movements; obligations; inventory carrying; cashbox; person balance; revenue/COGS/GP; trial balance.  
For every reject/replay: **no** new AccountingEvent, JournalEntry, physical movement, obligation mutation, extra outbox, opsWriter; durable canonical equality; operational persistence equality.

---

## 7. Proposed implementation sequencing (not authorized)

| Subpackage | Focus | Likely files | Dependencies | Acceptance tests | Risks / non-claims |
| --- | --- | --- | --- | --- | --- |
| **E2-B1** | Identity + catalog/piece contracts + parse/eligibility fix | `zar_asset_identity.dart`, eligibility, codec/SQLite attribute persistence, bridge asset mapping | E2-A | Parse/reject; no `gold:` bleed; hydration fail-closed | Do not mark registry ready |
| **E2-B2** | Pricing calculator (commercial) + policy versioning | New pricing module; TX-14 coordination docs | B1; accountant notes for tax | Exact invoice literals E–H | Not ACC-21; not product UI |
| **E2-B3** | Canonical purchase/sale/fulfillment for `mgold` | `zar_post_accounting_event.dart`, financial commands, Quick Add planner | B1–B2; E1 postings | Fixtures A–D, J, N–Q | No second engine |
| **E2-B4** | Cost layers specific/SKU-WAC + returns | cost basis, correction/return paths | B3; E1-C3 | Fixtures I, K, L, M | Historical WAC gaps remain |
| **E2-B5** | Reporting + persistence/replay/parity evidence | reports, SQLite, C5 scenario addenda | B3–B4 | GLD-04 reports; durable; parity counts | PB shared config still E3 |

Each subpackage: own fixtures first, Draft PR, ECC FALLBACK honesty, independent review. **No automatic start after this design review.**

---

## 8. Requirement coverage intent (not product-ready)

| ID | Design coverage |
| --- | --- |
| GLD-01 | Five-path functional contracts; identity separation from melted |
| GLD-02 | Gross/net/stone/fineness/pure/piece/SKU/custody fields + validation |
| GLD-03 | Labour modes, markup, discount, tax **structure**; fixtures E–H |
| GLD-04 | Specific/SKU cost; reporting isolation; fixtures I, M, N |
| TX-14 | Coordinated pricing bases — **acceptance not expanded** |
| ACC-15 | Homogeneous pool rule applied **within mgold SKU only** — ACC-20 still open |

---

## 9. Deliverable checklist for independent design review

- [x] Architecture impact + gaps (`gold:` insufficient)
- [x] Manufactured identity contract
- [x] Pricing contract (invoice ≠ accounting profit)
- [x] Cost policy decision register (ACC-20/21 open)
- [x] Five-path functional design
- [x] Exact numerical fixtures A–Q with independent literals
- [x] Implementation sequence B1–B5
- [x] Governance non-claims

**Status remains: E2-B — DESIGN REVIEW — IMPLEMENTATION NOT AUTHORIZED.**
