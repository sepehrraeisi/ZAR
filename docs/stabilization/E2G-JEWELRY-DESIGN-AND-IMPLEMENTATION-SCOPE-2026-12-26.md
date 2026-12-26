# E2-G — Jewelry Design and Proposed Bounded DEV Implementation Scope

**Package status:** **E2-G — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW AND EXPLICIT OWNER IMPLEMENTATION AUTHORIZATION.**  
**Date:** 2026-12-26  
**Closure / scope recording SHA:** `42f1ab26979c2c22509f0487a56d6202e47293c2` — docs-only vs reviewed E2-F pointer `d0eab4dcba332e8fa8440732d666ed95e2053c22`; not a recursive CI pin.  
**This document:** proposed jewelry design and bounded DEV implementation-scope contract. It is **not** independent scope acceptance, **not** implementation authorization, **not** accounting-policy approval, **not** product acceptance, and **not** a merge/production authorization.  
**Predecessor:** E2-F **ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY** (accepted engineering `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260`; tree `81e83dc0160eb7bd14bcef11d139ae94a6dce24f`; reviewed evidence `6a7614438f99613ab3bb1b437b3f3aa1c60b1231`; reviewed pointer `d0eab4dcba332e8fa8440732d666ed95e2053c22`; acceptance review [`6514459116`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514459116)).  
**E2-G engineering:** **NOT STARTED.** Implementation is **not authorized**.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **JWL-01**, **JWL-02**, **JWL-03**, **JWL-04**.  
**Coordination / preservation:** **ACC-03/05/12/13/14/15/16/17**, **ACC-22/23/24**, **TX-01…09**, **RPT-09**, **CAP-05**, **PRD-03/04/05/07/09**, **MIX-01**.  
**Remain product-incomplete / open:** **JWL-01** stays DESIGN. **JWL-02**, **JWL-03**, **JWL-04** remain PLANNED. This proposal does **not** change those statuses. **TX-14** remains PLANNED. **TX-16** remains PLANNED. **SLV-01** DESIGN; **SLV-02** PARTIAL; **SLV-03** PLANNED. **COIN-01** DESIGN; **COIN-02** PARTIAL; **COIN-03** PLANNED; **COIN-04** BASELINE. **FX-01/02/03** PARTIAL. **FX-04 / ACC-20/21** open. **GLD-01…04** product-incomplete. **RPT-14**, **GATE-05** product, **GATE-06**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

**Proposed bounded implementation label:** **unique jewelry-piece catalog**. Fungible jewelry SKU lots, wage/TX-14 posting, formal valuation, photo pipelines, and deferred silver artifacts/bullion are **not** included by default.

---

## 1. Purpose and boundary

E2-G, if later accepted as scope and separately authorized, would be the bounded DEV engineering integration of **unique jewelry pieces** on the existing canonical ledger, writer, `ZarReportingEngine`, and cost-layer machinery.

This proposal does **not**:

- implement jewelry accounting or UI;
- create accounts, migrate schema, add a writer, or activate the jewelry feature;
- invent approved GL mappings or new accounting policy;
- treat manufactured-gold SID, coin WAC, silver WAC, or melted-gold WAC as implicit jewelry policy;
- absorb TX-14 wage, TX-16 multi-asset settlement, formal valuation, NRV, or statutory margin;
- include silver bullion or manufactured-silver artifacts by default;
- claim JWL-01…04 product completion;
- reopen accepted E1, E2-A…E2-F packages without a concrete regression;
- close GATE-06, RPT-14, E3, or product JWL acceptance;
- migrate Toman to Rial;
- add a second ledger, reporting engine, competing writer, or extra jewelry accounting engine.

The old UI remains a **functional harness**. Presence of a card, button, widget, or green CI is not path completion.

Simple and Professional modes must use **identical** canonical accounting authority. Mode, profile, theme, or widget order posts zero financial events.

---

## 2. Four-way separation (mandatory)

### 2.1 Existing accepted or current behavior

