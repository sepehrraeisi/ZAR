# E2-E — Coin and Bullion Design and Implementation Scope

**Package status:** **E2-E — DESIGN/SCOPE PREPARATION — IMPLEMENTATION NOT AUTHORIZED**  
**Date:** 2026-12-23  
**This document:** proposed bounded DEV implementation scope for independent review and separate explicit owner implementation authorization. It is **not** implementation, **not** acceptance, and **not** a merge/production authorization.  
**Dependencies now closed at DEV scope:** E1-A…E1-C5, E2-A, E2-B1…B5, E2-C1…C3 **ACCEPTED — DEV SCOPE ONLY**; E2-C4 **ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY**; E2-C5 **ACCEPTED — BOUNDED DEV SCOPE ONLY**; E2-D **ACCEPTED — BOUNDED DEV SCOPE ONLY** (accepted engineering `ae37d91f5bcee749f3a7c71a1f3ae2b321e23896`; reviewed evidence `b7c849c30a9e4b43959546b8ec36a9a88474fc93`; reviewed pointer `4ec0037687ed3f6452f5ee11927d46eb3ad83ad2`; acceptance review [`6478409523`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6478409523); closure recording `8d4506322390551e5e6f0483030e09c0b0160a32`).  
**Authoritative coin/bullion contracts:** `docs/product/TITAN-GOLD-REQUIREMENTS.csv` COIN-01…COIN-04; `docs/product/TITAN-GOLD-MASTER-HANDOFF.md` industry row «سکه و شمش», identity rules, WAC/Specific policy note; `docs/product/TITAN-GOLD-IRAN-MARKET-UX-RESEARCH.md` coin row; E2 proposal E2-E row.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **COIN-01**, **COIN-02**, **COIN-03**, **COIN-04**.  
**Coordination / preservation:** **ACC-03/12/13/15/16/17**, **ACC-22/23/24**, **TX-01…09**, **RPT-09**, **CAP-05**, **PRD-03/04/07/09**, **MIX-01**.  
**Remain product-incomplete / open:** **COIN-01** stays DESIGN until a later authorized package is independently accepted; **COIN-02** remains PARTIAL; **COIN-03** remains PLANNED; **COIN-04** remains BASELINE for backup child-line roundtrip and is not product five-path completion. **FX-01/02/03** remain PARTIAL. **FX-04 / ACC-20/21** remain open. **RPT-14**, **GATE-05** product, **GATE-06**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

---

## 1. Purpose and boundary

E2-E, **when later authorized**, is the bounded DEV engineering integration of coin and bullion trading on the existing canonical ledger, writer, `ZarReportingEngine`, and cost-layer machinery.

This preparation does **not**:

- implement coin or bullion posting, UI, catalog schema, or recovery;
- invent coin premium, bullion valuation, purity conversion, fractional coin quantities, mint-year identity, or cost-method policy;
- treat operational coin catalog, lab widgets, or backup roundtrip as five-path capability completion;
- reopen accepted E1, E2-A, E2-B, E2-C1–C5, or E2-D packages without a concrete regression;
- close GATE-06, RPT-14, E3, or product COIN acceptance;
- migrate Toman to Rial;
- add a second ledger, reporting engine, or competing writer.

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
| Eligibility | `coin:` keys require operational `coinsBars`; disabled activity must fail closed |
| Legacy operational Quick Add | `_saveCoinQuickAdd` persists operational deals/settlements **only** when accounting foundation is off |
| Canonical live Quick Add | When foundation is on, coin save currently fail-closes: «ثبت سکه از مسیر حسابداری یکپارچه هنوز پشتیبانی نمی‌شود.» |
| Accepted C5 / isolated C4 / accepted E2-D | Preserved; E2-D fees / FX-to-FX / TX-16 remain deferred |

### 2.2 Engineering work supported by existing policy (proposed only; not authorized)

These items reuse existing agreement / delivery / collection / WAC machinery and identity isolation. They still require independent scope review and owner implementation authorization.

