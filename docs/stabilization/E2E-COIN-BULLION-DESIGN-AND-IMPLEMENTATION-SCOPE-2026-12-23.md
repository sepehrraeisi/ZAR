# E2-E — Coin and Bullion Design and Implementation Scope

**Package status:** **E2-E — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.** Residual correction engineering `4b2bcef3108148a343bb6df824fc38e30b49b675`. Residual review `6487052532` on `566b307…` / pointer `60d7524…`. Do not self-accept.  
**Date:** 2026-12-23  
**This document:** approved bounded coin-only DEV implementation contract. Independent scope acceptance [`6478883934`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6478883934). Owner policy approval and implementation authorization [`6478921154`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6478921154). Implementation evidence is `docs/stabilization/E2E-COIN-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-23.md`. This contract is **not** independent acceptance, **not** product acceptance, and **not** a merge/production authorization.  
**Independent E2-E scope review (historical correction):** review [`6478720743`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6478720743) on documentation HEAD `5af2ceb827fd80f1bf2e0c1172f2bcbed402cee2`.  
**Approved scope recording:** `9e046d029fd574ad933ab758e86ad41fcfe73350`. **Approved documentation HEAD:** `ab19e22f791bdc6f29976b50dd79b1adda916c2f`.  
**Dependencies now closed at DEV scope:** E1-A…E1-C5, E2-A, E2-B1…B5, E2-C1…C3 **ACCEPTED — DEV SCOPE ONLY**; E2-C4 **ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY**; E2-C5 **ACCEPTED — BOUNDED DEV SCOPE ONLY**; E2-D **ACCEPTED — BOUNDED DEV SCOPE ONLY** (accepted engineering `ae37d91f5bcee749f3a7c71a1f3ae2b321e23896`; reviewed evidence `b7c849c30a9e4b43959546b8ec36a9a88474fc93`; reviewed pointer `4ec0037687ed3f6452f5ee11927d46eb3ad83ad2`; acceptance review [`6478409523`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6478409523); closure recording `8d4506322390551e5e6f0483030e09c0b0160a32`).  
**Authoritative coin/bullion contracts:** `docs/product/TITAN-GOLD-REQUIREMENTS.csv` COIN-01…COIN-04; `docs/product/TITAN-GOLD-MASTER-HANDOFF.md` industry row «سکه و شمش», identity rules, WAC/Specific policy note; `docs/product/TITAN-GOLD-IRAN-MARKET-UX-RESEARCH.md` coin row; E2 proposal E2-E row.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **COIN-01**, **COIN-02**, **COIN-03**, **COIN-04**.  
**Coordination / preservation:** **ACC-03/12/13/15/16/17**, **ACC-22/23/24**, **TX-01…09**, **RPT-09**, **CAP-05**, **PRD-03/04/07/09**, **MIX-01**.  
**Remain product-incomplete / open:** **COIN-01** stays DESIGN; this corrected scope does **not** claim COIN-01 completion. **COIN-02** remains PARTIAL, including the still-open valid bullion unit. **COIN-03** remains PLANNED. **COIN-04** remains BASELINE for backup child-line roundtrip; live-path QA is recorded as bounded DEV evidence only. **FX-01/02/03** remain PARTIAL. **FX-04 / ACC-20/21** remain open. **RPT-14**, **GATE-05** product, **GATE-06**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

**Bounded implementation label:** **coin-only**. Bullion posting is **deferred**. Product industry name remains coins and bars; deferral is not deletion of COIN requirements.

---

## 1. Purpose and boundary

E2-E is the bounded DEV engineering integration of **catalogued coin-piece** trading on the existing canonical ledger, writer, `ZarReportingEngine`, and cost-layer machinery. Independent DEV scope review has not been performed.

This contract still does **not**:

- invent bullion identity, unit, or valuation;
- treat bounded DEV implementation as independent acceptance or product completion;
- treat operational coin catalog, lab widgets, or backup roundtrip as five-path capability completion;
- claim COIN-01 completion;
- reopen accepted E1, E2-A, E2-B, E2-C1–C5, or E2-D packages without a concrete regression;
- close GATE-06, RPT-14, E3, or product COIN acceptance;
- migrate Toman to Rial;
- add a second ledger, reporting engine, competing writer, or extra governance document.

The old UI remains a **functional harness**. Presence of a card, button, widget, or green CI is not path completion.

