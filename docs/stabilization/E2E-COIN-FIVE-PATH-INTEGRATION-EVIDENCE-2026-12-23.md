# E2-E — Coin-Only Five-Path Integration (DEV)

**Package status:** **E2-E — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**  
**Date:** 2026-12-23  
**This document:** consolidated implementation evidence for the authorized bounded coin-only DEV package. It is **not** independent acceptance, **not** product acceptance, and **not** a merge/production authorization.  
**Independent E2-E scope acceptance:** Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) review [`6478883934`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6478883934) — **E2-E SCOPE ACCEPTED — PENDING OWNER POLICY AND IMPLEMENTATION AUTHORIZATION**.  
**Explicit owner policy approval and implementation authorization:** Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) review [`6478921154`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6478921154). Owner statement relayed: «سیاست تأیید می‌شود و مجوز پیاده‌سازی صادر است.» Assistant-relayed; not a direct owner-authored GitHub statement.  
**Authoritative implementation contract:** `docs/stabilization/E2E-COIN-BULLION-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-23.md`  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **COIN-01**, **COIN-02**, **COIN-03**, **COIN-04**.  
**Coordination / preservation:** **ACC-03/12/13/15/16/17**, **ACC-22/23/24**, **TX-01…09**, **RPT-09**, **CAP-05**, **PRD-03/04/07/09**, **MIX-01**.  
**Remain product-incomplete / open:** **COIN-01** stays DESIGN; this package does **not** claim COIN-01 completion. **COIN-02** remains PARTIAL, including the still-open valid bullion unit. **COIN-03** remains PLANNED. **COIN-04** remains BASELINE for backup child-line roundtrip; live-path QA is recorded as bounded DEV evidence only. **FX-01/02/03** remain PARTIAL. **FX-04 / ACC-20/21** remain open. **RPT-14**, **GATE-05** product, **GATE-06**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

**Bounded implementation label:** **coin-only**. Bullion posting is **deferred**. Product industry name remains coins and bars; deferral is not deletion of COIN requirements.

---