- Independent coin-only workspace and mixed `coinsBars` + gold and/or USD workspace, without a ledger fork (PRD-04, MIX-01).
- Canonical identity `coin:<catalogId>` for catalogued coin types; never default unknown coin to `gold:*`.
- Exact **integer piece counts** as the canonical posting quantity for official coin types already represented as `ZarCoinLine.quantity` integers.
- Independent cost pools keyed by existing `coin:<id>` identity; no silent merge across types.
- Purchase, sale, delivery, partial settlement, original-cost returns, person obligations, and cashbox inventory on the existing `ZarFinancialCommands` → canonical writer path, **after** mapping coin inventory off `inventoryGold`.
- Toman-legged agreed consideration as integer Toman. Exact agreed quantity and Toman amount are authoritative; a rounded display unit price is never posted back.
- Historical carrying versus market display using CAP-05: missing quote → market unavailable; quote never rewrites journals/COGS.
- Realized managerial margin = net sale consideration − allocated historical cost, labeled managerial.
- Dashboard / cashbox / purchase / sale / reporting harness reading the one ledger (ACC-22).
- Simple/Professional numerical equivalence.
- Permissions, period lock, audit actor/time, idempotency.
- SQLite durability, PocketBase accounting sync, interrupted POST / remap / reopen recovery patterned on accepted C5 F9 / E2-D HTTP, without claiming F16.
- Preserve COIN-04 roundtrip and workspace-scoped coin catalog CAS.

### 2.3 Genuine accounting or owner decisions (do not assume approved)

| ID | Decision | Why it is not already approved |
| --- | --- | --- |
| **E2E-D1** | Coin cost method: per-identity weighted average **or** specific identification, and the pool grain (catalog type vs type+weight+fineness vs numbered piece) | Master says «per-identity WAC/Specific طبق policy». `ZarAccountingPolicy.coinCostMethod = per_identity_weighted_average` is a **draft bootstrap default**, not owner/accountant sign-off. Current writer still applies `meltedGoldCostMethod` MWA machinery keyed by `asset.key` |
| **E2E-D2** | Bullion identity and unit | No `bar:` / bullion identity exists. Master requires «شمش با هویت و واحد خودش» and a valid bar unit. Weight-gold `gold:<fineness>` and integer `coin:*` are different identities. Silver bars belong to E2-F / SLV, not silent coin posting |
| **E2E-D3** | Whether catalog `defaultWeightGrams` / `defaultFineness` / line snapshots are **metadata**, display equivalents, or posting quantity | Ledger quantity for coins is piece count. Purity conversion of coin metal content into gold grams is **not** approved posting policy |
| **E2E-D4** | Coin premium / حباب | COIN-03: bubble is a market indicator only with a valid benchmark definition. No approved benchmark, formula, or posting rule |
| **E2E-D5** | Bullion valuation | No approved cost or market valuation method for bars |
| **E2E-D6** | Fractional coin quantities | Canonical path currently rejects non-integers. Approving halves or grams-as-coins would be a new quantity policy |
| **E2E-D7** | Mint year / cut as identity versus catalog attribute | COIN-02 names year/cut «در صورت کاربرد». `ZarCoinType` currently has id, name, category, optional default weight/fineness, pricing method. Year is not a first-class field |
| **E2E-D8** | Parsian / per-gram operational pricing versus canonical piece identity | Operational `ZarCoinPricingMethod.perGram` exists. Whether Parsian inventory is counted pieces, weighed grams, or both is not signed off |
| **E2E-D9** | Dedicated coin inventory GL role for `1420` versus remaining on gold inventory | Chart name exists; posting currently books non-FX inventory to `acct-1400`. Mapping `1420` is an engineering necessity for independent pools, but chart/role change must stay documented and must not rewrite historical journals |
| **E2E-D10** | Official versus managerial coin profit / statutory valuation | ACC-20/21 remain open. E2-E must not claim official coin P&L |