Simple and Professional modes must use **identical** canonical accounting authority. Mode, profile, theme, or widget order posts zero financial events.

---

## 2. Four-way separation (mandatory)

### 2.1 Existing accepted behavior

| Item | Evidence / boundary |
| --- | --- |
| Integer Toman monetary authority | ACC-12; stored amounts stay integer Toman |
| Asset identity isolation | ACC-03 / ACC-13: coin counts are not summed with gold grams, silver grams, or currency quantities |
| Integer coin quantity rejection of fractional canonical posts | `ZarAssetPostingValidation` rejects `1.5` on `coin:*`; C2 test `t-c2-coin-frac` is not allowed; `t-c2-coin-ok` quantity `2` is allowed at command validation |
| Operational coin catalog and child lines | `ZarCoinType`, `ZarCoinLine`, SQLite coin tables, PocketBase `zar_coin_types` CAS, restore validation, seeds `zarInitialCoinTypes()` |
| COIN-04 backup child-line roundtrip | `test/zar_backup_coin_lines_roundtrip_test.dart` preserves `dealCoinLines` / `settlementCoinLines` |
| Revenue CoA name `4300` / server `acct-4300` | Default chart of accounts exists; existence is not posting-path completion |
| Inventory GL name `1420` «موجودی سکه» | Default chart row exists **without** a `ZarAccountSystemRole`; current posting maps non-FX inventory to `inventory_gold` / `acct-1400` |
| Industry activity `coinsBars` | Six-industry registry and mixed combinations exist at E2-A; `ZarFeatureRegistry.coinsBars` and `coinInventoryCost` remain **undeveloped** |
| Eligibility | `coin:` keys require operational `coinsBars`; disabled activity must fail closed for **new** trades |
| Legacy operational Quick Add | `_saveCoinQuickAdd` persists operational deals/settlements **only** when accounting foundation is off |
| Canonical live Quick Add | When foundation is on, coin save currently fail-closes: «ثبت سکه از مسیر حسابداری یکپارچه هنوز پشتیبانی نمی‌شود.» |
| Accepted C5 / isolated C4 / accepted E2-D | Preserved; E2-D fees / FX-to-FX / TX-16 remain deferred; accepted E2-D atomic `expectedCogsToman` guard is reusable machinery, not a coin implementation |

### 2.2 Engineering work supported by existing policy (authorized for bounded coin-only DEV)

These items reuse existing agreement / delivery / collection / WAC machinery and identity isolation. Owner authorization `6478921154` covers this bounded coin-only DEV work. Independent DEV scope review remains required.

- Independent coin-only workspace and mixed `coinsBars` + gold and/or USD workspace, without a ledger fork (PRD-04, MIX-01).
- Canonical identity `coin:<catalogId>` scoped to the **workspace catalog**; never default unknown coin to `gold:*`.
- Exact **positive integer piece counts** as the canonical posting quantity.
- Half, quarter, Bahar-old, Emami, one-gram and other catalog denominations are **distinct identities**, not fractional quantities of one coin.
- Independent cost pools keyed by economically distinct catalog identity; no silent merge across types or economically distinct variants.
- Purchase, sale, delivery, partial settlement, original-cost returns, person obligations, and cashbox inventory on the existing `ZarFinancialCommands` → canonical writer path, **after** mapping new coin inventory to dedicated `inventoryCoin` / `acct-1420`.
- Toman-legged agreed consideration as integer Toman. Exact agreed quantity and Toman amount are authoritative; a rounded display unit price is never posted back.
- Historical carrying versus market display using CAP-05: missing quote → market unavailable; quote never rewrites journals/COGS.
- Realized managerial margin = net sale consideration − allocated historical cost, labeled managerial.
- Dashboard / cashbox / purchase / sale / reporting harness reading the one ledger (ACC-22).
- Simple/Professional numerical equivalence.
- Permissions, period lock, audit actor/time, idempotency.
- SQLite durability, PocketBase accounting sync, interrupted POST / remap / reopen recovery patterned on accepted C5 F9 / E2-D HTTP, without claiming F16.
- Preserve COIN-04 roundtrip **and** later live-path QA of actual deal/settlement coin posting.
- Reuse the accepted E2-D atomic cost-authority guard for cost-consuming coin sales.

### 2.3 Consolidated owner policy (approved for bounded DEV implementation)

