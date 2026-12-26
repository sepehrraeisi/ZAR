# E2-G — Unique-Piece Jewelry Five-Path Integration (DEV)

**Package status:** **E2-G IMPLEMENTATION — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**Date:** 2026-12-26  
**This document:** consolidated implementation evidence for the authorized bounded unique-piece jewelry DEV package, including the G-R1–G-R6 material correction, the G-R1a/G-R3a/G-R5a residual correction, the G-R3b/G-R5b final-narrow residual correction, and independent bounded DEV acceptance `6516278225`. It is **not** product acceptance and **not** a merge/production authorization.  
**Historical engineering (NOT ACCEPTED):** `e9632da36f595e8d955f14c5e5bb932bff3ac14e` / tree `c1eb3b2c9e4f0583dabad53132aa6eccb83a9921`. Historical evidence `0953b9094a6f7366a58bfe92fb5a83bb37535e4f`. Historical pointer `875cf4422cca481180ceb956eeffedb5520ac2b3`. Historical CI pin Draft [#234](https://github.com/sepehrraeisi/ZAR/pull/234) remains immutable at `e9632da…`.  
**Independent implementation review:** [`6515172019`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6515172019) — **NOT ACCEPTED — MATERIAL CORRECTIONS REQUIRED.** Historical review outcome is preserved and not rewritten.  
**Corrected engineering (NOT ACCEPTED):** `4df3f697cf6174b08d86358d71664233e9aa7e3e` / tree `b4c080686aa906f95339e1b55ccb4549e558e038`. Correction CI pin Draft [#235](https://github.com/sepehrraeisi/ZAR/pull/235) remains immutable at `4df3f69…`. Independent residual review [`6515646826`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6515646826) — **NOT ACCEPTED — MATERIAL RESIDUAL CORRECTIONS REQUIRED** on pointer `7b37b4e43d65ace985cfa5d584965a970eb985cb`.
**Residual engineering (NOT ACCEPTED):** `cf16962df99108f77968aadbe2e4462f455a4769` / tree `a4c3b9caa144f92f4cea1884cc3a4fa6575aa08c`. Residual CI pin Draft [#236](https://github.com/sepehrraeisi/ZAR/pull/236) remains immutable at `cf16962…`. Independent residual review [`6515976495`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6515976495) found residual engineering **NOT ACCEPTED** on pointer `b6634625c1c91908e3309f4bf17a52d9d690b30a`.
**Accepted engineering:** `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` / tree `1479814da3224ef7e1bd498dc958dfa08191093b`. Independent acceptance [`6516278225`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6516278225). Accepted CI pin Draft [#237](https://github.com/sepehrraeisi/ZAR/pull/237).  
**Independent corrected-scope acceptance:** [`6514581153`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514581153) — **E2-G — INDEPENDENT CORRECTED DESIGN/SCOPE REVIEW — ACCEPTED (BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY).** Reviewed pointer `241229529eede09a17bb8e3693ee225d2ca5495a`. Accepted scope blob `4f467fe21cf6812d28ef207e465dda18d433ee63`.  
**Historical uncorrected-scope review:** [`6514524062`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514524062) — **NOT ACCEPTED YET.** Preserved; not rewritten.  
**Explicit owner policy approval and implementation authorization:** relayed in the 2026-12-26 owner mission. Owner statement: «سیاست پیشنهادی حسابداری جواهرات D1 تا D16 با تعویق D11-alt را مطابق دامنه اصلاح‌شده E2-G روی pointer 241229529eede09a17bb8e3693ee225d2ca5495a و بازبینی مستقل 6514581153 تأیید می‌کنم و مجوز پیاده‌سازی یکپارچه E2-G در دامنه محدود DEV را صادر می‌کنم.» This supersedes the previous implementation-not-authorized hold exclusively for the approved bounded DEV scope.  
**Authoritative implementation contract:** `docs/stabilization/E2G-JEWELRY-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-26.md`  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **JWL-01**, **JWL-02**, **JWL-03**, **JWL-04**.  
**Coordination / preservation:** **ACC-03/05/12/13/14/15/16/17**, **ACC-22/23/24**, **TX-01…09**, **RPT-09**, **CAP-05**, **PRD-03/04/05/07/09**, **MIX-01**.  
**Remain product-incomplete / open:** **JWL-01** stays DESIGN. **JWL-02**, **JWL-03**, **JWL-04** remain PLANNED. This package does **not** change those statuses. **TX-14** remains PLANNED. **TX-16** remains PLANNED. **SLV-01** DESIGN; **SLV-02** PARTIAL; **SLV-03** PLANNED. **COIN-01** DESIGN; **COIN-02** PARTIAL; **COIN-03** PLANNED; **COIN-04** BASELINE. **FX-01/02/03** PARTIAL. **FX-04 / ACC-20/21** open. **GLD-01…04** product-incomplete. **RPT-14**, **GATE-05** product, **GATE-06**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

**Bounded implementation label:** **unique jewelry-piece catalog**. Fungible jewelry SKU lots, wage/TX-14 posting, formal valuation, photo pipelines, consigned sale/commission/custody-to-ownership conversion, successful zero-cost jewelry acquisition, and deferred silver artifacts/bullion are **not** included.

---

## 1. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Accepted E2-F engineering (preserved) | `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260` — tree `81e83dc0160eb7bd14bcef11d139ae94a6dce24f`; review `6514459116` |
| E2-F reviewed evidence | `6a7614438f99613ab3bb1b437b3f3aa1c60b1231` |
| E2-F reviewed pointer | `d0eab4dcba332e8fa8440732d666ed95e2053c22` |
| Uncorrected E2-G scope pointer | `5f271c7a987b2489d3a8de73daa78908eea8b145` — review `6514524062` **NOT ACCEPTED YET**; blob `d2cd289eec8bf5b6b9c0b2a0483116e7d1428834` |
| Corrected-scope recording SHA | `2ed2d050913ddded367de0c930230541d4a95d47` |
| Independently accepted scope pointer / implementation base | `241229529eede09a17bb8e3693ee225d2ca5495a` — blob `4f467fe21cf6812d28ef207e465dda18d433ee63` |
| Independent corrected-scope acceptance | [`6514581153`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514581153) |
| Requirements registry blob | `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` — 153 unique IDs |
| Implementation engineering SHA | `e9632da36f595e8d955f14c5e5bb932bff3ac14e` |
| Implementation engineering tree | `c1eb3b2c9e4f0583dabad53132aa6eccb83a9921` |
| Implementation branch | `feature/e2g-jewelry-fivepath-integration` — stacked from accepted scope pointer `2412295…` on top of E2-F branch history |
| Draft implementation PR | [#233](https://github.com/sepehrraeisi/ZAR/pull/233) — stacked on `feature/e2f-silver-fivepath-integration`; **Draft/unmerged** |
| Exact-engineering CI pin (do not merge) | Draft [#234](https://github.com/sepehrraeisi/ZAR/pull/234) @ `e9632da…`, base `feature/e2c2-exact-weight-quotation` |
| Preserved E2-F Draft | [#228](https://github.com/sepehrraeisi/ZAR/pull/228) remains Draft at accepted E2-G scope pointer `2412295…` |
| Preserved historical CI pins | [#229](https://github.com/sepehrraeisi/ZAR/pull/229) @ `63ee521…`; [#230](https://github.com/sepehrraeisi/ZAR/pull/230) @ `3b307d8…`; [#231](https://github.com/sepehrraeisi/ZAR/pull/231) @ `f283552…`; [#232](https://github.com/sepehrraeisi/ZAR/pull/232) @ `fd3ca02…` |

Workflows were not modified. Stacked Draft #233 does not trigger Phase A2 / Supply Chain. Exact-SHA check evidence is Draft #234. Documentation-only tips are not claimed as recursive five-check pins. No merge, force-push, or production.

**Not:** product acceptance, commercial compliance, specialist accountant approval, merge, production, TX-14, TX-16, successful zero-cost origin, historical `1400` repair, RPT-14 pages, or GATE-06 design acceptance.

---

## 2. Owner-approved bounded DEV policy

| Policy | Approved decision | Implementation |
| --- | --- | --- |
| D1 identity | `jewelry:piece:<pieceId>` | `ZarAssetIdentity` jewelry prefix; malformed `jewelry:*` fail-closed; never default to gold/silver/coin/FX/`mgold` |
| D2 quantity | Exactly 1 | `ZarJewelryQuantity` / posting validation reject 0.5 |
| D3 attributes | Separate metal grams and stone carats; fineness is a piece attribute | Catalog fields `metalNetGrams`, `stoneCarats`, `metalFineness`; no sum; no carat-to-gram conversion |
| D4 catalog | Workspace unique piece; one active physical instance | `ZarJewelryCatalog`; serial/certificate trim, collapse whitespace, case-insensitive uniqueness |
| D5 SID | Actual piece acquisition cost | Existing cost-layer machinery keyed by unique jewelry identity; no averaging |
| D6 cost | One positive integer Toman cost | `_requirePositiveToman`; production save requires agreed integer Toman |
| D7 inventory GL | `1430` «موجودی جواهر» | `inventoryJewelry`; compatible provision; conflict fail-closed; no jewelry posting to 1400/1410/1420 |
| D8 sales GL | `4600` «فروش جواهر» | `revenueJewelry`; no fallback to 4100/4400/4500; shared 5000/4190 |
| D9 custody | Bounded receive/return of exact consigned piece | Unique-piece custody branch; consigned sale rejected |
| D10 returns | Original linked full returns; cash only on later settlement | Correction writer restores/removes original piece and original SID cost |
| D11 positive cost | Missing/null/unsupported zero fail closed; D11-alt deferred | Positive proven cost required; zero-cost return hold preserved |
| D12 market | Display-only | Quote does not rewrite journals/carrying/COGS/margin; missing quote unavailable |
| D13 margin | Managerial only | Net recognized sale consideration minus original allocated piece cost |
| D14 historical 1400 | Hold; no migration | `historicalJewelryCarryingOnGoldUnproven`; silver/coin holds preserved |
| D15 deferrals | TX-14/16, photos, SKU lots, reacquisition, consigned sale, valuation | Not implemented |
| D16 readiness | Remain non-ready | `ZarFeatureRegistry` jewelry stays `roadmap`; DEV posting flag default false |

---

## 3. Architecture reuse and additions

One canonical ledger, one writer (`ZarPostAccountingEvent` / correction writer), one `ZarReportingEngine`. SQLite remains local financial authority. PocketBase remains the authoritative server counterpart. Existing outbox/idempotency, maker/checker, permission, and workspace boundaries remain authoritative. Integer Toman is preserved.

Reused: cost-layer / SID machinery, original-cost return writer, 1600/2200 advances, outbox remap, H2 debug checkpoints, expected-cost POST guard, R4b opt-in HTTP capture.

Added, without a second jewelry ledger or SID engine:

- `lib/domain/accounting/zar_jewelry_piece.dart`
- `lib/application/accounting/zar_jewelry_five_path_queries.dart`
- `lib/application/accounting/zar_jewelry_production_consumers.dart`
- `lib/application/accounting/zar_jewelry_quick_add_submission.dart`

Canonical identity, quantity, GL roles, posting, returns, SQLite hydrate/backup validators, PocketBase jewelry SID/custody/mapping, and production Home/Cashbox/Person/Buy/Sell/Reports consumers were extended on existing files.

Engineering file inventory at `e9632da…` (49 paths):

- Modified: `lib/app_core.dart`; application projectors/commands; `lib/data/local/zar_accounting_sqlite_io.dart`; `lib/data/local/zar_local_repository.dart`; `lib/data/pocketbase/zar_cloud_offline_repository.dart`; `lib/data/firestore/zar_firestore_mapper.dart`; accounting identity/GL/posting/correction/Quick Add bridge; industry eligibility; domain amount models; confirmed Quick Add; cashbox/person/reports UI; `lib/repository_phase_a2_app_v2.dart`; `server/pb_hooks/zar_accounting.js`; `server/pb_hooks/zar_accounting_corrections.js`
- Added: jewelry catalog, five-path queries, production consumers, shared submission, five-path tests, HTTP recovery tests

---

## 4. D1–D16 policy-to-implementation trace

| ID | Result |
| --- | --- |
| D1 | PASS in local five-path: malformed jewelry identities throw; jewelry-only Home does not display gold-gram widgets as jewelry |
| D2 | PASS: T07 rejects quantity 0.5 atomically |
| D3 | PASS: T12 preserves 4.5 g and 1.25 ct through persistence and hydrate; 5.75 absent |
| D4 | PASS: T10 duplicate reject / exact replay; T11 normalized certificate and serial collision reject. Own-identifier retention is implemented in catalog comparison; workspace-isolation collision was not executed as a separate two-workspace fixture |
| D5 | PASS: T02/T03 consume P-B cost 11,000,000, not 8,000,000 or 9,500,000 |
| D6 | PASS: T23 posts exact 14,000,000 and rejects 14000000.5 with zero durable effect |
| D7 | PASS: T25 1430 control; mapping-conflict fail-closed locally and on server |
| D8 | PASS: T25 4600/5000; T08 net revenue/COGS/margin 0 after return. T25 test asserts 4100 remains 0; 4200/4300/4400/4500 leakage was not separately asserted in the T25 test body |
| D9 | PASS: T13 owned vs consigned counts/carrying; consigned sale rejected |
| D10 | PASS: T08/T09 original-cost returns; cash unchanged until separate settlement; T24 negatives |
| D11 | Unsupported zero agreement rejected in T14; positive 8,000,000 succeeds. Missing/null cost are fail-closed by `_requirePositiveToman` / server positive-cost guard; they were not posted as separate named fixtures. Jewelry-specific zero-cost return-hold fixture was **NOT EXECUTED**; shared correction writer still holds missing/zero original cost, including jewelry inventory lines |
| D12 | PASS: T17 book 8,000,000 vs market 10,000,000; missing quote «بازار ناموجود» |
| D13 | PASS: T03 managerial margin 3,000,000 attributed to P-B |
| D14 | PASS: HTTP historical jewelry-on-1400 hold; gold/silver/FX continue; truncated history fail-closed |
| D15 | Deferred items not implemented |
| D16 | Registry remains `roadmap`. DEV posting requires `jewelryFinancialPostingEnabled`. `enableLiveIntegrationLab()` enables that flag because `main.dart` uses the lab harness. This is not product readiness |

---

## 5. Numerical oracles — independent expected vs observed

Opening cash unless stated: **1,000,000,000**. Unique piece quantity **1**. Expected values are taken from the accepted scope document, not from implementation output.

| ID | Independent expected | Observed Dart | Observed PocketBase / HTTP |
| --- | --- | --- | --- |
| T01 jewelry-only | Pieces `jewelry:piece:P-A/P-B`; not gold/silver/coin/FX/`mgold` | PASS | NOT EXECUTED as a separate HTTP fixture |
| T01 mixed | Jewelry plus gold 10g, silver 10g, USD 100, catalogued coin; no cross-sum | PASS | NOT EXECUTED as a separate HTTP fixture |
| T02 paid A then B | After A: owned 1, carrying 8,000,000, cash 992,000,000, AP 0. After B: owned 2, carrying 19,000,000, cash 981,000,000, AP/AR 0. Average 9,500,000 fails | PASS | PASS drain/remap; T02 identity preserved after reopen |
| T03 sell P-B 14,000,000 | Before collection: remaining P-A 8,000,000; revenue 14,000,000; COGS 11,000,000; margin 3,000,000; AR 14,000,000; cash 981,000,000. After collection: cash 995,000,000; AR/AP 0. COGS 8,000,000 and 9,500,000 fail | PASS | Concurrent/lost-ack sales use the same P-B 11,000,000 SID cost |
| T04 credit P-C 5,000,000 | Cash 1,000,000,000; owned 0; carrying 0; AP 0; executory 5,000,000; remaining receive 1; supplier advance 0 | PASS | NOT EXECUTED as isolated HTTP fixture |
| T05 unpaid receipt | Owned 1; carrying 5,000,000; cash 1,000,000,000; AP 5,000,000; executory 0 | PASS | NOT EXECUTED as isolated HTTP fixture |
| T06 partial pay 2,000,000 | AP 3,000,000; carrying 5,000,000; cash 998,000,000 | PASS | NOT EXECUTED as isolated HTTP fixture |
| T07 quantity 0.5 | Reject atomically; durable identity unchanged | PASS | NOT EXECUTED as isolated HTTP fixture |
| T08 sale return after paid D | Restore P-B cost 11,000,000 not D 9,000,000; owned 3; carrying 28,000,000; payable 14,000,000; cash remains 986,000,000; after refund cash 972,000,000 | PASS | NOT EXECUTED as isolated HTTP fixture |
| T09 purchase return | After paid A cash 992,000,000; after return owned 0, supplier receivable 8,000,000, cash remains 992,000,000; after collection cash 1,000,000,000 | PASS | NOT EXECUTED as isolated HTTP fixture |
| T10 duplicate vs replay | Conflicting acquisition rejected; exact replay adds zero events | PASS | T02 HTTP replay adds zero extra durable events |
| T11 certificate/serial | Normalized `CERT-1` / serial collision rejected; P-E retains `cert-1` | PASS | NOT EXECUTED as isolated HTTP fixture |
| T12 stone/metal | 4.5 g and 1.25 ct preserved; 5.75 forbidden | PASS | Catalog attributes persist through HTTP hydrate of paid pieces |
| T13 custody | After receive H: physical 3, owned 2, consigned 1, custody 1, carrying 19,000,000; after return: physical 2, owned 2, custody 0; cash/AP/AR/revenue/COGS/margin unchanged; consigned sale rejected | PASS | NOT EXECUTED as isolated HTTP fixture |
| T14 positive cost | Zero cost rejected; positive P-A 8,000,000 succeeds | PASS for zero reject and positive success | Server jewelry acquisition cost must be positive |
| T15 restricted readers | Unauthorized structured/rendered output hides carrying/COGS/margin | PASS structured snapshot and reports text; widget restricted reports hide 8000000/11000000. Dedicated tooltip/overlay rendering beyond the reports overlay was not separately exercised | NOT EXECUTED |
| T16 mixed isolation | Gold 10g / 10,000,000; silver 10g / 20,000,000; USD 100; coin qty 3 / carrying 9,000,000 unchanged after jewelry T02/T03 | PASS | Historical-hold HTTP preserves unrelated gold/silver/FX continuation |
| T17 book vs market | Book 8,000,000; market 10,000,000; journals unchanged; missing quote unavailable | PASS | NOT EXECUTED |
| T18–T20 / §5.3 recovery | HTTP, concurrency, H2, replay, lost ack, corruption, restore | Local backup validators run inside HTTP suite | PASS: 10 HTTP tests. See section 7 |
| T21 advance before control | Pay before receipt: cash 995,000,000; advance 5,000,000; owned 0; AP 0. After receipt: carrying 5,000,000; owned 1; advance 0; AP 0 | PASS | NOT EXECUTED as isolated HTTP fixture |
| T22 native settlement / cutoff | Native confirmation shows person, piece, qty 1, unit piece; no fabricated Toman 0. Historical cutoff AR 14,000,000 and cash 981,000,000; later collection does not rewrite cutoff; current AR 0 | PASS | NOT EXECUTED as isolated HTTP fixture |
| T23 exact agreed amount | Posted consideration 14,000,000; preview posts nothing; fractional Toman fail-closed | PASS | NOT EXECUTED as isolated HTTP fixture |
| T24 return negatives | Repeated, wrong piece, wrong counterparty, wrong cashbox, missing lineage rejected; no durable mutation | PASS | NOT EXECUTED as isolated HTTP fixture |
| T25 GL | T02 net debit 1430 19,000,000. T03 unpaid: Dr AR 14,000,000 / Cr 4600 14,000,000; Dr 5000 11,000,000 / Cr 1430 11,000,000. Mapping conflict fail-closed | PASS for T02/T03 role balances, 4100 zero, local mapping conflict. T08 return journal lines 1430/5000/4190 were not separately asserted in T25/T08 test bodies | Server mapping-conflict POST rejected |
| ACC-22 | Home/Cashbox/Person/Reports identical canonical figures; Simple/Professional identical | PASS | NOT EXECUTED |
| ACC-23 | Pending collection does not change confirmed cash 981,000,000 or confirmed AR 14,000,000 | PASS | NOT EXECUTED |
| ACC-24 | Historical obligation remains open at cutoff; degraded figures not definitive | PASS via T22 cutoff and ACC incomplete flag | NOT EXECUTED |

---

## 6. Real product path and permission evidence

Production shell `lib/repository_phase_a2_app_v2.dart` saves jewelry through `ZarJewelryQuickAddSubmission.submitPostedTrade` / `submitNativeSettlement`. Confirmation widgets show piece identity, quantity 1, unit piece, and exact agreed grouped Toman `۱۴٬۰۰۰٬۰۰۰`. Native settlement confirmation does not display fabricated `۰ تومان` / `0 تومان`.

Home dashboard text comes from `ZarJewelryProductionConsumers.home`. Cashbox, Person, and Reports overlays consume the same five-path snapshot. Simple/Professional mode toggle produced identical owned count, carrying, revenue, COGS, margin, and report text, and posted no extra financial events in the ACC-22 widget.

Restricted readers: owner snapshot exposes carrying 8,000,000 and COGS 11,000,000; restricted snapshot sets sensitive fields null and report text omits 8000000 / 11000000 / 3000000.

R4b preserved: ordinary cloud repository `debugCaptureAccountingPosts` remains default false; HTTP capture test asserts ordinary operation retains no POST payload capture.

Device QA: **NOT EXECUTED**. Not required for this bounded DEV scope.

---

## 7. Authoritative HTTP, concurrency, H2, lost-ack, corruption, restore

Disposable PocketBase lab: `ZarE2c5DisposablePocketBase`. Binary present. Command used `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1`. Missing binary would fail, not skip. Suite: **10 PASS**.

| Witness | Observed |
| --- | --- |
| T02 HTTP drain/remap/replay | Unique jewelry identity remapped; T02 totals preserved; exact replay adds zero extra events |
| H2 pre-snapshot | Inject remaining 0; pending outbox retained; distinct intermediate state; reopen/drain; no duplicate piece |
| H2 post-snapshot before remap | Inject remaining 0; server-minted obligations present after recovery |
| H2 post-committed remap | Inject remaining 2 because T02 has two chained agreements; remap correlation 0 at interruption; recovery preserves P-A/P-B carrying 8,000,000 / 11,000,000 |
| Lost ACK | Exact unique-piece sale replay after piece unavailable resolves as already committed; zero second sale |
| Concurrent same-piece sale | Client preflight saw P-B remaining 1 and SID cost 11,000,000. Competing sale committed. Stale POST carried `expectedCogsToman=11000000` and was rejected with `sale COGS precondition failed`. Server financial identity after reject equals identity captured after competing commit. Stale key `atom-sd` absent; competing `atom-sd-b` present. Local pending retained. Independent P-A sale `atom-sd-a` succeeded |
| Per-piece cost-only corruption | Snapshot apply of P-A 9,000,000 / P-B 10,000,000 with aggregate 19,000,000 rejected; local T02 identity preserved. Server inject of the same offsetting corruption made pull/sync fail closed; local identity preserved |
| Backup/restore + pull | Unique piece identities and SID costs reconstructed |
| Historical 1400 hold | Inject remapped jewelry journals onto 1400; new jewelry inventory post rejected; gold/silver/FX openings continued |
| Mapping conflict | Server POST rejected |
| Truncated history | Jewelry opening fail-closed; gold/FX openings continued |
| R4b capture | Ordinary repository does not retain POST payloads |

Live snapshot import SKIP (`ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE`) and live v11 backup drain SKIP (`ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`) remain **SKIP**, not PASS.

---

## 8. Test commands and results

Executed on engineering SHA `e9632da36f595e8d955f14c5e5bb932bff3ac14e`.

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | Exit 0; 29 infos; 0 errors/warnings |
| `flutter test test/accounting/zar_e2g_jewelry_five_path_integration_test.dart` | **27 PASS** |
| `$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT='1'; flutter test test/accounting/zar_e2g_jewelry_http_recovery_test.dart` | **10 PASS** |
| `$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT='1'; $env:ZAR_C5_RUN_DART_SYNC='1'; flutter test` | **1232 PASS / 2 SKIP** |

SKIP classifications:

1. Live disposable PocketBase snapshot import — `Set ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE to actual PB snapshot JSON` — **SKIP**, not PASS.
2. Live v11 backup drain — `Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain.` — **SKIP**, not PASS.

FAIL: 0. POLICY-BLOCKED: none claimed as PASS.

Intermediate failures during implementation, later closed before the engineering commit:

- Jewelry methods initially inserted into `_assertCollectionTarget`; moved into `ZarPostAccountingEvent`.
- Manufactured purchase receive briefly routed through jewelry SID helper; restored.
- Five-path first run FAIL: coin identity `emami|8.133|900`; T08 revenue not netting 4190; T22/ACC confirmed AR using current remaining; widget confirmation tap/amount grouping.
- HTTP first run 8 FAIL: hydrate null `policyVersion` after pending jewelry SID reconcile; people `sup-g9` vs seeded `sup-f9`/`cust-f9`; replay AP lookup; H2 remaining; mapping marker path; concurrent sale rejected as inventory 0 before COGS check; pending merge reapplied conflicting sale.
- Analyze unused locals.
- E2-F R3 source witness broken by jewelry insertion; original silver substrings restored.

No assertion was removed, weakened, or skipped to make a run green.

---

## 9. Exact-SHA CI

Exact engineering SHA `e9632da36f595e8d955f14c5e5bb932bff3ac14e` via Draft #234:

| Check | Conclusion | Check-run ID | Workflow run ID | Head SHA |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | SUCCESS | `160648495630` | n/a | `e9632da36f595e8d955f14c5e5bb932bff3ac14e` |
| flutter-checks | SUCCESS | `160648499142` | `51959250515` | `e9632da36f595e8d955f14c5e5bb932bff3ac14e` |
| pocketbase-authorization | SUCCESS | `160648498965` | `51959250515` | `e9632da36f595e8d955f14c5e5bb932bff3ac14e` |
| secrets-scan | SUCCESS | `160648498933` | `51959250516` | `e9632da36f595e8d955f14c5e5bb932bff3ac14e` |
| dependency-sbom | SUCCESS | `160648499228` | `51959250516` | `e9632da36f595e8d955f14c5e5bb932bff3ac14e` |

Green CI is not product acceptance and is not independent implementation acceptance.

---

## 10. Deferred requirements, limitations, STOP

Deferred and not implemented: TX-14, TX-16, photos/lab certificates, fungible jewelry SKU lots, mixed-metal manufacturing, positive reacquisition outside original linked returns, consigned sale/commission/conversion, formal valuation/NRV/tax/statutory margin, silver bullion/manufactured silver, manufactured-gold SKU WAC, coin bullion, RPT-14, GATE-06, E2-H, E3, Rial migration.

Known limitations:

- JWL-01…04 remain product-incomplete.
- Feature registry jewelry remains `roadmap`.
- Isolated HTTP fixtures cover T02 drain, recovery, historical hold, mapping conflict, and capture; several Dart-only oracles were not repeated as isolated HTTP fixtures.
- T14 jewelry-specific zero-cost return-hold fixture **NOT EXECUTED**.
- T25 T08 return GL lines and some non-jewelry revenue leakage accounts were not separately asserted.
- T11 workspace-isolation collision fixture **NOT EXECUTED**.
- Device QA **NOT EXECUTED**.
- Live snapshot/v11 SKIPs are not PASS.
- Independent implementation review has not occurred.

**STOP: E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**STOP: E2-G DESIGN/SCOPE — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**STOP: E2-G IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT REVIEW OF RESIDUAL CORRECTIONS.**  
**STOP: E2-H — NOT STARTED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next authorized action: independent review of the exact G-R3b/G-R5b engineering and documentation evidence. Do not self-accept. Do not merge. Do not start E2-H.

---

## 11. Independent review 6515172019 and G-R1–G-R6 correction

Independent review [`6515172019`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6515172019) found historical engineering `e9632da…` **NOT ACCEPTED — MATERIAL CORRECTIONS REQUIRED**. The reviewer confirmed no new accounting policy was required. Historical sections 1–10 above remain the record of the original implementation evidence and its admitted gaps.

### G-R1 — Real account-role validation and isolation

Source: `server/pb_hooks/zar_accounting.js` `zarAccountingAssertJewelryMapping`; `lib/domain/accounting/zar_accounting_ledger_store.dart`; `lib/domain/accounting/zar_post_accounting_event.dart`; `lib/domain/accounting/zar_correction_posting.dart`. Jewelry mapping is now validated against workspace account ID, code, role, type, normal balance, parent, name, active/postable state, and unique binding. Compatible provisioning is idempotent and transactional. Conflicting ID/role is not overwritten. Jewelry mapping is applied only on jewelry-relevant posts, including returns. Unrelated gold/FX/silver/coin traffic is not blocked by an incompatible jewelry account. The historical test marker remains a fault-injection utility and is not the sole proof.

Witnesses: local incompatible 1430 and 4600; occupied `acct-1430`; duplicate role; compatible idempotent mapping; HTTP real incompatible 1430 and 4600; gold continues; disabled jewelry flag still allows gold and rejects jewelry; full durable identity unchanged on rejection.

### G-R2 — Server returns, SID and unique-piece transfer

Source: `server/pb_hooks/zar_accounting_corrections.js`; `server/pb_hooks/zar_accounting.js`. Jewelry returns use `inventory_jewelry` / 1430, exact quantity 1, original cashbox, original SID restore, historical 1400 hold, and complete-history fail-closed. Transfer requires quantity 1, exact owned source piece, empty destination, and preserves historical cost.

HTTP T08: original P-B cost 11,000,000; restored total carrying 28,000,000; customer payable 14,000,000; cash 986,000,000 before refund and 972,000,000 after separate refund. Return lines: Dr 1430 11,000,000; Cr 5000 11,000,000; Dr 4190 14,000,000; Cr AP 14,000,000. Independent wrong-person/piece/box negatives ran before the successful return. HTTP T09: owned/carrying 0; supplier receivable 8,000,000; cash 992,000,000 until collection; final cash 1,000,000,000. Unauthorized accounts 1400/1410/1420/4100–4500 remain zero on the return journal. Full transfer quantity 1 succeeds; fractional transfer rejects with unchanged server identity. Historical hold is exercised on otherwise-valid jewelry buy, receipt and sale return after remapped 1400 carrying, not on jewelry openingInventory. Truncated history rejects jewelry buy and return. Unrelated gold/silver/FX continue.

### G-R3 — Authoritative piece lifecycle, custody and persistence

Source: jewelry identity whitespace reject; PocketBase jewelry intent no longer falls through to gold; complete serial/certificate scan; new-acquisition reject for pending, active, previously sold and previously purchase-returned pieces; exact replay remains idempotent; custody return binds the original custody obligation, owner, piece and location; request `transferControl` cannot convert consignment to owned inventory. Hydration reconstructs catalog attributes from original buy/delivery provenance. Operational persistence stores proven metal/stone/fineness and fails closed if missing. Restore/pull validates per-cashbox physical uniqueness including consigned quantity.

Witnesses: same-workspace certificate clash; independent workspace isolation; pending duplicate; exact replay; reacquisition after sale or purchase return; HTTP custody receive/return with wrong owner/box/control reject; owned and consigned split backup restore fail-closed; P-G/P-B 4.5g and 1.25ct persist independently; later sale metadata cannot overwrite original catalog attributes.

### G-R4 — Actual production Quick Add

Source: `confirmed_quick_add_sheet.dart`; `zar_jewelry_quick_add_submission.dart`; `zar_financial_commands.dart`; `repository_phase_a2_app_v2.dart`. Fractional jewelry agreed Toman is rejected before confirmation. Draft no longer truncates via `split('.').first`. Missing agreed amount is rejected. Native omitted valuation stays omitted. Existing piece sale uses proven catalog attributes. Silver fractional guard remains.

Production widget path posts through `ZarJewelryQuickAddSubmission` into the canonical writer and durable store: Buy 14,000,000 with distinct preview; Sell 14,000,000; native receipt without optional valuation; native delivery; optional native valuation 5,000,000; 14,000,000.5 rejected with zero durable mutation; missing agreed rejected; wrong piece and consigned sale rejected. Source-string wiring remains supplementary, not sole proof.

### G-R5 — Scoped reports and historical carrying

Source: `zar_jewelry_five_path_queries.dart`. Scoped ownership, quantity and location come from visible movements. Historical carrying is reconstructed from jewelry 1430 journal lineage. Current depleted carrying is not used for an earlier cutoff. Confirmed figures remain last-confirmed under pending sale/transfer/collection. Jewelry AR/AP require jewelry lineage. Person-scoped jewelry P&L no longer inherits another person's sale. Unavailable/degraded figures are not presented as definitive.

Witnesses: T02 cutoff carrying 19,000,000 after later P-B sale; current remaining 8,000,000; ACC-23 confirmed AR 14,000,000 and cash 981,000,000 despite pending collection; ACC-24 later collection does not rewrite historical cutoff; Home/Cashbox/Person/Reports consume the same snapshot; restricted reports hide carrying; mixed gold AP is not attributed to jewelry.

### G-R6 — Previously admitted evidence gaps

T14 missing metal/null attributes and zero acquisition cost reject locally and on HTTP; jewelry-specific missing/zero original COGS return hold rejects locally with unchanged durable identity. T25 now asserts actual T08 return GL lines and zero leakage on 1400/1410/1420/4100–4500. T11 independent workspace isolation is executed locally and on HTTP. Preserved recovery evidence: stale POST / concurrent unique-piece sale with SID 11,000,000; H2 three checkpoints; same-device reopen/drain; lost-ACK exact replay; per-piece cost-only corruption 8M/11M → 9M/10M with unchanged aggregate 19M; backup and restore; conditional debug capture. D11-alt remains deferred. Zero-cost return hold remains.

### Corrected verification

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | Exit 0; 29 infos; 0 errors/warnings |
| `flutter test test/accounting/zar_e2g_jewelry_five_path_integration_test.dart` | **46 PASS** |
| `$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT='1'; $env:ZAR_B5_REQUIRE_SYNC='1'; flutter test test/accounting/zar_e2g_jewelry_http_recovery_test.dart` | **21 PASS** |
| `flutter test test/accounting/zar_e2f_silver_five_path_integration_test.dart test/accounting/zar_e2f_silver_review_correction_test.dart` | **All tests passed** |
| `$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT='1'; $env:ZAR_B5_REQUIRE_SYNC='1'; flutter test test/accounting/zar_e2f_silver_http_recovery_test.dart` | **11 PASS** |
| `$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT='1'; $env:ZAR_C5_RUN_DART_SYNC='1'; $env:ZAR_B5_REQUIRE_SYNC='1'; flutter test` | **1262 PASS / 2 SKIP** |

SKIP classifications remain: live disposable PocketBase snapshot import; live v11 backup drain. Neither SKIP is PASS.

Exact corrected engineering SHA `4df3f697cf6174b08d86358d71664233e9aa7e3e` via Draft #235:

| Check | Conclusion | Check-run ID | Workflow run ID | Head SHA |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | SUCCESS | `160683864629` | n/a | `4df3f697cf6174b08d86358d71664233e9aa7e3e` |
| flutter-checks | SUCCESS | `160683754841` | `51970402081` | `4df3f697cf6174b08d86358d71664233e9aa7e3e` |
| pocketbase-authorization | SUCCESS | `160683755126` | `51970402081` | `4df3f697cf6174b08d86358d71664233e9aa7e3e` |
| secrets-scan | SUCCESS | `160683754406` | `51970401958` | `4df3f697cf6174b08d86358d71664233e9aa7e3e` |
| dependency-sbom | SUCCESS | `160683754062` | `51970401958` | `4df3f697cf6174b08d86358d71664233e9aa7e3e` |

Green CI is not product acceptance and is not independent implementation acceptance. Residual limitations remain: JWL-01…04 product-incomplete; jewelry registry `roadmap`; D11-alt deferred; Device QA NOT EXECUTED; two live SKIPs not PASS. G-R4 production-path witnesses post through the real `ZarJewelryQuickAddSubmission` methods used by the shell, not a fake draft-only callback; they are not a full `ZarPhaseA2AppV2` shell navigation run. Device QA remains NOT EXECUTED.

Corrected evidence documentation SHA `9fbc2eada479987d01365fac2437d21dd8cd60bf` is recorded by this docs-only pointer. That pointer is not a recursive CI pin. Historical evidence `0953b90…` and historical pointer `875cf44…` remain preserved.

---

## 12. Independent residual review 6515646826 and G-R1a / G-R3a / G-R5a correction

Independent residual review [`6515646826`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6515646826) found corrected engineering `4df3f69…` **NOT ACCEPTED — MATERIAL RESIDUAL CORRECTIONS REQUIRED**. The reviewer confirmed no new accounting policy was required. Historical sections 1–11 remain the record of original and G-R1–G-R6 evidence.

### G-R1a / G-R6a — Workspace-safe account mapping

Source: `server/pb_hooks/zar_accounting.js`; `lib/domain/accounting/zar_accounting_ledger_store.dart`; `lib/data/local/zar_accounting_sqlite_io.dart`. PocketBase jewelry mapping no longer uses logical `acct-1430` / `acct-4600` as global record IDs. Physical record IDs are workspace-local and autogenerated. Lookup is by workspace plus logical `data.accountId`. Compatible mapping with an alternative logical ID fail-closes because journal lines remain canonical. Occupied canonical ID, duplicate role, and non-postable mapping remain fail-closed. Existing accounts are not overwritten or silently moved. Snapshot hydration keys CoA by logical account ID, not physical record ID.

HTTP witness: two authorized workspaces on **one** disposable PocketBase instance. Same piece `P-E`, certificate `CERT-1`, serial `SER 1`. Workspace 1 buy/sell SID 8,000,000 / 14,000,000. Workspace 2 buy/sell SID 11,000,000 / 15,000,000. Independent physical 1430/4600 records; journal 1430/4600/5000 totals match each workspace SID. Same-workspace certificate clash rejected with unchanged full durable identity. Compatible alternate 4600 plus occupied canonical `acct-4600` rejected; gold and FX openings continued. Closing the first server and starting a second instance is not used as isolation evidence.

### G-R3a — Canonical jewelry identity and custody parity

Source: `zar_post_accounting_event.dart`; `zar_asset_identity.dart`; `zar_accounting.js`. Jewelry intent plus explicit non-jewelry identity is rejected on Dart and PocketBase. Raw jewelry whitespace is rejected at canonical parse, not only factory trim. Wrong jewelry piece versus original obligation is rejected. No jewelry-to-gold fallback. Dart no longer silently converts custody `transferControl: true` to false; the same conflicting command is rejected locally and on HTTP with no pending or durable mutation. Positive custody receive/return, original owner/location, native receipt/delivery, and conversion rejection remain.

### G-R5a — Report scope and historical visibility

Source: `zar_jewelry_five_path_queries.dart`. Independent oracle: P-A 8,000,000; P-B 11,000,000; workspace 19,000,000. After confirmed P-A transfer to vault: vault 1 piece / 8,000,000; main 1 piece / 11,000,000; workspace GL 19,000,000; transfer adds no revenue or COGS. Cashbox-scoped carrying is not compared to workspace GL as if unreconciled. Workspace cash and obligations are labeled as control totals, not cashbox/person cash. Catalog-only identities without visible movements are omitted from cashbox/person scopes and labeled `کاتالوگ` on workspace scope. Inactive/sold pieces are `غیرفعال`, not `امانی`. Historical cutoff keeps P-A in `main` before the transfer. Restricted output hides carrying. Home, Cashbox and Reports consume the same snapshot. Person remains covered by existing ACC-22 five-path witnesses. No second reporting engine.

### Residual verification

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | Exit 0; 29 infos; 0 errors/warnings |
| Focused residual five-path tests, before the later snapshot-hydration fix | **10 PASS** |
| `flutter test test/accounting/zar_e2g_jewelry_five_path_integration_test.dart`, before the later snapshot-hydration fix | **50 PASS** |
| `$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT='1'; $env:ZAR_B5_REQUIRE_SYNC='1'; flutter test test/accounting/zar_e2g_jewelry_http_recovery_test.dart` | **24 PASS** after hydration fix |
| `flutter test test/accounting/zar_e2f_silver_five_path_integration_test.dart test/accounting/zar_e2f_silver_review_correction_test.dart`, before the later snapshot-hydration fix | **24 PASS** |
| `$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT='1'; $env:ZAR_B5_REQUIRE_SYNC='1'; flutter test test/accounting/zar_e2f_silver_http_recovery_test.dart` | **11 PASS** |
| `$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT='1'; $env:ZAR_C5_RUN_DART_SYNC='1'; $env:ZAR_B5_REQUIRE_SYNC='1'; flutter test` | **1269 PASS / 2 SKIP** after hydration fix; this full suite re-executed the five-path, E2-F local, HTTP and recovery witnesses |

SKIP classifications remain: live disposable PocketBase snapshot import; live v11 backup drain. Neither SKIP is PASS.

Intermediate HTTP failure during residual work: first residual HTTP run **15 PASS / 9 FAIL** after physical account IDs diverged from logical ledger IDs because snapshot hydration still keyed CoA by PocketBase `row.id`. Isolation test also expected snapshot account `acct-5000`. After hydration by logical `data.accountId` and journal 5000 assertions, HTTP rerun **24 PASS**. No assertion was removed or weakened to make a run green.

Exact residual engineering SHA `cf16962df99108f77968aadbe2e4462f455a4769` via Draft #236:

| Check | Conclusion | Check-run ID | Workflow run ID | Head SHA |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | SUCCESS | `160708548715` | n/a | `cf16962df99108f77968aadbe2e4462f455a4769` |
| flutter-checks | SUCCESS | `160708536502` | `51978263348` | `cf16962df99108f77968aadbe2e4462f455a4769` |
| pocketbase-authorization | SUCCESS | `160708536749` | `51978263348` | `cf16962df99108f77968aadbe2e4462f455a4769` |
| secrets-scan | SUCCESS | `160708536865` | `51978263423` | `cf16962df99108f77968aadbe2e4462f455a4769` |
| dependency-sbom | SUCCESS | `160708536548` | `51978263423` | `cf16962df99108f77968aadbe2e4462f455a4769` |

Green CI is not product acceptance and is not independent implementation acceptance. Residual limitations remain: JWL-01…04 product-incomplete; jewelry registry `roadmap`; D11-alt deferred; Device QA NOT EXECUTED; two live SKIPs not PASS. G-R4 production-path witnesses post through the real `ZarJewelryQuickAddSubmission` methods used by the shell, not a fake draft-only callback; they are not a full `ZarPhaseA2AppV2` shell navigation run.

Preserved prior evidence, not re-claimed as new: T08/T09 SID returns; T14 missing/null/zero cost; T25 actual 1430/4600/5000/4190 lines; production Quick Add; integer agreed Toman and fractional reject; historical 1400 hold; ACC-22/23/24; real HTTP concurrency; three distinct H2 checkpoints; lost-ack replay; per-piece cost-only corruption 8M/11M → 9M/10M with unchanged 19M; backup/restore; E2-F regression.

Residual evidence documentation SHA `a0ba9200a2786715ee85bcebf8d43063c408db14` is recorded by this docs-only pointer. That pointer is not a recursive CI pin. Historical evidence `0953b90…`, corrected evidence `9fbc2ea…`, and corrected pointer `7b37b4e…` remain preserved.

**STOP: E2-G IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT REVIEW OF RESIDUAL CORRECTIONS.**

---

## 13. Independent review 6515976495 and G-R3b / G-R5b correction

Independent review [`6515976495`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6515976495) found residual engineering `cf16962…` **NOT ACCEPTED**. Closed findings G-R1a/G-R6a, G-R3a main identity/custody guards, and G-R5a carrying/GL/historical/catalog/sensitivity were not reopened. No new accounting policy was introduced. Historical sections 1–12 remain the record of original, G-R1–G-R6, and G-R1a/G-R3a/G-R5a evidence.

### G-R3b — Canonical Dart/PocketBase admission parity

Source: `zar_post_accounting_event.dart`; PocketBase `zar_accounting.js` already trimmed jewelry intent and rejected padded jewelry keys. Dart `_resolveAssetIdentity` now derives jewelry intent from trimmed `assetType`. Delivery compares the raw untrimmed explicit jewelry `assetIdentityKey` and rejects padding. Invalid identities are not silently normalized into a valid posting. Cross-family jewelry intent remains rejected.

Expected vs observed:

| Witness | Expected | Observed |
| --- | --- | --- |
| Padded `assetType` `" jewelry "` + `gold:750` | Reject; no durable mutation | Dart and HTTP reject; full durable identity unchanged |
| Raw padded delivery key `" jewelry:piece:P-A "` against valid P-A obligation | Reject; no mutation | Dart and HTTP reject; identity unchanged |
| Wrong piece `jewelry:piece:P-B` against P-A obligation | Reject; no mutation | Dart and HTTP reject; identity unchanged |
| Exact canonical jewelry delivery `jewelry:piece:P-A` | Succeed; carrying 8,000,000 | Succeeded; carrying 8,000,000 |
| Valid custody receipt and linked return | Succeed | Succeeded locally and on HTTP |
| Custody conversion `transferControl=true` | Reject; no mutation | Rejected locally and on HTTP; identity unchanged |

HTTP G-R3b delivery payloads include metal grams, stone carats and fineness so rejection is identity, not missing catalog attributes.

### G-R5b — Cashbox obligation scope

Source: `zar_jewelry_five_path_queries.dart`. Piece location is reconstructed from visible movements under the same cutoff. Jewelry native/custody obligations with a selected cashbox follow that location. Jewelry-linked TOMAN AP/AR remain workspace-level on cashbox views and are labeled `AR/AP فضای کاری`. Selected-cashbox recognized AP/AR stay 0. No new monetary attribution policy. Existing reporting engine reused.

Expected vs observed after confirmed P-A transfer and custody/unpaid fixtures:

| Witness | Expected | Observed |
| --- | --- | --- |
| Vault after P-A transfer | 1 owned; carrying 8,000,000 | 1 / 8,000,000; incomplete false |
| Main after P-A transfer | 1 owned; carrying 11,000,000 | 1 / 11,000,000; incomplete false |
| Workspace GL 1430 | 19,000,000 | 19,000,000 |
| Extra revenue/COGS from transfer | none | revenue 0; COGS 0 |
| P-H consigned receive into main | main custody 1; vault 0; workspace 1; carrying unchanged | main 1 / vault 0 / workspace 1; carrying 19,000,000 |
| P-H linked return | custody 0; carrying unchanged | 0 / 0 / 0; carrying 19,000,000 |
| Unpaid owned P-C receipt | workspace AP 5,000,000; cashbox AP 0 | workspace 5,000,000; cashbox 0; person AP 5,000,000 |
| Unpaid P-B delivery | workspace AR 14,000,000; cashbox AR 0 | workspace 14,000,000; cashbox 0; person AR 14,000,000 |
| Historical cutoff before custody/receipt | later obligations hidden | custody 0 before receive; AP/AR 0 before unpaid receipt |
| Confirmed visibility | AP/AR preserved after ack | confirmed AP 5,000,000 / AR 14,000,000 |
| Restricted reader | amounts hidden | recognized/workspace AP/AR null; rendered 5000000/14000000 absent |
| Home/Cashbox/Reports | same snapshot | Home dashboard matches selected main cashbox; rendered labels distinguish workspace vs cashbox |

### Final-narrow verification

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | Exit 0; 29 infos; 0 errors/warnings |
| Focused `--name G-R3b` | **1 PASS** |
| Focused `--name G-R5b` | **1 PASS** |
| `flutter test test/accounting/zar_e2g_jewelry_five_path_integration_test.dart` | **52 PASS** |
| `$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT='1'; $env:ZAR_B5_REQUIRE_SYNC='1'; flutter test test/accounting/zar_e2g_jewelry_http_recovery_test.dart --name 'HTTP G-R3b'` | **1 PASS** |
| `$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT='1'; $env:ZAR_B5_REQUIRE_SYNC='1'; flutter test test/accounting/zar_e2g_jewelry_http_recovery_test.dart` | **25 PASS** after one intermediate **24 PASS / 1 FAIL** |
| `flutter test test/accounting/zar_e2f_silver_five_path_integration_test.dart test/accounting/zar_e2f_silver_review_correction_test.dart` | **24 PASS** |
| `$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT='1'; $env:ZAR_B5_REQUIRE_SYNC='1'; flutter test test/accounting/zar_e2f_silver_http_recovery_test.dart` | **11 PASS** |
| `$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT='1'; $env:ZAR_C5_RUN_DART_SYNC='1'; $env:ZAR_B5_REQUIRE_SYNC='1'; flutter test` | **1272 PASS / 2 SKIP** |

SKIP classifications remain: live disposable PocketBase snapshot import (`Set ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE to actual PB snapshot JSON`); live v11 backup drain (`Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain`). Neither SKIP is PASS.

Intermediate failures during this correction: first HTTP G-R3b run failed because delivery payloads omitted required jewelry attributes; attributes were added so negatives reject on identity. First dedicated HTTP suite rerun after engineering commit failed `backup restore and pull reconstruct unique piece identity and SID cost` during paid T02 receive with denial `فروش بدون بهای تمام‌شده معتبر مسدود شد (COGS ساختگی مجاز نیست).` Isolated backup test then **1 PASS**. Full HTTP rerun **25 PASS**. Full Flutter suite on the uncommitted working tree had already executed that backup witness successfully. No assertion was removed or weakened.

Exact final-narrow engineering SHA `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` via Draft #237:

| Check | Conclusion | Check-run ID | Workflow run ID | Head SHA |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | SUCCESS | `160732851718` | n/a | `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` |
| flutter-checks | SUCCESS | `160732856759` | `51985924667` | `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` |
| pocketbase-authorization | SUCCESS | `160732856370` | `51985924667` | `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` |
| secrets-scan | SUCCESS | `160732856670` | `51985924755` | `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` |
| dependency-sbom | SUCCESS | `160732856933` | `51985924755` | `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` |

Green CI is not product acceptance and is not independent implementation acceptance. Remaining limitations: JWL-01…04 product-incomplete; jewelry registry `roadmap`; D11-alt deferred; Device QA NOT EXECUTED; two live SKIPs not PASS. G-R4 production-path witnesses post through the real `ZarJewelryQuickAddSubmission` methods used by the shell, not a fake draft-only callback; they are not a full `ZarPhaseA2AppV2` shell navigation run.

Preserved prior evidence, not re-claimed as new: SID acquisition and returns; positive-cost and missing/null/unsupported-zero rejection; 1430/4600/5000/4190 mappings; historical 1400 hold; ACC-22/23/24; same-piece concurrency; three distinct H2 checkpoints; lost-ack and exact replay; per-piece cost-only corruption freeze; backup/restore; cross-workspace accounting isolation; E2-F regression.

Final-narrow evidence documentation SHA `029fc76d8eee03a687fcac0080146c9780b2f31f` is recorded by this docs-only pointer. That pointer is not a recursive CI pin. Historical evidence `0953b90…`, corrected evidence `9fbc2ea…`, corrected pointer `7b37b4e…`, residual evidence `a0ba920…`, and residual pointer `b663462…` remain preserved.

**STOP: E2-G IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT REVIEW OF G-R3b/G-R5b.**

---

## 14. Independent acceptance 6516278225 and formal bounded DEV closure

Independent review [`6516278225`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6516278225) accepted exact engineering `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` / tree `1479814da3224ef7e1bd498dc958dfa08191093b`, evidence `029fc76d8eee03a687fcac0080146c9780b2f31f`, and pointer `4cc86df6c577d90f3f044ddc94986ea14e2642ca` as **E2-G IMPLEMENTATION — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.** G-R3b and G-R5b are CLOSED. Historical reviews `6515172019`, `6515646826` and `6515976495` remain **NOT ACCEPTED** for their original snapshots. The section 13 STOP that recorded pending review of G-R3b/G-R5b is preserved as the historical outcome of that snapshot.

Independently verified five SUCCESS checks on the exact accepted engineering SHA via Draft #237: GitGuardian `160732851718`; flutter-checks `160732856759`; pocketbase-authorization `160732856370`; secrets-scan `160732856670`; dependency-sbom `160732856933`. Historical pins #234, #235 and #236 remain unchanged.

Preserved evidence and limitations: full Flutter **1272 PASS / 2 SKIP**; E2-G local **52 PASS**; E2-G HTTP **25 PASS** after intermediate backup-witness **24 PASS / 1 FAIL** and successful rerun; E2-F local **24 PASS**; E2-F HTTP **11 PASS**; Device QA **NOT EXECUTED**; live SKIPs are not PASS; D11-alt deferred; G-R4 submission-path evidence is not complete production shell navigation; product completeness unclaimed. JWL-01 remains DESIGN; JWL-02/03/04 remain PLANNED.

This acceptance is bounded DEV only. It is not product acceptance, production readiness, merge authorization, or accounting-policy expansion. E2-H design/scope was prepared separately and is not authorized for engineering. Independent review `6516359487` later found the uncorrected E2-H scope **NOT ACCEPTED YET**. Corrected E2-H design/scope is prepared separately and remains pending independent review. No new engineering CI pin was created for this documentation-only closure. Formal closure documentation SHA `349c7001ed38b08028f6d5b62d01b4e719402a2a` is recorded by the following docs-only pointer. That pointer is not a recursive CI pin. Historical uncorrected E2-H scope blob `cffe696e620a398854abe2955c77b2e32ad3e7cf` remains the snapshot reviewed by `6516359487`. Corrected E2-H scope blob `8401207a501068aa5f226231872387b71ec9773a` is pending independent review. Corrected-scope documentation SHA `5f03887c2a9d1c829f4c46ec3839b536c31d0f8c` is recorded by the following docs-only pointer and is not a recursive CI pin. Accepted engineering remains `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` / tree `1479814da3224ef7e1bd498dc958dfa08191093b`. Registry blob remains `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`. Historical pins #234, #235, #236 and accepted pin #237 remain unchanged.

**STOP: E2-G IMPLEMENTATION — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**STOP: E2-H — CORRECTED DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**STOP: E2-H ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: GATE-06 — OPEN.**