Until these are decided, implementation must **fail closed** on the blocked variants rather than invent policy.

### 2.4 Deferred product functionality

- Product completeness of COIN-01 five-path shops and professional UI (`GATE-06`, P6.2 rejected).
- حباب dashboards and official market valuation without D4/D5.
- Serial-numbered bar certificates, assay labs, and jewelry-style piece catalogs (JWL / later).
- Silver bullion (E2-F).
- Melted conversion of coins into gold lots (would be a transformation policy, not silent identity change).
- Shared PocketBase industry-profile CAS (E3).
- RPT-14 professional pages.
- F16-style cross-device catalog overlays beyond existing `zar_coin_types` CAS.
- Toman-to-Rial migration.

---

## 3. Existing implementation versus actual gaps

Audit of current source at accepted E2-D engineering SHA `ae37d91…` plus this docs-only closure. This is **not** E2-E completion.

| Area | Reusable now | Actual gap for E2-E |
| --- | --- | --- |
| **Identity** | `ZarAssetIdentity.coin`; parse `coin:*`; empty id rejected | No bullion identity. Catalog id is not proven as the live five-path identity. Operational inventory keys sometimes use `coin:<typeId>\|<weight>\|<fineness>` — that composite is **not** the canonical `coin:<id>` key |
| **Quantity** | Dart rejects fractional coin counts and incompatible units (`piece` / `عدد` / type id) | Server `zarAccountingCanonicalQuantity` checks FX scale and metal fineness, then `zarAcctRequirePositiveDecimal`; integer-coin enforcement on PocketBase is **not** proven as an E2-E package |
| **Catalog** | Types, archive, default weight/fineness, per-piece / per-gram methods, seeds, PB CAS, restore enums `official/parsian/other` | Year/cut absent. Catalog presence ≠ trading. Seed IDs (`coin-emami`, …) are global historical PKs; workspace clone already needed operationally |
| **Industry profile** | `coinsBars` in the six; mixed factories; eligibility gate | Activity remains **undeveloped**. Coin-only dashboard fields are not independently accepted |
| **Canonical writer** | Integer coin purchase agreement validates; revenue maps to `4300`; C2 rejects `1.5` | Live Quick Add fail-closes. Inventory role is `inventoryGold` for every non-FX asset, including coin, on Dart and server. Cash projector throws «سکه در پروژکتور صندوق یکپارچه پشتیبانی نشده.» |
| **Cost basis** | Existing MWA layer keyed by `asset.key`; draft `coinCostMethod` field | Method is not signed off (D1). Current acquire path ignores `coinCostMethod` and reuses melted MWA. No second cost engine is permitted |
| **Cashboxes** | Multi-asset physical transfer machinery; cashbox UI already lists «سکه» | Canonical coin cashbox projection missing. Transfer/oversell oracles not accepted |
| **Person obligations** | Operational person projector can emit coin items; canonical home overlay can copy operational coin inventory | Native coin person obligations on the canonical five-path readers are not an accepted package. Executory coin quantity is not Toman AR/AP |
| **Rates / premium** | Quote machinery (CAP-05); operational per-piece / per-gram pricing | Directional coin buy/sell quotes, agreed unit price, and حباب are not a proven command/read contract. Do not invent freshness TTL |
| **Reports** | `ZarReportingEngine`; book vs market capital reports | `coinInventoryCost` undeveloped. Reporting engine carrying union currently special-cases `inventoryGold` / `inventoryFx` only |
| **Durability / sync** | SQLite accounting repo; PB CAS; coin catalog CAS; C5/E2-D HTTP recovery patterns | No dedicated coin five-path recovery/parity suite. Shared PB industry config remains E3 |
| **Legacy writer** | Operational `saveCoinDeal` / `saveCoinSettlement` | Must not remain a competing financial writer once canonical coin posting is authorized. Until then, fail-closed live path stays |
| **Simple / Professional** | Mode toggle is preference-only | Must prove identical coin figures in both modes after authorization |