Review `6478720743` required D1–D10 to be consolidated into one owner decision proposal. The following is the **approved bounded DEV policy** after owner authorization `6478921154`. Official valuation and statutory accounting remain open.

| Topic | Recommended bounded DEV rule | Still not claimed |
| --- | --- | --- |
| Cost method | Per-identity **moving weighted average** for fungible catalogued coin pieces | Specific identification / FIFO are not the proposed DEV method. Homogeneous T05-style sale is insufficient to prove WAC; the two-acquisition oracle is required |
| Quantity | Positive **integer piece counts** only | Fractional coins remain rejected |
| Denominations | Half, quarter and other denominations are distinct identities | Not 0.5 of a full coin |
| Weight / fineness | Catalog and line weight/fineness are **metadata**, not posted gold quantities | No silent conversion of coin metal content into `gold:*` |
| Variants | Economically distinct mint-year or product variants must **not** share a cost pool | Year is not invented as a silent extra key unless the catalog identity itself is distinct |
| Parsian | Fixed-piece Parsian variants may be included **only** where exact catalog identity, weight and fineness are established | Unsupported gram-based Parsian variants remain **blocked** |
| Premium / bubble | Informational market data only. Without a valid benchmark definition, show **unavailable** | Bubble is never trading profit and never posts journals |
| Inventory GL | Dedicated `inventoryCoin` role mapped to account **1420** on Dart, PocketBase and reporting | Historical `1400` records are not silently migrated |
| Profit / valuation | Realized **managerial** margin only | Official valuation and statutory P&L remain open (ACC-20/21) |
| Bullion | **Deferred** from this bounded implementation (see §2.5) | COIN-01 / COIN-02 bar-unit acceptance is not claimed |

Until the owner accepts or amends this proposal, a later implementation authorization cannot treat these rows as signed policy.

### 2.4 Deferred product functionality

- Product completeness of COIN-01 five-path shops, including bullion, and professional UI (`GATE-06`, P6.2 rejected).
- حباب dashboards beyond honest unavailable/display rules.
- Serial-numbered bar certificates, assay labs, and jewelry-style piece catalogs.
- Silver bullion (E2-F).
- Melted conversion of coins into gold lots.
- Shared PocketBase industry-profile CAS (E3).
- RPT-14 professional pages.
- F16-style cross-device catalog overlays beyond existing `zar_coin_types` CAS.
- Toman-to-Rial migration.

### 2.5 Bullion inclusion / defer decision

**Decision: defer bullion. Label the later implementation scope coin-only.**

Justification from existing requirements and reusable machinery:

1. Master and Iran-market research require «شمش با هویت و واحد خودش» and a valid bar unit. COIN-02 acceptance still names a valid bullion unit.
2. Current source has **no** `bar:` / bullion identity, unit parser, catalog, or inventory role.
3. Reusing `coin:*` would treat bars as counted coin pieces and violate identity isolation. Reusing `gold:<fineness>` would silently default bars to melted-gold weight identity. Reusing `silver:*` would collide with E2-F.
4. No approved bullion cost or market-valuation method exists. Inventing one is forbidden.
5. A minimum viable contract would need a new identity namespace, a proven unit (count vs exact weight), catalog grain, cost-pool grain, and GL mapping. That contract cannot be derived from current coin-piece machinery without inventing policy.

Therefore bullion trades stay **blocked**. Coin-only DEV work, if later authorized, does **not** complete COIN-01 or the COIN-02 bar-unit criterion. Silver bars remain E2-F.

---

## 3. Existing implementation versus actual gaps

Audit of current source at accepted E2-D engineering SHA `ae37d91…` plus docs-only closure. This is **not** E2-E completion.

