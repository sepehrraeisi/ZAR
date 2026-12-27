# E2-TX-14 — Manufactured Gold Wage / Discount / Commercial Posting Evidence (DEV)

**Package status:** **E2-TX-14 IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT REVIEW OF CONSOLIDATED CORRECTIONS.**  
**Date:** 2026-12-27 / consolidated material correction 2026-12-27  
**This document:** bounded DEV implementation evidence for manufactured unique-piece wage/discount commercial posting. It is **not** independent implementation acceptance, **not** product acceptance, and **not** a merge/production authorization.  
**Independent corrected-scope acceptance:** [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) on pointer `c2655aefa2b104d7040b5c95cb98d93bca949011` / blob `5385554b63d7e69329784cf993f23c83733765f8`.  
**Historical uncorrected-scope review:** [`6521940998`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521940998) — **NOT ACCEPTED YET** on pointer `e4036a8b8d4266438acccc2b5af0aa9452e50ddd` / blob `d59a5bb4deb1e29822aa2eccd40297dc77160a71`. Preserved; not rewritten.  
**Independent implementation review of engineering `91e80ea…`:** [`6522523371`](https://github.com/sepehrraeisi/ZAR/pull/244#pullrequestreview-6522523371) — **NOT ACCEPTED — PENDING CONSOLIDATED MATERIAL CORRECTION** on reviewed engineering `91e80ea1aabd44ac6f70ea754e5b87c874000650` / tree `3490b1051dd41178d6096f240ba39851d5aa4e8e`, evidence `5daa9af87ed181855b41432559a2ee6021ad3111`, pointer `f55b901b03bfb94e9db12ab2d4e0923fa05f3760`, docs-only honesty tip `14d5f26501e15942fc47eea30ad62164b67a0bd1`. That verdict is preserved.  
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
| Historical implementation engineering SHA | `91e80ea1aabd44ac6f70ea754e5b87c874000650` — review `6522523371` **NOT ACCEPTED** |
| Historical implementation engineering tree | `3490b1051dd41178d6096f240ba39851d5aa4e8e` |
| Historical implementation evidence SHA | `5daa9af87ed181855b41432559a2ee6021ad3111` |
| Historical implementation pointer | `f55b901b03bfb94e9db12ab2d4e0923fa05f3760` |
| Historical docs-only honesty tip | `14d5f26501e15942fc47eea30ad62164b67a0bd1` |
| Historical exact-engineering CI pin | Draft [#245](https://github.com/sepehrraeisi/ZAR/pull/245) @ `91e80ea…` — preserved |
| Correction engineering SHA | `2f52d17b63b9d7a424fe807c79e8f842b2781aeb` |
| Correction engineering tree | `43a5de9f77ec8beb9f70c9d8328863a4d552c89e` |
| Correction evidence documentation SHA | `271cd2991073892aff84262c0930568702d6967e` |
| Correction documentation pointer | `68170c78bac91350146abcc6d4f8b8a5a7034fad` — recorded by this honesty tip |
| Implementation branch | `feature/e2tx14-manufactured-wage-discount-integration` — stacked from accepted pointer `c2655ae…` |
| Draft implementation PR | [#244](https://github.com/sepehrraeisi/ZAR/pull/244) — stacked on `feature/e2h-bank-pos-check-integration`; **Draft/unmerged** |
| Correction exact-engineering CI pin (do not merge) | Draft [#246](https://github.com/sepehrraeisi/ZAR/pull/246) @ `2f52d17…`, base `feature/e2c2-exact-weight-quotation` |
| Preserved predecessor Draft | [#238](https://github.com/sepehrraeisi/ZAR/pull/238) remains Draft/unmerged at pointer `c2655ae…` |
| Preserved historical CI pins | [#239](https://github.com/sepehrraeisi/ZAR/pull/239) @ `059bd2c…`; [#240](https://github.com/sepehrraeisi/ZAR/pull/240) @ `9115f29…`; [#241](https://github.com/sepehrraeisi/ZAR/pull/241) @ `3700d93…`; [#242](https://github.com/sepehrraeisi/ZAR/pull/242) @ `3a0cb25…`; [#243](https://github.com/sepehrraeisi/ZAR/pull/243) @ `9d43c2d…`; [#245](https://github.com/sepehrraeisi/ZAR/pull/245) @ `91e80ea…` |

Workflows were not modified. Stacked Draft #244 does not by itself substitute for the exact-SHA pin. Exact-SHA check evidence for the correction engineering SHA is Draft #246. Historical pin #245 remains immutable at `91e80ea…`. Documentation-only tips are not claimed as recursive five-check pins. No merge, force-push, or production.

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
| TX14-D12 | A — workspace-safe `4500` mapping; no silent fallback | Missing/foreign/incompatible `4500` rejects related trade atomically; posting does not create a missing account |
| TX14-D13 | A — PocketBase independently validates sealed components | Client split alone is not trusted; goods/wage swap with unchanged total rejected; same snapshot ID commercial overwrite rejected |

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

`4500` mapping reuses E2-G/E2-H workspace isolation. A missing `4500` fail-closes. Compatible dormant seed activation is allowed only after identity and mapping are proven. PocketBase workspace bootstrap may seed a dormant `4500` as default CoA initialization; TX-14 agreement/posting does not create a missing account. PocketBase physical IDs are not used as global logical identity. Incompatible existing accounts are not rewritten or stolen. Mapping completion in this grant is limited to `4500`. The validated logical account is the account credited in the journal.

Sealed commercial snapshot content is immutable under the original snapshot ID when TX-14 is enabled. Exact replay of identical content is idempotent. Conflicting commercial content under the same ID rejects. A later legitimate distinct snapshot does not replace the agreement's bound snapshot. Missing component fields do not default to zero.

Returns keep the accepted TX-13 / B4 contract. Contra-revenue `4190` remains the accepted return posting convention. Manufactured goods/wage dashboards walk manufactured movement and original-return lineage; workspace `4100`/`4190` totals are not treated as manufactured-exclusive.

Quick Add confirmation binds workspace, piece identity, pricing snapshot ID, immutable commercial content and integer Toman consideration to production submission. Save does not silently substitute a later latest snapshot.

---

## 4. Changed engineering files

Historical engineering SHA `91e80ea1aabd44ac6f70ea754e5b87c874000650` remains the independently reviewed snapshot recorded as NOT ACCEPTED by `6522523371`.

Correction engineering SHA `2f52d17b63b9d7a424fe807c79e8f842b2781aeb` changed:

- `lib/app_core.dart`
- `lib/application/accounting/zar_application_accounting.dart`
- `lib/application/accounting/zar_manufactured_quick_add_submission.dart`
- `lib/data/local/zar_accounting_sqlite_io.dart`
- `lib/domain/accounting/reporting/zar_manufactured_reports.dart`
- `lib/domain/accounting/zar_accounting_ledger_store.dart`
- `lib/domain/accounting/zar_manufactured_tx14_posting.dart`
- `lib/domain/accounting/zar_manufactured_tx14_reconstruct.dart`
- `lib/domain/accounting/zar_post_accounting_event.dart`
- `lib/features/editors/confirmed_quick_add_sheet.dart`
- `lib/repository_phase_a2_app_v2.dart`
- `server/pb_hooks/zar_accounting.js`
- `server/pb_hooks/zar_accounting_manufactured.js`
- `server/pb_hooks/zar_accounting_tx14.js`
- `server/pb_hooks/zar_bootstrap.js`
- `test/accounting/zar_e2tx14_wage_discount_test.dart`
- `test/accounting/zar_e2tx14_wage_discount_http_test.dart`
- `test/accounting/zar_e2tx14_quick_add_confirmation_test.dart`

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

Durable identity comparison includes events, journals, journal lines, movements, obligations, SID, snapshot lineage and accounts where the rejection itself did not require a lab fixture account mutation.

Device QA: **NOT EXECUTED**.  
Production: **NOT EXECUTED**.

---

## 7. Test commands and results

Classifications on correction engineering SHA `2f52d17b63b9d7a424fe807c79e8f842b2781aeb`:

1. `flutter analyze --no-fatal-infos` — **PASS** exit 0; 29 pre-existing infos; no errors/warnings.
2. Focused local TX-14: `flutter test test/accounting/zar_e2tx14_wage_discount_test.dart test/accounting/zar_e2tx14_quick_add_confirmation_test.dart` — **18 PASS** (17 local + 1 confirmation).
3. Disposable PocketBase HTTP TX-14 + recovery with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_B5_REQUIRE_SYNC=1`: **14 PASS** (9 HTTP + 5 recovery) on the correction tree before commit; later full Flutter reran the same files **PASS**.
4. Accepted B1–B5 manufactured regressions on the correction tree before the later oracle-only test strengthening: **102 PASS**. Jewelry HTTP recovery that asserts jewelry returns do not post `4500` remained **PASS** in the full Flutter suite.
5. Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_POCKETBASE` set, `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE=build/e1-c5/snapshots/E-p5-report.json`: **1380 PASS / 1 SKIP**. The SKIP is not PASS.
   - Live disposable PocketBase snapshot import **ran and PASS** in this suite.
   - SKIP live v11 backup drain: `Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain` — **SKIP**, not PASS.
6. Device QA: **NOT EXECUTED**. No live production tests were executed.

### Intermediate failures recorded honestly

Assertions were not weakened. Intermediate failures, later corrected:

Historical first-implementation failures on `91e80ea…` remain recorded: purchase rate `4,000,000` vs `3,000,000`; dashboard/outbox provisional; JSONRaw identity mismatch; `4500` UTF-8/JSONRaw mapping; uniqueness JSONRaw; combined C/E cash; two-workspace ID collision; H2 pending/timeout; B3 catalog baseline; unused imports. Historical HTTP partial asserts on that snapshot remain part of review `6522523371`.

Correction-cycle failures:

- First analyze: `assetFromDraft` missing `currencyCode`. Fixed with `currencyCode: null`. Later analyze **PASS** (infos only).
- Local backup restore of component-only corruption froze in `bootstrapLab`, not only `rehydrateFromSqlite`. Test now expects throw around both.
- Quick Add latest-snapshot lookup used `sealed_at`; pricing table has `captured_at`. Lookup corrected.
- Confirmation widget originally popped the root navigator and inserted the sell snapshot before purchase confirmation. Test now uses a nested navigator and inserts the sell snapshot after purchase.
- HTTP TX-14 sales failed after fail-closed mapping because the PocketBase lab had no `4500` row. Compatible dormant `4500` is now seeded at workspace bootstrap as CoA initialization; posting still fail-closes if the account is later deleted.
- HTTP durable identity mismatch after missing-account reject was JSON key-order only. Identity comparison is now canonicalized.
- HTTP N2 expense with `workshopCostToman` previously posted as ordinary expense. TX-14 deferred-cost reject now runs on that path.
- HTTP TX14-E refund replay used a different timestamp from the original refund. Replay now uses the same timestamp.
- HTTP TX14-B durable identity after N5 failed because the lab fixture itself inserted an incompatible `4500`. Identity is now compared after the fixture insert and after the rejected post.
- Confirmation reports-hub wage card was below the fold. Test now scrolls to the rendered cards.
- HTTP mixed rehydrate froze because the sealed snapshot was not restored locally. The mixed HTTP witness now inserts the sealed snapshot before reconstruct.

---

## 8. Exact-SHA CI

Five required checks SUCCESS on correction engineering SHA `2f52d17b63b9d7a424fe807c79e8f842b2781aeb` via Draft [#246](https://github.com/sepehrraeisi/ZAR/pull/246):

| Check | Check-run ID | Workflow run | Head SHA | Conclusion |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | `161253962438` | — | `2f52d17b63b9d7a424fe807c79e8f842b2781aeb` | SUCCESS |
| flutter-checks | `161253970522` | `52148589002` | `2f52d17b63b9d7a424fe807c79e8f842b2781aeb` | SUCCESS |
| pocketbase-authorization | `161253970784` | `52148589002` | `2f52d17b63b9d7a424fe807c79e8f842b2781aeb` | SUCCESS |
| secrets-scan | `161253970651` | `52148588994` | `2f52d17b63b9d7a424fe807c79e8f842b2781aeb` | SUCCESS |
| dependency-sbom | `161253970984` | `52148588994` | `2f52d17b63b9d7a424fe807c79e8f842b2781aeb` | SUCCESS |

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
- Zero-wage TX-14 sale with a stripped memo is indistinguishable from accepted B4 labour=`0` one-amount posting; that boundary is not fabricated.
- Manufactured return lineage still corroborates original event from journal memo `returnOf=`.
- Device QA was not executed.
- Production was not executed.
- Live v11 backup drain SKIP is not PASS.
- Independent implementation review of the correction SHA has not been performed. Cursor cannot self-accept.
- Review `6522523371` remains **NOT ACCEPTED** for the historical `91e80ea…` snapshot.

---

## 10. STOP

**STOP: E2-H — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.**  
**STOP: E2-TX-core DESIGN/SCOPE — ACCEPTED — BOUNDED STAGED DEV SCOPE ONLY.**  
**STOP: E2-TX-14 IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT REVIEW OF CONSOLIDATED CORRECTIONS.**  
**STOP: E2-TX-15 / E2-TX-16 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: E3 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next authorized action: independent review of the consolidated E2-TX-14 corrections. Do not self-accept. Do not start TX-15 or TX-16. Do not merge.