`ZarFeatureRegistry.coinsBars = undeveloped` is the honest current readiness flag. Raising it is not E2-E completion.

---

## 4. Proposed engineering contract (when later authorized)

Reuse `ZarFinancialCommands`, canonical writer, SQLite/PB adapters, `ZarReportingEngine`, existing cost layers, E2-A eligibility, and existing reversal/period-lock/idempotency. Do not add a second engine.

One consolidated implementation mission after approval. No artificial micro-phases.

### A. Identities and quantities (COIN-01 / COIN-02 / ACC-03 / ACC-13)

- Every official coin quantity is an exact **positive integer** piece count on `coin:<catalogId>`.
- `1.5`, `0`, negative, empty, or unknown identity is rejected with zero durable delta.
- Distinct catalog types keep independent quantities and cost pools. Emami is not Bahar-old, half, quarter, or one-gram.
- Unknown or missing coin type is rejected. Never default to `gold:900`, `gold:750`, or a generic gold identity.
- Display of catalog weight/fineness, if shown, posts nothing and does not change identity (pending D3).
- Bullion posting stays **blocked** until D2 names identity and unit. Do not park gold bars on `coin:other` or silent `gold:750`.

### B. Five paths (COIN-01)

**Dashboard.** Per-type owned count, Toman cash, native coin person obligations, unfulfilled trade obligations, buy/sell quote with source/timestamp when shown. Coin-only workspace shows no gold fineness/wage fields as if coins were melted stock. Missing quantity/cost/rate is unavailable, not zero.

**Cashbox / inventory.** Coin counts by identity and location; physical/owned/custody distinction where the existing engine already records it; transfer of coin counts without P&L; sale from a cashbox that lacks owned count rejected. Canonical cash projector must stop throwing on coin.

**Purchase.** Agreement creates native coin receive obligation and Toman pay obligation; no inventory/P&L JE until control transfer. Partial receipt and partial Toman payment follow existing T02-style independence. Payment before receipt remains supplier advance.

**Sale.** Delivery of native coin allocates that identity’s historical cost **only after D1**; Toman collection reduces recognized AR without second revenue. Partial delivery and partial collection stay independent. Missing cost → incomplete/reject; **not** GP 0.

**Reports.** One engine: per-identity inventory, historical carrying, realized managerial margin, person native balances, confirmed vs operational, historical cutoff, completeness. Market/حباب remain display-only and incomplete without D4. RPT-14 professional pages remain out of scope.

### C. Quotations and agreed consideration

Implementable without inventing D4:

- Preserve the exact agreed integer Toman consideration and exact integer count. The authoritative trade unit price is that exact ratio, with direction (buy vs sell), source, and timestamp of the **trade**.
- Distinguish (1) agreed consideration/quantity ratio; (2) directional market buy or sell quote used only for display; (3) any rounded display representation. Only (1) is posted consideration.
- If the ratio is non-terminating, retain the exact numerator and denominator.
- Two-way board quotes never auto-post journals, COGS, or profit.

Blocked until decision: premium posting, حباب as profit, converting coin metal content to gold grams as a trade, Parsian gram-quantity posting, bullion quotes as book value.

### D. Native coin obligation settlement

Same-identity settlement of an **existing** native coin obligation uses `postDelivery` with `transferControl` on `coin:<id>`. It is not Toman collection/payment.

- Partial native receipt/payment reduces remaining count exactly.
- Cross-identity fulfilment, wrong person/workspace/cashbox, over-receipt, over-delivery, or over-allocation is rejected with zero durable delta.
- Toman `postCollection` / `postPayablePayment` against a native coin obligation is rejected.
- No Toman substitution and no fabricated carrying cost.

Blocked: opening a standalone recognized native coin AR/AP without existing canonical opening support and historical carrying provenance; valuing an opening coin claim from a market quote.

### E. Book versus market; confirmed versus operational; cutoff