| Area | Reusable now | Actual gap for E2-E |
| --- | --- | --- |
| **Identity** | `ZarAssetIdentity.coin`; parse `coin:*`; empty id rejected | Catalog id is not proven as the live five-path identity. Operational inventory keys sometimes use `coin:<typeId>\|<weight>\|<fineness>` — that composite is **not** the canonical `coin:<id>` key. Workspace clone of global seed IDs already exists operationally and must be proven for canonical posting |
| **Quantity** | Dart rejects fractional coin counts and incompatible units | Server `zarAccountingCanonicalQuantity` checks FX scale and metal fineness, then `zarAcctRequirePositiveDecimal`; integer-coin enforcement on PocketBase is **not** proven |
| **Catalog** | Types, archive, default weight/fineness, per-piece / per-gram methods, seeds, PB CAS, restore enums `official/parsian/other` | Year/cut absent. Archived/disabled types must reject **new** trades while existing obligations remain completable. Catalog presence ≠ trading |
| **Industry profile** | `coinsBars` in the six; mixed factories; eligibility gate | Activity remains **undeveloped**. Coin-only dashboard fields are not independently accepted |
| **Canonical writer** | Integer coin purchase agreement validates; revenue maps to `4300`; C2 rejects `1.5` | Live Quick Add fail-closes. Inventory role is `inventoryGold` for every non-FX asset, including coin, on Dart and server. Cash projector throws «سکه در پروژکتور صندوق یکپارچه پشتیبانی نشده.» |
| **Cost basis** | Existing MWA layer keyed by `asset.key`; draft `coinCostMethod` field | Proposed per-identity WAC is not signed. Current acquire path ignores `coinCostMethod` and reuses melted MWA. Homogeneous single-cost sales cannot discriminate WAC from FIFO |
| **Cashboxes** | Multi-asset physical transfer machinery; cashbox UI already lists «سکه» | Canonical coin cashbox projection missing |
| **Person obligations** | Operational person projector can emit coin items | Native coin person obligations on canonical five-path readers are not an accepted package. Executory coin/Toman obligations are not recognized AP/AR |
| **Rates / premium** | Quote machinery (CAP-05); operational per-piece / per-gram pricing | Directional coin quotes are not a proven command/read contract. Bubble without benchmark must be unavailable |
| **Reports** | `ZarReportingEngine`; book vs market capital reports | `coinInventoryCost` undeveloped. Reporting carrying union currently special-cases `inventoryGold` / `inventoryFx` only |
| **Historical GL** | Account `1400` holds current non-FX inventory, including any historical coin-looking postings if they exist | New `1420` mapping must not silently rewrite `1400`, double-count carrying, or fabricate reconciliation |
| **Durability / sync** | SQLite accounting repo; PB CAS; coin catalog CAS; C5/E2-D HTTP recovery and atomic FX cost guard | No dedicated coin five-path recovery/parity suite |
| **Legacy writer** | Operational `saveCoinDeal` / `saveCoinSettlement` | Must not remain a competing financial writer once canonical coin posting is authorized |
| **Simple / Professional** | Mode toggle is preference-only | Must prove identical coin figures in both modes after authorization |

`ZarFeatureRegistry.coinsBars = undeveloped` is the honest current readiness flag. Raising it is not E2-E or COIN-01 completion.

---

## 4. Proposed engineering contract (when later authorized)

Reuse `ZarFinancialCommands`, canonical writer, SQLite/PB adapters, `ZarReportingEngine`, existing cost layers, E2-A eligibility, E1-C3 original-cost returns, and the accepted E2-D atomic cost-authority guard. Do not add a second engine.

One consolidated implementation mission after corrected-scope review, owner policy decision, and owner implementation authorization. No artificial micro-phases.

The later authorized mission is **coin-only**.

### A. Identities and quantities (COIN-01 coin slice / COIN-02 / ACC-03 / ACC-13)

- Every in-scope coin quantity is an exact **positive integer** piece count on workspace-scoped `coin:<catalogId>`.
- `1.5`, `0`, negative, empty, unknown, archived-as-new, or disabled-type identity is rejected for **new** trades with zero durable delta.
- Distinct catalog types keep independent quantities and cost pools. Emami is not Bahar-old, half, quarter, or one-gram.
- Economically distinct mint-year or product variants must not share a pool. If the current catalog cannot distinguish such a variant, that variant stays blocked rather than collapsing into a generic type.
- Unknown or missing coin type is rejected. Never default to `gold:900`, `gold:750`, or a generic gold identity.
- Display of catalog weight/fineness posts nothing and does not change identity.
- Canonical posting must prove the catalog row belongs to the **current workspace**. A global seed id owned by another workspace is rejected or remapped only through the existing workspace-clone rule, never silently posted.
- Bullion posting stays **blocked**. Do not park gold bars on `coin:other` or silent `gold:750`.

### B. Five paths (coin-only; COIN-01 remains incomplete)

**Dashboard.** Per-type owned count, Toman cash, native coin person obligations, unfulfilled trade obligations, buy/sell quote with source/timestamp when shown. Coin-only workspace shows no gold fineness/wage fields as if coins were melted stock. Missing quantity/cost/rate is unavailable, not zero. Bubble without a valid benchmark is unavailable.