## 1. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Approved scope recording | `9e046d029fd574ad933ab758e86ad41fcfe73350` |
| Approved documentation HEAD / implementation base | `ab19e22f791bdc6f29976b50dd79b1adda916c2f` |
| Accepted E2-D engineering (preserved) | `ae37d91f5bcee749f3a7c71a1f3ae2b321e23896` — review `6478409523` |
| Accepted E2-C5 engineering (preserved) | `90d969819c337b46c73c089e4b69aecdf557d84b` |
| Requirements registry blob | `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` |
| Engineering SHA | `f90b05e014111b50fb3b4894e99aa71eb8f4779f` |
| Implementation branch | `feature/e2e-coin-fivepath-integration` — stacked on `feature/e2d-fx-fivepath-integration` @ `ab19e22…` |
| Draft implementation PR | [#226](https://github.com/sepehrraeisi/ZAR/pull/226) — **Draft/unmerged** |
| CI pin (do not merge) | Draft [#227](https://github.com/sepehrraeisi/ZAR/pull/227) @ exact engineering SHA, base `feature/e2c2-exact-weight-quotation` |
| Preserved E2-D Draft | [#224](https://github.com/sepehrraeisi/ZAR/pull/224) remains Draft at `ab19e22…` |
| Preserved E2-D CI pin | [#225](https://github.com/sepehrraeisi/ZAR/pull/225) remains at `ae37d91…` |
| Preserved C5 Draft / pin | [#221](https://github.com/sepehrraeisi/ZAR/pull/221) at `f54b76c…`; [#223](https://github.com/sepehrraeisi/ZAR/pull/223) at `90d9698…` |
| Preserved C4 Draft | [#212](https://github.com/sepehrraeisi/ZAR/pull/212) at `050035d…` |

Workflows were not modified. Stacked Draft #226 does not trigger Phase A2 / Supply Chain; exact-SHA five-check evidence is Draft #227.

**Not:** product acceptance, commercial compliance, specialist accountant approval, merge, production, bullion, formal valuation, statutory P&L, coin-to-gold, RPT-14 pages, or GATE-06 design acceptance.

---

## 2. Implementation summary

E2-E integrates the five catalogued-coin paths on the existing canonical accounting engine:

1. Dashboard  
2. Cashbox / inventory  
3. Purchase  
4. Sale  
5. Reports  

`ZarCoinFivePathQueries` is a read model over the one ledger, native coin cost pools, obligations, directional quotes, and `ZarReportingEngine`. It is not a second ledger, reporting engine, cost calculator, or competing writer. Existing home, cashbox, Quick Add, person, and reports hub remain a functional harness. Display conversion, market quotes, bubble, and rounded display unit prices post zero accounting events.

Approved owner DEV policy used without reinterpretation:

- Moving weighted average per economically distinct fungible catalogued coin identity.
- Positive integer piece counts only.
- Half, quarter, Emami, Bahar-old and other denominations are separate identities.
- Weight and fineness are catalog metadata, not posted gold quantities.
- Dedicated `inventoryCoin` mapped to account `1420`. New coin inventory postings do not use `1400`.
- Coin revenue account `4300`.
- Realized managerial margin only.
- Official valuation and statutory FX/coin accounting policies remain open.
- Integer Toman remains the monetary authority.

Reuse:

- Canonical commands and writer (`ZarFinancialCommands`, `ZarCanonicalLiveWriter`)
- General ledger and chart of accounts
- Exact-decimal / integer-Toman machinery
- Moving weighted average cost engine
- Obligation lifecycle (`postDelivery` for native coin receipt/delivery)
- Reporting engine
- SQLite transaction authority
- PocketBase synchronization and C5 F9 / E2-D recovery and atomic expected-COGS machinery

Native coin trade obligations settle on the same `coin:<catalogId>` identity through `postDelivery`. Toman collection and payable payment remain Toman-only. Agreement creates executory obligations, not premature inventory or recognized AP/AR. Partial delivery recognizes only the allocated portion.

When accounting foundation is on, the production shell uses `_saveCanonicalCoinQuickAdd`. Legacy `_saveCoinQuickAdd` remains only when foundation is off. Operational child lines remain catalog/backup evidence and do not create competing canonical financial effects.

`ZarFeatureRegistry.coinsBars` is **ready** for this bounded DEV trading path. `coinInventoryCost` remains undeveloped. This is not COIN-01 completion and not product UI acceptance. Professional UI was not redesigned.

Historical coin journals on `1400` stay immutable. Unproven historical coin carrying on gold blocks new coin inventory posting and marks carrying unavailable. Existing 1420 rows without role are hydrated via `ensureInventoryCoinRole()` without rewriting journals.

---

## 3. Five actual functional paths

Production consumers and shell wiring:

| Path | Consumer / writer | Observed bounded DEV evidence |
| --- | --- | --- |
| Dashboard | `ZarCoinProductionConsumers.home` on `repository_phase_a2_app_v2.dart` | Per-identity owned counts; coin-only profile hides melted-gold fineness/wage copy |
| Cashbox / inventory | `ZarCoinProductionConsumers.cashbox` plus `cashbox_screen.dart` overlay | Location quantity distinguished from workspace carrying |
| Purchase | `ZarCoinQuickAddSubmission` → `ZarFinancialCommands` / canonical writer | Single catalog identity per financial post; integer quantity |
| Sale | Same canonical sale/delivery path; cost-consuming sales carry expected COGS | Identity-specific WAC; oversell/insufficient cashbox inventory rejected |
| Reports | `ZarCoinProductionConsumers.reports` on reports hub | Confirmed scope; missing provisional/historical evidence is unavailable, not a definitive zero |
| Person (ACC-22) | `ZarCoinProductionConsumers.person` | Canonical person coin obligations |

Simple and Professional modes read the same canonical figures. Widget presence is not the capability proof; executable harness tests use production submission and consumer paths.

---

## 4. T01–T22 expected versus observed

Independent literals from the approved scope. Observed values are from `test/accounting/zar_e2e_coin_five_path_integration_test.dart` (**21 PASS**), including T14 backup restore and the historical-1400 witness.

| Oracle | Expected | Observed | Result |
| --- | --- | --- | --- |
| T01 identity | Emami **10**; Bahar-old **4**; gold **10 g**; USD **100**; half distinct **0** | Same four independent quantities; 1420 carrying **680,000,000**; gold GL **400,000,000** | PASS |
| T02 purchase agreement | Owned **0**; receive **10**; executory Toman **500,000,000**; recognized AP **0**; cash unchanged | Same | PASS |
| T03 funded purchase | Opening cash **2,000,000,000**; owned **10**; carrying **500,000,000**; ending cash **1,500,000,000** | Same; cashbox TOMAN quantity | PASS |
| T04 partial receipt | Owned **4**; remaining receive **6**; carrying **200,000,000**; recognized AP **200,000,000**; remaining executory **300,000,000** | Same; executory + AP = agreed **500,000,000** | PASS |
| T05 sale | Owned **6**; carrying **300,000,000**; COGS **200,000,000**; revenue **220,000,000**; AR **220,000,000**; margin **20,000,000** | Same | PASS |
| T06 partial collection | AR **120,000,000**; revenue/COGS unchanged; coin still **6** | Same | PASS |
| T07 native settlement | Remaining **6**, then **0**; Toman cannot fulfil coin | Same | PASS |
| T08 transfer | Entity count, carrying, person balances, profit unchanged | Same | PASS |
| T09 mixed isolation | FX pool unchanged by coin trades; coin pool unchanged by FX trades | Same | PASS |
| T10 book vs market | Book **300,000,000**; market display **330,000,000**; missing quote → market unavailable | Same; journals/COGS/profit unchanged | PASS |
| T11 disable | Records/inventory/obligations preserved; new coin trading denied; existing obligation completable | Same | PASS |
| T12 ACC-22 | Home/Cashbox/Person/Report identical coin counts and Toman figures | Same after confirmation | PASS |
| T13 modes | Simple and Professional identical canonical numbers | Same consumers/figures | PASS |
| T14 COIN-04 | Backup restore of deal/settlement coin lines exact; live-path QA | Existing backup roundtrip **PASS**; live Quick Add child lines **emami / 2**; restore keeps `emami` / **2** / **50,000,000** | PASS |
| T15 discriminatory WAC | Pool **20 / 1,100,000,000**; COGS **220,000,000**; remaining **16 / 880,000,000**; margin **20,000,000**; FIFO **200,000,000** fails | Same | PASS |
| T16 original-cost partial return | Restore original allocated cost **100,000,000**; owned **8**; carrying **400,000,000**; net revenue/COGS/margin **110/100/10 million** | Same | PASS |
| T17 original-cost full return | Owned **10**; carrying **500,000,000**; net revenue/COGS/margin **0** | Same | PASS |
| T18 full depletion | Remaining **0 / 0**; COGS **500,000,000**; margin **50,000,000** | Same | PASS |
| T19 WAC residual depletion | Remaining **16** sold for explicit **960,000,000**; remaining **0 / 0**; cumulative allocated COGS **1,100,000,000** | Same | PASS |
| T20 funded partial payment | Recognized AP **0**; remaining executory **300,000,000**; remaining receive **6**; carrying **200,000,000**; ending cash **1,800,000,000** | Same | PASS |
| T21 discriminatory partial return | After intervening purchase: **20 / 1,280,000,000**; restore **110,000,000** not **128,000,000**; remaining **22 / 1,390,000,000** | Same | PASS |
| T22 discriminatory full return | Restore **220,000,000** not **256,000,000**; remaining **24 / 1,500,000,000**; original sale net revenue/COGS/margin **0** | Same | PASS |
| ACC-17 residual | Non-divisible integer carrying; first receive carrying **33,333,333**; final carrying **100,000,000** | Same | PASS |

Negatives PASS: fractional `1.5`, empty identity, unknown catalog id, gram-based Parsian, archived-as-new, oversell. Historical 1400 witness: after simulating immutable gold-inventory coin carrying, new coin delivery is blocked, 1400 balance stays **500,000,000**, 1420 stays **0**, reports/home carrying unavailable.

---

## 5. Real HTTP recovery, atomicity, and Dart/PocketBase parity

Disposable PocketBase HTTP suite `test/accounting/zar_e2e_coin_http_recovery_test.dart`: **6 PASS**. Actual HTTP, not mocked transport.

| Witness | Observed |
| --- | --- |
| Fresh coin purchase/sale drain | Owned Emami **6**; carrying **300,000,000**; 1420 net **300,000,000**; 1400 debit/credit **0**; managerial margin **20,000,000**; allocated COGS **200,000,000** |
| Native coin obligation remap | Local obligation ids remapped onto server ids; fingerprints match |
| Integer quantity parity | Server `coin:emami` movement deltas have no fractional component; summed quantity **6** |
| Exact replay | Second drain and identical lifecycle replay add **0** server events |
| Pre-snapshot / post-snapshot / post-committed checkpoints | Recoverable holds; reopen restores lifecycle |
| Interrupted POST / lost acknowledgement | Recovery without duplicate effects |
| Lost acknowledgement after depleted sale | Depleted inventory **0 / 0**; replay adds **0**; one `dep-sd` event |
| Concurrent same-pool receipt vs expected COGS | Server rejects mismatched allocation; local immutable event/carrying preserved; recoverable hold; independent Bahar-old pool continues |
| Corrupted carrying, unchanged quantity | Snapshot apply rejected; durable financial identity unchanged |
| Fractional persisted coin quantity | Snapshot apply and HTTP post rejected |
| Historical 1400 integrity | Fresh drain journals stay off 1400; no duplicate carrying |
| Legacy operational writer | Local operational deal/child-line insert plus drain does not add canonical server events |

Dart/PocketBase integer quantity: Dart rejects `1.5` on `coin:*`; PocketBase rejects fractional persisted coin quantity. E1-C5 PocketBase: `pbMatched=34 sync=PASS`; corruption **13/13**.

Pending coin cost layers are reconciled onto restored server layers before durable coin inventory/GL validation. Validators were not weakened.

---

## 6. Regression and exact-SHA CI

### Local, after E2-E engineering `f90b05e014111b50fb3b4894e99aa71eb8f4779f`

Reconfirmed on the same engineering SHA before this evidence record.

| Suite | Result |
| --- | --- |
| Focused E2-E five-path | **21 PASS** |
| E2-E HTTP recovery | **6 PASS** |
| COIN-04 backup roundtrip | **PASS** |
| E1-C2 / E1-C3 / E1-C5 Dart + COIN-04 backup | **60 PASS** |
| E1-C5 Dart / hydration | PASS, 34/34 hydrated |
| E1-C5 PB parity / corruption | PASS, 13/13; `pbMatched=34 sync=PASS` |
| E2-A industry + adaptive + C4 reporting | **60 PASS** |
| E2-B focused manufactured files | **102 PASS** |
| E2-C + E2-D Dart five-path / review | **184 PASS** |
| E2-B/C/D HTTP including C5 F9 and E2-D atomic cost | **26 PASS** |
| B5 dart / semantic negatives / PB parity | PASS; `matched=13` |
| B5 sync lab with require markers | PASS, including period-lock HTTP |
| `flutter analyze --no-fatal-infos` | exit 0; **29 infos** |
| Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` and `ZAR_B5_REQUIRE_SYNC=1` | **1156 PASS / 1 SKIP** |
| Web release | SUCCESS (`Built build/web`) |

Accepted E2-D baseline was **1129 PASS / 1 SKIP**. New E2-E tests account for the **27** additional PASS results.

### Failed / timeout / skip — reported separately

| Run | Classification |
| --- | --- |
| Parallel E2-B compile | **FAIL** — `PathExistsException` on Flutter test-cache `.dill` while another `flutter test` was running. Isolated sequential rerun **102 PASS**. Not a product FAIL. |
| Full gated Flutter | **1156 PASS / 1 SKIP**; no TIMEOUT on the implementation run or the later sequential reconfirmation |
| Sequential reconfirmation of focused E2-E, regressions, full Flutter and web | PASS; no FAIL / TIMEOUT on this reconfirmation |
| Live v11 backup drain | **SKIP** (`ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`) — **not PASS** |
| First HTTP drain before pending coin layer persist | **FAIL** — `مانده موجودی سکه با لایه بهای تمام‌شده هم‌خوان نیست`. Fixed by persisting replayed coin WAC layers. Later HTTP suite **6 PASS**. |

### Exact-SHA CI on Draft #227 @ `f90b05e014111b50fb3b4894e99aa71eb8f4779f`

| Check | Result | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS (6m50s) | Phase A2 `51345036107` / job `158625791339` |
| pocketbase-authorization | SUCCESS (59s) | Phase A2 `51345036107` / job `158625792067` |
| secrets-scan | SUCCESS | Supply `51345036344` / job `158625791849` |
| dependency-sbom | SUCCESS | Supply `51345036344` / job `158625792182` |
| GitGuardian Security Checks | SUCCESS | `https://github.com/sepehrraeisi/ZAR/runs/158625862908` |

Public job logs were not claimed without authenticated log download; local gated Flutter remains **1156 PASS / 1 SKIP**. Skipped test: live v11 backup drain. Analyze locally: 29 infos. Documentation-only tips are not claimed as recursive five-check pins. Timeouts: none on the exact-SHA CI jobs.

---

## 7. Requirement Coverage Matrix (product statuses unchanged)

| ID | Product / InitialStatus preserved | Bounded DEV evidence this package | Not claimed |
| --- | --- | --- | --- |
| COIN-01 | DESIGN | Coin-only five-path harness on canonical ledger | Product five-path shops; bullion; COIN-01 completion |
| COIN-02 | PARTIAL | Integer catalogued coin identities; never mapped to gold/silver/currency | Valid bullion unit |
| COIN-03 | PLANNED | Per-identity WAC, realized managerial margin, informational market/bubble | Formal valuation / statutory P&L |
| COIN-04 | BASELINE | Backup child-line roundtrip preserved; live-path child-line QA | Product live-path completion |
| ACC-03/12/13/15/16/17 | preserved | Integer Toman; identity isolation; original-cost returns; residual | Open historical WAC policies |
| ACC-22/23/24 | preserved | Five-path consumers; confirmed vs operational; cutoff | Product report pages / RPT-14 |
| FX-01/02/03 | PARTIAL | E2-D regressions preserved | FX product completion |
| FX-04 / ACC-20/21 | open / POLICY | unchanged | Policy closure |
| GATE-06 / E3 | open | unchanged | Design approval / shared PB industry config |

---

## 8. Preserved baselines and remaining limitations

- E2-D remains **ACCEPTED — BOUNDED DEV SCOPE ONLY** at `ae37d91…`. Do not reopen without a concrete regression.
- E2-C5 / isolated C4 / B5 / C5 recovery remain preserved.
- Optional transport COGS precondition remains a guarded DEV offline path, now extended to cost-consuming coin sales; not universal production server enforcement.
- Bullion, gram-based Parsian, coin-to-gold, TX-16, FX fees, FX-to-FX, F16, C4 commercial activation, D6/D7/D8, E2-F, E3, RPT-14, GATE-06, professional UI redesign, and Rial migration are out of scope.
- Historical 1400 coin carrying is not silently migrated.
- Live backup drain SKIP is not PASS.
- Independent DEV scope review has not been performed. This document does not self-accept.

**STOP: E2-D — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-E — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**