| Item | Evidence / boundary |
| --- | --- |
| Integer Toman monetary authority | ACC-12; stored amounts stay integer Toman |
| Asset identity isolation | ACC-03 / ACC-13. Current `ZarAssetType` has gold / silver / currency / coin / manufacturedGold only. `ZarAssetIdentity.parse` rejects `jewelry:*` |
| Eligibility stub | `jewelry:` keys require operational `jewelry` activity. Activity readiness is **roadmap**, not operational |
| Feature registry | `ZarBusinessActivity.jewelry` = **roadmap**. `jewelryPiecesInventory` = **roadmap**. Jewelry is not onboarding-selectable as ready |
| Adaptive fields | Jewelry piece-id / gross / net metal / stone / wage fields exist as hidden industry placeholders. Hidden fields are not posting |
| Quick Add fail-closed | Canonical bridge rejects jewelry receive/deliver: «مسیر جواهر در Accounting Core فعلاً غیرفعال است.» |
| Home widget | `jewelryCatalog` placeholder currently displays `—` |
| Policy field | `jewelryCostMethod` defaults to `specific_identification`. Manufactured unique-piece acquisition already rejects any other method. That manufactured-gold rule is **not** jewelry implementation |
| Manufactured-gold SID machinery | Unique `mgold:piece:` identity, sealed catalog row, indivisible piece count, duplicate-acquisition rejection. Reusable pattern only. Jewelry must **not** be parked on `mgold:piece:` |
| Inventory GL name `1430` «موجودی جواهر» | Default chart row exists **without** a `ZarAccountSystemRole` |
| Revenue CoA | `4100` فروش طلا; `4200` فروش نقره; `4300` فروش سکه; `4400` فروش ارز; `4500` درآمد اجرت. **No jewelry sales account exists** |
| Ownership kinds | `ZarOwnershipKind.owned` and `consignment` exist. ACC-05 / TX-08 custody machinery exists for other assets. Jewelry custody is not implemented |
| Carat / stone weight | No carat parser, stone-weight unit, or stone/metal split exists in current source |
| Certificate / serial catalog | No jewelry certificate or serial uniqueness store exists |
| Accepted predecessors | E2-B unique-piece SID, E2-C5 lifecycle, E2-D isolation, E2-E dedicated inventory / 1400 hold, E2-F dedicated silver inventory. None of these complete jewelry |
| Six-industry registry | Jewelry is a core industry at E2-A. Presence of the activity is not five-path completion |

### 2.2 Engineering work that could be supported after scope acceptance and owner authorization

These items reuse existing agreement / delivery / collection machinery and identity isolation. They are **proposals**, not approved policy and not authorized work.

- Independent jewelry-only workspace and mixed `jewelry` + gold and/or USD and/or coin and/or silver workspace, without a ledger fork (PRD-04, MIX-01).
- Unique piece identity distinct from `mgold:piece:`, `gold:*`, `silver:*`, and `coin:*`.
- Exact piece count **1** as the canonical posting quantity of a unique piece. Fractional unique-piece quantity rejected.
- Stone quantity and metal quantity stored and reported separately. Neither is silently converted into the other or into gold/silver inventory.
- Specific identification of the actual piece acquisition cost. No averaging across distinct pieces.
- Agreement / delivery / partial Toman settlement / native same-identity obligations on the existing writer.
- Original-cost sale returns and purchase returns.
- Owned versus consigned inventory and liability separation using existing ownership kinds, without a second engine.
- Book carrying versus display-only market value.
- Managerial margin distinct from official valuation.
- SQLite durability, PocketBase sync, atomic expected-cost protection, idempotent replay.
- Simple/Professional numerical parity and existing permission gates.

### 2.3 Proposed bounded DEV policy — not approved

This section is a **recommendation**. It is not owner-approved jewelry policy, not statutory/accountant product policy, and not implementation authorization. Silver, coin, and gold policies do **not** authorize these jewelry rows.