**Cashbox / inventory.** Coin counts by identity and location; physical/owned/custody distinction where the existing engine already records it; transfer of coin counts without P&L; sale from a cashbox that lacks owned count rejected. Canonical cash projector must stop throwing on coin.

**Purchase.** Agreement creates native coin receive obligation and **executory** Toman pay obligation; recognized AP is **zero** until control transfer. Partial receipt recognizes carrying and AP only for the received portion; remaining consideration stays executory. Payment before receipt remains supplier advance. Payment after receipt settles recognized AP and does not re-recognize inventory.

**Sale.** Delivery of native coin allocates that identity’s historical WAC cost under the proposed DEV policy; Toman collection reduces recognized AR without second revenue. Partial delivery and partial collection stay independent. Proven documented zero allocated cost is allowed only with explicit zero-cost evidence. Missing cost evidence → incomplete/reject; **not** GP 0.

**Reports.** One engine: per-identity inventory, historical carrying, realized managerial margin, person native balances, confirmed vs operational, historical cutoff, completeness. Market/حباب remain display-only. RPT-14 professional pages remain out of scope.

### C. Quotations and agreed consideration

- Preserve the exact agreed integer Toman consideration and exact integer count. The authoritative trade unit price is that exact ratio, with direction (buy vs sell), source, and timestamp of the **trade**.
- Distinguish (1) agreed consideration/quantity ratio; (2) directional market buy or sell quote used only for display; (3) any rounded display representation. Only (1) is posted consideration.
- If the ratio is non-terminating, retain the exact numerator and denominator.
- Two-way board quotes never auto-post journals, COGS, or profit.
- Coin premium/bubble, if shown, is informational only and requires a valid benchmark; otherwise unavailable.

Blocked: premium posting, حباب as profit, converting coin metal content to gold grams as a trade, Parsian gram-quantity posting, bullion quotes as book value.

### D. Native coin obligation settlement

Same-identity settlement of an **existing** native coin obligation uses `postDelivery` with `transferControl` on `coin:<id>`. It is not Toman collection/payment.

- Partial native receipt/payment reduces remaining count exactly.
- Cross-identity fulfilment, wrong person/workspace/cashbox, over-receipt, over-delivery, or over-allocation is rejected with zero durable delta.
- Toman `postCollection` / `postPayablePayment` against a native coin obligation is rejected.
- No Toman substitution and no fabricated carrying cost.
- After `coinsBars` is disabled, **existing** open obligations remain completable; new agreements are denied.

Blocked: opening a standalone recognized native coin AR/AP without existing canonical opening support and historical carrying provenance; valuing an opening coin claim from a market quote.

### E. Book versus market; confirmed versus operational; cutoff

- Book value = historical carrying from cost layers / journals.
- Market value requires a compatible quote for the exact identity, `quotedAt` ≤ as-of, and never replaces missing carrying.
- Confirmed vs operational scopes follow ACC-23. Pending coin collection does not enter confirmed cash/obligation figures.
- Settlement after cutoff leaves historical native or Toman obligations open (ACC-24).

### F. Reversals, returns, period lock, idempotency, audit

Reuse E1-C3: linked reversals, **original-cost** sale returns, period lock, immutable events, audit actor/time. Duplicate idempotency key with identical payload → +0 events. Period-locked coin posting rejected with zero durable delta.

Sale returns restore the original allocated cost of the returned quantity, not current WAC. Partial return restores only the returned portion. Full return of a sale restores that sale’s original quantity and cost and leaves net revenue, net COGS and managerial margin at zero for that sale.

### G. Dedicated inventoryCoin role and historical 1400 integrity

When later authorized, define `ZarAccountSystemRole.inventoryCoin` mapped to `acct-1420` in:

- Dart role map and default CoA role assignment;
- PocketBase `zarAccountingRoleToAccountId` and posting role selection;
- `ZarReportingEngine` carrying/completeness union.

Rules:

- **New** canonical coin receipts, deliveries, openings and returns post inventory to **1420**, not **1400**.
- Historical **1400** journals and balances stay as recorded. No silent migration, journal rewrite, or reclassification batch.
- Coin quantity must not be added into gold inventory totals.
- If a historical coin carrying amount on **1400** cannot be proven as coin rather than gold, reports show **unavailable/incomplete**, or the affected new posting is **blocked**. Do not fabricate a 1400→1420 reconciliation.
- Duplicate carrying across 1400 and 1420 is forbidden.

