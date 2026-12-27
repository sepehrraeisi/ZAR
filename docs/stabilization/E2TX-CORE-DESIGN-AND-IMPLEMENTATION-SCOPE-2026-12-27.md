# E2-TX-core — DESIGN AND IMPLEMENTATION SCOPE

**Package status:** **E2-TX-core — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW AND EXPLICIT OWNER IMPLEMENTATION AUTHORIZATION.**  
**Engineering status:** **E2-TX-core ENGINEERING — NOT STARTED.**  
**Date:** 2026-12-27  
**This document:** proposed bounded DEV design/scope for owner decision and independent review. It is **not** independent scope acceptance, **not** owner policy approval, **not** engineering authorization, **not** product acceptance, and **not** a merge/production authorization.  
**Predecessor:** E2-H **ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY** (independent review [`6521852428`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521852428); accepted engineering `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c`; tree `443f860880f4885016d2540be582b28bfce041e7`; reviewed evidence `5d643c055fe2c7d4674580a6d3960cf857610856`; reviewed pointer `dd10514668f3c41dca7059515c610838b15ab3ba`; accepted scope `803334e7baab1d2a1c5e9799e151c0859f7e6346`; scope acceptance `6516408994`; exact engineering CI pin Draft [#243](https://github.com/sepehrraeisi/ZAR/pull/243)). H-R2b and H-R5c are CLOSED on the accepted engineering SHA.  
**Accepted engineering baseline:** unchanged `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c` / tree `443f860880f4885016d2540be582b28bfce041e7`. This documentation task must not modify that engineering tree.  
**Requirements registry blob:** `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` — 153 unique IDs; InitialStatus unchanged.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **TX-14**, **TX-15**, **TX-16**.  
**Directly applicable dependencies (registry IDs only):** **GLD-03**, **MLT-03**, **SLV-02**, **SLV-03**, **JWL-02**, **FX-03**, **FX-04**, **MIX-01**, **TX-01/02/03/04/05/06/07/09/10/11/12/13/19**, **ACC-01/02/03/04/06/07/08/09/10/12/13/14/15/16/18/19/22/23/24**, **RPT-01/13**, **CAP-01/02**, **PRD-02/03/05**, **SYS-03/04/05/07/08/11/12/13/14/15/17**, **GATE-07**.  
**Remain product-incomplete / open:** **TX-14 / TX-15 / TX-16** stay PLANNED. **TX-17 / TX-18** stay PLANNED. **GLD-03** PLANNED. **MLT-03** PLANNED. **JWL-01** DESIGN; **JWL-02/03/04** PLANNED. **SLV-01** DESIGN; **SLV-02** PARTIAL; **SLV-03** PLANNED. **FX-01/02/03** PARTIAL; **FX-04** DECISION. **ACC-20/21** DECISION. **MIX-01** DESIGN. **RPT-14** DESIGN. **GATE-06** OPEN.  
**153 Requirement IDs / InitialStatus:** unchanged.

No recommendation in this document is owner-approved. Independent review and a later explicit owner authorization are required before any engineering.

---

## 1. Purpose and boundary

If later independently accepted as design/scope **and** separately authorized by the owner, E2-TX-core would add bounded DEV wage/discount/ancillary posting, inventory adjustment/conversion gaps, and multi-asset settlement on the existing canonical ledger, writer, obligation engine, `ZarReportingEngine`, SQLite authority, PocketBase counterpart, and outbox/idempotency path.

This proposal does **not**:

- implement TX-14, TX-15, or TX-16 posting;
- create accounts, migrate schema, add a writer, or activate a new feature flag;
- reopen accepted E2-A through E2-H packages without a concrete integrity defect;
- treat E2-B2 commercial worksheet math, E2-C4 isolated lab no-loss transform, or E2-D same-identity FX trades as product completion of TX-14/15/16;
- redesign accepted E2-H Toman bank / POS / whole-check rails;
- introduce GST/VAT/legal tax liability, official FX translation, statutory valuation, or Rial migration;
- authorize E2-TX-core engineering, E3, merge, production, or GATE-06 closure;
- claim legal, accountant, or production approval.

One ledger. One writer. One reporting engine. No second source of truth.

Existing accepted recognition: revenue and COGS follow **control transfer / delivery**, not cash. Collection of recognized Toman AR is Dr cash / Cr AR and does **not** recognize revenue or COGS again. Native asset obligations are fulfilled by same-identity delivery/receipt. Display-only rates, quotes, and 750-equivalent grams post nothing.

---

## 2. Sources read before this proposal

Read, without engineering change:

- Registry `docs/product/TITAN-GOLD-REQUIREMENTS.csv` (153 IDs; blob `0d75ef3e…`)
- Master Handoff, Project State, Owner Roadmap, coverage matrix MD/CSV, blockers register
- Iran market UX research (wage types, stocktake with reason, mixed settlement, no silent gold-to-FX conversion)
- Accepted accounting contracts and evidence for E2-A through E2-H, including E2-B2/B3/B4/B5, E2-C1/C2/C3/C4/C5, E2-D, E2-E, E2-F, E2-G, E2-H
- Current Dart / SQLite / PocketBase posting, pricing, transformation, collection, settlement, correction, and reporting paths
- Existing tests for manufactured pricing/sale, C4 lab transform, C3 gold obligation identity, E2-D FX five-path, and E2-H Toman rails

This inventory is observational. Tests were **not** re-executed in this documentation task. Unexecuted tests are **NOT EXECUTED**, not PASS.

---

## 3. Current implementation inventory

Inspected on accepted E2-H engineering `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c` / tree `443f860880f4885016d2540be582b28bfce041e7`. No E2-TX-core engineering change was made.

### 3.1 TX-14 / GLD-03 — discount, wage, ancillary cost

| Surface | Observed current behavior | Gap versus TX-14 / GLD-03 |
| --- | --- | --- |
| Manufactured pricing `zar_manufactured_pricing.dart` | Commercial worksheet: labour `none/fixed/weight/percent`; markup `none/fixed/percent`; invoice-level discount; hypothetical tax preview. `preDiscount = material + nonMetal + labour + markup`; reject `discountToman > preDiscount`; `preTax = preDiscount - discount`. Flags `notPostedTaxLiability`, `notFinancialSale`, `acc21Open`, `acc20Open`. Per-line discount, SKU-WAC bases, acquisition-cost percent bases deferred | Calculator only. No ledger event for labour, markup, or discount |
| Snapshot persistence | SQLite stores full snapshot JSON and recomputes canonical match. PocketBase `zarManufacturedUpsertSnapshot` stores identity / fingerprint / policyVersion / contractual consideration; hooks do **not** recompute labour/discount | Server does not persist or recompute B2 labour/discount components |
| Purchase binding | Acquisition cost = explicit contractual line consideration. Silent labour inflate forbidden | No post-contract capitalize-labour event. No landed/transport capitalization identifiers in `lib/` / `server/` |
| Sale binding / delivery | Snapshot required. Sale posts one `amountToman` to **`4100` فروش طلا**. `saleConsiderationToman` is **not** required to equal `preTaxCommercialToman`, except tax-inclusive preview is rejected. COGS uses original SID carrying | Labour/markup/discount not split. Account **`4500` درآمد اجرت** is seeded with **no** system role and is never credited by sale posting |
| Discount | Worksheet reduces commercial pre-tax consideration. Fixture H recognizes net `18,000,000`, not tax-inclusive `19,800,000`. No discount CoA. Ledger has no discount event | Discount is absent as its own journal. If posted `amountToman` equals discounted preview, `4100` is already net |
| Jewelry | Unique-piece catalog; one positive integer Toman piece cost; E2-G deferred TX-14 wage split. Jewelry sale uses `4600`; tests assert `acct-4500` stays zero | JWL-02 wage/stone/certificate posting absent |
| Silver | Weight-metal unit price; E2-F deferred SLV-02 wage. Quick Add shows disabled chip `اجرت ۰٪` for weight metal | SLV-02 wage by product type absent |
| Coin / FX / melted | Coin line unit prices; FX toman-per-unit; melted quotation + agreed consideration. Managerial FX spread is display-only | Trade fees/commission absent. Distinct posted fee today is E2-H POS `feeToman` → `6110` (TX-17, not TX-14) |
| Returns | Original journal cost and original consideration. Market price and another pool’s WAC are not substitutes. Manufactured/jewelry unique pieces full-return only. `_isRevenueCredit` matches sales roles/`4100`/`4200`/`4300`/`4400`/`4600`; **`acct-4500` is not included** | No wage/discount component return. A later `4500` split would miss the current matcher unless extended |
| Quick Add / writer | Trade payload: `amountToman` + optional `pricingSnapshotId`. No `labourToman` / `discountToman` / `markupToman` | No wage/discount entry on canonical trade |
| Reports | Manufactured reports: commercial worksheet values are never accounting gross profit. No labour/discount columns | No posted wage/discount reporting |

**Accepted overlap (do not redesign):** E2-B2 snapshot calculator; E2-B3 SID acquisition; E2-B4 sale/COGS/returns; E2-B5 reporting/Quick Add/PB bind. Evidence repeatedly states these packages **do not complete GLD-03/TX-14**. E2-G and E2-F deferred wage. E2-D deferred fee posting.

**Already accepted B2/B4 fixture literals used only as current-behavior witnesses, not as TX-14 posting oracles:**

- B2 fixture I: discount `2,000,000`; pre-tax `18,000,000`; hypothetical tax `1,800,000`; tax-inclusive preview `19,800,000`; preview is not posted.
- B4 fixture F: fixed labour worksheet `1,000,000`; acquisition `15,000,000`; sale consideration `16,000,000`; revenue still posts as one `4100` amount.
- B4 fixture H: discounted sale recognizes `18,000,000`; tax-inclusive `19,800,000` is rejected; return restores original carrying `9,000,000` where that fixture acquired at `9,000,000`.

### 3.2 TX-15 / MLT-03 — adjustment, shortage, conversion, melt

| Surface | Observed current behavior | Gap versus TX-15 / MLT-03 |
| --- | --- | --- |
| Quantity authority | Canonical on-hand = sum of `ZarPhysicalAssetMovement.quantityDelta`. Opening inventory posts a movement + historical cost. Manual journal cannot move inventory/cash/persons. Accounting `adjustment` is only `journal_reversal` | No stocktake / shortage / surplus accounting document |
| Direct balance edit | Engine-internal remaining quantity changes only as a consequence of posted events. Observational lot grams are non-authoritative | No public set-on-hand API. Legacy cash `ZarCashEntryKind.adjustment` can change **legacy** cashbox balances; that is **not** TX-15 accounting adjustment |
| Display-only purity | `equivalentGramsDisplay` / `معادل ۷۵۰` posts nothing. Distinct native `gold:740` vs `gold:750` pools remain. ACC-14 preserved | Must never become a physical dest |
| C4 no-loss transform | Isolated DEV/LAB `C4-NOLOSS-DEV-GOV-v0.2`. Exact `Ad * Fd == As * Fs`. Consume source lot, produce dest child. Pooled WAC carrying transfer; shared `acct-1400` net unchanged. Lab workspace `lab-c4-*`. Not wired into production UI. PocketBase has no `physicalTransformation`; C4 events stay pre-transport | Commercial activation, PB sync, multi-source melt, same-key recast, custody transform unimplemented. D5/D9 commercially unactivated |
| C4 accepted W2 witness (preserve; do not reopen) | `75@740 → 74@750` transfers pooled carrying: source remaining carrying `750,000,000`; dest `1,010,000,000`; total `1,760,000,000`; inventory gold GL unchanged | This is accepted lab behavior, not product TX-15 |
| Loss / shortage / fees / byproducts | Fail-closed rejects. Design mass example `100g@740 → 98g@750` is **not** a posting oracle. D6/D7/D8 blocked. Independently authenticated specialist approval not recorded | Entire posting path absent |
| Assay | Append-only observational assays. Mismatch/pending **blocks** C4. Assay does not rewrite identity or cost | No assay-driven shortage poster |
| Stock count UI | Cashbox more-menu lists opening/contribution/withdrawal/expense. No accounting `_entry('count')` caller found. Legacy count rows still exist in restore/write validation | Cash-count must not be promoted to TX-15 |

**Accepted overlap (do not redesign):** E2-C1 lot/assay foundation; E2-C2 display equivalent; E2-C3 lot binding / WAC; E2-C4 bounded DEV/LAB no-loss; E2-C5 melted five-path. C5 can read authorized lab facts and keeps C4 traffic held. E2-C4/C5 **do not complete MLT-03/TX-15**.

### 3.3 TX-16 — conversion and multi-asset settlement

| Surface | Observed current behavior | Gap versus TX-16 |
| --- | --- | --- |
| Trade agreement | Opens **two** executory obligations: native asset + `currency:TOMAN` consideration. Comment may say “multi-asset”; implementation is asset-versus-Toman, not conversion | No command to close identity A with asset B at an explicit rate |
| Native fulfilment | Delivery/receipt uses the obligation’s own `assetIdentity`. Cross-currency stock cannot fulfil another ISO. Wrong gold fineness rejected | Same-identity only |
| Toman collection / AP payment | `_assertCollectionTarget` requires `currency:TOMAN` and recognized receivable. Native USD remaining cannot be closed by Toman collection. C3 F5: implicit conversion of gold obligation into Toman collection fails | Reverse conversion (customer owes USD, pays Toman equivalent) absent |
| E2-D T01 witness (preserve) | Native USD remaining stays `1000` after attempted Toman collection against the USD obligation; collection `allowed=false`. After USD sale delivery, remaining recognized AR is **Toman**; later Toman collection reduces that Toman AR without second revenue | Same-identity two-leg trade is **not** TX-16 conversion |
| FX-to-FX | USD sale rejected when only EUR is in stock. Independent pools | No USD→EUR poster |
| Mixed workspace | E2-D T08 mixed gold+USD **workspace**, each with its own Toman consideration. No single settlement closes gold+USD+Toman | P6-D3 mixed close of one Toman AR with Toman + USD is documented as **non-operational** |
| Rate / time | Posted consideration is integer Toman + exact native quantity. `ZarFxAgreedRateRatio` keeps numerator/denominator. Directional market quotes are display-only. Trade queries attach `source: trade:<eventId>` and `effectiveAt` | No conversion-settlement rate object. Trade rate is not reused as a later settlement conversion rate |
| Rounding | Native remaining exact. Toman remaining integer. Partial consideration uses residual-safe allocation. Over-collection / over-delivery rejected | No rounding policy for converting quantity B into remaining of identity A |
| Advances | Customer advance / supplier prepayment are Toman-only | No native-FX or mixed-asset advance |
| Lineage | Journals, movements, obligations, fulfilments share `eventId`. Journal helpers generally stamp Toman amounts, not native quantity / `assetIdentityKey` | Native identity lives on movements and obligations. Journal-line native identity is incomplete versus “lineage of each journal line” |
| Reversal | Sale/purchase return links to original delivery and original cost. Journal-only reversal cannot undo collection/delivery. No dedicated reverse-Toman-collection command found | TX-16 conversion reversal absent |
| E2-H rails | Accepted Toman bank / POS / whole-check against recognized Toman AR/AP. H-D15: FX/gold bank deferred | Do not redesign E2-H to carry TX-16 |
| Latent guards | Server `payablePayment` and E2-H `_requireAr`/`_requireAp` do not re-assert `currency:TOMAN` because recognized AR/AP are Toman today. Native recognized FX AR/AP opening is blocked | If native recognized AR were added, identity guards must be explicit. Out of this proposed first slice unless owner includes native recognized AR |

**Accepted overlap (do not redesign):** E2-D same-identity FX buy/sell, Toman consideration legs, display-only rates, managerial spread; E2-C3/C5 native gold obligations; E2-E/F/G analogous native settlement; E2-H Toman instruments. E2-D deferred FX-to-FX and gold-to-FX. Coverage TX-16 remains **MISSING / NOT_IMPLEMENTED**.

---

## 4. Capability matrix — existing / accepted / unimplemented / policy / out of scope

For each capability: (1) current code; (2) previously accepted DEV; (3) unimplemented; (4) owner policy; (5) out of proposed bounded DEV.

| Capability | 1 Current code | 2 Accepted DEV overlap | 3 Unimplemented | 4 Owner policy | 5 Stay out unless separately scoped |
| --- | --- | --- | --- | --- | --- |
| Manufactured wage/markup/discount worksheet | B2 calculator + snapshot | E2-B2/B4/B5 | Posted split; server recompute; Quick Add entry | TX14-D1…D8 | SKU-WAC; deferred formula bases; product UI |
| Posted sale consideration | One `amountToman` to industry sales account | B4/C5/D/E/F/G | Component journals | Whether consideration must equal sealed snapshot | Tax-inclusive posting |
| Purchase acquisition cost | SID/WAC = contractual consideration | B3/C3/E/F/G | Landed/ancillary capitalization | TX14-D5 / C4 A1 | Historical 1400 repair |
| Jewelry / silver / coin / FX wage or trade fee | Absent; jewelry/silver deferred | E2-D/E/F/G | JWL-02 / SLV-02 / FX-03 fees | TX14-D9 | POS `6110` merchant fee (TX-17) |
| Returns with wage/discount | Original journals; unique-piece full return | E1-C3 + industry returns | `4500` matcher; component reverse | TX14-D8 | Restated market-price return |
| Direct inventory-balance edit | Movement-derived on-hand | E1/C3/C4 | Dedicated TX-15 overwrite suite | TX15-D1 | `remainingQuantity` editors |
| Display 750 equivalent | Posts nothing | C2/C3/C4/C5; ACC-14 | Professional UI | None for posting | Treating display grams as physical dest |
| C4 no-loss physical transform | Isolated lab only | E2-C4 bounded DEV/LAB | Commercial UI / PB sync | D5/D9; do not lift lab isolation here | Reopening C4; multi-source melt |
| Stocktake / shortage / surplus | No accounting document | None | Entire path | D6/D7; TX15-D2…D6 | Promoting legacy cash count |
| Process loss / melt loss | Fail-closed | C4 negative freeze only | Entire poster | D6 A/B/C; D8 | Invented loss journals |
| Same-identity native settlement | Delivery/receipt of original identity | C3/D/E/F/G | — | Keep | Cross-identity fulfilment without TX-16 |
| Toman AR/AP collection | Toman-only recognized AR/AP | E1 + industry + E2-H | — | Keep | Redesign of E2-H |
| Close Toman AR with FX/gold | Rejected / absent | Negative witnesses | Conversion settlement poster | TX16-D1…D8 | Hidden netting |
| FX-to-FX | Rejected | E2-D independent pools | Conversion poster | TX16-D4 | Fabricated Toman cash legs |
| Mixed Toman+USD close of one AR | Non-operational | P6-D3 example only | Atomic or sequenced mixed settlement | TX16-D5 | Implicit netting |
| Agreed vs market difference | Managerial display | E2-D T05 | Posted conversion P&L | FX-04 / TX16-D7 | Official translation |
| Native FX advance / recognized native AR | Blocked | E2-D opening native AR blocked | Native recognized AR/AP | TX16-D9 | Silent identity change |

---

## 5. Proposed bounded DEV scope (recommendation only)

Logical split is required. TX-14, TX-15, and TX-16 have different accepted overlaps, different policy blockers, and different posting surfaces. They must not be implemented as one undifferentiated package.

### 5.1 Recommended engineering stages — not authorized now

| Stage | Proposed label | Include only if later authorized | Prerequisite |
| --- | --- | --- | --- |
| **E2-TX-14** | Bounded manufactured wage/discount posting DEV | Manufactured unique-piece invoice-level labour/markup/discount lineage from the accepted B2 snapshot; sale consideration bound to sealed pre-tax commercial amount unless an explicit override document exists; wage posted separately from metal sales; discount not mixed into inventory cost; full unique-piece return reverses original posted components; SID/COGS unchanged by commercial wage; tax remains unposted | Independent scope acceptance + owner TX14 decisions + explicit implementation authorization |
| **E2-TX-15** | Bounded inventory-adjustment DEV | Movement-only correction with reason, permission, lineage, cutoff, and atomic reject of direct balance edit. **No** shortage/surplus/loss posting until D6/D7 are decided. **No** commercial C4 activation. Display equivalent remains non-posting | Independent scope acceptance + owner TX15 decisions. Shortage/loss remains blocked without D6/D7 |
| **E2-TX-16** | Bounded Toman-obligation conversion settlement DEV | Settle a recognized **Toman** AR/AP with a different real asset identity at an explicit agreed rate and rate time; two identities preserved; remaining Toman obligation exact; no implicit netting; original-cost reverse of the conversion settlement | Independent scope acceptance + owner TX16 decisions. FX-04 remains open. E2-H rails unchanged |

Do **not** start any stage from this document.

### 5.2 Proposed first bounded DEV inclusions

**TX-14 first slice (manufactured gold only):**

- Reuse accepted B2 snapshot math; do not redesign the calculator.
- Persist and post invoice-level `material`, `nonMetal`, `labour`, `markup`, `discount` as explicit lineage on the sale/purchase document.
- Recommended posting (unapproved): metal/non-metal/markup net of allocated discount → industry sales `4100`; labour → existing dormant `4500` if the owner selects split wage income; purchase-side supplier discount reduces acquisition cost, not revenue.
- SID carrying and COGS remain original acquisition cost. Wage on sale is not silently added to inventory cost.
- Unique-piece full return reverses original posted revenue/wage/AR and restores original SID carrying.
- Tax preview remains hypothetical and unposted.

**TX-15 first slice:**

- Prohibit any new path that edits on-hand, lot remaining, or cost-layer remaining except as a consequence of a posted movement.
- Optional capture-only stocktake session: counted vs book, reason, permission, custody/branch split, **zero** financial mutation.
- Preserve C4 lab no-loss as accepted reference; do not commercial-activate, do not add PB C4, do not treat display grams as dest.
- Shortage/surplus/process-loss posting remains fail-closed until D6/D7.

**TX-16 first slice:**

- Keep same-identity native settlement unchanged.
- Proposed conversion settlement closes a recognized **Toman** obligation with another real owned/received identity at an explicit agreed rate and rate time.
- Native remaining of a USD or gold obligation still cannot be closed by Toman collection.
- FX-to-FX, gold-to-FX, gold-to-silver, native recognized FX AR, and mixed three-asset atomic close stay deferred unless the owner includes them.
- E2-H bank/POS/check remains the Toman instrument path; conversion settlement must not recognize sale revenue again.

### 5.3 Industry allowance in the proposed first slices

| Industry | TX-14 | TX-15 | TX-16 |
| --- | --- | --- | --- |
| Manufactured gold | Proposed first slice | Capture-only / reject direct edit; no unique-piece “melt” | Toman AR/AP conversion settlement only if owner includes gold as settlement asset |
| Melted gold | No wage; melted quotation remains | C4 lab preserved; commercial melt/loss blocked | Same-identity gold fulfilment preserved; gold-to-Toman conversion of native gold obligation deferred |
| FX | Trade fee deferred | N/A as metal conversion | First slice may receive/deliver FX against Toman AR/AP; FX-to-FX deferred |
| Coin | Fee deferred | Piece count capture-only if later authorized | Coin-to-Toman conversion deferred unless owner includes |
| Silver | SLV-02 wage deferred | Weight capture-only; silver≠gold pools preserved | Silver conversion deferred |
| Jewelry | JWL-02 wage deferred | Unique-piece count capture-only; no silent piece rewrite | Jewelry conversion deferred |

---

## 6. Semantic and financial distinctions

### 6.1 TX-14 distinctions — must not be mixed without lineage and policy

| Term | Meaning in this proposal | Current engine |
| --- | --- | --- |
| Base goods price | Commercial metal/piece material amount before wage/markup/discount | B2 `materialRefToman` / jewelry piece consideration; not a separate posted component |
| Wage / اجرت | Service/making component; manufactured modes weight/percent/fixed | Worksheet only |
| Markup / سود | Commercial add-on distinct from wage | Worksheet only |
| Buy discount | Supplier reduction of acquisition consideration | Not a posted event; acquisition uses contractual `amountToman` |
| Sell discount | Reduction of commercial sale consideration | Worksheet; if posted, currently buried in net `amountToman` |
| Inventory acquisition cost | Historical SID/WAC carrying | Posted purchase consideration / opening historical cost |
| Operational ancillary cost | Shop operating expense, not inventory | Generic `6100` expense; POS fee is `6110` |
| Final agreed amount | Contractual consideration | `amountToman` / `agreedConsiderationToman` |
| Payable / receivable | Recognized Toman AP/AR after control transfer, plus remaining native obligations | Existing obligation engine |
| Historical inventory cost | SID or pooled WAC | Accepted E1-C2 / B3 / C3 / D / E / F / G |
| COGS | Original carrying released on delivery | Existing; returns use original evidence |
| Revenue | Recognized on control transfer | Industry sales accounts; wage account unused |
| Managerial margin | Revenue − COGS, not statutory profit | Existing reporting; commercial worksheet is not GP |
| Full / partial return | Reverse original consideration and original cost; unique pieces full-piece only | Accepted TX-13 bounded DEV |

GST/VAT/legal tax and official valuation stay out. ACC-20/21 remain DECISION.

### 6.2 TX-15 distinctions

| Term | Meaning | Current engine |
| --- | --- | --- |
| Positive / negative adjustment | Posted movement with reason | No accounting document |
| Shortage / surplus | Counted vs book difference | Unimplemented; D7 blocked |
| Quantity discrepancy vs cost discrepancy | Grams/pieces vs carrying | Must stay separate; cost follows accepted WAC/SID |
| Real purity conversion | Physical dest identity + conserved or recorded-loss pure gold | C4 lab no-loss only |
| Display-only equivalent | ACC-14 display | Posts nothing |
| Melt / physical conversion | Consume source, produce dest | C4 lab; commercial blocked |
| Fine-gold conservation | `Ad * Fd == As * Fs` unless recorded shortage | C4 enforces no-loss; shortage blocked |
| Process-loss policy | D6 A expense / B capitalize / C other | Unselected |
| Historical cost allocation | Transfer source carrying; do not use market quote | C4 W2 |
| Reason / lineage / audit / linked correction | Required TX-15 acceptance | C4 reversal lineage exists in lab only |
| Direct balance edit | Forbidden | Movement-derived on-hand |

### 6.3 TX-16 distinctions

| Term | Meaning | Current engine |
| --- | --- | --- |
| Settle obligation with a different asset | Close remaining identity A using identity B at explicit rate/time | Absent; Toman collection rejects non-Toman identity |
| FX → Toman / Toman → FX | Conversion settlement | Absent; FX trade is two same-identity legs |
| FX → FX | Convert one ISO to another | Rejected |
| Mixed gold/Toman/FX | One commercial settlement using more than one identity | Non-operational |
| Agreed vs actual settlement quantity | Contracted conversion quantity versus delivered/received quantity | Native remaining exact; no conversion remainder policy |
| Explicit rate and rate time | Agreed ratio + timestamp; market quote is not authority | Trade rate exists; conversion-settlement rate absent |
| Rounding and remaining obligation | Residual stays on original identity | Toman residual-safe allocation exists; conversion remainder absent |
| Agreed rate vs market | Managerial difference; not official FX P&L | E2-D display |
| Lineage | Every movement and financial line traces to the conversion event | Event/movement/obligation lineage exists; journal native identity incomplete |
| Advance / prepaid / incomplete | Toman advances accepted; native advances absent | Include native/mixed advances only if owner policy fits |
| Settlement return | Reverse with original identities and original cost | TX-13 original-cost returns exist; conversion reverse absent |

Forbidden: hidden netting, unapproved auto rates, fake identity, fabricated income/loss.

---

## 7. E2-C and E2-D overlap — explicit

**E2-C overlap:**

- C2/C5 display equivalent is TX-15-adjacent and already accepted as non-posting. E2-TX-core must preserve ACC-14 and must not post display grams.
- C3 same-fineness gold obligation, lot binding, and WAC are accepted. TX-16 must not convert a native gold obligation into Toman collection.
- C4 no-loss transform is accepted bounded DEV/LAB only. E2-TX-core must not reopen C4, lift `lab-c4-*` isolation, or claim MLT-03/TX-15 complete.
- C4 D6/D7/D8 remain blocked. A later TX-15 shortage/loss slice cannot inherit silent approval from C4.

**E2-D overlap:**

- Same-identity FX buy/sell, native receipt/delivery, Toman consideration, exact agreed ratio, and display-only market quotes are accepted. Those are **not** TX-16 conversion settlement.
- Cross-currency fulfilment is already rejected. TX-16 must not weaken that reject in order to “make conversion work.”
- FX-to-FX and gold-to-FX were deferred by the E2-D roadmap. They remain TX-16 / owner-policy items.
- Managerial spread is not posted fee and not official FX P&L. FX-04 stays DECISION.
- E2-H H-D15 deferred FX/gold bank. TX-16 must not redesign bank rails.

E2-TX-core must not reopen E2-A through E2-H without a concrete integrity defect.

---

## 8. Shared future-domain requirements

Any later authorized engineering must preserve:

- One ledger, one canonical writer, one `ZarReportingEngine`.
- Accepted WAC / SID engines.
- SQLite local authority; PocketBase server counterpart.
- Real product paths: Quick Add / Home / Cashbox / Person / Reports.
- Simple and Professional read the same financial source.
- Access control, workspace isolation, confirmed vs operational, historical cutoff, idempotency, concurrency, recovery, H2, lost-ack, corruption freeze.
- Integer Toman; exact decimal native quantities; no floats.
- Feature flag remains off outside isolated tests and non-release lab unless separately authorized.

Final Professional UI and GATE-06 are **not** authorized by this mission.

---

## 9. Owner decision table

None of these rows is approved. Recommendations are proposals for owner/accountant decision.

| ID | Topic | Existing behavior | Valid options | Recommendation | Reason | Financial / product effect | Include or defer | Related oracles |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| TX14-D1 | Wage income classification | Labour calculated, never posted to `4500`; sale nets into `4100` | A bundle wage into industry sales; B split wage to `4500`; C wage as contra/other | **B** for manufactured first slice | GLD-03 requires cost/revenue separation; `4500` already exists unused | Separate wage income; reports can show اجرت | Include in TX-14 first slice if owner selects B | TX14-A, TX14-C |
| TX14-D2 | Sale discount classification | Worksheet subtracts discount; ledger has no discount account | A net revenue; B contra-revenue; C expense | **A** for first slice, with explicit discount lineage on the document | Avoids inventing a new account before owner mapping; document lineage still separates discount from wage | Recognized sales = agreed net; COGS unchanged | Include lineage; account mapping owner-selected | TX14-A |
| TX14-D3 | Purchase discount | Acquisition = contractual consideration | A reduce inventory cost; B other income; C ignore | **A** | Purchase discount is not sales revenue | SID/WAC carrying = net acquisition | Include | TX14-B |
| TX14-D4 | Contractual amount vs sealed snapshot | Sale `amountToman` need not equal `preTaxCommercialToman` | A require equality; B allow explicit override document; C leave unbound | **B** | Current unbound amount can silently diverge from sealed wage/discount | Prevents hidden commercial rewrite | Include | TX14-A, TX14-N1 |
| TX14-D5 | Post-contract acquisition labour / landed cost | No capitalize-after-contract event; A1 historically Accountant | A capitalize to SID/WAC; B operating expense; C defer | **C defer** from first slice | No current poster; mixed-cost returns still policy-blocked | Avoids silent cost inflate | Defer | TX14-N2 |
| TX14-D6 | Markup classification | Worksheet `markupToman` only | A include in goods sales; B separate income | **A** | Markup is commercial goods margin, not wage | `4100` includes markup net of discount | Include | TX14-A |
| TX14-D7 | Non-metal / stone commercial | Adds to invoice; design: does not enter metal COGS | A commercial add-on only; B capitalize stone cost | **A** for manufactured first slice | B2 already separates non-metal from metal COGS; jewelry stone cost already in piece SID | Do not reopen E2-G | Include manufactured rule; jewelry wage deferred | TX14-A |
| TX14-D8 | Return of wage/discount sale | Original journals; `4500` not in matcher | A reverse original posted components; B restate to current snapshot | **A** | TX-13 original-cost rule | Full unique-piece return restores original SID and original recognized amounts | Include | TX14-C |
| TX14-D9 | Jewelry / silver / coin / FX wage or trade fee | Deferred by E2-G / E2-F / E2-D / E2-E | A include now; B defer | **B defer** | Those IDs have separate product contracts | First slice stays manufactured | Defer | — |
| TX14-D10 | Tax / official invoice | Hypothetical preview only | A keep preview; B post liability | **A** | ACC-21 open; GST/VAT forbidden without owner | No tax liability posting | Defer posting | TX14-N3 |
| TX15-D1 | Direct inventory edit | Movement-derived; legacy cash count ≠ accounting | A continue reject; B allow supervised overwrite | **A** | TX-15 acceptance forbids balance edit | On-hand remains movement-derived | Include as invariant | TX15-N1 |
| TX15-D2 | Stocktake posting | No accounting count | A capture-only; B post shortage/surplus after D7; C defer all | **A** until D7 | D7 unselected | Count can be evidenced without inventing P&L | Capture-only in first slice | TX15-A |
| TX15-D3 | Shortage classification | D7 blocked | A expense; B reduce carrying; C other | **No selection** | Accountant/owner required | Shortage poster stays fail-closed | Defer posting | TX15-N2 |
| TX15-D4 | Surplus classification | Unimplemented | A income; B contra-cost; C unknown hold | **No selection** | Same | Surplus poster stays fail-closed | Defer posting | TX15-N2 |
| TX15-D5 | Process loss D6 | C4 fail-closed | A expense; B capitalize; C other | **No selection** | D6 blocked | No melt-loss journal | Defer | TX15-N3 |
| TX15-D6 | Commercial C4 activation | Lab-only | A keep lab; B commercial no-loss; C wait specialist | **A** | D5/D9 unactivated; specialist approval not recorded | Do not lift isolation | Defer commercial C4 | TX15-B |
| TX15-D7 | Display vs physical | Display posts nothing | A preserve; B post display dest | **A** | ACC-14 | No silent identity change | Include as invariant | TX15-C |
| TX16-D1 | Close Toman AR with FX | Rejected | A allow at explicit agreed rate/time; B forbid; C require two trades | **A** for first slice | Iranian mixed settlement need; identities remain real | Toman AR decreases; FX inventory increases; no sale revenue | Include if owner selects A | TX16-A |
| TX16-D2 | Close native USD/gold obligation with Toman | Rejected | A keep reject; B allow conversion | **A** for first slice | Native obligation identity is the accepted contract | Prevents implicit conversion | Include as invariant | TX16-N1 |
| TX16-D3 | Rate authority | Trade rate exact; market display-only | A agreed settlement rate + time; B original trade rate; C live market | **A** | TX-16 requires rate at the conversion event | Market difference stays managerial | Include | TX16-A, TX16-N2 |
| TX16-D4 | FX-to-FX | Rejected | A two Toman-legged trades; B direct conversion poster | **A defer direct poster** | E2-D deferred FX-to-FX; cost and identity rules unset | Independent pools preserved | Defer | TX16-N3 |
| TX16-D5 | Mixed Toman + USD close | Non-operational | A sequenced same-event lines; B atomic mixed event; C defer | **B** only after D1/D3; otherwise **C** | Need explicit remaining Toman and residual FX | One event may contain two identity lines if authorized | Propose, do not treat as approved | TX16-B |
| TX16-D6 | Conversion remainder / rounding | No conversion remainder policy | A residual stays on original Toman obligation; B force full close; C reject inexact | **A** with integer Toman | Existing residual-safe Toman rule | Remaining AR/AP exact | Include | TX16-A |
| TX16-D7 | Agreed vs market / realized conversion difference | Managerial only | A display only; B post managerial difference; C official FX | **A** | FX-04 / ACC-21 open; no fabricated P&L | Journals ignore market quote | Include as invariant | TX16-C |
| TX16-D8 | Conversion carrying of received FX/gold | N/A | A agreed Toman equivalent; B current pool WAC; C market | **A** | Settlement asset cost must have lineage to the agreed conversion | Received FX carrying = agreed Toman closed | Include | TX16-A |
| TX16-D9 | Native advances / recognized native AR | Blocked / Toman-only advances | A keep Toman advances; B add native advances | **A** for first slice | Avoids new obligation identities | Partial Toman settlement remains | Defer native advances | TX16-N4 |
| TX16-D10 | Conversion reversal | Absent | A linked reverse restoring original identities and agreed cost; B restated market reverse | **A** | TX-13 original identity/cost | Reverse reopens original Toman remaining | Include | TX16-D |
| TX16-D11 | E2-H interaction | Toman instruments accepted | A reuse E2-H unchanged; B add FX bank | **A** | H-D15 deferred FX/gold bank | Bank/POS/check not redesigned | Include as invariant | TX16-N5 |

---

## 10. Independent numerical oracles

Design-level witnesses only. **Not executed. Not PASS.** Amounts integer Toman. Native quantities exact decimal. None of these oracles is owner-approved policy. Expected values are specified here **before** any implementation and must not be taken from future engine output.

Each fixture is independent and restarts from the stated opening.

### 10.1 Common opening unless a fixture overrides

- Physical cash main: `100,000,000`
- Bank A confirmed: `50,000,000` (E2-H accepted; TX-16 must not change bank rails)
- Customer C1 AR: `0` unless fixture states otherwise
- Supplier S1 AP: `0` unless fixture states otherwise
- Manufactured piece P1: not owned unless fixture states otherwise
- USD owned: `0` unless fixture states otherwise
- `gold:750` owned: `0` unless fixture states otherwise

### Oracle TX14-A — manufactured sale with wage, markup, and discount

Opening: cash `100,000,000`. Piece P1 acquired and paid at SID `12,000,000`. Snapshot: material `10,000,000`; labour `1,500,000`; markup `500,000`; discount `1,000,000`; pre-tax commercial `11,000,000`. Tax preview, if shown, is unposted.

Order: T0 acquire/pay; T1 sale agreement; T2 delivery/control transfer; T3 later Toman collection `11,000,000`.

Recommended journals if TX14-D1-B / D2-A / D6-A were later approved:

| Step | Cash | C1 AR | Inventory carrying | `4100` | `4500` | COGS | Managerial margin |
| --- | --- | --- | --- | --- | --- | --- | --- |
| T0 acquire paid | 88,000,000 | 0 | 12,000,000 | 0 | 0 | 0 | 0 |
| T2 delivery | 88,000,000 | 11,000,000 | 0 | 9,500,000 | 1,500,000 | 12,000,000 | −1,000,000 |
| T3 collection | 99,000,000 | 0 | 0 | 9,500,000 | 1,500,000 | 12,000,000 | −1,000,000 |

T2 journals: Dr AR `11,000,000` / Cr `4100` `9,500,000` / Cr `4500` `1,500,000`; Dr COGS `12,000,000` / Cr Inventory `12,000,000`.  
`9,500,000 = 10,000,000 + 500,000 − 1,000,000`. Wage is not added to SID. T3: Dr Cash / Cr AR; no second revenue/COGS.

Cutoff after T2: AR `11,000,000`; cash `88,000,000`; revenue components as above.

Negative:

- Post tax-inclusive amount: reject; no journal.
- Discount `12,000,001` against pre-discount `12,000,000`: reject.
- Direct remaining-quantity edit of P1: reject.
- Same-key replay of T2: zero additional effect.

### Oracle TX14-B — purchase discount reduces acquisition cost

Opening cash `100,000,000`. Contractual piece price `12,000,000`; supplier discount `1,000,000`; agreed acquisition `11,000,000`.

T1 receive unpaid: Dr Inventory `11,000,000` / Cr AP `11,000,000`; piece owned; SID `11,000,000`.  
T2 pay: Dr AP / Cr Cash; cash `89,000,000`.  
No sales revenue. No wage income.

Reject: capitalizing the undiscounted `12,000,000` while paying `11,000,000` without a linked discount document.

### Oracle TX14-C — full return of TX14-A sale

After TX14-A T2, before collection: full unique-piece return.

Restore: piece owned; SID `12,000,000`; C1 AR `0`; `4100` `0`; `4500` `0`; COGS `0`. Cash unchanged. Reverse original posted components, not current market or a new snapshot.

Reject: partial unique-piece return; return using restated wage; return that credits `4500` if the original sale never posted `4500`.

### Oracle TX14-N1 — unbound consideration

Sealed pre-tax `11,000,000`. Posted sale `amountToman` `10,000,000` with no override document: reject if TX14-D4-B is later approved. Current engine allows this; the oracle records the proposed future reject, not current behavior.

### Oracle TX14-N2 — post-contract labour capitalize

After T0 acquisition `12,000,000`, a later workshop labour `800,000` without TX14-D5 approval: reject capitalization. First slice does not add this event.

### Oracle TX14-N3 — tax preview

Hypothetical 10% on `11,000,000` = `1,100,000`; preview `12,100,000`. Posting `12,100,000` rejects. No tax liability account movement.

### Oracle TX15-A — capture-only stocktake

Opening: `gold:750` book `75.000` g; carrying `1,500,000,000`; cash `100,000,000`.

Count session: counted `74.500` g; reason `شمارش ویترین`; permission owner.

Result: session records book `75.000`, counted `74.500`, difference `0.500`. On-hand remains `75.000`. Carrying remains `1,500,000,000`. No journal. No P&L.

Cutoff during open session: reports still show book quantity.

Negative: posting shortage without D7 reject; silent remaining rewrite reject.

### Oracle TX15-B — preserve accepted C4 W2; do not reopen

Lab-only reference: opening carrying `1,500,000,000` on the source pool fixture; `75@740 → 74@750`; after accepted transform, source carrying `750,000,000`, dest `1,010,000,000`, total `1,760,000,000`, inventory gold GL unchanged. Commercial workspace transform reject. Display dest reject. This oracle is a preservation witness, not new TX-15 engineering.

### Oracle TX15-C — display equivalent posts nothing

`100` g @ `740` → pure `74` g; 750-equivalent `98.666666666667` g. Journals: none. Native `gold:740` quantity unchanged.

### Oracle TX15-N1 — direct balance edit

Attempt to set `gold:750` on-hand from `75.000` to `74.500` without a movement: reject; durable identity unchanged.

### Oracle TX15-N2 — shortage posting blocked

Counted shortage `0.500` g with D7 unselected: posting reject; freeze/degraded not required if the command never becomes durable; on-hand unchanged.

### Oracle TX15-N3 — process loss blocked

`100g@740 → 98g@750` with pure-gold loss: C4/TX-15 poster reject until D6. No invented expense journal.

### Oracle TX16-A — close Toman AR with USD at explicit rate

Opening: C1 recognized Toman AR `100,000,000`; USD owned `400.00`; USD carrying `40,000,000`; cash `50,000,000`; Bank A `50,000,000`.

T1 agreement: settle `60,000,000` of C1 AR with `200.00` USD at agreed `300,000` Toman per USD; rate time T1. `200.00 × 300,000 = 60,000,000`.

T2 receive `200.00` USD:

- USD owned `600.00`
- USD carrying `100,000,000` if TX16-D8-A
- C1 AR `40,000,000`
- Cash `50,000,000`; Bank A `50,000,000`
- Revenue `0`; COGS `0`; no FX gain/loss

T3 collect remaining `40,000,000` Toman: cash `90,000,000`; AR `0`.

Cutoff after T2: AR `40,000,000`; USD `600.00`.

Journals T2 recommended: Dr USD inventory `60,000,000` / Cr AR `60,000,000`, with native movement `+200.00` `currency:USD` and lineage to T1 rate/time.

Negative:

- Use market `310,000` automatically: reject.
- Collect Toman against a remaining native USD obligation: reject; native remaining unchanged.
- Hidden netting of unrelated gold grams: reject.
- Same-key replay: zero additional effect.
- Workspace W2 cannot settle W1 AR.

### Oracle TX16-B — mixed Toman cash + USD against one AR

Opening: C1 AR `100,000,000`; cash `50,000,000`; USD owned `400.00`; carrying `40,000,000`.

T1: receive `40,000,000` Toman cash **and** `200.00` USD @ `300,000`.  
Result: cash `90,000,000`; USD `600.00`; carrying `100,000,000`; AR `0`; revenue `0`.

If the owner later selects sequenced rather than atomic mixed settlement, the same ending numbers must hold after both authorized steps, with remaining AR `60,000,000` after the cash step.

Reject: treating the USD receipt as a USD sale; recognizing `60,000,000` revenue.

### Oracle TX16-C — agreed versus market

After TX16-A T2, market sell quote `310,000`. Managerial display may show USD `600.00 × 310,000 = 186,000,000` versus book `100,000,000`. Journals unchanged. Missing quote → unavailable, not book substitution. No official FX P&L.

### Oracle TX16-D — reverse conversion settlement

After TX16-A T2, linked reverse of the USD conversion:

- USD owned `400.00`; carrying `40,000,000`
- C1 AR `100,000,000`
- Cash unchanged
- Original agreed rate/time remain in lineage

Reject: reverse at a new market rate; reverse that leaves native USD and still reduces AR.

### Oracle TX16-N1 — native obligation identity

USD remaining `600` after partial native receipt. Toman collection against that USD obligation: reject; remaining `600`.

### Oracle TX16-N2 — unapproved auto rate

Conversion command without explicit agreed rate or rate time: reject; AR and USD unchanged.

### Oracle TX16-N3 — FX-to-FX

USD obligation fulfilment from EUR stock: reject. Direct USD→EUR conversion poster: absent / reject in first slice.

### Oracle TX16-N4 — native advance

Customer pays `200.00` USD as advance against future Toman sale: reject in first slice; cash/USD/AR unchanged.

### Oracle TX16-N5 — E2-H rail unchanged

Accepted POS capture of Toman AR still Dr POS-clearing / Cr AR. Conversion settlement must not be implemented by rewriting POS capture. FX bank remains deferred.

### Oracle TX16-N6 — inexact residual

AR `100,000,000`; receive `199.00` USD @ `300,000` = `59,700,000`. Remaining AR `40,300,000` if TX16-D6-A. Reject silent write-off of `300,000`.

---

## 11. Independent acceptance criteria for a later engineering package

If a stage is later authorized, independent acceptance would require executable witnesses, not this document:

1. Positive oracles for the authorized stage match independently specified numbers.
2. Negative oracles reject atomically with unchanged durable identity.
3. Accepted E2-A…H regressions remain green; C4 lab isolation preserved; E2-H rails unchanged.
4. Dart/SQLite and PocketBase counterparts agree, or unsupported server paths fail closed.
5. Recovery / H2 / lost-ack / corruption freeze / cutoff / workspace isolation / restricted reader.
6. Simple and Professional read the same source.
7. Quick Add / Home / Cashbox / Person / Reports consume the canonical writer, not a second engine.
8. TX-14/15/16 remain PLANNED unless a later owner product decision says otherwise.
9. Two live SKIPs are not PASS. Device QA and production are separate.
10. Registry InitialStatus unchanged. No new CI pin for docs-only work.

This documentation task executed **no** E2-TX-core tests.

---

## 12. Proposed implementation order if later authorized

1. Independent review of this design/scope.
2. Owner decisions on the rows required for the chosen stage.
3. Explicit owner implementation authorization for **one** stage, starting with E2-TX-14 unless the owner chooses otherwise.
4. Engineering on a new stacked branch from the then-current accepted pointer; do not modify accepted E2-H engineering `9d43c2d…`.
5. Independent implementation review. No self-acceptance.

Do not start E2-TX-15 shortage/loss posting before D6/D7. Do not start FX-to-FX before TX16-D4. Do not start E3.

---

## 13. Real risks

- Treating B2 worksheet labour/discount as posted TX-14 completion.
- Splitting wage onto `4500` without extending the return matcher.
- Mixing purchase discount into sales revenue, or sale discount into SID.
- Promoting display 750 grams or legacy cash count to physical conversion/adjustment.
- Commercial-activating C4 or posting D6/D7/D8 loss without specialist/owner policy.
- Implementing TX-16 by weakening same-identity collection rejects.
- Hidden netting across gold/USD/Toman person buckets.
- Using market quotes as conversion authority or fabricating FX gain/loss.
- Redesigning accepted E2-H bank/POS/check to carry conversion.
- Journal lines remaining Toman-only while claiming per-line native identity.
- Coverage-bucket upgrades or product-status upgrades from a design document.

---

## 14. Remaining blockers

- Independent scope review of this document has not occurred.
- Owner decisions TX14-D*, TX15-D*, TX16-D* are unapproved.
- D6/D7/D8 remain blocked.
- FX-04 / ACC-20/21 remain DECISION.
- C4 commercial activation D5/D9 remains unactivated; specialist approval not recorded.
- TX-17/TX-18 remain PLANNED despite bounded E2-H DEV acceptance.
- GATE-06 OPEN. E3 not started. ECC FALLBACK.
- Two live Flutter SKIPs remain; Device QA and production were not executed for E2-H acceptance and are not executed here.

---

## 15. Requirement coverage matrix (this documentation task)

| ID | Register InitialStatus | Current coverage note | This task |
| --- | --- | --- | --- |
| TX-14 | PLANNED | PARTIAL via B2 worksheet; no poster | Design/scope prepared only; still PLANNED |
| TX-15 | PLANNED | PARTIAL via C4 lab no-loss; shortage unimplemented | Design/scope prepared only; still PLANNED |
| TX-16 | PLANNED | MISSING / NOT_IMPLEMENTED | Design/scope prepared only; still PLANNED |
| GLD-03 | PLANNED | PARTIAL via B2 | Unchanged; not completed |
| MLT-03 | PLANNED | PARTIAL via C4 | Unchanged; not completed |
| TX-17 | PLANNED | Bounded E2-H DEV accepted | Unchanged PLANNED |
| TX-18 | PLANNED | Bounded E2-H DEV accepted; endorsement deferred | Unchanged PLANNED |
| FX-04 | DECISION | Open | Unchanged |
| ACC-20/21 | DECISION | Open | Unchanged |
| GATE-06 | OPEN | Open | Unchanged |

No product-status upgrade is made from bounded DEV acceptance or from this design document.

---

## 16. STOP

**STOP: E2-H — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.**  
**STOP: E2-TX-core — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW AND EXPLICIT OWNER IMPLEMENTATION AUTHORIZATION.**  
**STOP: E2-TX-core ENGINEERING — NOT STARTED.**  
**STOP: E3 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next authorized action: independent E2-TX-core design/scope review. Do not self-accept. Do not start engineering. Do not merge.
