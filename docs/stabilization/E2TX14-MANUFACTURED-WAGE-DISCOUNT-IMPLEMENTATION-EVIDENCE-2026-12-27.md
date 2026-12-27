# E2-TX-14 — Manufactured Gold Wage / Discount / Commercial Posting Evidence (DEV)

**Package status:** **E2-TX-14 IMPLEMENTATION — OWNER-AUTHORIZED IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**  
**Date:** 2026-12-27  
**This document:** bounded DEV implementation evidence for manufactured unique-piece wage/discount commercial posting. It is **not** independent implementation acceptance, **not** product acceptance, and **not** a merge/production authorization.  
**Independent corrected-scope acceptance:** [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) on pointer `c2655aefa2b104d7040b5c95cb98d93bca949011` / blob `5385554b63d7e69329784cf993f23c83733765f8`.  
**Historical uncorrected-scope review:** [`6521940998`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521940998) — **NOT ACCEPTED YET** on pointer `e4036a8b8d4266438acccc2b5af0aa9452e50ddd` / blob `d59a5bb4deb1e29822aa2eccd40297dc77160a71`. Preserved; not rewritten.  
**Scope correction recording SHA:** `63b643f584700025dae9bf8e6a5286ed23d9c959`.  
**Accepted scope document:** `docs/stabilization/E2TX-CORE-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-27.md`.  
**Owner authorization:** TX14-D1 through TX14-D13 approved with selections **B, A, A, A, C, A, A, A, B, A, A, A, A** and approved deferrals; integrated bounded DEV implementation of **E2-TX-14 only**.  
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
| Accepted E2-H engineering | `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c` — tree `443f860880f4885016d2540be582b28bfce041e7` |
| Requirements registry blob | `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` — 153 unique IDs |
| Implementation engineering SHA | `91e80ea1aabd44ac6f70ea754e5b87c874000650` |
| Implementation engineering tree | `3490b1051dd41178d6096f240ba39851d5aa4e8e` |
| Implementation branch | `feature/e2tx14-manufactured-wage-discount-integration` — stacked from accepted pointer `c2655ae…` |
| Draft implementation PR | [#244](https://github.com/sepehrraeisi/ZAR/pull/244) — stacked on `feature/e2h-bank-pos-check-integration`; **Draft/unmerged** |
| Exact-engineering CI pin (do not merge) | Draft [#245](https://github.com/sepehrraeisi/ZAR/pull/245) @ `91e80ea…`, base `feature/e2c2-exact-weight-quotation` |
| Preserved predecessor Draft | [#238](https://github.com/sepehrraeisi/ZAR/pull/238) remains Draft/unmerged at pointer `c2655ae…` |
| Preserved historical CI pins | [#239](https://github.com/sepehrraeisi/ZAR/pull/239) @ `059bd2c…`; [#240](https://github.com/sepehrraeisi/ZAR/pull/240) @ `9115f29…`; [#241](https://github.com/sepehrraeisi/ZAR/pull/241) @ `3700d93…`; [#242](https://github.com/sepehrraeisi/ZAR/pull/242) @ `3a0cb25…`; [#243](https://github.com/sepehrraeisi/ZAR/pull/243) @ `9d43c2d…` |

Workflows were not modified. Stacked Draft #244 does not by itself substitute for the exact-SHA pin. Exact-SHA check evidence for the engineering SHA is Draft #245. Historical pins #239–#243 remain immutable. Documentation-only tips are not claimed as recursive five-check pins. No merge, force-push, or production.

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
| TX14-D12 | A — workspace-safe `4500` mapping; no silent fallback | Missing/foreign/incompatible `4500` rejects related trade atomically |
| TX14-D13 | A — PocketBase independently validates sealed components | Client split alone is not trusted; goods/wage swap with unchanged total rejected |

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

`4500` mapping reuses E2-G/E2-H workspace isolation. Seed existence is not authorization. PocketBase physical IDs are not used as global logical identity. Incompatible existing accounts are not rewritten or stolen. Mapping completion in this grant is limited to `4500`.

Returns keep the accepted TX-13 / B4 contract. Contra-revenue `4190` remains the accepted return posting convention. Net goods/wage dashboards allocate `4190` using original TX-14 sale journal lineage so oracles can show net goods/wage `0` without changing posting policy.

---

## 4. Changed engineering files

Engineering SHA `91e80ea1aabd44ac6f70ea754e5b87c874000650` changed:

- `lib/data/local/zar_accounting_sqlite_io.dart`
- `lib/data/local/zar_persistent_accounting_repository_impl.dart`
- `lib/domain/accounting/reporting/zar_manufactured_reports.dart`
- `lib/domain/accounting/zar_account_role_map.dart`
- `lib/domain/accounting/zar_accounting.dart`
- `lib/domain/accounting/zar_accounting_feature_flags.dart`
- `lib/domain/accounting/zar_accounting_ledger_store.dart`
- `lib/domain/accounting/zar_accounting_types.dart`
- `lib/domain/accounting/zar_correction_posting.dart`
- `lib/domain/accounting/zar_manufactured_purchase_binding.dart`
- `lib/domain/accounting/zar_manufactured_sale_binding.dart`
- `lib/domain/accounting/zar_manufactured_tx14_posting.dart`
- `lib/domain/accounting/zar_manufactured_tx14_reconstruct.dart`
- `lib/domain/accounting/zar_post_accounting_event.dart`
- `lib/features/editors/confirmed_quick_add_sheet.dart`
- `lib/features/reports/financial_reports_hub_screen.dart`
- `lib/main.dart`
- `lib/repository_phase_a2_app_v2.dart`
- `server/pb_hooks/zar_accounting.js`
- `server/pb_hooks/zar_accounting_corrections.js`
- `server/pb_hooks/zar_accounting_manufactured.js`
- `server/pb_hooks/zar_accounting_tx14.js`
- `test/accounting/zar_e2b3_manufactured_purchase_test.dart`
- `test/accounting/zar_e2c5_disposable_pocketbase.dart`
- `test/accounting/zar_e2tx14_wage_discount_test.dart`
- `test/accounting/zar_e2tx14_wage_discount_http_test.dart`
- `test/accounting/zar_e2tx14_wage_discount_http_recovery_test.dart`

---

## 5. Numerical oracles

Independent expected results are those in the accepted corrected scope / owner mission. Observed results below are from executable tests, not from rewriting expected numbers.

### TX14-A — sale with wage, markup and discount

Opening cash `100,000,000`. Acquire and pay P1 at SID `12,000,000`; cash `88,000,000`. Snapshot: material `10,000,000`; nonMetal `0`; labour `1,500,000`; markup `500,000`; discount `1,000,000`. goodsGross `10,500,000`; goodsNet `9,500,000`; agreed `11,000,000`.

| Step | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| Sale agreement | No revenue/COGS | Observed match | Observed match: `4100`/`4500` remain `0` |
| Delivery | AR `11,000,000`; `4100` `9,500,000`; `4500` `1,500,000`; COGS `12,000,000`; remaining carrying `0`; managerial margin `−1,000,000`; cash `88,000,000` | Observed match | Partial: observed `4100` `9,500,000`, `4500` `1,500,000`, cash `88,000,000`. HTTP did **not** independently assert AR, COGS, remaining carrying, or managerial margin |
| Full collection | cash `99,000,000`; AR `0`; no second revenue/COGS | Observed match | Partial: cash `99,000,000`; `4100`/`4500` unchanged. HTTP did **not** independently assert AR `0` |
| Cutoff before/after delivery and collection | Agreement posts nothing; delivery recognizes once; collection does not re-recognize | Observed match via `asOf` dashboard and journal asserts | Partial: agreement/delivery/collection journal asserts; dedicated HTTP `asOf` cutoff query **NOT EXECUTED** |

### TX14-B — purchase discount

Opening cash `100,000,000`. Purchase `12,000,000`; discount `1,000,000`; agreed `11,000,000`.

| Step | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| Unpaid receive | inventory/SID/AP `11,000,000`; cash `100,000,000` | Observed match | Partial: cash `100,000,000`; sales/wage `0`. HTTP did **not** independently assert inventory/SID/AP `11,000,000` |
| Payment | AP `0`; cash `89,000,000` | Observed match | **NOT EXECUTED** as a dedicated HTTP TX14-B payment assert |
| Sales/wage revenue | `0` | Observed match | Observed match |

### TX14-C — return before collection

After TX14-A delivery, full return of P1: owned P1; SID `12,000,000`; AR `0`; net goods/wage/COGS `0`; cash `88,000,000`. Cash unchanged.

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| Full return before collection | Piece/SID restored; AR `0`; net revenue/COGS `0`; cash `88,000,000` | Observed match | Partial: cash `88,000,000`; contra-revenue `4190` `−11,000,000`. HTTP did **not** independently assert SID restore, AR `0`, or net goods/wage dashboard `0` |

### TX14-E — return after collection, then independent refund

After TX14-A collection: cash `99,000,000`; AR `0`. Return: SID `12,000,000`; net goods/wage/COGS `0`; refund liability `11,000,000`; cash `99,000,000`. Independent refund: cash `88,000,000`; liability `0`; no extra revenue/COGS.

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| Return after collection | Refund liability `11,000,000`; cash unchanged | Observed match | Partial: independent lab; cash remains `99,000,000` and a recognized payable exists. HTTP did **not** independently assert liability amount `11,000,000` or net goods/wage/COGS `0` |
| Independent refund | cash `88,000,000`; liability `0` | Observed match | Partial: cash `88,000,000` after payable payment. HTTP did **not** independently assert liability closed |

### Negative oracles

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| TX14-N1 sealed `11,000,000` posted `10,000,000` | Atomic reject; no durable effect | Observed match | Observed match |
| TX14-N2 post-acquisition `800,000` capitalize | Reject; SID unchanged | Observed match | **NOT EXECUTED** as a dedicated HTTP case; Dart reject path is the local witness |
| TX14-N3 tax-inclusive `12,100,000` | Reject; no tax liability | Observed match | **NOT EXECUTED** as a dedicated HTTP case; Dart reject path is the local witness |
| TX14-N4 Case 1 discount `11,000,000` agreed `1,000,000` | Reject; goodsNet negative forbidden | Observed match | **NOT EXECUTED** as a dedicated HTTP case |
| TX14-N4 Case 2 discount `10,500,000`; goodsNet `0`; labour `1,500,000`; agreed `1,500,000` | Accept; zero goods revenue; positive wage | Observed match | **NOT EXECUTED** as a dedicated HTTP case |
| TX14-N4 Case 3 discount `10,500,001` | Reject | Observed match | **NOT EXECUTED** as a dedicated HTTP case |
| TX14-N4 Case 4 agreed `<= 0` | Reject | Observed match | **NOT EXECUTED** as a dedicated HTTP case |
| TX14-N5 missing/foreign/incompatible `4500` | Atomic reject; no `4100` fallback; SID/balances unchanged | Observed match on incompatible mapping | Observed match |
| TX14-N6 client labour `1,500,000` vs sealed `1,000,000` | PocketBase reject | Local reconstruct freeze | Observed match |
| TX14-N6 goods/wage swap with unchanged total | Reject even if AR/total/balance/quantity unchanged | Observed match | Observed match; corruption inject `4100` `10,000,000` / `4500` `1,000,000` |

---

## 6. Product-path, HTTP, concurrency and recovery evidence

Product-path evidence uses canonical Quick Add / `ZarFinancialCommands.postQuickAdd` and production Home/Cashbox/Person/Reports readers. Manufactured confirmation lists goods, wage, markup, discount and agreed amount from the authorized sealed snapshot. Confirmed components reach the writer. Existing B2 wage modes `none` / `fixed` / `weight` / `percent` posted from sealed snapshots. Simple/Professional dashboard amounts for goods and wage matched at the query layer. Restricted denied reader did not receive the manufactured dashboard. Reports hub cards `درآمد کالای مصنوعات` and `درآمد اجرت` are wired to the same dashboard fields; dedicated widget render of those cards was **NOT EXECUTED**. Wage income is labeled separately from managerial/gross profit. Professional UI was not redesigned. GATE-06 remains OPEN.

Workspace coverage:
- Isolated TX-14 labs posted unique-piece manufactured sales without mixed-capability configuration.
- The Quick Add product-path test enabled mixed capabilities (`manufacturedGold` + `meltedGold`) and posted the sealed manufactured sale.
- Dedicated HTTP mixed-capability configuration: **NOT EXECUTED**. HTTP two-workspace isolation was executed on manufactured TX-14 labs.

Disposable PocketBase HTTP evidence, with required lab flags on:

- TX14-A/B/C/E oracles
- N1/N5/N6 fail-closed
- same unique-piece concurrent sale: one valid post; conflicting attempt atomic reject; independent piece sale may continue
- two workspaces on one PocketBase with independent `4500` mapping and distinct identities
- goods/wage swap corruption freeze after cloud pull; valid snapshot captured before inject
- drain remap keeps `4100`/`4500` split; exact replay
- lost acknowledgement after collection
- H2 distinct checkpoints recover compound sale delivery without extra wage
- backup restore after TX-14 cloud pull keeps wage lineage
- unauthorized / foreign workspace fail-closed

Durable identity comparison includes events, journals, journal lines, movements, obligations, fulfilments, SID, snapshot lineage and audit. Reject/freeze left no half-applied effect.

Device QA: **NOT EXECUTED**.  
Production: **NOT EXECUTED**.

---

## 7. Test commands and results

Classifications on engineering SHA `91e80ea1aabd44ac6f70ea754e5b87c874000650`:

1. `flutter analyze --no-fatal-infos` — **PASS** exit 0; 29 pre-existing infos; no errors/warnings.
2. Focused local TX-14: `flutter test test/accounting/zar_e2tx14_wage_discount_test.dart` — **11 PASS** on the engineering SHA.
3. Disposable PocketBase HTTP TX-14 + recovery with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_B5_REQUIRE_SYNC=1`: **10 PASS** on the engineering SHA.
4. Accepted B2/B3/B4/B5 / TX-13 / ACC-22/23/24 regressions executed on the same engineering tree before commit: B3–B5 **54 PASS**; C–H / B2 / C3 / C4 local **226 PASS**; manufactured PocketBase failclosed/support/parity **PASS** with TX-14 off.
5. Required C5/B5 labs generated successfully: E1-C5 sync **PASS**; corruption **13/13**; B5 sync lab **PASS**; shared parity **PASS**; semantic negatives **PASS**; B5-R3 parity matched **13**.
6. Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_POCKETBASE` set, `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE=build/e1-c5/snapshots/E-p5-report.json`: **1369 PASS / 1 SKIP**. The SKIP is not PASS.
   - Live disposable PocketBase snapshot import **ran and PASS** in this suite.
   - SKIP live v11 backup drain: `Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain` — **SKIP**, not PASS.
7. Device QA: **NOT EXECUTED**. No live production tests were executed.

### Intermediate failures recorded honestly

Assertions were not weakened. Intermediate failures, later corrected:

- First local TX-14 run: acquire rejected because purchase rate `4,000,000` with N=`4.000` produced material `16,000,000`, not SID `12,000,000`. Local purchase snapshot rate corrected to `3,000,000`.
- Second local TX-14 run: journals/4100/4500 already matched; dashboard wage/gross profit appeared `0` because `enqueueOutbox: true` left events provisional. Tests now post with `enqueueOutbox: false`. Rerun **11 PASS**.
- First HTTP suite: **FAIL** `Pricing snapshot identity mismatch` because PocketBase JSONRaw was not parsed. `zarTx14Plain` now parses JSON/JSONRaw.
- After identity fix: delivery rejected `4500` as incompatible because JSONRaw UTF-8 bytes were Latin-1-decoded (`fromCharCode`). UTF-8 decode restored. TX14-A then **PASS**.
- Concurrent sale initially allowed two posts because obligation JSONRaw was not plain-parsed. Uniqueness now uses `zarManufacturedPlainData` and is TX-14 gated.
- Combined TX14-C then TX14-E in one lab made cash `87,000,000` instead of independent `99,000,000`. TX14-E moved to a fresh lab.
- Two-workspace HTTP **FAIL** `403 Record belongs to another workspace` from colliding cashbox/person IDs. Second workspace now uses `main-ws2` / `sup-ws2` / `cust-ws2`.
- Corruption freeze originally fetched the “valid” snapshot after inject. Valid snapshot is now captured before inject.
- First H2 recovery **FAIL** `pending==0` because inject ran after agreement already remapped. H2 now drains compound agreement+delivery, then injects. A later H2 run timed out at 30s; timeout increased to 8 minutes. H2 then **PASS**.
- B3 regression **FAIL** after backup began dumping `mgoldCatalog`: tax-preview piece `pTax` was sealed after the durable baseline. Seal moved before baseline. B3–B5 rerun **PASS**.
- First `flutter analyze` **FAIL** unused imports in TX-14 posting/reconstruct. Imports removed. Later analyze **PASS** (infos only).

---

## 8. Exact-SHA CI

Five required checks SUCCESS on engineering SHA `91e80ea1aabd44ac6f70ea754e5b87c874000650` via Draft [#245](https://github.com/sepehrraeisi/ZAR/pull/245):

| Check | Check-run ID | Workflow run | Head SHA | Conclusion |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | `161216704086` | — | `91e80ea1aabd44ac6f70ea754e5b87c874000650` | SUCCESS |
| flutter-checks | `161216716186` | `52136963757` | `91e80ea1aabd44ac6f70ea754e5b87c874000650` | SUCCESS |
| pocketbase-authorization | `161216715903` | `52136963757` | `91e80ea1aabd44ac6f70ea754e5b87c874000650` | SUCCESS |
| secrets-scan | `161216715962` | `52136963770` | `91e80ea1aabd44ac6f70ea754e5b87c874000650` | SUCCESS |
| dependency-sbom | `161216716245` | `52136963770` | `91e80ea1aabd44ac6f70ea754e5b87c874000650` | SUCCESS |

Five SUCCESS checks are evidence, not independent acceptance. A documentation pointer is not a substitute for the engineering CI pin. Evidence documentation SHA `5daa9af87ed181855b41432559a2ee6021ad3111` is recorded by documentation pointer `f55b901b03bfb94e9db12ab2d4e0923fa05f3760` and is not a recursive CI pin. Later docs-only honesty corrections of HTTP observation scope do not move the engineering SHA or CI pin.

---

## 9. Limitations

- TX-14 and GLD-03 remain PLANNED; this is bounded DEV evidence only.
- TX-15 and TX-16 were not implemented and remain unauthorized.
- Jewelry/silver/coin/FX wage remains deferred.
- Post-acquisition capitalization, landed cost and sealed-amount override remain deferred.
- Tax remains preview-only.
- Feature flag remains off outside isolated tests and non-release lab.
- Historical records without split components are not silently divided into goods and wage.
- Device QA was not executed.
- Production was not executed.
- Live v11 backup drain SKIP is not PASS.
- HTTP dedicated N2/N3/N4 cases were not executed.
- Some HTTP oracle fields were only partially asserted; local Dart remains the full numerical witness for those fields.
- Dedicated HTTP mixed-capability configuration was not executed.
- Dedicated reports-hub widget render was not executed.
- Independent implementation review has not been performed. Cursor cannot self-accept.

---

## 10. STOP

**STOP: E2-H — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.**  
**STOP: E2-TX-core DESIGN/SCOPE — ACCEPTED — BOUNDED STAGED DEV SCOPE ONLY.**  
**STOP: E2-TX-14 IMPLEMENTATION — OWNER-AUTHORIZED IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**  
**STOP: E2-TX-15 / E2-TX-16 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: E3 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next authorized action: independent E2-TX-14 DEV-scope implementation review. Do not self-accept. Do not start TX-15 or TX-16. Do not merge.
