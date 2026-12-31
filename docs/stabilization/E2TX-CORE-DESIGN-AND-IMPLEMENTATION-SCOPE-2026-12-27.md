# E2-TX-core — DESIGN AND IMPLEMENTATION SCOPE

**Package status:** **E2-TX-core DESIGN/SCOPE — ACCEPTED — BOUNDED STAGED DEV SCOPE ONLY.** Independent acceptance [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) on pointer `c2655aefa2b104d7040b5c95cb98d93bca949011` / blob `5385554b63d7e69329784cf993f23c83733765f8`.  
**Engineering status:** **E2-TX-14 IMPLEMENTATION — ACCEPTED — BOUNDED MANUFACTURED GOLD WAGE / DISCOUNT DEV SCOPE ONLY.** Independent acceptance `6530202273`. Historical engineering `91e80ea…` review `6522523371` remains **NOT ACCEPTED**. Correction engineering `2f52d17…` review `6523001584` remains **NOT ACCEPTED**. Residual-closure engineering `bc40df5…` review `6527903271` remains **NOT ACCEPTED**. Final-narrow residual engineering `2ef49ae…` review `6529156478` remains **NOT ACCEPTED**. E2-TX-15 IMPLEMENTATION — ACCEPTED — BOUNDED OBSERVATIONAL STOCKTAKE CAPTURE-ONLY DEV SCOPE ONLY. Independent acceptance `6542358749`. Original engineering `383057c…` remains **NOT ACCEPTED** by review `6533506445`. R1–R5 correction engineering `cc9fd1f…` remains **NOT ACCEPTED** by review `6534948795`. Residual engineering `550320b…` remains **NOT ACCEPTED** by review `6536338308`. Final-narrow engineering `d92dcde…` remains **NOT ACCEPTED** by review `6537204502`. Accepted sealed-replay engineering `963185a…` independently accepted by `6542358749`. E2-TX-16 IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT CLOSURE REVIEW. Original engineering `4a171808fb8020771ba1f76b577dfecc04aa9e2c` remains **NOT ACCEPTED** by independent review `6550810224`. R1–R5 correction engineering `1582f109544187847662034a9df846a9c5c806d1` / tree `e12cadab337206863afc5b40fa8b89bad70f4c6f` remains **NOT ACCEPTED** by independent review `6558510101`. Residual R1a/R3a/R5a correction engineering `b106ae83a3112d00f536eacc4965842f043928f9` / tree `190563ece7c5f6c36b9f1ee62503dbe0f4668852` remains **NOT ACCEPTED** by independent review `6559850263`. R3a-final / R5a-final correction engineering `1798a5c13051e0d9de248d52066d9ede20421e66` / tree `c929377fa0e2f7f9beee3f2a20695bd252e8ab43` remains **NOT ACCEPTED** by independent review `6561535923`. R3a-final-c1 / R3a-final-c2 / R5a-final-c correction engineering `b0a125443b296847d94b4c215da0ee440ceedcc0` / tree `7f1018d7f26342f184e6456f357d2921959ebe72` remains **NOT ACCEPTED** by independent review `6564141689`. Complete AR lineage / accepted E2-H interop correction engineering `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` / tree `32521881fa185242bc7d3cb22ee694782a941867` remains **NOT ACCEPTED** by independent review `6566914322`. Implicit ordinary collection lineage correction engineering `d2adb2aa8fe20daad442c2006c2f961db209b7bd` / tree `b0e39c6abfc252a1a57db43dc67404db0bbf1260` remains **NOT ACCEPTED** by independent review `6574395156`. Historical implicit target causality correction engineering `3044125bd6c31baec608a4ec5b8c9a42fff205f6` / tree `a566f99d4a9c7fc96844a2b8c6ebf1045f200181` is **NOT ACCEPTED** pending independent closure review.  
**Date:** 2026-12-27 / consolidated documentation correction 2026-12-27 / independent scope acceptance and E2-TX-14 implementation recording 2026-12-27  
**This document:** accepted bounded DEV design/scope. Independent review `6521987453` accepted the corrected scope. The owner later approved TX14-D1…D13 and authorized E2-TX-14 bounded DEV implementation only. Independent review `6530202273` later accepted the bounded E2-TX-14 DEV implementation. This remains **not** product acceptance and **not** a merge/production authorization. E2-TX-15 owner decision package records owner TX15-D1…D7. The owner later authorized bounded capture-only E2-TX-15 implementation. Independent review `6533506445` found original engineering `383057c…` **NOT ACCEPTED**. R1–R5 correction engineering `cc9fd1f…` remains **NOT ACCEPTED** by review `6534948795`. Residual engineering `550320b…` remains **NOT ACCEPTED** by review `6536338308`. Final-narrow engineering `d92dcde…` remains **NOT ACCEPTED** by review `6537204502`. Accepted sealed-replay engineering `963185a…` was independently accepted by `6542358749` as bounded capture-only DEV only. E2-TX-16 IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT CLOSURE REVIEW.  
**Historical uncorrected-scope review:** [`6521940998`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521940998) — **NOT ACCEPTED YET** on pointer `e4036a8b8d4266438acccc2b5af0aa9452e50ddd` / blob `d59a5bb4deb1e29822aa2eccd40297dc77160a71`. TX-S1–TX-S4 required. That historical verdict is preserved and is not rewritten.  
**This correction:** documentation-only response to TX-S1–TX-S4. Independent review `6521987453` later accepted the corrected scope. The original correction text is preserved.  
**Predecessor:** E2-H **ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY** (independent review [`6521852428`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521852428); accepted engineering `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c`; tree `443f860880f4885016d2540be582b28bfce041e7`; reviewed evidence `5d643c055fe2c7d4674580a6d3960cf857610856`; reviewed pointer `dd10514668f3c41dca7059515c610838b15ab3ba`; accepted scope `803334e7baab1d2a1c5e9799e151c0859f7e6346`; scope acceptance `6516408994`; exact engineering CI pin Draft [#243](https://github.com/sepehrraeisi/ZAR/pull/243)). H-R2b and H-R5c are CLOSED on the accepted engineering SHA.  
**Accepted engineering baseline:** unchanged `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c` / tree `443f860880f4885016d2540be582b28bfce041e7`. This documentation task must not modify that engineering tree.  
**Requirements registry blob:** `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` — 153 unique IDs; InitialStatus unchanged.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **TX-14**, **TX-15**, **TX-16**.  
**Directly applicable dependencies (registry IDs only):** **GLD-03**, **MLT-03**, **SLV-02**, **SLV-03**, **JWL-02**, **FX-03**, **FX-04**, **MIX-01**, **TX-01/02/03/04/05/06/07/09/10/11/12/13/19**, **ACC-01/02/03/04/06/07/08/09/10/12/13/14/15/16/18/19/22/23/24**, **RPT-01/13**, **CAP-01/02**, **PRD-02/03/05**, **SYS-03/04/05/07/08/11/12/13/14/15/17**, **GATE-07**.  
**Remain product-incomplete / open:** **TX-14 / TX-15 / TX-16** stay PLANNED. **TX-17 / TX-18** stay PLANNED. **GLD-03** PLANNED. **MLT-03** PLANNED. **JWL-01** DESIGN; **JWL-02/03/04** PLANNED. **SLV-01** DESIGN; **SLV-02** PARTIAL; **SLV-03** PLANNED. **FX-01/02/03** PARTIAL; **FX-04** DECISION. **ACC-20/21** DECISION. **MIX-01** DESIGN. **RPT-14** DESIGN. **GATE-06** OPEN.  
**153 Requirement IDs / InitialStatus:** unchanged.

Independent review `6521987453` accepted this corrected bounded staged DEV scope. The owner then approved TX14-D1…D13 and authorized E2-TX-14 bounded DEV implementation only. TX-15/TX-16 remain unauthorized. Independent review `6522523371` found historical engineering `91e80ea…` **NOT ACCEPTED**. Independent review `6523001584` found correction engineering `2f52d17…` **NOT ACCEPTED**. Residual-closure engineering `bc40df5…` remains **NOT ACCEPTED** by independent review `6527903271`. Final-narrow residual engineering `2ef49ae…` remains **NOT ACCEPTED** by independent review `6529156478`. Accepted E2-TX-14 engineering `7d1d31f…` was independently accepted by `6530202273` as bounded DEV only. TX14-R2a-final-c CLOSED. E2-TX-15 owner authorization is recorded. Original engineering `383057c…` remains **NOT ACCEPTED** by review `6533506445`. R1–R5 correction engineering `cc9fd1f…` remains **NOT ACCEPTED** by review `6534948795`. Residual engineering `550320b…` remains **NOT ACCEPTED** by review `6536338308`. Final-narrow engineering `d92dcde…` remains **NOT ACCEPTED** by review `6537204502`. Accepted sealed-replay engineering `963185a…` was independently accepted by `6542358749` as bounded capture-only DEV only. E2-TX-16 IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT CLOSURE REVIEW.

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
| C4 accepted W2 witness (preserve; do not reopen) | Opening `gold:740` `150` g / `1,500,000,000` and existing `gold:750` `26` g / `260,000,000`; total `1,760,000,000`. Lab `75@740 → 74@750` transfers carrying `750,000,000`. Ending source `75` g / `750,000,000`; dest `100` g / `1,010,000,000`; total `1,760,000,000`; inventory gold GL unchanged | This is accepted lab behavior, not product TX-15 |
| Loss / shortage / fees / byproducts | Fail-closed rejects. Design mass example `100g@740 → 98g@750` is **not** a posting oracle. Unresolved **C4-D6 / C4-D7 / C4-D8** blocked. Independently authenticated specialist approval not recorded | Entire posting path absent |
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

**Accepted overlap (do not redesign):** E2-D same-identity FX buy/sell, Toman consideration legs, display-only rates, managerial spread; E2-C3/C5 native gold obligations; E2-E/F/G analogous native settlement; E2-H Toman instruments. E2-D deferred FX-to-FX and gold-to-FX. Coverage TX-16 remains **PLANNED**. Original bounded DEV implementation `4a17180…` is **NOT ACCEPTED** by review `6550810224`. R1–R5 correction `1582f10…` remains **NOT ACCEPTED** by review `6558510101`. Residual correction `b106ae8…` is **NOT ACCEPTED** by review `6559850263`. R3a-final / R5a-final correction `1798a5c…` remains **NOT ACCEPTED** by review `6561535923`. R3a-final-c1 / R3a-final-c2 / R5a-final-c correction `b0a1254…` remains **NOT ACCEPTED** by review `6564141689`. Complete AR lineage / accepted E2-H interop correction `638c149…` remains **NOT ACCEPTED** by review `6566914322`. Implicit ordinary collection lineage correction `d2adb2a…` remains **NOT ACCEPTED** by review `6574395156`. Historical implicit target causality correction `3044125…` remains **NOT ACCEPTED** pending independent closure review.

---

## 4. Capability matrix — existing / accepted / unimplemented / policy / out of scope

For each capability: (1) current code; (2) previously accepted DEV; (3) unimplemented; (4) owner policy; (5) out of proposed bounded DEV.

| Capability | 1 Current code | 2 Accepted DEV overlap | 3 Unimplemented | 4 Owner policy | 5 Stay out unless separately scoped |
| --- | --- | --- | --- | --- | --- |
| Manufactured wage/markup/discount worksheet | B2 calculator + snapshot | E2-B2/B4/B5 | Posted split; server recompute; Quick Add entry | TX14-D1…D8 | SKU-WAC; deferred formula bases; product UI |
| Posted sale consideration | One `amountToman` to industry sales account | B4/C5/D/E/F/G | Component journals; first-slice equality to sealed pre-tax | TX14-D4; override deferred | Tax-inclusive posting |
| Purchase acquisition cost | SID/WAC = contractual consideration | B3/C3/E/F/G | Landed/ancillary capitalization | TX14-D5 / C4 A1 | Historical 1400 repair |
| Jewelry / silver / coin / FX wage or trade fee | Absent; jewelry/silver deferred | E2-D/E/F/G | JWL-02 / SLV-02 / FX-03 fees | TX14-D9 | POS `6110` merchant fee (TX-17) |
| Returns with wage/discount | Original journals; unique-piece full return | E1-C3 + industry returns | `4500` matcher; component reverse | TX14-D8 | Restated market-price return |
| Direct inventory-balance edit | Movement-derived on-hand | E1/C3/C4 | Dedicated TX-15 overwrite suite | TX15-D1 | `remainingQuantity` editors |
| Display 750 equivalent | Posts nothing | C2/C3/C4/C5; ACC-14 | Professional UI | None for posting | Treating display grams as physical dest |
| C4 no-loss physical transform | Isolated lab only | E2-C4 bounded DEV/LAB | Commercial UI / PB sync | D5/D9; do not lift lab isolation here | Reopening C4; multi-source melt |
| Stocktake / shortage / surplus | No accounting document | None | Entire path | Capture-only TX15-D2; shortage/surplus remain blocked by unresolved **C4-D7** | Promoting legacy cash count |
| Process loss / melt loss | Fail-closed | C4 negative freeze only | Entire poster | Unresolved **C4-D6** / **C4-D8**; not TX15-D6/D7 | Invented loss journals |
| Same-identity native settlement | Delivery/receipt of original identity | C3/D/E/F/G | — | Keep | Cross-identity fulfilment without TX-16 |
| Toman AR/AP collection | Toman-only recognized AR/AP | E1 + industry + E2-H | — | Keep | Redesign of E2-H |
| Close Toman AR with received FX | Rejected / absent | Negative witnesses | Receive-only conversion settlement poster | TX16-D1…D8 | Hidden netting; AP payment with FX deferred |
| Pay Toman AP with owned FX / gold / other assets | Rejected / absent | Negative witnesses | Entire outgoing conversion path | TX16-D12 | Unbalanced WAC vs agreed liability; silent P&L |
| FX-to-FX | Rejected | E2-D independent pools | Conversion poster | TX16-D4 | Fabricated Toman cash legs |
| Mixed Toman+USD close of one AR | Non-operational | P6-D3 example only | Atomic or sequenced mixed settlement | TX16-D5 | Implicit netting |
| Agreed vs market difference | Managerial display | E2-D T05 | Posted conversion P&L | FX-04 / TX16-D7 | Official translation |
| Native FX advance / recognized native AR | Blocked | E2-D opening native AR blocked | Native recognized AR/AP | TX16-D9 | Silent identity change |

---

## 4A. Historical independent review and consolidated correction

Independent review [`6521940998`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521940998) inspected pointer `e4036a8b8d4266438acccc2b5af0aa9452e50ddd` / scope blob `d59a5bb4deb1e29822aa2eccd40297dc77160a71` and recorded **NOT ACCEPTED YET**. Required narrow documentation corrections: **TX-S1**, **TX-S2**, **TX-S3**, **TX-S4**. The historical pointer, blob, and verdict remain frozen.

This revision is the documentation-only response. It does not authorize engineering, does not approve owner policy, and does not rewrite the historical review.

| Finding | Historical gap | This documentation response |
| --- | --- | --- |
| **TX-S1** | Proposed goods credit `4100 = goods+markup−discount` could become negative; wage/discount/non-positive allocation incomplete; TX14-D4 recommended an undefined override; return after full collection unspecified | Explicit first-slice discount allocation against goods only; reject discount above goods; wage posted in full; D4 recommend **A** equality and defer override; return-after-collection oracle; workspace-safe `4500`; PocketBase authoritative component validation |
| **TX-S2** | TX-15 stage mixed movement correction with optional capture; W2 opening incomplete; C4-D6/D7/D8 could be confused with TX15-D6/D7 | First slice capture-only observational count; full identity fields; zero financial/physical/GL/cost/book mutation; C4 identifiers preserved; W2 opening/ending completed |
| **TX-S3** | TX-16 scope said Toman AR/AP with FX or gold without specifying direction; AP payment with owned FX cannot balance without a chosen policy | First slice receive-only FX against recognized Toman AR; mixed Toman+FX receipt if later approved; AP/gold/FX-to-FX/native AR/advances/FX bank/implicit conversion explicitly deferred |
| **TX-S4** | No true fractional-Toman oracle; agreement vs receipt unseparated; mixed atomicity underspecified; reverse after WAC disposition could create negative carrying | `0.01 × 300,050 = 3,000.5` oracle; integer-Toman reject recommended; residual stays on original Toman AR; agreement without control transfer posts nothing; mixed atomic one-event; reverse after WAC disposition fail-closed |

---

## 5. Proposed bounded DEV scope (recommendation only)

Logical split is required. TX-14, TX-15, and TX-16 have different accepted overlaps, different policy blockers, and different posting surfaces. They must not be implemented as one undifferentiated package.

### 5.1 Recommended engineering stages — not authorized now

| Stage | Proposed label | Include only if later authorized | Prerequisite |
| --- | --- | --- | --- |
| **E2-TX-14** | Bounded manufactured wage/discount posting DEV | Manufactured unique-piece invoice-level labour/markup/discount lineage from the accepted B2 snapshot; sale consideration **equal** to sealed pre-tax commercial amount in the first slice; wage posted separately from goods sales; sale discount allocated only against goods components; wage not reduced by sale discount; discount not mixed into inventory cost; full unique-piece return reverses original posted components, including after collection by creating a refund liability rather than moving cash; SID/COGS unchanged by commercial wage; tax remains unposted | Independent scope acceptance + owner TX14 decisions + explicit implementation authorization |
| **E2-TX-15** | Bounded capture-only stocktake DEV | Observational count with workspace, location, asset identity, unit, ownership/custody, cutoff, book quantity, counted quantity, difference, reason, actor/lineage, and replay. **Zero** financial movement, physical movement, GL change, cost change, or book rewrite. **No** shortage/surplus/loss posting until **C4-D6 / C4-D7 / C4-D8** are separately decided. **No** commercial C4 activation. Display equivalent remains non-posting. Direct balance edit remains forbidden | Independent scope acceptance + owner TX15 decisions. Shortage/loss remains blocked without later **C4-D6/D7/D8** owner/specialist decisions |
| **E2-TX-16** | Bounded receive-only Toman AR conversion settlement DEV | Receive a real **FX** identity against a recognized **Toman AR** at an explicit agreed rate and rate time; two identities preserved; remaining Toman AR exact; no implicit netting; no second revenue. **Pay Toman AP with owned FX, gold, or other assets is out of the first slice.** Immediate original-cost reverse only while the received identity and original carrying remain intact; later WAC disposition fail-closes or holds the reverse | Independent scope acceptance + owner TX16 decisions. FX-04 remains open. E2-H rails unchanged. AP/gold/FX-to-FX deferred |

Do **not** start any stage from this document.

### 5.2 Proposed first bounded DEV inclusions

**TX-14 first slice (manufactured gold only):**

- Reuse accepted B2 snapshot math; do not redesign the calculator.
- Persist and post invoice-level `material`, `nonMetal`, `labour`, `markup`, `discount` as explicit lineage on the sale/purchase document.
- Recommended posting (unapproved): goods components = material + non-metal + markup; sale discount allocates **only** against those goods components; goods net → industry sales `4100`; labour posted **in full** to existing dormant `4500` if the owner selects split wage income; purchase-side supplier discount reduces acquisition cost, not revenue.
- First-slice sale discount **must not exceed** goods components. If discount is greater than goods, reject the financial post even though the B2 calculator currently allows discount up to pre-discount including wage. Do **not** redesign the B2 calculator.
- Recommended TX14-D4: posted `amountToman` **must equal** sealed `preTaxCommercialToman`. Independent override is **deferred** until an explicit component-allocation contract and positive/negative oracles exist.
- Non-positive agreed consideration is rejected. Component sums must equal the agreed integer Toman.
- SID carrying and COGS remain original acquisition cost. Wage or sale discount does not change SID.
- Workspace-safe `4500` mapping is required; missing, foreign-workspace, or conflicting-role accounts fail closed.
- PocketBase must authoritatively persist/recompute the sealed components; client split is not trusted.
- Unique-piece full return reverses original posted revenue/wage. If collection already occurred, return creates a refund liability; cash moves only on a later independent refund.
- Tax preview remains hypothetical and unposted.

**TX-15 first slice:**

- Prohibit any new path that edits on-hand, lot remaining, or cost-layer remaining except as a consequence of a posted movement.
- First slice **includes capture-only observational stocktake**. Required identity: workspace; cashbox/location; asset identity; unit; ownership/custody; cutoff time; book quantity; counted quantity; difference; reason; user and recording lineage; idempotent replay.
- Observational count creates **no** financial movement, physical movement, GL change, cost change, or book rewrite.
- A later valid movement after cutoff uses the then-current book quantity; the count record remains a historical observation.
- Preserve C4 lab no-loss as accepted reference; do not commercial-activate, do not add PB C4, do not treat display grams as dest.
- Shortage/surplus/process-loss posting remains fail-closed until unresolved **C4-D6 / C4-D7 / C4-D8**. Those C4 identifiers are **not** TX15-D6/D7.

**TX-16 first slice:**

- Keep same-identity native settlement unchanged.
- Proposed conversion settlement **receives** FX against a recognized **Toman AR** at an explicit agreed rate and rate time. Direction is receipt, not payment.
- Mixed Toman + FX **receipt** against one Toman AR may be included only if TX16-D5 is later approved; otherwise deferred.
- Native remaining of a USD or gold obligation still cannot be closed by Toman collection.
- Explicitly deferred: AP payment with owned FX; settlement with gold or other assets; FX-to-FX; native recognized FX AR/AP; native advances; FX bank; implicit conversion of a native obligation.
- Received FX carrying uses the documented agreed Toman equivalent. Rate/cost difference is not silently converted into income or loss.
- Agreement without transfer of control creates no receipt journal. Pending, confirmed, and cutoff remain distinct.
- Fractional Toman from quantity × rate is rejected in the recommended first slice, or later rounded only by an explicit owner policy. Residual stays on the original Toman AR. Over-settlement and silent write-off are rejected.
- If mixed receipt is later included, one canonical event allocates exactly one obligation; any component failure rejects the whole event.
- Immediate linked reverse restores original quantity and original agreed carrying while the received pool remains intact. If intervening WAC disposition makes original quantity or original carrying unavailable, reverse fail-closes or holds. Current WAC must not replace original cost.
- E2-H bank/POS/check remains the Toman instrument path; conversion settlement must not recognize sale revenue again.

### 5.3 Industry allowance in the proposed first slices

| Industry | TX-14 | TX-15 | TX-16 |
| --- | --- | --- | --- |
| Manufactured gold | Proposed first slice | Capture-only / reject direct edit; no unique-piece “melt” | Receive-only FX vs Toman AR; gold settlement deferred |
| Melted gold | No wage; melted quotation remains | C4 lab preserved; commercial melt/loss blocked | Same-identity gold fulfilment preserved; gold-to-Toman conversion of native gold obligation deferred |
| FX | Trade fee deferred | N/A as metal conversion | First slice may **receive** FX against recognized Toman AR; deliver FX against Toman AP deferred; FX-to-FX deferred |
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
| Sell discount | Reduction of commercial sale consideration, allocated in the first slice only against goods components | Worksheet; if posted, currently buried in net `amountToman` |
| Discount boundary | Sale discount cannot exceed material + non-metal + markup in the first slice; wage is not reduced | B2 allows discount up to full pre-discount including wage; posting must still fail closed |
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
| Shortage / surplus | Counted vs book difference | Unimplemented; **C4-D7** blocked; capture-only difference is observational only |
| Quantity discrepancy vs cost discrepancy | Grams/pieces vs carrying | Must stay separate; cost follows accepted WAC/SID |
| Real purity conversion | Physical dest identity + conserved or recorded-loss pure gold | C4 lab no-loss only |
| Display-only equivalent | ACC-14 display | Posts nothing |
| Melt / physical conversion | Consume source, produce dest | C4 lab; commercial blocked |
| Fine-gold conservation | `Ad * Fd == As * Fs` unless recorded shortage | C4 enforces no-loss; shortage blocked |
| Process-loss policy | **C4-D6** A expense / B capitalize / C other | Unselected; not TX15-D6 |
| Historical cost allocation | Transfer source carrying; do not use market quote | C4 W2 |
| Reason / lineage / audit / linked correction | Required TX-15 acceptance | C4 reversal lineage exists in lab only |
| Direct balance edit | Forbidden | Movement-derived on-hand |

### 6.3 TX-16 distinctions

| Term | Meaning | Current engine |
| --- | --- | --- |
| Receive FX against Toman AR | Close recognized Toman AR by receiving a real FX identity at explicit rate/time | Absent; Toman collection rejects non-Toman identity |
| Pay Toman AP with owned FX | Deliver owned FX to extinguish Toman AP | Deferred; WAC exit and agreed liability can differ without a chosen policy |
| FX → Toman receipt / Toman → FX payment | Receipt conversion vs payment conversion | Receipt proposed; payment deferred |
| Agreement vs actual receipt | Agreed conversion terms vs transfer of control | Agreement alone must post nothing |
| Pending / confirmed / cutoff | Unconfirmed receipt vs recognized control vs historical read | Must stay distinct |
| FX → FX | Convert one ISO to another | Rejected |
| Mixed gold/Toman/FX | One commercial settlement using more than one identity | Non-operational |
| Agreed vs actual settlement quantity | Contracted conversion quantity versus delivered/received quantity | Native remaining exact; no conversion remainder policy |
| Explicit rate and rate time | Agreed ratio + timestamp; market quote is not authority | Trade rate exists; conversion-settlement rate absent |
| Rounding and remaining obligation | Exact rate ratio; integer Toman or reject fractional Toman; residual stays on original Toman AR | Toman residual-safe allocation exists; conversion remainder absent |
| Reverse after WAC disposition | Linked reverse only if original quantity and original carrying remain available | Absent; unauthorized current-WAC substitution forbidden |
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
- Unresolved **C4-D6 / C4-D7 / C4-D8** remain blocked. A later TX-15 shortage/loss slice cannot inherit silent approval from C4. TX15-D6 is commercial C4 activation; TX15-D7 is display vs physical. Those TX-15 identifiers are not C4-D6/D7/D8.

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
| TX14-D2 | Sale discount classification | Worksheet subtracts discount; ledger has no discount account | A net goods revenue; B contra-revenue; C expense | **A** for first slice, with explicit discount lineage on the document | Avoids inventing a new account before owner mapping; document lineage still separates discount from wage and from purchase discount | Recognized goods sales = goods components − allocated sale discount; COGS unchanged | Include lineage; account mapping owner-selected | TX14-A |
| TX14-D3 | Purchase discount | Acquisition = contractual consideration | A reduce inventory cost; B other income; C ignore | **A** | Purchase discount is not sales revenue | SID/WAC carrying = net acquisition | Include | TX14-B |
| TX14-D4 | Contractual amount vs sealed snapshot | Sale `amountToman` need not equal `preTaxCommercialToman` | A require equality; B allow explicit override document; C leave unbound | **A** for first slice; **B deferred** until an explicit component-allocation contract and positive/negative oracles exist | Independent override without allocation can create hidden rewrite or negative goods revenue | Posted amount equals sealed pre-tax; no unbound commercial amount | Include equality; defer override | TX14-A, TX14-N1 |
| TX14-D5 | Post-contract acquisition labour / landed cost | No capitalize-after-contract event; A1 historically Accountant | A capitalize to SID/WAC; B operating expense; C defer | **C defer** from first slice | No current poster; mixed-cost returns still policy-blocked | Avoids silent cost inflate. Post-acquisition cost is not expanded here | Defer | TX14-N2 |
| TX14-D6 | Markup classification | Worksheet `markupToman` only | A include in goods sales; B separate income | **A** | Markup is commercial goods margin, not wage | `4100` includes markup net of allocated sale discount | Include | TX14-A |
| TX14-D7 | Non-metal / stone commercial | Adds to invoice; design: does not enter metal COGS | A commercial add-on only; B capitalize stone cost | **A** for manufactured first slice | B2 already separates non-metal from metal COGS; jewelry stone cost already in piece SID | Do not reopen E2-G | Include manufactured rule; jewelry wage deferred | TX14-A |
| TX14-D8 | Return of wage/discount sale | Original journals; `4500` not in matcher | A reverse original posted components; B restate to current snapshot | **A** | TX-13 original-cost rule | Full unique-piece return restores original SID and original recognized amounts. After collection, return creates refund liability; cash moves only on independent refund | Include | TX14-C, TX14-E |
| TX14-D9 | Jewelry / silver / coin / FX wage or trade fee | Deferred by E2-G / E2-F / E2-D / E2-E | A include now; B defer | **B defer** | Those IDs have separate product contracts | First slice stays manufactured | Defer | — |
| TX14-D10 | Tax / official invoice | Hypothetical preview only | A keep preview; B post liability | **A** | ACC-21 open; GST/VAT forbidden without owner | No tax liability posting. Tax policy is not expanded here | Defer posting | TX14-N3 |
| TX14-D11 | Sale discount allocation and boundary | B2 allows discount up to full pre-discount including wage; proposed old split could credit goods negatively | A allocate discount only against goods = material+non-metal+markup and reject excess; B allocate across goods+wage by unspecified owner rule; C net everything into one sales account | **A** for first slice | Prevents fabricated negative goods revenue and keeps wage identity | Wage posted in full; goods net non-negative; agreed Toman positive; SID unchanged | Include | TX14-A, TX14-N4 |
| TX14-D12 | Workspace-safe `4500` mapping | `4500` exists as seed; sale never credits it; jewelry must keep it zero | A require current-workspace `4500` wage-income mapping and fail closed on missing/conflict; B post wage into `4100` if `4500` missing | **A** | Silent fallback mixes wage into goods revenue | Fail-closed on role/account conflict | Include if TX14-D1-B | TX14-A, TX14-N5 |
| TX14-D13 | Authoritative component validation | PocketBase stores snapshot identity/fingerprint; hooks do not recompute labour/discount | A server recomputes/validates sealed components; B trust client split | **A** | Client split is not authority | Dart/SQLite and PocketBase must agree or fail closed; reports must show goods and wage totals correctly | Include | TX14-A, TX14-N6 |
| TX15-D1 | Direct inventory edit | Movement-derived; legacy cash count ≠ accounting | A continue reject; B allow supervised overwrite | **A** | TX-15 acceptance forbids balance edit | On-hand remains movement-derived | Include as invariant | TX15-N1 |
| TX15-D2 | Stocktake posting | No accounting count | A capture-only; B post shortage/surplus after later **C4-D7**; C defer all count recording | **A** — first slice is capture-only | Observational count can be evidenced without inventing P&L. Count recording is included; adjustment posting is not | Count records identity fields with zero financial/physical/GL/cost/book mutation | Include capture-only | TX15-A, TX15-A2 |
| TX15-D3 | Shortage classification | Unresolved **C4-D7** blocked; not TX15-D7 | A expense; B reduce carrying; C other | **No selection** | Accountant/owner required. Do not finalize a new shortage policy here | Shortage poster stays fail-closed | Defer posting | TX15-N2 |
| TX15-D4 | Surplus classification | Unimplemented | A income; B contra-cost; C unknown hold | **No selection** | Same as shortage | Surplus poster stays fail-closed | Defer posting | TX15-N2 |
| TX15-D5 | Process loss **C4-D6** | C4 fail-closed | A expense; B capitalize; C other | **No selection** | Unresolved **C4-D6** blocked; not TX15-D6 | No melt-loss journal | Defer | TX15-N3 |
| TX15-D6 | Commercial C4 activation | Lab-only | A keep lab; B commercial no-loss; C wait specialist | **A** | D5/D9 unactivated; specialist approval not recorded. Distinct from **C4-D6** | Do not lift isolation | Defer commercial C4 | TX15-B |
| TX15-D7 | Display vs physical | Display posts nothing | A preserve; B post display dest | **A** | ACC-14. Distinct from **C4-D7** | No silent identity change | Include as invariant | TX15-C |
| TX16-D1 | Close Toman AR by **receiving** FX | Rejected | A allow receipt at explicit agreed rate/time; B forbid; C require two trades | **A** for first slice, receive-only | Iranian mixed receipt need; identities remain real | Toman AR decreases; FX inventory increases at agreed carrying; no sale revenue | Include if owner selects A | TX16-A |
| TX16-D2 | Close native USD/gold obligation with Toman | Rejected | A keep reject; B allow conversion | **A** for first slice | Native obligation identity is the accepted contract | Prevents implicit conversion | Include as invariant | TX16-N1 |
| TX16-D3 | Rate authority | Trade rate exact; market display-only | A agreed settlement rate + time; B original trade rate; C live market | **A** | TX-16 requires rate at the conversion event | Market difference stays managerial | Include | TX16-A, TX16-N2 |
| TX16-D4 | FX-to-FX | Rejected | A two Toman-legged trades; B direct conversion poster | **A defer direct poster** | E2-D deferred FX-to-FX; cost and identity rules unset | Independent pools preserved | Defer | TX16-N3 |
| TX16-D5 | Mixed Toman + USD **receipt** against one Toman AR | Non-operational | A sequenced same-event lines; B atomic mixed event; C defer | **B** only after D1/D3; otherwise **C**. Mixed payment deferred | Need exact allocation of one AR and no half-applied effect | One canonical event; any component failure rejects all; revenue remains zero | Propose receipt only, do not treat as approved | TX16-B, TX16-N9 |
| TX16-D6 | Conversion remainder / rounding | No conversion remainder policy | A residual stays on original Toman AR and exact integer conversion is required; B force full close; C reject fractional Toman in first slice | **C** recommended for first slice; residual after exact integer conversion stays on original AR under **A** | `0.01 × 300,050 = 3,000.5` is a real fractional Toman | Reject inexact Toman; remaining AR exact; no silent write-off or over-settlement | Include reject + residual rule | TX16-N6, TX16-N8 |
| TX16-D7 | Agreed vs market / realized conversion difference | Managerial only | A display only; B post managerial difference; C official FX | **A** | FX-04 / ACC-21 open; no fabricated P&L | Journals ignore market quote | Include as invariant | TX16-C |
| TX16-D8 | Conversion carrying of **received** FX | N/A | A agreed Toman equivalent; B current pool WAC; C market | **A** | Received FX cost must have lineage to the agreed conversion | Received FX carrying = agreed Toman closed. Gold/other-asset carrying deferred with TX16-D12 | Include for FX receipt | TX16-A |
| TX16-D9 | Native advances / recognized native AR | Blocked / Toman-only advances | A keep Toman advances; B add native advances | **A** for first slice | Avoids new obligation identities | Partial Toman settlement remains | Defer native advances | TX16-N4 |
| TX16-D10 | Conversion reversal | Absent | A linked reverse restoring original identities and original agreed cost while the received pool remains intact; B restated market reverse; C current-WAC reverse | **A** | TX-13 original identity/cost | Immediate reverse reopens original Toman remaining. Lineage: original event, fulfilment, agreed rate/time, asset movement, financial lines, duplicate-reverse reject, historical cutoff | Include immediate reverse | TX16-D |
| TX16-D11 | E2-H interaction | Toman instruments accepted | A reuse E2-H unchanged; B add FX bank | **A** | H-D15 deferred FX/gold bank | Bank/POS/check not redesigned | Include as invariant | TX16-N5 |
| TX16-D12 | Pay Toman AP with owned FX / gold / other assets | Rejected / absent | A later explicit outgoing policy with balanced journals, WAC/SID, unit, identity, positive/negative oracles; B keep deferred | **B defer** | Without a chosen policy, WAC exit can differ from agreed Toman extinguished and cannot post an unexplained difference | AP payment with FX cannot be approved from this document | Defer | TX16-N7 |
| TX16-D13 | Agreement versus actual receipt | Conversion command absent | A agreement without control transfer posts nothing; pending stays pending; confirmed posts only after receipt | **A** | Agreement is not receipt | No AR reduction or inventory increase before control transfer | Include | TX16-A, TX16-N10 |
| TX16-D14 | Reverse after intervening WAC disposition | Absent | A fail-closed/hold if original quantity or original carrying unavailable; B substitute current WAC; C restated market reverse | **A** | Current WAC must not replace original cost; negative carrying forbidden | Immediate valid reverse preserved; later reverse held | Include | TX16-D, TX16-N11 |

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

Recommended journals if TX14-D1-B / D2-A / D6-A / D11-A / D4-A were later approved. Discount `1,000,000` is within goods `10,500,000`, so goods net stays non-negative and wage is posted in full.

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
- Discount `10,500,001` against goods `10,500,000` even if pre-discount is `12,000,000`: reject under TX14-D11-A; no negative goods revenue.
- Direct remaining-quantity edit of P1: reject.
- Same-key replay of T2: zero additional effect.

### Oracle TX14-B — purchase discount reduces acquisition cost

Opening cash `100,000,000`. Contractual piece price `12,000,000`; supplier discount `1,000,000`; agreed acquisition `11,000,000`.

T1 receive unpaid: Dr Inventory `11,000,000` / Cr AP `11,000,000`; piece owned; SID `11,000,000`.  
T2 pay: Dr AP / Cr Cash; cash `89,000,000`.  
No sales revenue. No wage income.

Reject: capitalizing the undiscounted `12,000,000` while paying `11,000,000` without a linked discount document.  
Reject: treating the supplier discount as sales revenue or as a reduction of `4500`. Purchase discount is not sale discount.

### Oracle TX14-C — full return of TX14-A sale

After TX14-A T2, before collection: full unique-piece return.

Restore: piece owned; SID `12,000,000`; C1 AR `0`; `4100` `0`; `4500` `0`; COGS `0`. Cash unchanged. Reverse original posted components, not current market or a new snapshot.

Reject: partial unique-piece return; return using restated wage; return that credits `4500` if the original sale never posted `4500`.

### Oracle TX14-E — return after full collection, then independent refund

After TX14-A T3 collection: cash `99,000,000`; AR `0`; P1 not owned; `4100` `9,500,000`; `4500` `1,500,000`; COGS `12,000,000`.

T4 full unique-piece return after collection:

- Restore P1 owned; SID `12,000,000`
- Reverse original `4100` `9,500,000` and original `4500` `1,500,000`
- Reverse original COGS; restore inventory `12,000,000`
- Cash remains `99,000,000`
- Create customer refund liability `11,000,000` to C1
- No second revenue or COGS
- No cash movement

T5 later independent refund `11,000,000`: Dr refund liability / Cr cash; cash `88,000,000`; liability `0`.

Cutoff after T4: cash `99,000,000`; refund liability `11,000,000`; piece owned.

Negative: moving cash at T4; restating wage; duplicate return; refund without the T4 liability.

### Oracle TX14-N1 — unbound consideration

Sealed pre-tax `11,000,000`. Posted sale `amountToman` `10,000,000`: reject under recommended TX14-D4-A. Current engine allows this; the oracle records the proposed future reject, not current behavior. Override without an explicit component-allocation contract remains deferred.

### Oracle TX14-N2 — post-contract labour capitalize

After T0 acquisition `12,000,000`, a later workshop labour `800,000` without TX14-D5 approval: reject capitalization. First slice does not add this event.

### Oracle TX14-N3 — tax preview

Hypothetical 10% on `11,000,000` = `1,100,000`; preview `12,100,000`. Posting `12,100,000` rejects. No tax liability account movement.

### Oracle TX14-N4 — mandatory wage/discount witness that would create negative goods revenue

Opening: cash `100,000,000`. Piece P1 acquired and paid at SID `12,000,000`. Snapshot: goods+markup `10,500,000`; wage `1,500,000`; pre-discount `12,000,000`; discount `11,000,000`; agreed `1,000,000`.

Historical defective proposal, recorded only as a reject witness:

- Goods credit `4100` = `10,500,000 − 11,000,000 = −500,000`
- Wage credit `4500` = `1,500,000`
- Agreed AR = `1,000,000`

That split fabricates negative goods revenue and is forbidden.

First-slice expected outcome if TX14-D11-A / D4-A / D1-B are later approved:

- Reject financial post
- No journal
- P1 remains owned; SID remains `12,000,000`
- Cash remains `88,000,000` after T0 paid acquisition
- AR remains `0`
- `4100` and `4500` remain `0`

Negative sibling: agreed consideration `0` or negative: reject. Discount `10,500,000` against goods `10,500,000` with wage `1,500,000`: goods net `0`; wage `1,500,000`; agreed `1,500,000` — first slice allows non-negative goods and requires positive agreed Toman; wage remains unreduced. Discount `10,500,001`: reject.

### Oracle TX14-N5 — workspace-safe 4500 mapping

Valid TX14-A snapshot, but current workspace has no `4500`, or `4500` belongs to another workspace, or the mapped account is not the wage-income role: fail closed; no sale journal; SID and cash unchanged.

### Oracle TX14-N6 — PocketBase authoritative components

Client payload claims labour `1,500,000` while sealed snapshot recomputes labour `1,000,000`: server reject. Client-only split is not posted. Dart/SQLite and PocketBase must agree or the command fails closed.

### Oracle TX15-A — capture-only stocktake

Opening workspace W1, location `vitrine-1`, owned `gold:750`: book `75.000` g; carrying `1,500,000,000`; cash `100,000,000`; cutoff T_c.

Count session records:

- workspace W1
- location `vitrine-1`
- asset identity `gold:750`
- unit gram
- ownership owned, not custody
- cutoff T_c
- book quantity `75.000`
- counted quantity `74.500`
- difference `−0.500`
- reason `شمارش ویترین`
- actor/permission owner
- recording lineage / event id
- idempotency key

Result: session stores those fields. On-hand remains `75.000`. Carrying remains `1,500,000,000`. No journal. No physical movement. No GL change. No P&L. Book inventory is not rewritten.

Cutoff during or after the count: reports still show book quantity `75.000` until a later valid movement.

Same-key replay: zero additional count effect; still one observation.

Negative: posting shortage without later **C4-D7**; silent remaining rewrite; count of custody metal as owned; count without cutoff; foreign workspace count of W1 metal.

### Oracle TX15-A2 — count at cutoff, then later valid movement

After TX15-A at T_c, a later valid `gold:750` sale of `1.000` g at T_c+1:

- Book becomes `74.000` g
- Carrying decreases only by the accepted sale/COGS rule of that later movement
- Count record remains historical: cutoff T_c, book `75.000`, counted `74.500`, difference `−0.500`
- Count does not rewrite the later book or substitute for the later sale

### Oracle TX15-B — preserve accepted C4 W2; do not reopen

Lab-only reference. Opening:

- `gold:740` `150` g / `1,500,000,000`
- existing `gold:750` `26` g / `260,000,000`
- total `1,760,000,000`

Accepted lab transform `75@740 → 74@750` transfers carrying `750,000,000`.

Ending:

- `gold:740` `75` g / `750,000,000`
- `gold:750` `100` g / `1,010,000,000`
- total `1,760,000,000`
- inventory gold GL unchanged

Commercial workspace transform reject. Display dest reject. This oracle is a preservation witness, not new TX-15 engineering.

### Oracle TX15-C — display equivalent posts nothing

`100` g @ `740` → pure `74` g; 750-equivalent `98.666666666667` g. Journals: none. Native `gold:740` quantity unchanged.

### Oracle TX15-N1 — direct balance edit

Attempt to set `gold:750` on-hand from `75.000` to `74.500` without a movement: reject; durable identity unchanged.

### Oracle TX15-N2 — shortage posting blocked

Counted shortage `0.500` g with unresolved **C4-D7** unselected: posting reject; freeze/degraded not required if the command never becomes durable; on-hand unchanged. Observational count of TX15-A remains allowed.

### Oracle TX15-N3 — process loss blocked

`100g@740 → 98g@750` with pure-gold loss: C4/TX-15 poster reject until unresolved **C4-D6**. No invented expense journal. TX15-D6 commercial C4 activation is a different identifier and is also not authorized.

### Oracle TX16-A — receive USD against recognized Toman AR at explicit rate

Opening: C1 recognized Toman AR `100,000,000`; USD owned `400.00`; USD carrying `40,000,000`; cash `50,000,000`; Bank A `50,000,000`.

T1 agreement only: settle `60,000,000` of C1 AR with `200.00` USD at agreed `300,000` Toman per USD; rate time T1. Exact ratio `200.00 × 300,000 = 60,000,000`. Agreement without transfer of control:

- USD owned remains `400.00`
- USD carrying remains `40,000,000`
- C1 AR remains `100,000,000`
- No receipt journal

T2 confirmed receive `200.00` USD:

- USD owned `600.00`
- USD carrying `100,000,000` if TX16-D8-A
- C1 AR `40,000,000`
- Cash `50,000,000`; Bank A `50,000,000`
- Revenue `0`; COGS `0`; no FX gain/loss
- Pending/unconfirmed T2 posts nothing

T3 collect remaining `40,000,000` Toman: cash `90,000,000`; AR `0`.

Cutoff after T1: AR `100,000,000`; USD `400.00`.  
Cutoff after T2: AR `40,000,000`; USD `600.00`.

Journals T2 recommended: Dr USD inventory `60,000,000` / Cr AR `60,000,000`, with native movement `+200.00` `currency:USD` and lineage to T1 rate/time, original event, fulfilment, and financial lines.

Negative:

- Use market `310,000` automatically: reject.
- Collect Toman against a remaining native USD obligation: reject; native remaining unchanged.
- Hidden netting of unrelated gold grams: reject.
- Same-key replay: zero additional effect.
- Workspace W2 cannot settle W1 AR.
- Treat T1 agreement as receipt: reject / post nothing.

### Oracle TX16-B — mixed Toman cash + USD against one AR

Opening: C1 AR `100,000,000`; cash `50,000,000`; USD owned `400.00`; carrying `40,000,000`.

T1: one canonical mixed **receipt** event: receive `40,000,000` Toman cash **and** `200.00` USD @ `300,000`, allocating exactly the one C1 AR `100,000,000`.  
Result: cash `90,000,000`; USD `600.00`; carrying `100,000,000`; AR `0`; revenue `0`.

If the USD component is invalid, the cash component also has zero effect. No half-applied AR reduction, cash increase, or USD increase.

If the owner later selects sequenced rather than atomic mixed receipt, the same ending numbers must hold after both authorized steps, with remaining AR `60,000,000` after the cash step.

Reject: treating the USD receipt as a USD sale; recognizing `60,000,000` revenue; mixed **payment** of AP.

### Oracle TX16-C — agreed versus market

After TX16-A T2, market sell quote `310,000`. Managerial display may show USD `600.00 × 310,000 = 186,000,000` versus book `100,000,000`. Journals unchanged. Missing quote → unavailable, not book substitution. No official FX P&L.

### Oracle TX16-D — immediate reverse conversion settlement while the pool remains intact

After TX16-A T2, with no intervening USD sale, linked reverse of the USD receipt:

- USD owned `400.00`; carrying `40,000,000`
- C1 AR `100,000,000`
- Cash unchanged
- Original agreed rate/time, original carrying `60,000,000`, original event, fulfilment, asset movement, and financial lines remain in lineage
- Duplicate reverse reject

Reject: reverse at a new market rate; reverse that leaves native USD and still reduces AR; reverse that substitutes current WAC for original agreed carrying.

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

### Oracle TX16-N6 — exact integer residual, not a fractional-Toman case

AR `100,000,000`; receive `199.00` USD @ `300,000` = `59,700,000` exactly. Remaining AR `40,300,000` after exact integer conversion. Reject silent write-off of `300,000`. Reject over-receipt that would drive AR negative.

### Oracle TX16-N7 — pay Toman AP with owned FX is deferred and not approvable from this document

Opening: USD owned `400.00`; carrying `40,000,000`; S1 Toman AP `60,000,000`.

Attempted payment: deliver `200.00` USD at agreed `300,000`. Agreed Toman extinguished would be `60,000,000`. WAC exit of `200.00` USD would be `20,000,000`. Unexplained difference `40,000,000`.

Without an explicit owner policy, accounts, balanced journal, WAC/SID, unit, identity, and independent positive/negative oracles, this command is deferred / reject. No hidden conversion of the `40,000,000` difference into income or loss. FX-04 and ACC-20/21 stay open.

### Oracle TX16-N8 — true fractional Toman

Receive `0.01` USD at `300,050` Toman per USD:

`0.01 × 300,050 = 3,000.5` Toman.

Recommended first slice: reject because the converted Toman is not an integer. AR, USD quantity, and carrying unchanged. Do not silently round, truncate, allocate a residual half-Toman, or write off the fraction unless a later explicit owner policy selects a rounding rule. Rate ratio and rate time remain exact lineage fields.

### Oracle TX16-N9 — mixed receipt component failure

TX16-B mixed receipt where the USD leg fails identity/quantity/rate validation: whole event reject. Cash, USD, AR, and journals unchanged. No cash-only partial close.

### Oracle TX16-N10 — agreement is not receipt

TX16-A T1 recorded; customer has not transferred USD: confirmed AR remains `100,000,000`; owned USD remains `400.00`. Pending command is not confirmed receipt. Cutoff before T2 still shows open AR.

### Oracle TX16-N11 — reverse after WAC pool exit must not create negative carrying

After TX16-A T2: USD `600.00` / carrying `100,000,000`.

Intervening valid USD sale: `300.00` USD with COGS `50,000,000`. Remaining USD `300.00` / carrying `50,000,000`.

Attempted reverse of the original receipt `200.00` USD / original carrying `60,000,000`:

- Quantity `200.00` is available, but original carrying `60,000,000` is not available from remaining carrying `50,000,000`.
- A WAC reverse would create carrying `50,000,000 − 60,000,000 = −10,000,000`.
- First-slice outcome: fail-closed or hold. Remaining stays `300.00` / `50,000,000`. Original AR reduction is not silently undone by substituting current WAC.
- Immediate reverse of TX16-D remains valid only while original quantity and original carrying remain intact.

Lineage that must remain readable: original event, fulfilment, agreed rate/time, asset movement, financial lines, duplicate-reverse prevention, historical cutoff.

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

Do not start E2-TX-15 shortage/loss posting before unresolved **C4-D6 / C4-D7 / C4-D8**. Do not start AP payment with FX, gold settlement, or FX-to-FX before TX16-D12 / TX16-D4. Do not start E3.

---

## 13. Real risks

- Treating B2 worksheet labour/discount as posted TX-14 completion.
- Allocating sale discount beyond goods and fabricating negative goods revenue.
- Splitting wage onto `4500` without workspace-safe mapping or extending the return matcher.
- Mixing purchase discount into sales revenue, or sale discount into SID.
- Promoting display 750 grams or legacy cash count to physical conversion/adjustment.
- Treating capture-only count as a book rewrite or shortage poster.
- Confusing **C4-D6 / C4-D7 / C4-D8** with **TX15-D6 / TX15-D7**.
- Commercial-activating C4 or posting C4-D6/D7/D8 loss without specialist/owner policy.
- Implementing TX-16 by weakening same-identity collection rejects.
- Approving AP payment with owned FX without a balanced journal for the unexplained WAC vs agreed difference.
- Hidden netting across gold/USD/Toman person buckets.
- Using market quotes as conversion authority or fabricating FX gain/loss.
- Treating agreement as receipt, or posting a half-applied mixed settlement.
- Reversing a received FX conversion after WAC disposition by substituting current WAC or creating negative carrying.
- Redesigning accepted E2-H bank/POS/check to carry conversion.
- Journal lines remaining Toman-only while claiming per-line native identity.
- Coverage-bucket upgrades or product-status upgrades from a design document.

---

## 14. Remaining blockers

- Historical independent review `6521940998` recorded **NOT ACCEPTED YET** on pointer `e4036a8…` / blob `d59a5bb…`.
- This corrected document awaits independent re-review. Self-acceptance is forbidden.
- Owner decisions TX14-D*, TX15-D*, TX16-D* remain proposed and unapproved.
- Unresolved **C4-D6 / C4-D7 / C4-D8** remain blocked. TX15-D6/D7 are different identifiers.
- FX-04 / ACC-20/21 remain DECISION.
- C4 commercial activation D5/D9 remains unactivated; specialist approval not recorded.
- TX-17/TX-18 remain PLANNED despite bounded E2-H DEV acceptance.
- GATE-06 OPEN. E3 not started. ECC FALLBACK.
- Two live Flutter SKIPs remain; Device QA and production were not executed for E2-H acceptance and are not executed here.

---

## 15. Requirement coverage matrix (this documentation task)

| ID | Register InitialStatus | Current coverage note | This task |
| --- | --- | --- | --- |
| TX-14 | PLANNED | Historical E2-TX-14 `91e80ea` review `6522523371` NOT ACCEPTED; correction `2f52d17` review `6523001584` NOT ACCEPTED; residual closure `bc40df5` review `6527903271` NOT ACCEPTED; final-narrow residual `2ef49ae` review `6529156478` NOT ACCEPTED; accepted engineering `7d1d31f` independently accepted by `6530202273` as bounded DEV only | Still PLANNED; not product-complete |
| TX-15 | PLANNED | PARTIAL via C4 lab no-loss plus capture-only DEV implementation; original `383057c…` NOT ACCEPTED by `6533506445`; R1–R5 correction `cc9fd1f…` NOT ACCEPTED by `6534948795`; residual `550320b…` NOT ACCEPTED by `6536338308`; final-narrow `d92dcde…` NOT ACCEPTED by `6537204502`; sealed-replay `963185a…` independently accepted by `6542358749` as bounded capture-only DEV only; shortage unimplemented | Still PLANNED; not product-complete |
| TX-16 | PLANNED | Original `4a17180…` NOT ACCEPTED by `6550810224`; R1–R5 correction `1582f10…` NOT ACCEPTED by `6558510101`; residual correction `b106ae8…` NOT ACCEPTED by `6559850263`; R3a-final / R5a-final correction `1798a5c…` NOT ACCEPTED by `6561535923`; R3a-final-c1 / R3a-final-c2 / R5a-final-c correction `b0a1254…` NOT ACCEPTED by `6564141689`; complete AR lineage / accepted E2-H interop correction `638c149…` NOT ACCEPTED by review `6566914322`; implicit ordinary collection lineage correction `d2adb2a…` NOT ACCEPTED by review `6574395156`; historical implicit target causality correction `3044125…` NOT ACCEPTED | Still PLANNED; independent closure review pending |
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
**STOP: E2-TX-core DESIGN/SCOPE — ACCEPTED — BOUNDED STAGED DEV SCOPE ONLY.**  
**STOP: E2-TX-14 IMPLEMENTATION — ACCEPTED — BOUNDED MANUFACTURED GOLD WAGE / DISCOUNT DEV SCOPE ONLY.**  
**STOP: E2-TX-15 IMPLEMENTATION — ACCEPTED — BOUNDED OBSERVATIONAL STOCKTAKE CAPTURE-ONLY DEV SCOPE ONLY. Independent acceptance `6542358749`.**  
**STOP: E2-TX-16 IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT CLOSURE REVIEW.**  
**STOP: E3 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next permitted action: independent closure review of exact E2-TX-16 historical implicit target causality correction engineering SHA `3044125bd6c31baec608a4ec5b8c9a42fff205f6` and evidence. Implicit ordinary collection lineage review `6574395156` remains NOT ACCEPTED for `d2adb2a…`. Original review `6550810224` remains **NOT ACCEPTED** for `4a17180…`. R1–R5 review `6558510101` remains **NOT ACCEPTED** for `1582f10…`. Independent review `6542358749` accepted E2-TX-15 bounded capture-only DEV. Original review `6533506445` remains **NOT ACCEPTED** for `383057c…`. R1–R5 review `6534948795` remains **NOT ACCEPTED** for `cc9fd1f…`. Residual review `6536338308` remains **NOT ACCEPTED** for `550320b…`. Final-narrow review `6537204502` remains **NOT ACCEPTED** for `d92dcde…`. TX-16 original implementation remains NOT ACCEPTED by `6550810224`. R1–R5 correction remains NOT ACCEPTED by `6558510101`. Residual correction remains NOT ACCEPTED by review `6559850263`. R3a-final / R5a-final correction remains NOT ACCEPTED by review `6561535923`. R3a-final-c1 / R3a-final-c2 / R5a-final-c correction remains NOT ACCEPTED by review `6564141689`. Complete AR lineage / accepted E2-H interop correction remains NOT ACCEPTED by review `6566914322`. Implicit ordinary collection lineage correction remains NOT ACCEPTED pending independent closure review. Do not merge. Do not self-accept.
