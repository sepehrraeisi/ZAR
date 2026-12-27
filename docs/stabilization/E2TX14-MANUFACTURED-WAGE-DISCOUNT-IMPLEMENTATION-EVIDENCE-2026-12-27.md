# E2-TX-14 — Manufactured Gold Wage / Discount / Commercial Posting Evidence (DEV)

**Package status:** **E2-TX-14 IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT CLOSURE REVIEW.**  
**Date:** 2026-12-27 / consolidated material correction 2026-12-27 / narrow residual closure 2026-12-27  
**This document:** bounded DEV implementation evidence for manufactured unique-piece wage/discount commercial posting. It is **not** independent implementation acceptance, **not** product acceptance, and **not** a merge/production authorization.  
**Independent corrected-scope acceptance:** [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) on pointer `c2655aefa2b104d7040b5c95cb98d93bca949011` / blob `5385554b63d7e69329784cf993f23c83733765f8`.  
**Historical uncorrected-scope review:** [`6521940998`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521940998) — **NOT ACCEPTED YET** on pointer `e4036a8b8d4266438acccc2b5af0aa9452e50ddd` / blob `d59a5bb4deb1e29822aa2eccd40297dc77160a71`. Preserved; not rewritten.  
**Independent implementation review of engineering `91e80ea…`:** [`6522523371`](https://github.com/sepehrraeisi/ZAR/pull/244#pullrequestreview-6522523371) — **NOT ACCEPTED — PENDING CONSOLIDATED MATERIAL CORRECTION** on reviewed engineering `91e80ea1aabd44ac6f70ea754e5b87c874000650` / tree `3490b1051dd41178d6096f240ba39851d5aa4e8e`, evidence `5daa9af87ed181855b41432559a2ee6021ad3111`, pointer `f55b901b03bfb94e9db12ab2d4e0923fa05f3760`, docs-only honesty tip `14d5f26501e15942fc47eea30ad62164b67a0bd1`. That verdict is preserved.  
**Independent residual review of engineering `2f52d17…`:** [`6523001584`](https://github.com/sepehrraeisi/ZAR/pull/244#pullrequestreview-6523001584) — **NOT ACCEPTED — PENDING NARROW ACCOUNT IDENTITY AND DURABLE LINEAGE CORRECTION** on reviewed engineering `2f52d17b63b9d7a424fe807c79e8f842b2781aeb` / tree `43a5de9f77ec8beb9f70c9d8328863a4d552c89e`, evidence `271cd2991073892aff84262c0930568702d6967e`, pointer `68170c78bac91350146abcc6d4f8b8a5a7034fad`, docs tip `cad8fa036814b853222d3c9081d99505077d1373`. That verdict is preserved.  
**Scope correction recording SHA:** `63b643f584700025dae9bf8e6a5286ed23d9c959`.  
**Accepted scope document:** `docs/stabilization/E2TX-CORE-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-27.md`.  
**Owner authorization:** TX14-D1 through TX14-D13 approved with selections **B, A, A, A, C, A, A, A, B, A, A, A, A** and approved deferrals; integrated bounded DEV implementation of **E2-TX-14 only**. Owner-approved TX14-D1 through TX14-D13 remain unchanged.  
**Accepted E2-H engineering:** `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c` / tree `443f860880f4885016d2540be582b28bfce041e7`; independent acceptance `6521852428`.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **TX-14**, **GLD-03**.  
**Coordination / preservation:** **TX-01/02/03/04/05/06/07/13/19**, **ACC-01/02/03/04/06/07/08/09/10/12/14/15/16/18/19/22/23/24**, **RPT-01/13**, related CAP/PRD/SYS IDs from the accepted scope and registry.  
**Remain product-incomplete / open:** **TX-14** and **GLD-03** stay PLANNED. **TX-15/16/17/18** stay PLANNED. **GATE-06** OPEN.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

**Bounded implementation label:** manufactured unique-piece gold wage/discount posting. SKU-WAC, non-unique manufactured goods, jewelry/silver/coin/FX wage, post-acquisition capitalization, landed cost, sealed-amount override, legal tax, NRV, ACC-20/21 completion, historical 1400 migration, TX-15, TX-16, E3 and GATE-06 are **not** included.

---

## 1. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Accepted design/scope pointer / implementation base | `c2655aefa2b104d7040b5c95cb98d93bca949011` |
| Accepted scope blob | `5385554b63d7e69329784cf993f23c83733765f8` |
| Scope correction recording SHA | `63b643f584700025dae9bf8e6a5286ed23d9c959` |
| Independent scope acceptance | [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) |
| Historical uncorrected-scope review | [`6521940998`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521940998) — **NOT ACCEPTED YET** |
| Historical implementation engineering SHA | `91e80ea1aabd44ac6f70ea754e5b87c874000650` — review `6522523371` **NOT ACCEPTED** |
| Historical implementation engineering tree | `3490b1051dd41178d6096f240ba39851d5aa4e8e` |
| Historical implementation evidence SHA | `5daa9af87ed181855b41432559a2ee6021ad3111` |
| Historical implementation pointer | `f55b901b03bfb94e9db12ab2d4e0923fa05f3760` |
| Historical docs-only honesty tip | `14d5f26501e15942fc47eea30ad62164b67a0bd1` |
| Historical exact-engineering CI pin | Draft [#245](https://github.com/sepehrraeisi/ZAR/pull/245) @ `91e80ea…` — preserved |
| Correction engineering SHA | `2f52d17b63b9d7a424fe807c79e8f842b2781aeb` — review `6523001584` **NOT ACCEPTED** |
| Correction engineering tree | `43a5de9f77ec8beb9f70c9d8328863a4d552c89e` |
| Correction evidence documentation SHA | `271cd2991073892aff84262c0930568702d6967e` |
| Correction documentation pointer | `68170c78bac91350146abcc6d4f8b8a5a7034fad` |
| Correction docs tip at residual review | `cad8fa036814b853222d3c9081d99505077d1373` |
| Correction exact-engineering CI pin | Draft [#246](https://github.com/sepehrraeisi/ZAR/pull/246) @ `2f52d17…` — preserved |
| Residual-closure engineering SHA | `bc40df5583a2baac58056dc5c9362e9e80485046` |
| Residual-closure engineering tree | `3859cf5566e0d722084f0f638fb13c7c92794b2c` |
| Residual-closure evidence documentation SHA | `30ca824b1b8cea262707ca4c567dfad33a5ae94b` |
| Residual-closure documentation pointer | `a2e5413bad02e589a4f56f52add7d56af7381cc0` — recorded by this honesty tip |
| Implementation branch | `feature/e2tx14-manufactured-wage-discount-integration` — stacked from accepted pointer `c2655ae…` |
| Draft implementation PR | [#244](https://github.com/sepehrraeisi/ZAR/pull/244) — stacked on `feature/e2h-bank-pos-check-integration`; **Draft/unmerged** |
| Residual exact-engineering CI pin (do not merge) | Draft [#247](https://github.com/sepehrraeisi/ZAR/pull/247) @ `bc40df5…`, base `feature/e2c2-exact-weight-quotation` |
| Preserved predecessor Draft | [#238](https://github.com/sepehrraeisi/ZAR/pull/238) remains Draft/unmerged at pointer `c2655ae…` |
| Preserved historical CI pins | [#239](https://github.com/sepehrraeisi/ZAR/pull/239) @ `059bd2c…`; [#240](https://github.com/sepehrraeisi/ZAR/pull/240) @ `9115f29…`; [#241](https://github.com/sepehrraeisi/ZAR/pull/241) @ `3700d93…`; [#242](https://github.com/sepehrraeisi/ZAR/pull/242) @ `3a0cb25…`; [#243](https://github.com/sepehrraeisi/ZAR/pull/243) @ `9d43c2d…`; [#245](https://github.com/sepehrraeisi/ZAR/pull/245) @ `91e80ea…`; [#246](https://github.com/sepehrraeisi/ZAR/pull/246) @ `2f52d17…` |

Workflows were not modified. Stacked Draft #244 does not by itself substitute for the exact-SHA pin. Exact-SHA check evidence for the residual-closure engineering SHA is Draft #247. Historical pins #245 and #246 remain immutable at `91e80ea…` and `2f52d17…`. Documentation-only tips are not claimed as recursive five-check pins. No merge, force-push, or production.

**Not:** product acceptance, commercial compliance, specialist accountant approval, merge, production, full TX-14/GLD-03 coverage, TX-15, TX-16, E3, or GATE-06 design acceptance.

---

## 2. Owner-approved bounded DEV policy

| Policy | Approved decision | Implementation |
| --- | --- | --- |
| TX14-D1 | B — split manufactured wage income to `4500` | Sale delivery credits `4100` goodsNet and `4500` labour |
| TX14-D2 | A — sale discount in net goods revenue, independent lineage | Discount subtracted only from goods; memo lineage retained |
| TX14-D3 | A — purchase discount reduces acquisition, not sales | Inventory/AP/SID posted at agreed net acquisition |
| TX14-D4 | A — agreed amount equals sealed pre-tax; override deferred | Atomic reject if posted amount ≠ sealed pre-tax |
| TX14-D5 | C — post-acquisition capitalize / landed cost deferred | Deferred-cost payload rejected; SID unchanged |
| TX14-D6 | A — markup in goods revenue, distinct from wage | Markup remains in goodsGross / `4100` |
| TX14-D7 | A — non-metal commercial addon within B2; historical cost unchanged | Non-metal stays in goods components; SID not rewritten |
| TX14-D8 | A — return original components/cost; refund liability after collection | Full unique-piece return of original snapshot/SID; cash moves only on later refund |
| TX14-D9 | B — jewelry/silver/coin/FX wage deferred | TX-14 posting gated to manufactured unique pieces |
| TX14-D10 | A — tax preview only; no tax liability | Tax-inclusive posting rejected |
| TX14-D11 | A — sale discount only against material+nonMetal+markup | Discount above goods fail-closed; goodsNet 0 with positive labour allowed |
| TX14-D12 | A — workspace-safe `4500` mapping; no silent fallback | Missing/foreign/incompatible/duplicate logical `4500` rejects related trade atomically; posting does not create a missing account |
| TX14-D13 | A — PocketBase independently validates sealed components | Client split alone is not trusted; goods/wage swap with unchanged total rejected; same snapshot ID commercial overwrite rejected even after the feature gate is later disabled |

Deferrals remain deferred. Historical snapshots are not silently rewritten. TX-14 posting is DEV-gated (`manufacturedWageDiscountPostingEnabled` default false; PocketBase `ZAR_TX14_WAGE_DISCOUNT_DEV` / workspace meta / dataDir marker). Accepted B3/B4/B5 one-amount `4100` posting remains when the flag is off.

---

## 3. Architecture reuse and additions

One canonical ledger, one writer (`ZarPostAccountingEvent` / `ZarCanonicalLiveWriter`), one obligation engine, one `ZarReportingEngine`, one SID engine. SQLite remains local financial authority. PocketBase remains the authoritative server counterpart. Existing outbox/idempotency and workspace boundaries remain authoritative. Integer Toman is preserved.

The accepted E2-B2 calculator, immutable snapshot, policy version, exact decimal, wage modes, markup, discount and tax preview are reused. The calculator was not redesigned. TX-14 adds sealed-component validation and approved financial posting only.

Identity remains `mgold:piece:<pieceId>`. Agreement is not receipt/delivery and is not payment/collection. Revenue and COGS recognize only on control transfer. Collection does not recognize revenue again.

Formula:

- `goodsGross = materialToman + nonMetalToman + markupToman`
- `goodsNet = goodsGross - discountToman`
- `agreedConsideration = goodsNet + labourToman`
- `discountToman <= goodsGross`; `goodsNet >= 0`; `agreedConsideration > 0`; `agreedConsideration == sealed pre-tax`

Sale after control transfer: Dr AR / Cr `4100` goodsNet / Cr `4500` labour; Dr `5000` / Cr inventory at original SID carrying. Later collection: Dr cash / Cr AR. Purchase with discount: Dr inventory / Cr AP at agreed acquisition; SID equals net acquisition. Purchase discount does not post to `4100`/`4500`/sales income.

`4500` mapping reuses E2-G/E2-H workspace isolation. A missing `4500` fail-closes. Compatible dormant seed activation is allowed only after unique logical ID, code, role and physical identity are proven. PocketBase workspace bootstrap may seed a dormant `4500` as default CoA initialization; TX-14 agreement/posting does not create a missing account. PocketBase physical IDs are not used as global logical identity. Occupied or duplicate logical `acct-4500` is rejected regardless of physical record order. The save path writes only the previously validated physical record. Incompatible existing accounts are not rewritten or stolen. Mapping completion in this grant is limited to `4500`. The validated logical account is the account credited in the journal.

Authoritative TX-14 posting identity is persisted as `tx14Booking` on the original delivery event payload, bound to event, fulfilled native obligation, identity key and immutable pricing snapshot. Booking version is `tx14-dev-v1`. Fingerprints strip client `tx14Booking`. Journal memo `tx14:1` and positive wage credit may corroborate; they are not the authority. Reconstruct treats an intact booking as TX-14 authority independent of memo and wage. Booking absent while memo or manufactured `4500` credit indicates TX-14 freezes. Genuine historical B4 with no booking, no TX-14 memo, and one-amount `4100` remains valid. Feature-gate changes do not reclassify persisted bookings. Missing validation authority for known bookings freezes.

Sealed commercial snapshot content bound to TX-14 remains immutable under the original snapshot ID even if the TX-14 feature gate is later disabled. Exact replay of identical content is idempotent. Conflicting commercial content under the same ID rejects. A later legitimate distinct snapshot does not replace the agreement's bound snapshot. Missing component fields do not default to zero. Disposable-lab manufactured seed applies catalog and snapshot changes atomically for TX-14 lineage.

Returns keep the accepted TX-13 / B4 contract. Contra-revenue `4190` remains the accepted return posting convention. Manufactured goods/wage dashboards walk manufactured movement and original-return lineage; workspace `4100`/`4190` totals are not treated as manufactured-exclusive. Return reconstruct uses structured `originalEventId` as authority. Journal memo `returnOf=` may corroborate; it is not the sole source. Missing or contradictory original lineage freezes rather than skipping the return.

Quick Add confirmation binds workspace, piece identity, pricing snapshot ID, immutable commercial content and integer Toman consideration to production submission. Save does not silently substitute a later latest snapshot.

Valid R3, R4 and R5 corrections from the consolidated correction remain preserved. Accepted E2-A through E2-H were not reopened.

---

## 4. Changed engineering files

Historical engineering SHA `91e80ea1aabd44ac6f70ea754e5b87c874000650` remains the independently reviewed snapshot recorded as NOT ACCEPTED by `6522523371`.

Correction engineering SHA `2f52d17b63b9d7a424fe807c79e8f842b2781aeb` remains the independently reviewed snapshot recorded as NOT ACCEPTED by `6523001584`.

Residual-closure engineering SHA `bc40df5583a2baac58056dc5c9362e9e80485046` changed:

- `lib/data/local/zar_accounting_sqlite_io.dart`
- `lib/data/local/zar_persistent_accounting_repository_impl.dart`
- `lib/domain/accounting/reporting/zar_manufactured_reports.dart`
- `lib/domain/accounting/zar_accounting_ledger_store.dart`
- `lib/domain/accounting/zar_canonical_command.dart`
- `lib/domain/accounting/zar_manufactured_tx14_reconstruct.dart`
- `lib/domain/accounting/zar_post_accounting_event.dart`
- `server/pb_hooks/zar_accounting.js`
- `server/pb_hooks/zar_accounting_manufactured.js`
- `server/pb_hooks/zar_accounting_tx14.js`
- `test/accounting/zar_e2tx14_wage_discount_http_recovery_test.dart`
- `test/accounting/zar_e2tx14_wage_discount_http_test.dart`
- `test/accounting/zar_e2tx14_wage_discount_test.dart`

---

## 5. Numerical oracles

Independent expected results are those in the accepted corrected scope / owner mission. Observed results below are from executable tests, not from rewriting expected numbers.

### TX14-A — sale with wage, markup and discount

Opening cash `100,000,000`. Acquire and pay P1 at SID `12,000,000`; cash `88,000,000`. Snapshot: material `10,000,000`; nonMetal `0`; labour `1,500,000`; markup `500,000`; discount `1,000,000`. goodsGross `10,500,000`; goodsNet `9,500,000`; agreed `11,000,000`.

| Step | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| After acquisition | cash `88,000,000`; SID `12,000,000` | Observed match | Observed match |
| Sale agreement | No revenue/COGS | Observed match | Observed match: `4100`/`4500` remain `0` |
| Delivery | AR `11,000,000`; `4100` `9,500,000`; `4500` `1,500,000`; COGS `12,000,000`; remaining carrying `0`; managerial margin `−1,000,000`; cash `88,000,000` | Observed match | Observed match |
| Full collection | cash `99,000,000`; AR `0`; no second revenue/COGS | Observed match | Observed match |
| Historical cutoff between delivery and collection | cash `88,000,000`; goods/wage/COGS unchanged until collection | Observed match | Observed match from server snapshot event times |

### TX14-B — purchase discount

Opening cash `100,000,000`. Purchase `12,000,000`; discount `1,000,000`; agreed `11,000,000`.

| Step | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| Unpaid receive | inventory/SID/AP `11,000,000`; cash `100,000,000` | Observed match | Observed match |
| Separate full payment | AP `0`; cash `89,000,000` | Observed match | Observed match |
| Sales/wage revenue | `0` | Observed match | Observed match |

### TX14-C — return before collection

After TX14-A delivery, full return of P1: owned P1; SID `12,000,000`; AR `0`; net goods/wage/COGS `0`; cash `88,000,000`. Cash unchanged.

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| Full return before collection | Piece/SID restored; AR `0`; net revenue/COGS `0`; cash `88,000,000` | Observed match | Observed match: cash `88,000,000`; SID `12,000,000`; piece quantity restored; AR `0`; COGS `0`; `4100`+`4500`+`4190` net `0` |

### TX14-E — return after collection, then independent refund

After TX14-A collection: cash `99,000,000`; AR `0`. Return: SID `12,000,000`; net goods/wage/COGS `0`; refund liability `11,000,000`; cash `99,000,000`. Independent refund: cash `88,000,000`; liability `0`; no extra revenue/COGS.

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| Return after collection | Refund liability `11,000,000`; cash unchanged | Observed match | Observed match |
| Independent refund | cash `88,000,000`; liability `0` | Observed match | Observed match; exact replay no duplicate cash effect |
| Historical cutoff after return before refund | cash remains `99,000,000` until refund | Local cutoff | Observed match from captured post-return snapshot and later as-of cash |

### Residual TX14-R1a — unique logical account binding

Mandatory same-workspace witness: physical record A logical ID `acct-4500` code `4699`; physical record B logical ID `acct-4500` valid dormant code `4500`.

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| Duplicate logical `acct-4500`, occupied record first | Atomic reject at sale agreement; neither physical record changes; durable identity unchanged | Local mapping remains fail-closed | Observed match both physical orderings |
| Duplicate logical `acct-4500`, dormant record first | Atomic reject; neither physical record changes; durable identity unchanged | Local mapping remains fail-closed | Observed match |
| Missing `4500` | Atomic reject; no auto-create; no steal | Observed match | Observed match |
| Two workspaces, one missing `4500` | Isolated reject | Observed match | Observed match |

### Residual TX14-R2a — durable posting identity independent of journal memo

| Witness | Independent expected | Local Dart | PocketBase / recovery |
| --- | --- | --- | --- |
| TX14-A delivery | booking goods `9,500,000`; wage `1,500,000`; agreed `11,000,000` | Observed match | Observed match |
| Wage downgrade to goods `11,000,000` / wage `0`, total unchanged, memo stripped | Freeze; not silent B4 reclassification | Observed match; local restore also freezes | Observed match after cloud pull |
| Genuine zero-wage TX-14 with stripped memo | Reconstruct from booking; goods `9,500,000`; wage `0` | Observed match | Covered by local booking authority |
| Zero-wage TX-14 with booking removed and contradictory memo | Freeze | Observed match | Covered by local reconstruct |
| Wrong snapshot reference with unchanged total | Freeze | Observed match | Covered by local reconstruct |
| Known TX-14 booking when validation authority unavailable | Freeze | Observed match | Covered by local reconstruct |
| Positive wage and zero goods | goods `0`; wage `1,500,000`; agreed `1,500,000`; reconstruct after memo strip | Observed match | HTTP N4b already posted this boundary |
| Genuine historical B4 | One-amount `4100` `11,000,000`; wage `0`; no fabricated TX-14 booking | Observed match | Historical B4 path unchanged |

### Residual TX14-R2b — permanent snapshot immutability and atomic seed

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| Same-ID overwrite after feature gate disable | Reject; labour `1,500,000` / discount `1,000,000` retained after re-enable | Observed match | Observed match |
| Conflicting same-ID seed | Catalog and snapshot identities/revisions unchanged | Local snapshot overwrite rejects | Observed match |
| Exact seed replay | No unnecessary revision or content change | Observed match on exact replay | Observed match |
| Missing required components | No partial catalog mutation | Fail-closed | Observed match |
| Legitimate distinct snapshot | Original `snap-sell-P1` labour `1,500,000` / discount `1,000,000` retained | Observed match | Observed match |

### Residual TX14-R2c — authoritative original-return lineage

TX14-A full return: original goods `9,500,000`; wage `1,500,000`; SID/COGS `12,000,000`; return `11,000,000`; net goods/wage/COGS after return `0`.

| Witness | Independent expected | Local Dart | PocketBase / recovery |
| --- | --- | --- | --- |
| Strip only the return memo | Reconstruct net goods/wage/COGS `0` from structured original lineage | Observed match | Observed match after cloud pull; `4190` net `−11,000,000` |
| Remove structured `originalEventId` | Freeze; do not silently skip the return | Observed match; local restore also freezes | Structured lineage required after pull |
| TX14-C / TX14-E | Original contra-revenue convention and exact replay preserved | Observed match | Observed match |

### Negative oracles

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| TX14-N1 sealed `11,000,000` posted `10,000,000` | Atomic reject; no durable effect | Observed match | Observed match; durable identity unchanged |
| TX14-N2 post-acquisition `800,000` capitalize | Reject; SID unchanged | Observed match | Observed match; durable identity unchanged |
| TX14-N3 tax-inclusive `12,100,000` | Reject; no tax liability | Observed match | Observed match; durable identity unchanged |
| TX14-N4 Case 1 discount `11,000,000` against goods `10,500,000` | Reject; goodsNet negative forbidden | Observed match | Observed match; durable identity unchanged |
| TX14-N4 Case 2 discount `10,500,000`; goodsNet `0`; labour `1,500,000`; agreed `1,500,000` | Accept; zero goods revenue; positive wage | Observed match | Observed match: `4100` `0`; `4500` `1,500,000` |
| TX14-N4 Case 3 discount `10,500,001` | Reject | Observed match | Observed match; durable identity unchanged |
| TX14-N4 Case 4 agreed `<= 0` | Reject | Observed match | Observed match; durable identity unchanged |
| TX14-N5 missing `4500` | Atomic reject; no auto-create; no `4100` fallback | Observed match | Observed match; `4500` remains absent; durable identity unchanged |
| TX14-N5 incompatible `4500` | Atomic reject | Observed match | Observed match |
| TX14-R1 two workspaces, one missing `4500` | Isolated reject; other workspace sale remains functional | Observed match | Observed match on one PocketBase instance/database |
| TX14-N6 client labour mismatch / goods-wage swap | Reject even if AR/total/balance/quantity unchanged | Observed match | Observed match |
| TX14-R2 same snapshot ID commercial overwrite | Reject; original labour `1,500,000` / discount `1,000,000` retained | Observed match | Observed match; snapshot and durable identity unchanged |

---

## 6. Product-path, HTTP, concurrency and recovery evidence

Product-path evidence uses `ConfirmedQuickAddSheet` → `ZarManufacturedQuickAddConfirmation` → production submission contract → canonical writer → durable rehydrate for purchase and sale. A later same-total snapshot did not replace the confirmed snapshot. Fractional agreed amount `11000000.5` rejected. Authorized reports hub rendered goods `9,500,000` and wage `1,500,000`. Restricted reader did not receive those cards. Professional UI was not redesigned. GATE-06 remains OPEN.

Mixed-workspace evidence:

- Local TX14-A sale plus ordinary gold revenue `4,000,000` kept manufactured goods `9,500,000` and wage `1,500,000` while workspace `4100` was `13,500,000`.
- Unrelated gold return did not reduce manufactured goods/wage.
- HTTP mixed sale of TX-14 goods/wage plus ordinary gold `4,000,000` produced workspace `4100` `13,500,000`; after cloud snapshot apply, manufactured dashboard remained goods `9,500,000` / wage `1,500,000`. Subsequent ordinary gold return left manufactured goods/wage unchanged.
- Simple/Professional query parity, historical cutoff and restricted-reader denial were executed on the local mixed witness.

Disposable PocketBase HTTP evidence, with required lab flags on:

- TX14-A/B/C/E numerical oracles including AR, COGS, SID, margin, payment, return restore and refund
- N1/N2/N3/N4/N5/N6 fail-closed with durable identity
- same unique-piece concurrent sale: one valid post; conflicting attempt atomic reject
- two workspaces on one PocketBase with independent `4500` mapping
- missing `4500` fail-closed on HTTP
- conflicting snapshot overwrite reject on HTTP
- goods/wage swap corruption freeze after cloud pull; valid snapshot captured before inject
- drain remap keeps `4100`/`4500` split; exact replay
- lost acknowledgement after collection
- H2 distinct checkpoints recover compound sale delivery without extra wage
- backup restore after TX-14 cloud pull keeps wage lineage
- local backup restore rejects component-only corruption
- unauthorized / foreign workspace fail-closed
- R1a duplicate logical `acct-4500` rejected for both physical orderings with complete account contents unchanged
- R2a wage-downgrade with stripped memo freezes after actual cloud pull
- R2b snapshot remains immutable after feature-gate disable; seed remains atomic
- R2c return reconstructs after memo strip through actual cloud pull

Durable identity comparison includes events, journals, journal lines, movements, obligations, SID, snapshot lineage and accounts where the rejection itself did not require a lab fixture account mutation.

Device QA: **NOT EXECUTED**.  
Production: **NOT EXECUTED**.

---

## 7. Test commands and results

Classifications on residual-closure engineering SHA `bc40df5583a2baac58056dc5c9362e9e80485046`:

1. `flutter analyze --no-fatal-infos` — **PASS** exit 0; 29 pre-existing infos; no errors/warnings.
2. Focused local TX-14: `flutter test test/accounting/zar_e2tx14_wage_discount_test.dart` — **23 PASS**.
3. Disposable PocketBase HTTP TX-14 + recovery with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_B5_REQUIRE_SYNC=1`: **18 PASS** (11 HTTP + 7 recovery), including residual R1a/R2a/R2b/R2c witnesses. Isolated rerun after leftover disposable PocketBase cleanup also **18 PASS**.
4. Accepted B4/B5 manufactured regression slice: **34 PASS**.
5. Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_POCKETBASE` set, `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE=build/e1-c5/snapshots/E-p5-report.json`: **1390 PASS / 1 SKIP**. The SKIP is not PASS.
   - Live disposable PocketBase snapshot import **ran and PASS** in this suite.
   - SKIP live v11 backup drain: `Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain` — **SKIP**, not PASS.
6. Device QA: **NOT EXECUTED**. No live production tests were executed.

### Intermediate failures recorded honestly

Assertions were not weakened. Intermediate failures, later corrected:

Historical first-implementation failures on `91e80ea…` remain recorded: purchase rate `4,000,000` vs `3,000,000`; dashboard/outbox provisional; JSONRaw identity mismatch; `4500` UTF-8/JSONRaw mapping; uniqueness JSONRaw; combined C/E cash; two-workspace ID collision; H2 pending/timeout; B3 catalog baseline; unused imports. Historical HTTP partial asserts on that snapshot remain part of review `6522523371`.

Correction-cycle failures on `2f52d17…` remain recorded: `assetFromDraft` missing `currencyCode`; backup restore freeze in `bootstrapLab`; Quick Add `sealed_at` lookup; confirmation navigator; HTTP lab missing `4500`; durable identity JSON key-order; deferred-cost expense path; TX14-E refund replay timestamp; N5 lab fixture identity; reports-hub wage card fold; mixed rehydrate missing sealed snapshot. Historical residual findings on that snapshot remain part of review `6523001584`.

Residual-closure failures:

- Local backup restore of valid TX-14 froze during bootstrap hydrate before manufactured session bind. Hydrate now validates TX-14 only when authority and session are present; bound validation still freezes if bookings exist without authority.
- Local restore of wage-downgrade backup failed XOR validation because wage credit `0` is neither debit nor credit. The corruption witness removes the `4500` line and sets goods credit to `11,000,000`.
- HTTP R1a initially posted agreement outside the expected rejection. Sale agreement itself calls wage-account mapping; the test now expects agreement rejection.
- HTTP R2c return quantity comparison failed on string form of `quantityDelta`. Comparison now uses exact quantity equality.
- H2 interrupted drain froze reconstruct because keep-fulfilment remint overwrote `tx14Booking.obligationId` onto a sibling AR obligation. Keep rewrite is now native-delivery-only, pending delivery remap always rewrites the booking to the native obligation, and snapshot merge/remap aligns the booking to the unique native manufactured deliver fulfilment.
- Analyze warned on unused `priorEventObl` after remap rewrite. The unused variable was removed. Later analyze **PASS** (infos only).
- First B4/B5 regression attempt failed because concurrent HTTP tests held `sqlite3mc.dll`. Isolated rerun after HTTP completed **34 PASS**.
- Full Flutter run 1: **1388 PASS / 1 SKIP / 2 FAIL**. Failures were 30s timeouts on E2-H backup restore outstanding transit and E2-H HTTP T-A2/T-A3. Isolated reruns **PASS**.
- Full Flutter run 2: **1389 PASS / 1 SKIP / 1 FAIL**. Failure was E2-F R3 production submission UNIQUE `zar_acct_movements.movement_id`. Isolated silver file later **12 PASS**.
- Full Flutter run 3: **1385 PASS / 1 SKIP / 5 FAIL** after leftover disposable PocketBase processes in `%TEMP%\e2c5-f9-pb-*` degraded later suites. Failures were C5 F5 UNIQUE journal line, E2-H T-A2 timeout, TX-14 concurrent sale timeout, TX14-C/E timeout, and TX14-R1/R2 timeout. Residual R1a and R2a/b/c HTTP witnesses still passed in that degraded run. Leftover loopback PocketBase processes were stopped.
- Isolated C5 rerun while a full suite was running failed because `sqlite3mc.dll` was locked. Later isolated rerun **PASS**. Isolated E2-H T-A2 later **PASS**.
- Clean full Flutter after leftover PocketBase cleanup: **1390 PASS / 1 SKIP**.

---

## 8. Exact-SHA CI

Five required checks SUCCESS on residual-closure engineering SHA `bc40df5583a2baac58056dc5c9362e9e80485046` via Draft [#247](https://github.com/sepehrraeisi/ZAR/pull/247):

| Check | Check-run ID | Workflow run | Head SHA | Conclusion |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | `161328466376` | — | `bc40df5583a2baac58056dc5c9362e9e80485046` | SUCCESS |
| flutter-checks | `161328473877` | `52171822649` | `bc40df5583a2baac58056dc5c9362e9e80485046` | SUCCESS |
| pocketbase-authorization | `161328473521` | `52171822649` | `bc40df5583a2baac58056dc5c9362e9e80485046` | SUCCESS |
| secrets-scan | `161328473803` | `52171822691` | `bc40df5583a2baac58056dc5c9362e9e80485046` | SUCCESS |
| dependency-sbom | `161328473513` | `52171822691` | `bc40df5583a2baac58056dc5c9362e9e80485046` | SUCCESS |

Historical five SUCCESS checks on `2f52d17…` via Draft #246 remain recorded and are not rewritten: GitGuardian `161253962438`; flutter-checks `161253970522`; pocketbase-authorization `161253970784`; secrets-scan `161253970651`; dependency-sbom `161253970984`. Those checks did not constitute independent acceptance. Review `6523001584` remains **NOT ACCEPTED** for that snapshot.

Historical five SUCCESS checks on `91e80ea…` via Draft #245 remain recorded and are not rewritten: GitGuardian `161216704086`; flutter-checks `161216716186`; pocketbase-authorization `161216715903`; secrets-scan `161216715962`; dependency-sbom `161216716245`. Those checks did not constitute independent acceptance.

Five SUCCESS checks are evidence, not independent acceptance. A documentation pointer is not a substitute for the engineering CI pin.

---

## 9. Limitations

- TX-14 and GLD-03 remain PLANNED; this is bounded DEV evidence only.
- TX-15 and TX-16 were not implemented and remain unauthorized.
- Jewelry/silver/coin/FX wage remains deferred.
- Post-acquisition capitalization, landed cost and sealed-amount override remain deferred.
- Tax remains preview-only.
- Feature flag remains off outside isolated tests and non-release lab.
- Historical records without split components are not silently divided into goods and wage.
- Historical B4 is not given fabricated TX-14 provenance.
- Device QA was not executed.
- Production was not executed.
- Live v11 backup drain SKIP is not PASS.
- Independent implementation review of the residual-closure SHA has not been performed. Cursor cannot self-accept.
- Review `6522523371` remains **NOT ACCEPTED** for the historical `91e80ea…` snapshot.
- Review `6523001584` remains **NOT ACCEPTED** for the reviewed `2f52d17…` snapshot.

---

## 10. STOP

**STOP: E2-H — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.**  
**STOP: E2-TX-core DESIGN/SCOPE — ACCEPTED — BOUNDED STAGED DEV SCOPE ONLY.**  
**STOP: E2-TX-14 IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT CLOSURE REVIEW.**  
**STOP: E2-TX-15 / E2-TX-16 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: E3 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next authorized action: independent residual-closure review of E2-TX-14. Do not self-accept. Do not start TX-15 or TX-16. Do not merge.