| Topic | Recommended bounded DEV rule | Still not claimed |
| --- | --- | --- |
| Cost method | **Specific identification** of actual piece cost (JWL-03) | WAC / FIFO across jewelry pieces is not recommended |
| Identity | Unique piece namespace distinct from manufactured gold | SKU-lot jewelry remains deferred unless separately approved |
| Quantity | Positive integer piece count **1** for a unique piece | Fractional unique-piece quantity remains rejected |
| Metal / stone | Persist separate metal net grams and stone carats as piece attributes | Carat-to-gram conversion is **not** approved here |
| Wage / ancillary | Persist acquisition cost as one integer Toman piece cost unless owner later authorizes TX-14 split | TX-14 remains PLANNED |
| Inventory GL | Propose dedicated jewelry inventory on existing `1430` after conflict review | Mapping is **not** approved. No account is created by this document |
| Sales GL | Propose a dedicated jewelry sales account after conflict review | `4400` is FX; `4100` is gold; neither is an approved jewelry mapping |
| Profit / valuation | Realized **managerial** margin only | Official valuation and statutory P&L remain ACC-20/21 |
| Consignment | Owned vs consigned separation using existing ownership kinds | New consignment engine is not proposed |
| Historical `1400` | If any historical jewelry carrying is later found on `1400`, hold it; do not silently migrate | No historical jewelry posting path currently exists |

Until the owner accepts or amends this proposal, a later implementation authorization cannot treat these rows as signed policy.

### 2.4 Explicitly unresolved product requirements

- JWL-01 five-path product shops and professional UI (`GATE-06`, P6.2 rejected).
- JWL-02 wage, photo, lab certificate workflow, and mixed-metal / multi-stone product completeness.
- JWL-03 product consignment beyond a bounded DEV owned/consigned witness.
- JWL-04 official piece P&L and formal valuation.
- TX-14 wage/discount/ancillary posting.
- TX-16 multi-asset settlement.
- Official jewelry valuation (ACC-20/21).
- Manufactured-silver artifacts and silver bullion (remain E2-F deferrals; not absorbed here).

Do not invent those contracts in this package.

---

## 3. Proposed implementation boundary

### A. Jewelry identity and catalog (JWL-01 / JWL-02 / ACC-03 / ACC-13)

**Proposed identity, not approved:** `jewelry:piece:<pieceId>`.

Rules if later authorized:

- Every in-scope unique jewelry piece has a workspace-scoped unique `pieceId`.
- Serial, SKU label, and certificate number are catalog attributes. A certificate number, when present, must be unique in the workspace. Duplicate piece identity or certificate identity is rejected with zero durable delta.
- SKU is a catalog/filter attribute of a unique piece unless owner later approves fungible jewelry SKU lots. Current manufactured `mgold:sku:` WAC remains a separate deferred path and is not jewelry.
- Stone quantity and metal quantity are distinct. Proposed bounded DEV units: metal grams as ExactDecimal; stone carats as ExactDecimal. Do **not** sum grams and carats. Do **not** treat stone carats as gold or silver grams.
- Metal fineness is a piece attribute. Stone carat is a gem quantity, not a metal fineness.
- Multiple stones and mixed metals, if recorded, remain attributes of one unique piece. They do not create a second fungible pool unless owner later approves that identity.
- Unknown, missing, empty, or colliding identity is rejected for **new** trades. Never default jewelry to `gold:750`, `silver:925`, `coin:*`, or `mgold:piece:*`.
- Display of photo, label, or wage description posts nothing.

Current source has **no** jewelry identity parser, catalog, carat unit, certificate uniqueness, or five-path posting. Eligibility `jewelry:` prefix exists only as a future key gate.

### B. Accounting and valuation (JWL-03 / JWL-04 / ACC-05 / ACC-15 / ACC-16)

Specific identification of actual piece cost is the JWL-03 requirement and the recommended bounded DEV method. Distinct pieces must not share a cost pool. Sale of piece B uses B’s acquisition cost, not A’s cost and not an average.

Purchase, sale, partial Toman settlement, and native piece obligations reuse the existing agreement–delivery–collection lifecycle:

- Agreement creates a native receive/deliver obligation of **1** unique piece and an executory Toman obligation. Recognized AP/AR is **zero** until control transfer.
- Unique pieces are indivisible. “Partial fulfillment” in this package means independent delivery versus payment, not half a ring.
- Receipt of the unique piece recognizes carrying and AP/AR for that piece. Payment after receipt settles recognized AP/AR and does not re-recognize inventory.
- Payment before receipt remains supplier/customer advance.
- Original-cost sale returns restore the original piece identity and original allocated cost, not a later piece’s cost.
- Purchase returns reverse original purchase carrying and consideration and create **no** sales revenue, sales COGS, or managerial sales margin.