### H. SQLite, PocketBase, recovery, atomic cost authority

Local-first SQLite durability; one outbox row per fresh accepted event; workspace isolation; exact hydration; interrupted POST / remap / reopen recovery patterned on accepted C5 F9 and E2-D HTTP, without claiming F16.

Cost-consuming coin sales reuse the accepted E2-D transaction-bound expected-COGS guard:

- transport/precondition metadata is not canonical payload and does not change fingerprint;
- mismatch produces no durable server financial effect and an explicit local hold;
- exact acknowledged replay resolves **before** a fresh-sale precondition;
- independent identities/pools continue;
- proven zero allocated cost requires explicit zero-cost evidence; missing evidence is not zero.

Required HTTP evidence before any later implementation can be reviewed:

1. Fresh coin purchase/sale drain to PocketBase with matching Dart snapshot, including **1420** carrying.
2. Interrupted POST then retry: no duplicate events; lost-ack replay resolves existing receipt before a fresh post.
3. Snapshot restore / reopen preserves integer counts, remaining obligations, carrying, and catalog child lines.
4. Competing same-pool cost-consuming sale vs intervening receipt follows the accepted E2-D fail-closed cost-authority pattern.
5. Incompatible snapshot (count-only match with altered carrying, or fractional persisted coin quantity) freezes atomically.
6. Legacy operational coin writer cannot create canonical financial effects beside the canonical writer.

### I. Mixed workspaces, disable lifecycle, and modes

Melted gold + USD + Emami keep independent identities, quantities, and cost pools (MIX-01 example). Simple and Professional show the same figures.

Disabling `coinsBars` or archiving a coin type:

- preserves records, inventory, cost layers and open obligations;
- denies **new** trades of the disabled/archived identity;
- still allows completion of **existing** receive/deliver/Toman settlement lifecycle for already opened obligations.

Financial readers remain permission-gated. Canonical journals remain balanced.

### J. Legacy operational writer

After canonical coin posting is authorized, `_saveCoinQuickAdd` / `saveCoinDeal` / `saveCoinSettlement` must not remain a competing financial writer. Canonical Quick Add must post through `ZarFinancialCommands`. Operational child lines may persist as catalog/backup evidence only if they cannot create a second inventory, obligation, or P&L effect.

---

## 5. Numerical witnesses (independent oracles; approved, executed in implementation evidence)

These literals are **acceptance oracles for a later authorized package**. They are not current test results. WAC oracles are conditional on owner acceptance of the §2.3 proposal. Do not rewrite C2 `1.5` / `2`, COIN-04 roundtrip, T05, or T01 literals. Preserve E2E-T01…T14 literals; correct recognition wording only.

Funded cash fixtures use opening Toman cash **2,000,000,000** unless a row states a delta only.

