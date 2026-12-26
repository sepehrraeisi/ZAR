# E2-G — Jewelry Design and Proposed Bounded DEV Implementation Scope

**Package status:** **E2-G DESIGN/SCOPE — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.** Implementation: **E2-G IMPLEMENTATION — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.** Independent acceptance `6516278225`.  
**Date:** 2026-12-26  
**Prior scope recording SHA:** `42f1ab26979c2c22509f0487a56d6202e47293c2` — docs-only vs reviewed E2-F pointer `d0eab4dcba332e8fa8440732d666ed95e2053c22`; not a recursive CI pin.  
**Reviewed uncorrected pointer:** `5f271c7a987b2489d3a8de73daa78908eea8b145`. Reviewed uncorrected scope blob `d2cd289eec8bf5b6b9c0b2a0483116e7d1428834`.  
**Corrected-scope recording SHA:** `2ed2d050913ddded367de0c930230541d4a95d47` — docs-only vs reviewed uncorrected pointer `5f271c7…`; not a recursive CI pin.  
**Independent scope review:** [`6514524062`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514524062) — **E2-G — INDEPENDENT DESIGN/SCOPE REVIEW — NOT ACCEPTED YET (documentation-only corrections).**  
**Independent corrected-scope acceptance:** [`6514581153`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514581153) on pointer `241229529eede09a17bb8e3693ee225d2ca5495a` / blob `4f467fe21cf6812d28ef207e465dda18d433ee63`.  
**Owner policy/implementation authorization:** 2026-12-26 D1–D16 approved; D11-alt deferred; bounded DEV implementation authorized.  
**This document:** independently accepted jewelry design and bounded DEV implementation-scope contract. Implementation evidence is recorded separately. Independent implementation acceptance `6516278225` is bounded DEV only. This document is **not** product acceptance and **not** a merge/production authorization.  
**Predecessor:** E2-F **ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY** (accepted engineering `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260`; tree `81e83dc0160eb7bd14bcef11d139ae94a6dce24f`; reviewed evidence `6a7614438f99613ab3bb1b437b3f3aa1c60b1231`; reviewed pointer `d0eab4dcba332e8fa8440732d666ed95e2053c22`; acceptance review [`6514459116`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514459116)).  
**Historical E2-G engineering:** `e9632da36f595e8d955f14c5e5bb932bff3ac14e` / tree `c1eb3b2c9e4f0583dabad53132aa6eccb83a9921` — independent review [`6515172019`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6515172019) **NOT ACCEPTED — MATERIAL CORRECTIONS REQUIRED.**  
**Corrected E2-G engineering:** `4df3f697cf6174b08d86358d71664233e9aa7e3e` / tree `b4c080686aa906f95339e1b55ccb4549e558e038` — independent review [`6515646826`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6515646826) **NOT ACCEPTED — MATERIAL RESIDUAL CORRECTIONS REQUIRED.** Historical CI pin [#234](https://github.com/sepehrraeisi/ZAR/pull/234) remains at `e9632da…`. Correction CI pin [#235](https://github.com/sepehrraeisi/ZAR/pull/235) remains at `4df3f69…`. Corrected evidence documentation SHA `9fbc2eada479987d01365fac2437d21dd8cd60bf`. Corrected pointer `7b37b4e43d65ace985cfa5d584965a970eb985cb`.
**Residual E2-G engineering:** `cf16962df99108f77968aadbe2e4462f455a4769` / tree `a4c3b9caa144f92f4cea1884cc3a4fa6575aa08c` — independent review [`6515976495`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6515976495) **NOT ACCEPTED**. Residual CI pin [#236](https://github.com/sepehrraeisi/ZAR/pull/236) remains at `cf16962…`. Residual evidence documentation SHA `a0ba9200a2786715ee85bcebf8d43063c408db14`. Residual pointer `b6634625c1c91908e3309f4bf17a52d9d690b30a`.
**Accepted E2-G engineering:** `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` / tree `1479814da3224ef7e1bd498dc958dfa08191093b` — independent review [`6516278225`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6516278225) **ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.** Final-narrow CI pin [#237](https://github.com/sepehrraeisi/ZAR/pull/237). Reviewed evidence `029fc76d8eee03a687fcac0080146c9780b2f31f`. Reviewed pointer `4cc86df6c577d90f3f044ddc94986ea14e2642ca`.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **JWL-01**, **JWL-02**, **JWL-03**, **JWL-04**.  
**Coordination / preservation:** **ACC-03/05/12/13/14/15/16/17**, **ACC-22/23/24**, **TX-01…09**, **RPT-09**, **CAP-05**, **PRD-03/04/05/07/09**, **MIX-01**.  
**Remain product-incomplete / open:** **JWL-01** stays DESIGN. **JWL-02**, **JWL-03**, **JWL-04** remain PLANNED. This proposal does **not** change those statuses. **TX-14** remains PLANNED. **TX-16** remains PLANNED. **SLV-01** DESIGN; **SLV-02** PARTIAL; **SLV-03** PLANNED. **COIN-01** DESIGN; **COIN-02** PARTIAL; **COIN-03** PLANNED; **COIN-04** BASELINE. **FX-01/02/03** PARTIAL. **FX-04 / ACC-20/21** open. **GLD-01…04** product-incomplete. **RPT-14**, **GATE-05** product, **GATE-06**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

**Proposed bounded implementation label:** **unique jewelry-piece catalog**. Fungible jewelry SKU lots, wage/TX-14 posting, formal valuation, photo pipelines, consigned sale/commission/custody-to-ownership conversion, successful zero-cost jewelry acquisition, and deferred silver artifacts/bullion are **not** included by default.

---

## 0. Correction matrix for independent review 6514524062

| Finding | Uncorrected defect | Corrected contract in this document |
| --- | --- | --- |
| **G-S1** | T02/T03/T08/T09 did not specify paid-in-full versus credit funding, cash at each step, or return settlement order. T03 cash `1,014,000,000` is valid only if A and B were received unpaid | Paid-in-full T02/T03/T08/T09 with explicit acquisition, payment, receipt, delivery, return and refund/collection order. T04–T06 remain the credit/partial-payment witnesses. Advance-before-control and native settlement/cutoff have exact numerical witnesses. No implicit netting and no cash movement on a return before separate settlement |
| **G-S2** | T14/D11 required a successful documented-zero jewelry sale, conflicting with positive-cost acquisition, unique-piece SID positive carrying, and the existing zero-cost return hold | Bounded DEV requires positive proven piece cost. Missing/null/unsupported zero fail closed. Successful zero-cost acquisition/sale/return is deferred. Existing zero-cost return hold is preserved. Alternative zero-cost inclusion is a separate unapproved policy row |
| **G-S3** | Duplicate identity/certificate rejection, linked return restore, and a static 3/2 custody count were underspecified | Workspace-scoped immutable identity; optional serial/certificate uniqueness; catalog record versus active physical instance; at most one active physical instance; replay versus conflicting acquisition; linked original returns; wrong person/identity/cashbox and repeated return rejection; re-acquisition deferred; bounded consignment receive/return only |
| **G-S4** | D7/D8 left the sales account unnamed | Proposed mapping: `1430` dedicated jewelry inventory role; `4600` dedicated jewelry sales account; shared `5000` COGS; shared `4190` sales returns with original jewelry lineage. `4600` is a proposal only and is not claimed free in every live workspace. Fail closed on conflict. No fallback to `4100`/`4400`/`4500`/`1400` |
| **G-S5** | T01 mixed jewelry-only and mixed-workspace fixtures; T15–T20 and ACC-22–24 remained descriptive | Separated jewelry-only and mixed fixtures; production Buy/Sell and native receipt/delivery; actual Home/Cashbox/Person/Reports consumers; Simple/Professional identical scopes; structured and rendered restricted-reader negatives; exact agreed integer Toman versus rounded preview; native settlement without optional valuation; independent unchanged gold/FX/silver/coin literals; real disposable HTTP recovery; per-piece cost-only corruption that preserves the `19,000,000` control |

This matrix is documentation-only. No code, schema, account, writer, or feature was changed.

---

## 1. Purpose and boundary

E2-G, if later accepted as corrected scope and separately authorized, would be the bounded DEV engineering integration of **unique jewelry pieces** on the existing canonical ledger, writer, `ZarReportingEngine`, and cost-layer machinery.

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

### 1.1 Current documentation-only exclusions versus later proposed engineering scope

**This documentation mission excludes and does not perform:**

- jewelry accounting or UI implementation;
- migration, schema change, account creation, new writer, production hook, or feature activation;
- accounting-policy modification;
- merge, force-push, production, workflow change, Rial migration, or GATE-06 closure.

**Later proposed bounded DEV engineering, if independently accepted and owner-authorized, would still exclude:**

- TX-14 wage/discount/ancillary posting;
- TX-16 multi-asset settlement;
- successful zero-cost jewelry acquisition, sale, or return;
- consigned sale, commission, or custody-to-ownership conversion;
- fungible jewelry SKU lots, photos, lab-certificate workflow, mixed-metal manufacturing;
- official valuation, NRV, statutory margin, and tax;
- silver bullion and manufactured-silver artifacts;
- RPT-14, GATE-06, E3, production, merge.

---

## 2. Four-way separation (mandatory)

### 2.1 Existing accepted or current behavior

Inspected on accepted E2-F engineering `fd3ca02…`. No jewelry engineering was changed.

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
| Positive-cost acquisition | Opening carrying and agreement `amountToman` require positive Toman. Unique manufactured SID sale delivery rejects nonpositive carrying |
| Zero-cost return hold | Original-cost correction rejects sale returns whose original COGS is zero or whose journal has no positive cost line |
| Inventory GL name `1430` «موجودی جواهر» | Dart default chart row exists as asset / debit / parent `acct-1000` **without** a `ZarAccountSystemRole`. PocketBase role map currently has no `inventory_jewelry` entry and no `acct-1430` mapping |
| Revenue CoA | `4100` فروش طلا (`revenue_sales`); `4190` برگشت از فروش (`sales_returns`, debit-normal contra-revenue); `4200` فروش نقره; `4300` فروش سکه; `4400` فروش ارز; `4500` درآمد اجرت; `5000` بهای تمام‌شده (`cogs`). **`4600` is absent from the default chart.** Dart `_revenueAccountForAsset` has no jewelry family. Server `zarAccountingRevenueAccountIdForAssetKey` falls through to `acct-4100` |
| Control accounts | `1100`/`cashbox` cash; `1500` AR; `1600` supplier advances; `2100` AP; `2200` customer advances |
| Ownership kinds | `ZarOwnershipKind.owned` and `consignment` exist. Generic non-control custody writes a consignment movement and updates an obligation. Manufactured SID currently excludes custody. Jewelry custody is not implemented |
| Return money | Accepted `_settleReturnMoney`: a fully collected sale return creates customer payable; a fully paid purchase return creates supplier receivable. Cash changes only on a later refund or collection |
| Carat / stone weight | No carat parser, stone-weight unit, or stone/metal split exists in current source |
| Certificate / serial catalog | No jewelry certificate or serial uniqueness store exists |
| Accepted predecessors | E2-B unique-piece SID, E2-C5 lifecycle, E2-D isolation, E2-E dedicated inventory / 1400 hold, E2-F dedicated silver inventory. None of these complete jewelry |
| Six-industry registry | Jewelry is a core industry at E2-A. Presence of the activity is not five-path completion |

### 2.2 Engineering work that could be supported after corrected-scope acceptance and owner authorization

These items reuse existing agreement / delivery / collection machinery and identity isolation. They are **proposals**, not approved policy and not authorized work.

- Independent jewelry-only workspace and mixed `jewelry` + gold and/or USD and/or coin and/or silver workspace, without a ledger fork (PRD-04, MIX-01).
- Unique piece identity distinct from `mgold:piece:`, `gold:*`, `silver:*`, and `coin:*`.
- Exact piece count **1** as the canonical posting quantity of a unique piece. Fractional unique-piece quantity rejected.
- Stone quantity and metal quantity stored and reported separately. Neither is silently converted into the other or into gold/silver inventory.
- Specific identification of the actual piece acquisition cost. No averaging across distinct pieces.
- Agreement / delivery / partial Toman settlement / native same-identity obligations on the existing writer.
- Original-cost sale returns and purchase returns with accepted return-settlement semantics.
- Bounded owned versus consigned receive/return of the exact unique custody piece.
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
| Positive cost | Positive proven piece acquisition cost; missing/null/unsupported zero fail closed | Successful documented-zero jewelry acquisition is not recommended for this package |
| Inventory GL | Propose dedicated jewelry inventory on existing `1430` after conflict review | Mapping is **not** approved. No account is created by this document |
| Sales GL | Propose dedicated jewelry sales account `4600` after conflict review | `4600` is not claimed available in every live workspace. `4400` is FX; `4100` is gold |
| Shared COGS / returns | Shared `5000` and `4190` only with original jewelry piece/event lineage | Cross-family leakage is forbidden |
| Profit / valuation | Realized **managerial** margin only | Official valuation and statutory P&L remain ACC-20/21 |
| Consignment | Bounded receive and return of the exact unique custody piece | Consigned sale, commission, and custody-to-ownership conversion remain deferred |
| Historical `1400` | If any historical jewelry carrying is later found on `1400`, hold it; do not silently migrate | No historical jewelry posting path currently exists |

Until the owner accepts or amends this proposal, a later implementation authorization cannot treat these rows as signed policy.

### 2.4 Explicitly unresolved product requirements

- JWL-01 five-path product shops and professional UI (`GATE-06`, P6.2 rejected).
- JWL-02 wage, photo, lab certificate workflow, and mixed-metal / multi-stone product completeness.
- JWL-03 product consignment beyond a bounded DEV owned/consigned receive/return witness.
- JWL-04 official piece P&L and formal valuation.
- TX-14 wage/discount/ancillary posting.
- TX-16 multi-asset settlement.
- Official jewelry valuation (ACC-20/21).
- Manufactured-silver artifacts and silver bullion (remain E2-F deferrals; not absorbed here).
- Successful zero-cost jewelry origin, provenance, and return treatment.

Do not invent those contracts in this package.

---

## 3. Proposed implementation boundary

### A. Jewelry identity and catalog (JWL-01 / JWL-02 / ACC-03 / ACC-13)

**Proposed identity, not approved:** `jewelry:piece:<pieceId>`.

Rules if later authorized:

- Every in-scope unique jewelry piece has a workspace-scoped immutable `pieceId`. Catalog identity is not the same thing as active physical ownership.
- At most **one** active physical instance of a given `pieceId` may exist across every cashbox and every ownership kind. A second active owned or consigned instance is rejected with zero durable delta.
- Serial, SKU label, and certificate number are catalog attributes. Normalization is deterministic: trim, collapse internal whitespace, and compare case-insensitively for uniqueness. Empty optional values are absent, not a colliding empty key.
- The same piece may retain its own serial/certificate. A different piece cannot claim an existing serial or certificate. Collision rejects with zero durable delta.
- SKU is a catalog/filter attribute of a unique piece unless owner later approves fungible jewelry SKU lots. Current manufactured `mgold:sku:` WAC remains a separate deferred path and is not jewelry.
- Stone quantity and metal quantity are distinct. Proposed bounded DEV units: metal grams as ExactDecimal; stone carats as ExactDecimal. Do **not** sum grams and carats. Do **not** treat stone carats as gold or silver grams.
- Metal fineness is a piece attribute. Stone carat is a gem quantity, not a metal fineness.
- Multiple stones and mixed metals, if recorded, remain attributes of one unique piece. They do not create a second fungible pool unless owner later approves that identity.
- Unknown, missing, empty, or colliding identity is rejected for **new** trades. Never default jewelry to `gold:750`, `silver:925`, `coin:*`, or `mgold:piece:*`.
- Exact replay of an accepted event with the same idempotency key and identical payload adds zero new events. A new acquisition of an already catalogued and actively owned or custodied `pieceId` is a conflicting acquisition and is rejected.
- An original linked full sale return restores the original catalog piece and original allocated cost. An original linked full purchase return removes the piece from active owned inventory. Neither return creates a second piece.
- Repeated return of the same original trade, return of the wrong identity, return to the wrong counterparty, and return from the wrong cashbox reject with zero durable delta.
- Positive re-acquisition of a previously sold or purchase-returned piece after the original trade is closed is **deferred**. Bounded DEV includes original linked returns only.
- Per-piece cost and original transaction provenance are sealed at acquisition and reconstructed from trusted journal lineage, not from a later average or a current-market rewrite.
- Display of photo, label, or wage description posts nothing.

Current source has **no** jewelry identity parser, catalog, carat unit, certificate uniqueness, or five-path posting. Eligibility `jewelry:` prefix exists only as a future key gate.

### B. Accounting and valuation (JWL-03 / JWL-04 / ACC-05 / ACC-15 / ACC-16)

Specific identification of actual piece cost is the JWL-03 requirement and the recommended bounded DEV method. Distinct pieces must not share a cost pool. Sale of piece B uses B’s acquisition cost, not A’s cost and not an average.

Purchase, sale, partial Toman settlement, and native piece obligations reuse the existing agreement–delivery–collection lifecycle:

- Agreement creates a native receive/deliver obligation of **1** unique piece and an executory Toman obligation. Recognized AP/AR is **zero** until control transfer. Payment is not recognition.
- Unique pieces are indivisible. “Partial fulfillment” in this package means independent delivery versus payment, not half a ring.
- Receipt of the unique piece recognizes carrying and AP/AR for that piece. Payment after receipt settles recognized AP/AR and does not re-recognize inventory.
- Payment before receipt remains supplier/customer advance (`1600` / `2200`). Advance is not inventory carrying and is not recognized AP/AR.
- Collection after a credit sale settles recognized AR and does not re-recognize revenue or COGS.
- Original-cost sale returns restore the original piece identity and original allocated cost, not a later piece’s cost.
- A fully collected sale return reverses original revenue through `4190` and original COGS, restores inventory, and creates customer payable for the original consideration. Cash is unchanged until a separate refund.
- A fully paid purchase return reverses original purchase carrying and creates supplier receivable for the original consideration. Cash is unchanged until a separate collection.
- Purchase returns create **no** sales revenue, sales COGS, or managerial sales margin.
- No implicit netting of return consideration against unrelated open AR/AP.

Owned versus consigned, bounded DEV proposal:

- Owned pieces enter owned inventory and owned carrying.
- Bounded custody is receive and return of the **exact** unique custody piece, with the actual owner recorded and a native custody obligation of **1**.
- Consigned pieces may increase physical count. They must not enter owned carrying, owned COGS, owned AP/AR of a purchase, owned revenue, or owned managerial sales margin.
- Custody-only movement changes cash, owned carrying, AP/AR, revenue, COGS, and owned margin by **zero**.
- Sale, transfer of control, commission settlement, or conversion of a consigned piece to owned stock is blocked/deferred unless separately scoped.
- The existing generic non-control custody branch and the manufactured SID custody exclusion do **not** by themselves establish safe jewelry piece custody. A later authorized implementation must prove unique-piece custody isolation.
- A new consignment accounting engine is not proposed.

Cost composition proposals, all requiring owner decision:

- Stone cost, metal cost, manufacturing cost, and ancillary charges may remain one integer Toman acquisition cost of the piece in bounded DEV.
- Splitting those components into separate posted costs is TX-14 / product work and is **not** silently included.
- Missing, null, or unsupported zero acquisition cost is unavailable, not documented zero. Successful zero-cost jewelry acquisition is deferred.

Historical carrying versus market:

- Book value = historical piece carrying.
- Market value requires a compatible quote for the exact piece or approved catalog identity, `quotedAt` ≤ as-of, and never rewrites journals/COGS (CAP-05 / RPT-09).
- Managerial margin = net sale consideration − allocated historical piece cost, labeled managerial.
- Formal valuation remains ACC-20/21.

Proposed GL mapping, **not approved** and **not created**:

| Role / account | Current verified state | Proposed mapping | Conflict / fail-closed rule |
| --- | --- | --- | --- |
| Inventory | Dart `1430` «موجودی جواهر»: asset, debit-normal, parent `acct-1000`, **no system role**. PB role map has no `inventory_jewelry` and no `acct-1430` | Dedicated role `inventoryJewelry` → `acct-1430` / code `1430` | If `1430` is occupied by an incompatible name/type/normal/parent/role, fail closed. Do not post jewelry inventory to `1400`, `1410`, or `1420` |
| Sales | Default chart has `4100`/`4200`/`4300`/`4400`/`4500`/`4900`. **`4600` is absent.** Dart has no jewelry revenue family. Server unknown keys fall through to `acct-4100` | Dedicated jewelry sales account code `4600`, name «فروش جواهر», revenue, credit-normal, parent `acct-4000`. Proposed dedicated role `revenueJewelry` rather than reusing generic `revenueSales`/`4100` | `4600` is a **proposal only**. Do not claim it is free in every existing workspace. If `4600` is occupied or incompatible, fail closed. Do not silently reassign, migrate, or fall back to `4100`, `4400`, or `4500`. Until the dedicated mapping is valid, jewelry sale posting is rejected |
| COGS | Shared `5000` `cogs`, debit-normal | Shared `5000` with unique-piece SID allocation of that piece’s proven cost | COGS without original piece lineage, or COGS of the wrong piece, fails closed |
| Sales returns | Shared `4190` `salesReturns`, debit-normal contra-revenue, parent `acct-4000` | Shared `4190` with original jewelry sale lineage | A jewelry return that cannot recover original jewelry consideration from the original event fails closed. Do not reverse jewelry sales through gold/FX/wage accounts |
| Historical `1400` | No current jewelry posting path | If later discovered, preserve journals and hold | Silent migration is forbidden |

Idempotent provisioning of `1430` role mapping and `4600`, if later authorized, happens only after owner approval and conflict review. This document creates no account.

One ledger, one financial writer, one reporting engine. No parallel jewelry accounting engine.

### C. Five-path product contract (JWL-01 remains incomplete)

**Home.** Owned piece count, owned carrying, Toman cash, native piece obligations, consigned piece count, custody obligation, unfulfilled trade obligations. Missing quantity/cost/rate is unavailable, not zero. Jewelry-only workspace does not present gold-fineness or coin-count widgets as if jewelry were those assets.

**Cashbox / Inventory.** Pieces by identity and location; owned versus consigned; stone and metal attributes visible as attributes, not as a mixed gram total; transfer of an **owned** piece without P&L; sale from a cashbox that lacks the owned piece rejected; at most one active physical instance across cashboxes.

**Buy.** Piece identity, serial/SKU/certificate when used, metal net grams, stone carats, fineness, agreed integer Toman consideration, actual receipt versus payment. Confirmation shows the exact piece identity and exact agreed whole-Toman amount. Rounded preview is not the posted consideration.

**Sell.** Select the actual unique piece. COGS is that piece’s specific cost. Confirmation shows piece identity and exact agreed whole-Toman amount. Native delivery without optional valuation, if later authorized, must not fabricate a zero Toman amount. Sale of a consigned piece is rejected.

**Reports.** One engine: per-piece inventory, historical carrying, realized managerial margin, person native balances, owned versus consigned, confirmed versus operational, historical cutoff, completeness. Market remains display-only. RPT-14 professional pages remain out of scope.

**Cross-cutting.** Person, receivable/payable, and native piece obligations stay consistent with Home/Cashbox/Reports under the same explicit scope (ACC-22). Restricted readers do not receive sensitive cost or margin in either structured or rendered output. Simple and Professional modes use the same canonical figures. Existing permission gates remain. Production Buy/Sell and native receipt/delivery must use the one shared submission contract. Test-only duplicated command construction is not production submission.

### D. Persistence, recovery, and atomic cost authority

If later authorized:

- Local-first SQLite durability; one outbox row per fresh accepted event; workspace isolation; exact hydration.
- Interrupted POST / remap / reopen recovery patterned on accepted C5 F9 / E2-D / E2-E / E2-F HTTP, without claiming F16.
- Cost-consuming jewelry sales reuse the accepted expected-cost guard, keyed to the unique piece’s specific cost rather than a fungible WAC pool.
- Exact acknowledged replay resolves before a fresh-sale precondition.
- Concurrent sale of the same unique piece rejects atomically with no durable server financial effect.
- Independent eligible pieces continue.
- Per-piece cost-only snapshot corruption freezes atomically, including an offsetting edit that preserves aggregate control and quantity.
- Distinct H2 checkpoints remain: before snapshot, after snapshot, and after committed remap.

No implementation, schema change, account creation, or hook overlay is performed by this document.

---

## 4. Actual implementation gaps

Inspected on accepted E2-F engineering `fd3ca02…` / reviewed uncorrected pointer `5f271c7…`. No jewelry engineering was changed.

| Gap | Current state | Proposed E2-G treatment |
| --- | --- | --- |
| Jewelry asset type / identity parser | Missing. `jewelry:*` parse throws | Unique piece identity after owner approval; never default to gold/silver/coin/mgold |
| Piece catalog / serial / certificate | Missing | Workspace-scoped immutable piece catalog with deterministic optional uniqueness |
| Stone / carat / net metal | Adaptive field names only | Persist distinct stone and metal quantities; no silent unit conversion |
| Specific identification | Policy string exists; manufactured SID exists; jewelry posting missing | SID per unique jewelry piece; no averaging; positive proven cost required |
| Canonical Quick Add | Fail-closed | Later production path on the one writer, if authorized |
| Dedicated inventory role | Dart `1430` exists without role; PB map has no `acct-1430` | Propose dedicated role; do not approve mapping here |
| Jewelry sales account | Missing; `4600` absent from default chart; server fallthrough to `4100` | Propose `4600`; fail closed; no `4100`/`4400`/`4500` fallback |
| Unique-piece custody | Generic custody movement exists; manufactured SID excludes custody | Bounded receive/return of the exact custody piece; no consigned sale |
| Five-path queries | Placeholder Home widget `—` | Read model over the one ledger if later authorized |
| Feature registry | `roadmap` | Remain non-ready until bounded DEV five-path proof; still not product completion |
| Wage | TX-14 PLANNED | Out of bounded DEV unless separately authorized |
| Formal reports | JWL-04 PLANNED | Managerial figures only; official valuation unavailable |
| Photos / lab workflow | Missing | Deferred product work |
| Zero-cost jewelry origin | Opening/agreement require positive Toman; zero-cost returns held | Defer successful zero-cost jewelry acquisition/sale/return |

---

## 5. Numerical acceptance oracles (independent; not derived from an implementation)

Opening cash unless a row states otherwise: **1,000,000,000**. Unique piece quantity is **1**. These literals are independent expected results for any later authorized implementation.

Payment is not recognition. Returns do not move cash until a separate refund or collection. There is no implicit netting.

### 5.1 Paid-in-full baseline and credit witnesses

| ID | Event order | Independent expected |
| --- | --- | --- |
| **E2G-T02 two similar pieces** | 1. Opening cash **1,000,000,000**. 2. Acquire `P-A` for **8,000,000**; receive `P-A`; pay **8,000,000** in full. 3. Acquire `P-B` for **11,000,000**; receive `P-B`; pay **11,000,000** in full | After A: owned **1**; carrying **8,000,000**; cash **992,000,000**; AP **0**. After B: owned **2**; carrying **19,000,000**; cash **981,000,000**; AP **0**; AR **0**. Average **9,500,000** is a negative comparison, not an accepted result |
| **E2G-T03 SID sale of second piece** | After T02: 1. Sell `P-B` for **14,000,000**. 2. Deliver `P-B`. 3. Collect **14,000,000** in full | After delivery unpaid: owned remaining `P-A`; carrying **8,000,000**; revenue **14,000,000**; COGS **11,000,000**; managerial margin **3,000,000**; AR **14,000,000**; cash still **981,000,000**. After collection: cash **995,000,000**; AR **0**; AP **0**; remaining carrying **8,000,000**. First-piece COGS **8,000,000** **fails**. Average COGS **9,500,000** **fails** |
| **E2G-T04 credit agreement** | Isolated from T02. Buy `P-C` for **5,000,000**; receive none; pay none | Owned **0**; cash **1,000,000,000**; carrying **0**; AP **0**; executory pay **5,000,000**; remaining receive **1** piece. Revenue/COGS **0**. Supplier advance **0** |
| **E2G-T05 unpaid receipt** | After T04, receive `P-C` only; unpaid | Owned **1**; cash **1,000,000,000**; carrying **5,000,000**; recognized AP **5,000,000**; executory **0** |
| **E2G-T06 partial payment** | After T05, pay **2,000,000** | Recognized AP **3,000,000**; carrying still **5,000,000**; cash **998,000,000** |
| **E2G-T07 indivisible piece** | Attempt to receive or sell **0.5** of unique `P-C` | Reject; durable state unchanged |
| **E2G-T08 original-cost full sale return** | After T03 full collection: 1. Acquire `P-D` for **9,000,000**; receive `P-D`; pay **9,000,000** in full. 2. Return sold `P-B` using original consideration **14,000,000** and original cost **11,000,000**. 3. Separately refund **14,000,000** | After paid D: owned `P-A`+`P-D`; carrying **17,000,000**; cash **986,000,000**; AP/AR **0**. After physical return before refund: restore identity `P-B` and original cost **11,000,000**, not `P-D` cost **9,000,000** and not average. Owned `P-A`+`P-B`+`P-D`; carrying **28,000,000**; net revenue **0**; net COGS **0**; managerial margin **0** of that sale; customer payable **14,000,000**; cash remains **986,000,000**. After refund: cash **972,000,000**; customer payable **0**. Current-piece or average restore **fails** |
| **E2G-T09 isolated purchase return** | Isolated fixture, not after T02. 1. Acquire and fully pay `P-A` for **8,000,000**. 2. Physically return `P-A` to the original supplier. 3. Separately collect **8,000,000** | After paid A: owned **1**; carrying **8,000,000**; cash **992,000,000**; AP **0**. After physical return before collection: owned **0**; carrying **0**; supplier receivable **8,000,000**; cash remains **992,000,000**; sales revenue **0**; sales COGS **0**; managerial sales margin **0**. After collection: cash **1,000,000,000**; supplier receivable **0** |
| **E2G-T21 advance before control** | Isolated credit purchase of `P-C` for **5,000,000**. Pay **5,000,000** before receipt. Then receive `P-C` | After payment before receipt: cash **995,000,000**; supplier advance **5,000,000**; owned **0**; carrying **0**; recognized AP **0**; remaining receive **1**. After receipt: owned **1**; carrying **5,000,000**; supplier advance **0**; AP **0**; cash **995,000,000**. Advance is not carrying and not AP |
| **E2G-T22 native settlement / cutoff** | Native receive obligation of `P-C` quantity **1**, without optional monetary valuation. Receive `P-C`. Separately, after T03 unpaid delivery of `P-B`, record cutoff while AR remains **14,000,000**, then collect **14,000,000** after cutoff | Native confirmation shows person, piece identity, quantity **1**, and unit `piece`; it does **not** fabricate Toman **0**. After native receipt: remaining native receive **0**. Historical cutoff still shows AR **14,000,000** open. Current confirmed AR after later collection is **0**. Post-cutoff collection does not rewrite the historical obligation |

### 5.2 Identity, cost, custody, isolation, and recovery witnesses

| ID | Witness | Independent expected |
| --- | --- | --- |
| **E2G-T01 jewelry-only identity** | Jewelry-only workspace: unique pieces `P-A` and `P-B` only | Jewelry pieces are not gold grams, silver grams, coin counts, FX quantities, or `mgold:piece:` identities. Jewelry-only Home does not display foreign-family widgets as jewelry |
| **E2G-T01 mixed identity** | Mixed workspace, separate fixture: jewelry pieces plus `gold:750` **10g**; `silver:925` **10g**; `currency:USD` **100**; catalogued coin identity | Four-plus independent families. No cross-identity sum |
| **E2G-T10 duplicate piece** | Second new acquisition of already-owned `P-A` | Reject; durable state unchanged. Exact replay of the original accepted acquisition is not this witness |
| **E2G-T11 certificate conflict** | `P-E` certificate `CERT-1`; attempt `P-F` with the same normalized `CERT-1` | Reject; durable state unchanged. `P-E` may retain `CERT-1` |
| **E2G-T12 distinct stone and metal** | `P-G` metal net **4.5** g; stone **1.25** ct | Quantities remain **4.5** g and **1.25** ct. Sum **5.75** is forbidden. Stone carats are not gold or silver grams |
| **E2G-T13 owned vs consigned** | After T02 paid-in-full: owned `P-A` and `P-B` carrying **19,000,000**. Receive consigned `P-H` from owner `Person-H`. Then return exact `P-H` | After custody receipt: physical **3**; owned **2**; owned carrying **19,000,000**; custody obligation **1**; cash, AP/AR, revenue, COGS, and owned margin unchanged. After custody return: physical **2**; owned **2**; owned carrying **19,000,000**; custody obligation **0**; cash and owned financials still unchanged |
| **E2G-T13 negatives** | Attempt a second active `P-H` in another cashbox or as owned; attempt to sell consigned `P-H` | Reject; durable state unchanged. Consigned sale/commission/conversion remain deferred |
| **E2G-T14 missing / null / unsupported zero vs positive proven cost** | Attempt to acquire `P-Z` with missing, null, or zero cost. Separately, acquire `P-A` with proven positive cost **8,000,000** | Missing/null/unsupported zero: fail closed; durable financial identity unchanged; missing cost is **not** documented zero. Positive proven `P-A`: owned **1**; carrying **8,000,000**. A weight-based rounding-zero allocation is not a valid jewelry-piece witness |
| **E2G-T14 return hold** | Any jewelry sale whose original cost line is missing, null, or zero | Original-cost sale return remains held under the existing correction-writer hold. Successful zero-cost jewelry sale and zero-cost return are deferred |
| **E2G-T15 restricted readers** | Same jewelry sale/report scope as an authorized owner, with explicit comparable scope | Restricted readers do not receive sensitive piece cost, COGS, or margin in structured output or rendered overlay |
| **E2G-T16 mixed isolation** | Mixed gold + silver + coin + FX + jewelry workspace. Independently seed accepted family literals: gold **10g** carrying **10,000,000**; silver **10g** `silver:925` carrying **20,000,000**; USD **100**; catalogued coin identity/count as independently posted | Jewelry T02/T03 leave those gold, silver, FX, and coin quantities and carrying amounts unchanged. Jewelry-only fixtures do not use this mixed seed |
| **E2G-T17 book vs market** | Remaining `P-A` carrying **8,000,000**; piece quote **10,000,000** | Book **8,000,000**; market display **10,000,000**; journals/COGS/profit unchanged. Missing quote → market unavailable, book remains |
| **E2G-T23 agreed amount versus preview** | Agreement of `P-B` at exact integer **14,000,000** while a rounded preview would display another figure | Posted consideration remains **14,000,000**. Rounded preview posts nothing |
| **E2G-T24 repeated / wrong return** | After T08 physical return, attempt a second return of the same original sale; attempt return of `P-A`; attempt return to the wrong person or wrong cashbox | Reject; durable state unchanged |
| **E2G-T25 GL control** | After authorized proposed mapping, post T02 then T03 delivery | T02: debit `1430` **19,000,000** and credit cash **19,000,000**; `1400`/`1410`/`1420` unchanged by jewelry. T03 delivery unpaid: debit AR **14,000,000** / credit `4600` **14,000,000**; debit `5000` **11,000,000** / credit `1430` **11,000,000**. T08 return: debit `1430` **11,000,000** / credit `5000` **11,000,000**; debit `4190` **14,000,000** / credit AP **14,000,000**. Gold `4100`, FX `4400`, wage `4500`, and inventory `1400` receive **zero** jewelry lines |
| **ACC-22** | Same explicit scope on actual Home/Cashbox/Person/Report consumers; Simple and Professional | Identical piece and Toman figures |
| **ACC-23** | After T03 delivery of `P-B` unpaid: AR **14,000,000**; cash **981,000,000**. Create a pending collection of **14,000,000** | Confirmed cash remains **981,000,000** and confirmed AR remains **14,000,000** until the collection is confirmed. Pending does not change confirmed figures |
| **ACC-24** | Native or Toman settlement after cutoff | Historical obligation remains open at cutoff; degraded report not definitive. T22 supplies the exact AR **14,000,000** cutoff figure |

### 5.3 Recovery contract

If later authorized, reuse accepted harness patterns. Do not reopen predecessor packages.

- Successful client preflight to sell `P-B` with expected SID cost **11,000,000**.
- A concurrent sale of the same `P-B` commits.
- The actual stale POST arrives with expected SID cost **11,000,000**.
- Authoritative server rejection.
- Complete server financial identity unchanged across the stale request.
- Local immutable allocation of the stale request retained.
- Independent eligible sale of `P-A` continues.
- Distinct H2 checkpoints: before snapshot, after snapshot, and after committed remap.
- Same-device reopen/drain; lost-ack exact replay of a committed unique-piece sale adds **0** events and does not sell the piece twice.
- Backup/restore or restore/pull witness reconstructs per-piece identity and cost.
- Plausible per-piece cost-only corruption: correct `P-A` **8,000,000** and `P-B` **11,000,000** changed to `P-A` **9,000,000** and `P-B` **10,000,000**. Aggregate control remains **19,000,000** and quantities remain **2**. Fail closed using independent trusted per-piece ledger provenance. Durable financial identity unchanged.
- Live backup drain SKIP is **not PASS**.
- Device, product, and production acceptance are excluded from this bounded DEV contract.

### 5.4 Future product requirements — not mandatory bounded DEV

- Photo catalog and lab-certificate workflow.
- Wage / TX-14 split of metal, stone, manufacturing, and ancillary charges.
- Fungible jewelry SKU lots.
- Mixed-metal manufacturing transformation.
- Official jewelry valuation, NRV, statutory margin, and tax.
- TX-16 multi-asset jewelry settlement.
- Successful zero-cost jewelry acquisition, sale, and return.
- Consigned sale, commission, and custody-to-ownership conversion.
- Positive re-acquisition after a closed original trade, except original linked returns.
- Professional RPT-14 pages and GATE-06 UI.
- Silver bullion and manufactured-silver artifacts.

---

## 6. Owner decisions

None of these rows was approved by this document at the time of independent corrected-scope acceptance `6514581153`. Prior silver, coin, or gold policies are not implicit jewelry authorization. Later, on 2026-12-26, the owner explicitly approved D1–D16 for bounded DEV implementation and explicitly deferred D11-alt. That later authorization does not accept the implementation, complete JWL product statuses, or close GATE-06.

| ID | Decision | Existing verified behavior | Exact recommended bounded DEV policy | Alternatives and accounting consequences | Inclusion or deferral | Owner approval required |
| --- | --- | --- | --- | --- | --- | --- |
| **D1** | Unique-piece identity namespace | No jewelry parser; `mgold:piece:` is manufactured gold | Distinct workspace-scoped immutable `jewelry:piece:<pieceId>` | Reusing `mgold:piece:` mixes jewelry with manufactured gold. Reusing `gold:*` / `silver:*` collapses pieces into fungible weight | Include unique pieces only | Yes |
| **D2** | Canonical quantity | Manufactured unique pieces seal net alloy grams; coins use integer counts | Piece count **1**; fractional unique-piece quantity rejected | Posting jewelry as metal grams would hide stone quantity and invite WAC-by-weight | Include piece count 1 | Yes |
| **D3** | Stone / metal units | No carat or stone-weight support | Persist metal grams and stone carats separately; no approved carat-to-gram conversion | Converting 1 ct = 0.2 g without approval invents a unit rule. Summing grams and carats destroys identity | Include distinct quantities; defer conversion | Yes |
| **D4** | Serial / SKU / certificate | No jewelry uniqueness store | Unique `pieceId`; deterministic normalized optional serial/certificate uniqueness; same piece may retain its own identifier; SKU as attribute | Treating SKU as a fungible WAC lot invents a second identity family. Loose uniqueness would allow two pieces to share `CERT-1` | Include uniqueness; defer SKU-lot WAC | Yes |
| **D5** | Cost method | JWL-03 requires SID; `jewelryCostMethod` default SID is unused by jewelry posting | Specific identification of actual piece cost | Averaging distinct pieces violates JWL-03. Coin/silver WAC is not jewelry policy | Include SID | Yes |
| **D6** | Cost composition | TX-14 PLANNED; one integer Toman acquisition is current core pattern | Store one integer Toman piece cost in bounded DEV | Splitting stone/metal/manufacturing/ancillary without TX-14 authorization invents wage policy | Include one piece cost; defer TX-14 split | Yes |
| **D7** | Inventory GL | Dart `1430` exists without role; PB map has no `acct-1430`; coin `1420` and silver `1410` are accepted dedicated patterns | Propose dedicated `inventoryJewelry` on `1430` after conflict review; fail closed if occupied/incompatible | Posting to `1400` mixes jewelry with gold. Creating a new code without approval invents CoA. Silent remapping rewrites history | Propose; do not create accounts now | Yes |
| **D8** | Sales GL | No jewelry sales account; `4600` absent from default chart; `4400` is FX; `4100` is gold; `4500` is wage; server unknown keys fall through to `4100` | Propose dedicated jewelry sales account `4600` «فروش جواهر»; fail closed on conflict; no fallback to `4100`/`4400`/`4500` | Reusing `4100`/`4400`/`4500` misstates revenue family. Claiming `4600` free in every live workspace is false | Propose; do not create accounts now | Yes |
| **D9** | Owned vs consigned | Ownership kinds and generic custody exist for other assets; manufactured SID excludes custody; jewelry custody missing | Bounded receive and return of the exact unique custody piece; owned carrying remains separate | Treating consignment as owned inventory overstates assets and margin. Using the generic custody branch without unique-piece isolation can duplicate a piece | Include bounded custody receive/return; defer consigned sale/commission/conversion | Yes |
| **D10** | Returns and settlement order | Original-cost returns accepted for manufactured/coin/silver DEV; fully collected sale return creates customer payable; fully paid purchase return creates supplier receivable; cash moves only on later settlement | Restore original piece identity and original cost; no cash on return before separate refund/collection; no implicit netting | Current-average restore would violate SID. Immediate cash on return would invent settlement | Include original-cost returns with accepted settlement order | Yes |
| **D11** | Positive cost vs missing/zero | Opening and agreement require positive Toman; unique SID delivery rejects nonpositive carrying; zero-cost original-cost returns held; missing carrying is not zero | Require positive proven piece acquisition cost. Missing/null/unsupported zero fail closed. Preserve the existing zero-cost return hold. Defer successful zero-cost acquisition/sale/return | Treating missing as zero fabricates profit. A weight-rounding zero is invalid for an indivisible piece. Fabricating a zero-cost layer would change shared positive-cost rules | Include fail-closed positive-cost rule; defer successful zero-cost jewelry | Yes |
| **D11-alt** | Alternative zero-cost inclusion | Current shared rules do not provide an authorized jewelry zero-cost origin | Not recommended for this bounded package | Inclusion requires a separately owner-approved authoritative origin, journal provenance, local/server parity, and explicit return treatment. It is not a blanket change to positive-cost rules | Defer | Yes |
| **D12** | Market vs carrying | CAP-05 / RPT-09 display-only quotes | Quote never rewrites journals/COGS | Using market as book value invents valuation policy | Include display-only market | Yes |
| **D13** | Managerial vs formal margin | Accepted predecessor DEV packages use managerial margin | Managerial only | Statutory P&L remains ACC-20/21 | Include managerial only | Yes |
| **D14** | Historical `1400` | No current jewelry posting path | If later discovered, hold; do not migrate | Silent migration rewrites history | Preserve hold rule; no migration | Yes |
| **D15** | Wage / photos / SKU lots / formal valuation / re-acquisition / consigned sale | Product requirements remain open | Defer | Including them absorbs TX-14 / JWL product completeness or invents a new trade cycle without a separate scope | Defer | Yes |
| **D16** | Feature activation | Jewelry remains `roadmap` | Remain non-ready until later authorized DEV proof | Marking ready now would advertise unfinished capability | Do not activate in this mission | Yes |

---

## 7. Explicit exclusions

These exclusions applied to the documentation-only scope mission. They remain in force except where the later 2026-12-26 owner authorization permitted bounded DEV implementation of the accepted unique-piece jewelry contract.

- Jewelry accounting or UI implementation in the original documentation mission.
- Migration, schema change, account creation, new writer, production hook, or feature activation.
- TX-14 wage/discount/ancillary posting unless separately scoped and authorized.
- TX-16 multi-asset settlement.
- Formal valuation, NRV, tax, statutory margin.
- Successful zero-cost jewelry acquisition, sale, or return.
- Consigned sale, commission, and custody-to-ownership conversion.
- Silver bullion and manufactured-silver artifacts.
- Manufactured-gold SKU-WAC.
- Coin bullion.
- Historical `1400` repair or silent migration.
- RPT-14, GATE-06, E3, E2-H, Rial migration.
- Merge, force-push, production, workflow change.
- Device QA, product acceptance, and production readiness.

---

## 8. Authorization gate

**E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**E2-G DESIGN/SCOPE — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**E2-G IMPLEMENTATION — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.** Independent review `6516278225`. G-R3b and G-R5b CLOSED.

This is bounded DEV acceptance only. It is not product acceptance, merge authorization, or E2-H implementation authorization.

**STOP: E2-E — ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY.**  
**STOP: E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**STOP: E2-G DESIGN/SCOPE — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**STOP: E2-G IMPLEMENTATION — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**STOP: E2-H — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW AND EXPLICIT OWNER IMPLEMENTATION AUTHORIZATION.**  
**STOP: E2-H ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: GATE-06 — OPEN.**