Owned versus consigned:

- Owned pieces enter owned inventory and owned carrying.
- Consigned pieces may increase physical count and create custody liability/obligation as existing TX-08 / ACC-05 machinery already distinguishes for other assets.
- Consigned pieces must not enter owned carrying, owned COGS, or owned managerial sales margin.
- A new consignment accounting engine is not proposed.

Cost composition proposals, all requiring owner decision:

- Stone cost, metal cost, manufacturing cost, and ancillary charges may remain one integer Toman acquisition cost of the piece in bounded DEV.
- Splitting those components into separate posted costs is TX-14 / product work and is **not** silently included.
- Missing acquisition cost is unavailable, not zero. Documented zero is allowed only with explicit zero-cost evidence.

Historical carrying versus market:

- Book value = historical piece carrying.
- Market value requires a compatible quote for the exact piece or approved catalog identity, `quotedAt` ≤ as-of, and never rewrites journals/COGS (CAP-05 / RPT-09).
- Managerial margin = net sale consideration − allocated historical piece cost, labeled managerial.
- Formal valuation remains ACC-20/21.

Proposed GL mapping, **not approved**:

- Inventory: existing name `1430` «موجودی جواهر» currently has no system role. A dedicated `inventoryJewelry` role mapped to `1430` is a proposal only. New jewelry inventory must not silently post to `1400` or `1420`.
- Sales: no jewelry revenue account currently exists. Posting jewelry sales to `4100` gold, `4400` FX, or `4500` wage is a conflict and is not recommended without owner approval.
- Historical continuity: current source has no jewelry posting path, so no accepted historical jewelry-on-`1400` witness exists. If such carrying is later discovered, preserve journals and fail closed rather than migrate.

One ledger, one financial writer, one reporting engine. No parallel jewelry accounting engine.

### C. Five-path product contract (JWL-01 remains incomplete)

**Home.** Owned piece count, owned carrying, Toman cash, native piece obligations, consigned piece count, unfulfilled trade obligations. Missing quantity/cost/rate is unavailable, not zero. Jewelry-only workspace does not present gold-fineness or coin-count widgets as if jewelry were those assets.

**Cashbox / Inventory.** Pieces by identity and location; owned versus consigned; stone and metal attributes visible as attributes, not as a mixed gram total; transfer of a piece without P&L; sale from a cashbox that lacks the owned piece rejected.

**Buy.** Piece identity, serial/SKU/certificate when used, metal net grams, stone carats, fineness, agreed integer Toman consideration, actual receipt versus payment. Confirmation shows the exact piece identity and exact agreed whole-Toman amount.

**Sell.** Select the actual unique piece. COGS is that piece’s specific cost. Confirmation shows piece identity and exact agreed whole-Toman amount. Native delivery without optional valuation, if later authorized, must not fabricate a zero Toman amount.

**Reports.** One engine: per-piece inventory, historical carrying, realized managerial margin, person native balances, owned versus consigned, confirmed versus operational, historical cutoff, completeness. Market remains display-only. RPT-14 professional pages remain out of scope.

**Cross-cutting.** Person, receivable/payable, and native piece obligations stay consistent with Home/Cashbox/Reports under the same scope (ACC-22). Restricted readers do not receive sensitive cost or margin. Simple and Professional modes use the same canonical figures. Existing permission gates remain.

### D. Persistence, recovery, and atomic cost authority

If later authorized:

- Local-first SQLite durability; one outbox row per fresh accepted event; workspace isolation; exact hydration.
- Interrupted POST / remap / reopen recovery patterned on accepted C5 F9 / E2-D / E2-E / E2-F HTTP, without claiming F16.
- Cost-consuming jewelry sales reuse the accepted expected-cost guard, keyed to the unique piece’s specific cost rather than a fungible WAC pool.
- Exact acknowledged replay resolves before a fresh-sale precondition.
- Concurrent sale of the same unique piece rejects atomically with no durable server financial effect.
- Independent eligible pieces continue.
- Cost-only snapshot corruption freezes atomically.

No implementation, schema change, account creation, or hook overlay is performed by this document.

---

## 4. Actual implementation gaps

Inspected on accepted E2-F engineering `fd3ca02…` / docs pointer `d0eab4d…`. No jewelry engineering was changed.