| ID | Witness | Independent expected |
| --- | --- | --- |
| **C2 coin integer** (accepted validation) | `coin:emami` quantity `1.5` vs `2` | `1.5` rejected; `2` allowed at current command validation. Durable five-path posting is **not** claimed by C2 |
| **E2E-T01 identity** | Emami count **10**; Bahar-old count **4**; gold **10 g**; USD **100** | Four independent quantities. Unlabelled sum is forbidden. Half-coin, if present, is a distinct identity, not **0.5** Emami |
| **E2E-T02 purchase agreement** | Buy **10** Emami for **500,000,000** Toman; no receipt; no payment | Owned coin **0**; remaining receive **10**; **executory** Toman obligation **500,000,000**; recognized AP **0**; no inventory/P&L JE; cash unchanged |
| **E2E-T03 full purchase** | Opening cash **2,000,000,000**. After T02, receive **10** and pay **500,000,000** | Owned **10**; obligations **0**; historical carrying **500,000,000**. Cash **delta −500,000,000**; ending cash **1,500,000,000** |
| **E2E-T04 partial receipt** | After T02, receive **4** only; unpaid | Owned **4**; remaining receive **6**; carrying **200,000,000**; recognized AP **200,000,000**; remaining **executory** consideration **300,000,000**. Executory **300,000,000** + recognized AP **200,000,000** = agreed **500,000,000**. Do **not** keep **500,000,000** executory and also recognize AP **200,000,000** |
| **E2E-T05 sale** (homogeneous WAC; insufficient alone to prove WAC) | After T03, sell **4** for **220,000,000**; full delivery; unpaid | Owned **6**; carrying **300,000,000**; COGS **200,000,000**; revenue **220,000,000**; AR **220,000,000**; managerial margin **20,000,000**. FIFO would match this homogeneous case; it does **not** prove WAC |
| **E2E-T06 partial collection** | After T05 delivery, collect **100,000,000** | AR **120,000,000**; revenue/COGS unchanged; coin still **6** |
| **E2E-T07 native settlement** | Existing native receive obligation **10** Emami; receive **4**; then **6** | Remaining **6**, then **0**. Same identity `coin:emami`. Toman collection against the coin obligation rejected |
| **E2E-T08 transfer** | Move **3** Emami between cashboxes | Entity count, carrying, person balances, and profit unchanged |
| **E2E-T09 mixed isolation** | USD T05 remaining **600** / carrying **60,000,000** plus Emami T03 | FX pool unchanged by coin trades; coin pool unchanged by FX trades |
| **E2E-T10 book vs market** | Remaining **6** Emami / carrying **300,000,000**; board quote **55,000,000** per piece | Book **300,000,000**; market display **330,000,000**; journals/COGS/profit unchanged. Missing quote → market unavailable, book remains |
| **E2E-T11 disable** | Disable `coinsBars` with remaining **6** Emami and one open existing obligation | Records/inventory/obligations preserved; **new** coin trading denied; existing obligation lifecycle remains completable |
| **E2E-T12 ACC-22** | Same scope on Home/Cashbox/Person/Report | Identical coin counts and Toman figures |
| **E2E-T13 modes** | Same T03/T05 figures in Simple and Professional | Identical canonical numbers |
| **E2E-T14 COIN-04** | Backup restore of deal/settlement coin lines | Child lines exact; live path QA still required beyond backup |
| **E2E-T15 discriminatory WAC** | Purchase **10** Emami for **500,000,000**; purchase another **10** for **600,000,000**; sell and deliver **4** for **240,000,000** | Pool after two acquisitions: qty **20** / carrying **1,100,000,000**; WAC **55,000,000** per piece. Sale: allocated COGS **220,000,000**; remaining qty **16**; remaining carrying **880,000,000**; realized managerial margin **20,000,000**. FIFO or lot-specific COGS of **200,000,000** **fails** this oracle |
| **E2E-T16 original-cost partial return** | After T05, return **2** of the **4** sold pieces | Restore qty **+2**; restore original allocated cost **100,000,000**; reverse consideration **110,000,000**. Owned **8**; carrying **400,000,000**; remaining sold **2**; net revenue **110,000,000**; net COGS **100,000,000**; managerial margin **10,000,000**. Return cost is the original sale allocation |
| **E2E-T17 original-cost full return** | After T05, return all **4** sold pieces | Owned **10**; carrying **500,000,000**; net revenue **0**; net COGS **0**; managerial margin **0**. Gross sale figures must not survive as false margin |
| **E2E-T18 full-depletion residual** | After T03, sell and deliver all **10** for **550,000,000** | Remaining qty **0**; remaining carrying **0**; COGS **500,000,000** exactly; managerial margin **50,000,000**. No residual carrying on a depleted pool |
| **E2E-T19 WAC residual depletion** | After T15, sell and deliver remaining **16** | Remaining qty **0**; remaining carrying **0**; allocated COGS **880,000,000** exactly |
| **E2E-T20 funded partial payment** | Opening cash **2,000,000,000**. After T04, pay **200,000,000** | Recognized AP **0**; remaining executory **300,000,000**; remaining receive **6**; carrying still **200,000,000**; cash delta **−200,000,000**; ending cash **1,800,000,000** |
| **E2E-T21 discriminatory original-cost return** | After T15, purchase **4** more Emami for **400,000,000**; then return **2** pieces of the T15 sale | After the intervening purchase: qty **20** / carrying **1,280,000,000** / current WAC **64,000,000**. Partial return restores original allocated cost **110,000,000** (not current WAC **128,000,000**) and reverses consideration **120,000,000**. Owned **22**; carrying **1,390,000,000**. Current-WAC restore **128,000,000** **fails** this oracle |
| **E2E-T22 discriminatory original-cost full return** | After T15, purchase **4** more for **400,000,000**; then return all **4** T15 sold pieces | Restore original allocated cost **220,000,000**; reverse consideration **240,000,000**. Owned **24**; carrying **1,500,000,000**; net revenue **0**; net COGS **0**; managerial margin **0** of that sale. Current-WAC restore **256,000,000** **fails** |
| **E2E-BULLION** | Any gold or silver bar trade | **Blocked / deferred**. No expected posting oracle |