- Book value = historical carrying from cost layers / journals.
- Market value requires a compatible quote for the exact identity, `quotedAt` ≤ as-of, and never replaces missing carrying.
- Confirmed vs operational scopes follow ACC-23. Pending coin collection does not enter confirmed cash/obligation figures.
- Settlement after cutoff leaves historical native or Toman obligations open (ACC-24).

### F. Reversals, period lock, idempotency, audit

Reuse E1-C3: linked reversals, original-cost returns, period lock, immutable events, audit actor/time. Duplicate idempotency key with identical payload → +0 events. Period-locked coin posting rejected with zero durable delta.

### G. SQLite, PocketBase, recovery

Local-first SQLite durability; one outbox row per fresh accepted event; workspace isolation; exact hydration; interrupted POST / remap / reopen recovery patterned on accepted C5 F9 and E2-D HTTP, without claiming F16. Coin catalog CAS remains the existing `zar_coin_types` path. Shared PB industry-profile CAS remains E3.

Required HTTP evidence before any later implementation can be reviewed:

1. Fresh coin purchase/sale drain to PocketBase with matching Dart snapshot.
2. Interrupted POST then retry: no duplicate events; lost-ack replay resolves existing receipt before a fresh post.
3. Snapshot restore / reopen preserves integer counts, remaining obligations, carrying, and catalog child lines.
4. Competing same-pool cost-consuming sale vs intervening receipt follows the accepted E2-D fail-closed cost-authority pattern if coin sales consume cost; do not invent a new ordering policy.
5. Incompatible snapshot (count-only match with altered carrying, or fractional persisted coin quantity) freezes atomically.

### H. Mixed workspaces and modes

Melted gold + USD + Emami keep independent identities, quantities, and cost pools (MIX-01 example). Simple and Professional show the same figures. Disabling `coinsBars` with remaining coin inventory preserves history and denies new coin trades.

Financial readers remain permission-gated. Canonical journals remain balanced.

---

## 5. Numerical witnesses (independent oracles; proposed, not executed)

These literals are **acceptance oracles for a later authorized package**. They are not current test results. Conditional oracles are labeled. Do not rewrite C2 `1.5` / `2`, COIN-04 roundtrip, T05, or T01 literals.

| ID | Witness | Independent expected |
| --- | --- | --- |
| **C2 coin integer** (accepted validation) | `coin:emami` quantity `1.5` vs `2` | `1.5` rejected; `2` allowed at current command validation. Durable five-path posting is **not** claimed by C2 |
| **E2E-T01 identity** | Emami count **10**; Bahar-old count **4**; gold **10 g**; USD **100** | Four independent quantities. Unlabelled sum is forbidden |
| **E2E-T02 purchase agreement** | Buy **10** Emami for **500,000,000** Toman; no receipt; no payment | Owned coin **0**; remaining receive **10**; remaining Toman pay **500,000,000**; no inventory/P&L JE |
| **E2E-T03 full purchase** | After T02, receive **10** and pay **500,000,000** | Owned **10**; obligations **0**; historical carrying **500,000,000** if full agreed consideration is the acquisition cost under existing recognition. Cash Toman **−500,000,000** |
| **E2E-T04 partial receipt** | After T02, receive **4** only; unpaid | Owned **4**; remaining receive **6**; carrying **200,000,000** if ACC-17 proportional allocation of the **500,000,000** agreement; unpaid remainder independent of unreceived count |
| **E2E-T05 sale** (**conditional on D1 = per-identity WAC** of homogeneous Emami) | After T03, sell **4** for **220,000,000**; full delivery; unpaid | Owned **6**; carrying **300,000,000**; COGS **200,000,000**; revenue **220,000,000**; AR **220,000,000**; managerial margin **20,000,000**. If D1 chooses specific identification, this WAC oracle is **not** used; piece cost must be identified instead |
| **E2E-T06 partial collection** | After T05 delivery, collect **100,000,000** | AR **120,000,000**; revenue/COGS unchanged; coin still **6** |
| **E2E-T07 native settlement** | Existing native receive obligation **10** Emami; receive **4**; then **6** | Remaining **6**, then **0**. Same identity `coin:emami`. Toman collection against the coin obligation rejected |
| **E2E-T08 transfer** | Move **3** Emami between cashboxes | Entity count, carrying, person balances, and profit unchanged |
| **E2E-T09 mixed isolation** | USD T05 remaining **600** / carrying **60,000,000** plus Emami T03 | FX pool unchanged by coin trades; coin pool unchanged by FX trades |
| **E2E-T10 book vs market** | Remaining **6** Emami / carrying **300,000,000**; board quote **55,000,000** per piece | Book **300,000,000**; market display **330,000,000**; journals/COGS/profit unchanged. Missing quote → market unavailable, book remains |
| **E2E-T11 disable** | Disable `coinsBars` with remaining **6** Emami | Records/inventory/obligations preserved; new coin trading denied |
| **E2E-T12 ACC-22** | Same scope on Home/Cashbox/Person/Report | Identical coin counts and Toman figures |
| **E2E-T13 modes** | Same T03/T05 figures in Simple and Professional | Identical canonical numbers |
| **E2E-T14 COIN-04** | Backup restore of deal/settlement coin lines | Child lines exact; live path QA still required beyond backup |
| **E2E-BULLION** | Any gold or silver bar trade | **Blocked** until D2. No expected posting oracle |