| Gap | Current state | Proposed E2-G treatment |
| --- | --- | --- |
| Jewelry asset type / identity parser | Missing. `jewelry:*` parse throws | Unique piece identity after owner approval; never default to gold/silver/coin/mgold |
| Piece catalog | Missing | Workspace-scoped unique piece catalog with serial/SKU/certificate attributes |
| Stone / carat / net metal | Adaptive field names only | Persist distinct stone and metal quantities; no silent unit conversion |
| Specific identification | Policy string exists; manufactured SID exists; jewelry posting missing | SID per unique jewelry piece; no averaging |
| Canonical Quick Add | Fail-closed | Later production path on the one writer, if authorized |
| Dedicated inventory role | `1430` exists without role | Propose dedicated role; do not approve mapping here |
| Jewelry sales account | Missing; `4400` is FX | Owner decision required; do not reuse FX or gold by inference |
| Five-path queries | Placeholder Home widget `—` | Read model over the one ledger if later authorized |
| Feature registry | `roadmap` | Remain non-ready until bounded DEV five-path proof; still not product completion |
| Wage | TX-14 PLANNED | Out of bounded DEV unless separately authorized |
| Formal reports | JWL-04 PLANNED | Managerial figures only; official valuation unavailable |
| Photos / lab workflow | Missing | Deferred product work |

---

## 5. Numerical acceptance oracles (independent; not derived from an implementation)

Opening cash unless a row states otherwise: **1,000,000,000**. Unique piece quantity is **1**. These literals are independent expected results for any later authorized implementation.

### 5.1 Mandatory bounded DEV cases

| ID | Witness | Independent expected |
| --- | --- | --- |
| **E2G-T01 identity** | Jewelry-only or mixed workspace: unique pieces `P-A` and `P-B`; `gold:750` **10g**; `silver:925` **10g**; `currency:USD` **100** | Four independent families. Jewelry pieces are not gold grams, silver grams, coin counts, or `mgold:piece:` identities |
| **E2G-T02 two similar pieces** | Acquire visually similar `P-A` for **8,000,000** and `P-B` for **11,000,000** | Owned pieces **2**; carrying **19,000,000**. Average **9,500,000** is a negative comparison, not an accepted result |
| **E2G-T03 SID sale of second piece** | After T02, sell and deliver `P-B` for **14,000,000**; collect in full | Remaining owned `P-A` carrying **8,000,000**; revenue **14,000,000**; COGS **11,000,000**; managerial margin **3,000,000**; cash **1,014,000,000**. First-piece COGS **8,000,000** **fails**. Average COGS **9,500,000** **fails** |
| **E2G-T04 agreement** | Buy `P-C` for **5,000,000**; receive none; pay none | Owned **0**; cash **1,000,000,000**; carrying **0**; AP **0**; executory pay **5,000,000**; remaining receive **1** piece. Revenue/COGS **0** |
| **E2G-T05 unpaid receipt** | After T04, receive `P-C` only; unpaid | Owned **1**; cash **1,000,000,000**; carrying **5,000,000**; recognized AP **5,000,000**; executory **0** |
| **E2G-T06 partial payment** | After T05, pay **2,000,000** | Recognized AP **3,000,000**; carrying still **5,000,000**; cash **998,000,000** |
| **E2G-T07 indivisible piece** | Attempt to receive or sell **0.5** of unique `P-C` | Reject; durable state unchanged |
| **E2G-T08 original-cost full sale return** | After T03, acquire `P-D` for **9,000,000**; then return `P-B` | Restore identity `P-B` and original cost **11,000,000**, not `P-D` cost **9,000,000** and not average. Owned `P-A`+`P-B`+`P-D`; carrying **28,000,000**. Net revenue **0**; net COGS **0**; managerial margin **0** of that sale |
| **E2G-T09 purchase return** | After acquiring `P-A` for **8,000,000**, return `P-A` | Owned pieces decrease by **1**; reverse carrying **8,000,000** and consideration **8,000,000**. Sales revenue **0**; sales COGS **0**; managerial sales margin **0** |
| **E2G-T10 duplicate piece** | Second acquisition of already-owned `P-A` | Reject; durable state unchanged |
| **E2G-T11 certificate conflict** | `P-E` certificate `CERT-1`; attempt `P-F` with the same `CERT-1` | Reject; durable state unchanged |
| **E2G-T12 distinct stone and metal** | `P-G` metal net **4.5** g; stone **1.25** ct | Quantities remain **4.5** g and **1.25** ct. Sum **5.75** is forbidden. Stone carats are not gold or silver grams |
| **E2G-T13 owned vs consigned** | Owned `P-A` and `P-B` carrying **19,000,000**; consigned `P-H` | Physical piece count **3**; owned **2**; owned carrying **19,000,000**. Consigned `P-H` is not in owned inventory, owned COGS, or owned managerial sales margin |
| **E2G-T14 documented zero vs missing** | Sell `P-Z` for **3,000,000** with explicit documented zero cost; separately, the same sale with missing cost evidence | Documented zero: COGS **0**; managerial margin **3,000,000**. Missing evidence: incomplete/reject; margin unavailable; **not** GP 0 |
| **E2G-T15 restricted readers** | Same jewelry sale/report scope as an authorized owner | Restricted readers do not receive sensitive piece cost, COGS, or margin |
| **E2G-T16 mixed isolation** | Mixed gold + silver + coin + FX + jewelry workspace | Accepted gold/silver/coin/FX literals unchanged by jewelry trades |
| **E2G-T17 book vs market** | Remaining `P-A` carrying **8,000,000**; piece quote **10,000,000** | Book **8,000,000**; market display **10,000,000**; journals/COGS/profit unchanged. Missing quote → market unavailable, book remains |
| **E2G-T18 durability / replay / lost-ack** | Replay an accepted jewelry purchase or sale with the same idempotency key; lost-ack replay after a committed unique-piece sale | +0 new events. Unique piece is not sold twice |
| **E2G-T19 concurrent posting** | After successful preflight to sell `P-B`, a concurrent sale of `P-B` commits; stale POST arrives | Stale POST rejects atomically; complete server financial identity unchanged across rejection; local allocation preserved; independent sale of `P-A` continues |
| **E2G-T20 corruption rejection** | Same quantity, altered piece carrying | Fail closed / freeze; do not accept the corrupted carrying as proven cost |
| **ACC-22** | Same explicit scope on actual Home/Cashbox/Person/Report consumers | Identical piece and Toman figures |
| **ACC-23** | Confirmed vs pending jewelry collection | Pending does not change confirmed figures |
| **ACC-24** | Native or Toman settlement after cutoff | Historical obligation remains open at cutoff |