### Negative cases (zero durable delta unless noted)

- Fractional, zero, or negative coin count.
- Empty / unknown / archived-as-new / disabled-as-new coin identity.
- Catalog identity from another workspace.
- Defaulting coin to gold or silver.
- Treating catalog weight×fineness as a silent gold receipt.
- Cross-type fulfilment (Emami obligation settled with half-coin).
- Sharing a cost pool across economically distinct variants.
- Gram-based Parsian posting without proven piece identity/weight/fineness.
- Oversell or sale from a cashbox lacking owned count.
- Wrong workspace, person, or cashbox.
- Period-locked posting.
- Duplicate idempotency with a **different** payload.
- Restricted member reading sensitive coin P&L.
- Missing cost treated as GP 0.
- Proven zero-cost evidence confused with missing cost evidence.
- Market quote rewriting carrying or profit.
- حباب posted as trading profit, or shown as a number without a valid benchmark.
- Bullion posted without approved identity/unit.
- Legacy operational coin save competing with canonical writer after authorization.
- Server accepting a fractional `coin:*` quantity that Dart rejects.
- New coin inventory posted to `1400` after `inventoryCoin` is required.
- Silent rewrite or duplicate carrying of historical `1400` coin-looking balances.
- FIFO/lot-specific **200,000,000** accepted as T15 COGS.
- T04 counted as both full executory **500,000,000** and recognized AP **200,000,000**.
- T21/T22 return restored at current WAC **128,000,000** / **256,000,000** instead of original allocated cost.

### Baseline regressions (must remain green; SKIP is not PASS)

- Full Flutter suite last accepted E2-D baseline: **1129 PASS / 1 SKIP**. Live backup drain SKIP is not PASS.
- E1-C2 coin fractional rejection and integer allowance.
- E1-C3 original-cost returns.
- E1-C5 Dart/PB parity.
- E2-A mixed-industry fixtures, unmodified.
- E2-C5 melted five-path and E2-D FX five-path / HTTP recovery / atomic cost guard, unmodified except shared-writer regressions proven necessary.
- COIN-04 backup coin-line roundtrip plus later live-path QA.
- `flutter analyze --no-fatal-infos`.
- Five required CI checks on any later exact engineering SHA. This docs-only correction is not a recursive CI pin.

---

## 6. Out of scope even after a later implementation authorization

- Product COIN-01 completion, including bullion five-path shops.
- GATE-06, RPT-14, E3.
- Treating bounded DEV §2.3 approval as official statutory/accountant policy or product acceptance.
- Bullion identity, unit, cost or valuation invention.
- Gram-based Parsian variants without proven piece identity.
- Silver bars (E2-F), jewelry pieces (E2-G), FX-04, TX-16, fees, FX-to-FX.
- C4 commercial activation; D6/D7/D8; F16.
- Reopening E2-D, E2-C5, or E2-C4 without a concrete regression.
- Merge, force-push, production, workflow change, Rial migration.

---

## 7. Authorization gate

**E2-E — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**

Independent scope acceptance `6478883934` and owner authorization `6478921154` permitted bounded coin-only DEV implementation. Independent implementation review `6481012845` on engineering `f90b05e014111b50fb3b4894e99aa71eb8f4779f` and pointer `d3e6d01674c04bffd3a2881430054725a8e0446d` required R1–R3 corrections. Independent residual review `6487052532` on engineering `566b307bca8c996540d4150425e2c56778d316ca` and pointer `60d752405ca7b0193f0f392c031d8b7f5902de77` required residual catalog, margin and security-gate corrections. Residual correction engineering SHA `4b2bcef3108148a343bb6df824fc38e30b49b675`. Implementation Draft [#226](https://github.com/sepehrraeisi/ZAR/pull/226); CI pin [#227](https://github.com/sepehrraeisi/ZAR/pull/227). Evidence: `docs/stabilization/E2E-COIN-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-23.md`. Do not self-accept. Do not start E2-F.

**STOP: E2-D — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-E — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**