WAC sale oracles remain **unusable** until D1 is signed. Specific-identification oracles cannot be invented here.

### Negative cases (zero durable delta unless noted)

- Fractional, zero, or negative coin count.
- Empty / unknown / archived-as-new coin identity.
- Defaulting coin to gold or silver.
- Treating catalog weight×fineness as a silent gold receipt.
- Cross-type fulfilment (Emami obligation settled with half-coin).
- Oversell or sale from a cashbox lacking owned count.
- Wrong workspace, person, or cashbox.
- Period-locked posting.
- Duplicate idempotency with a **different** payload.
- Restricted member reading sensitive coin P&L.
- Missing cost treated as GP 0.
- Market quote rewriting carrying or profit.
- حباب posted as trading profit.
- Bullion posted without approved identity/unit.
- Legacy operational coin save competing with canonical writer after authorization.
- Server accepting a fractional `coin:*` quantity that Dart rejects.

### Baseline regressions (must remain green; SKIP is not PASS)

- Full Flutter suite last accepted E2-D baseline: **1129 PASS / 1 SKIP**. Live backup drain SKIP is not PASS.
- E1-C2 coin fractional rejection and integer allowance.
- E1-C5 Dart/PB parity.
- E2-A mixed-industry fixtures, unmodified.
- E2-C5 melted five-path and E2-D FX five-path / HTTP recovery, unmodified except shared-writer regressions proven necessary.
- COIN-04 backup coin-line roundtrip.
- `flutter analyze --no-fatal-infos`.
- Five required CI checks on any later exact engineering SHA. This docs-only preparation is not a recursive CI pin.

---

## 6. Out of scope even after a later implementation authorization

- Product COIN acceptance, GATE-06, RPT-14, E3.
- D1–D10 policy invention.
- Silver bars (E2-F), jewelry pieces (E2-G), FX-04, TX-16, fees, FX-to-FX.
- C4 commercial activation; D6/D7/D8; F16.
- Reopening E2-D, E2-C5, or E2-C4 without a concrete regression.
- Merge, force-push, production, workflow change, Rial migration.

---

## 7. Authorization gate

**E2-E — DESIGN/SCOPE PREPARATION — IMPLEMENTATION NOT AUTHORIZED.**

Independent review `6478409523` authorized docs-only E2-D closure and this E2-E design/scope preparation. It did **not** authorize implementation. Separate independent scope review and explicit owner implementation authorization are required before any E2-E code change.

**STOP: E2-D — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-E — DESIGN/SCOPE PREPARATION — IMPLEMENTATION NOT AUTHORIZED.**