### 5.2 Future product requirements — not mandatory bounded DEV

- Photo catalog and lab-certificate workflow.
- Wage / TX-14 split of metal, stone, manufacturing, and ancillary charges.
- Fungible jewelry SKU lots.
- Mixed-metal manufacturing transformation.
- Official jewelry valuation, NRV, statutory margin, and tax.
- TX-16 multi-asset jewelry settlement.
- Professional RPT-14 pages and GATE-06 UI.
- Silver bullion and manufactured-silver artifacts.

---

## 6. Owner decisions

None of these rows is approved by this document. Prior silver, coin, or gold policies are not implicit jewelry authorization.

| ID | Decision | Existing verified behavior | Recommended policy | Alternatives and consequences | Owner approval required | Proposed bounded DEV |
| --- | --- | --- | --- | --- | --- | --- |
| **D1** | Unique-piece identity namespace | No jewelry parser; `mgold:piece:` is manufactured gold | Distinct `jewelry:piece:<pieceId>` | Reusing `mgold:piece:` mixes jewelry with manufactured gold. Reusing `gold:*` / `silver:*` collapses pieces into fungible weight | Yes | Include unique pieces only |
| **D2** | Canonical quantity | Manufactured unique pieces seal net alloy grams; coins use integer counts | Piece count **1** | Posting jewelry as metal grams would hide stone quantity and invite WAC-by-weight | Yes | Include piece count 1 |
| **D3** | Stone / metal units | No carat or stone-weight support | Persist metal grams and stone carats separately; no approved carat-to-gram conversion | Converting 1 ct = 0.2 g without approval invents a unit rule. Summing grams and carats destroys identity | Yes | Include distinct quantities; defer conversion |
| **D4** | Serial / SKU / certificate | No jewelry uniqueness store | Unique pieceId; certificate unique when present; SKU as attribute | Treating SKU as a fungible WAC lot invents a second identity family | Yes | Include uniqueness; defer SKU-lot WAC |
| **D5** | Cost method | JWL-03 requires SID; `jewelryCostMethod` default SID is unused by jewelry posting | Specific identification of actual piece cost | Averaging distinct pieces violates JWL-03. Coin/silver WAC is not jewelry policy | Yes | Include SID |
| **D6** | Cost composition | TX-14 PLANNED; one integer Toman acquisition is current core pattern | Store one integer Toman piece cost in bounded DEV | Splitting stone/metal/manufacturing/ancillary without TX-14 authorization invents wage policy | Yes | Include one piece cost; defer TX-14 split |
| **D7** | Inventory GL | `1430` exists without role; coin `1420` and silver `1410` are accepted dedicated patterns | Propose dedicated jewelry inventory on `1430` after conflict review | Posting to `1400` mixes jewelry with gold. Creating a new code without approval invents CoA | Yes | Propose; do not create accounts now |
| **D8** | Sales GL | No jewelry sales account; `4400` is FX; `4100` is gold; `4500` is wage | Propose a dedicated jewelry sales account after conflict review | Reusing `4100`/`4400`/`4500` misstates revenue family | Yes | Propose; do not create accounts now |
| **D9** | Owned vs consigned | Ownership kinds and TX-08 exist for other assets; jewelry custody missing | Separate owned carrying from consigned physical quantity | Treating consignment as owned inventory overstates assets and margin | Yes | Include owned/consigned witness |
| **D10** | Returns | Original-cost returns accepted for manufactured/coin/silver DEV | Restore original piece identity and original cost | Current-average restore would violate SID | Yes | Include original-cost returns |
| **D11** | Documented zero vs missing | ACC-16; zero-cost original-cost returns held | Documented zero allowed only with explicit evidence; missing cost fail-closed | Treating missing as zero fabricates profit | Yes | Include |
| **D12** | Market vs carrying | CAP-05 / RPT-09 display-only quotes | Quote never rewrites journals/COGS | Using market as book value invents valuation policy | Yes | Include display-only market |
| **D13** | Managerial vs formal margin | Accepted predecessor DEV packages use managerial margin | Managerial only | Statutory P&L remains ACC-20/21 | Yes | Include managerial only |
| **D14** | Historical `1400` | No current jewelry posting path | If later discovered, hold; do not migrate | Silent migration rewrites history | Yes | Preserve hold rule; no migration |
| **D15** | Wage / photos / SKU lots / formal valuation | Product requirements remain open | Defer | Including them absorbs TX-14 / JWL product completeness without a separate scope | Yes | Defer |
| **D16** | Feature activation | Jewelry remains `roadmap` | Remain non-ready until later authorized DEV proof | Marking ready now would advertise unfinished capability | Yes | Do not activate in this mission |

---

## 7. Explicit exclusions

- Jewelry accounting or UI implementation.
- Migration, schema change, account creation, new writer, production hook, or feature activation.
- TX-14 wage/discount/ancillary posting unless separately scoped and authorized.
- TX-16 multi-asset settlement.
- Formal valuation, NRV, tax, statutory margin.
- Silver bullion and manufactured-silver artifacts.
- Manufactured-gold SKU-WAC.
- Coin bullion.
- Historical `1400` repair or silent migration.
- RPT-14, GATE-06, E3, E2-H, Rial migration.
- Merge, force-push, production, workflow change.

---

## 8. Authorization gate

**E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**E2-G — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW AND EXPLICIT OWNER IMPLEMENTATION AUTHORIZATION.**  
**E2-G ENGINEERING — NOT STARTED.**

Do not self-accept this scope. Do not start jewelry implementation. Independent scope review is required. Owner policy and implementation authorization, if later given, must be explicit.

**STOP: E2-E — ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY.**  
**STOP: E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**STOP: E2-G — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW AND EXPLICIT OWNER IMPLEMENTATION AUTHORIZATION.**  
**STOP: E2-G ENGINEERING — NOT STARTED.**
