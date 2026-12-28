# E2-TX-15 — Bounded Capture-Only Stocktake Implementation Evidence (DEV)

**Package status:** **E2-TX-15 IMPLEMENTATION — OWNER-AUTHORIZED IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**  
**Date:** 2026-12-28  
**This document:** bounded DEV implementation evidence for capture-only observational stocktake. It is **not** independent implementation acceptance, **not** product acceptance, and **not** a merge/production authorization.  
**Independent corrected-scope acceptance:** [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) on pointer `c2655aefa2b104d7040b5c95cb98d93bca949011` / blob `5385554b63d7e69329784cf993f23c83733765f8`.  
**Accepted scope document:** `docs/stabilization/E2TX-CORE-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-27.md`.  
**Owner decision package:** `docs/stabilization/E2TX15-OWNER-DECISION-PACKAGE-2026-12-28.md`.  
**E2-TX-14 bounded DEV closure:** independent acceptance [`6530202273`](https://github.com/sepehrraeisi/ZAR/pull/244#pullrequestreview-6530202273). TX-14/GLD-03 remain product **PLANNED**.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **TX-15**. Related: **MLT-03**.  
**Remain product-incomplete / open:** **TX-15** and **MLT-03** stay PLANNED. **TX-16/17/18** stay PLANNED. **GATE-06** OPEN.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

**Bounded implementation label:** capture-only observational stocktake. Shortage posting, surplus posting, process-loss accounting, commercial C4 activation, TX-16, E3 and GATE-06 are **not** included.

---

## 1. Explicit owner authorization

The owner explicitly approved:

| Decision | Selection |
| --- | --- |
| TX15-D1 | **A** — reject direct inventory-balance edit |
| TX15-D2 | **A** — capture-only observational stocktake |
| TX15-D3 | **No selection / DEFERRED** |
| TX15-D4 | **No selection / DEFERRED** |
| TX15-D5 | **No selection / DEFERRED** |
| TX15-D6 | **A** — preserve C4 laboratory-only conversion |
| TX15-D7 | **A** — display-only equivalent |

The owner authorized integrated engineering of **E2-TX-15 ONLY**, within the independently accepted bounded capture-only DEV scope.

Preserved distinction:

- E2-TX-15 DESIGN/SCOPE — **ACCEPTED**
- E2-TX-15 IMPLEMENTATION — **OWNER AUTHORIZED**
- E2-TX-15 IMPLEMENTATION — **NOT YET ACCEPTED**

This authorization does **not** include shortage posting, surplus posting, process-loss accounting, commercial C4 activation, TX-16 or E3. C4-D6 / C4-D7 / C4-D8 remain unresolved and are not TX15-D6 / TX15-D7.

---

## 2. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Accepted design/scope pointer | `c2655aefa2b104d7040b5c95cb98d93bca949011` |
| Accepted scope blob | `5385554b63d7e69329784cf993f23c83733765f8` |
| Independent scope acceptance | [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) |
| Owner decision package blob at start | `0ec17a3a0fac15dbdcc1bc81ecb0eb41da35e37e` |
| Accepted E2-TX-14 engineering SHA | `7d1d31f15e9c7d80cdfb70e7f7e07012e6d2e446` |
| Accepted E2-TX-14 engineering tree | `b3bee14f0ae22f32804fda9d607e6c640534b7a6` |
| Independent E2-TX-14 acceptance | [`6530202273`](https://github.com/sepehrraeisi/ZAR/pull/244#pullrequestreview-6530202273) |
| E2-TX-14 formal closure documentation | `f19ee7e47f78a44c5e2a66739a174862fcc0bd0c` |
| E2-TX-14 closure documentation pointer | `3a6713a03518bd222d48bb4d9a0be7e5ccce1bf1` |
| E2-TX-15 branch starting point | `3b6912d0b38013caf31bb1c5ac5a9f6a39b23b7f` |
| Requirements registry blob | `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` |
| Engineering SHA | `383057cd70b49f9581003b76a2f54632d2827653` |
| Engineering tree | `f8b04ea8567dfdfc3c739dcd005f6a7ec1b0687c` |
| Evidence documentation SHA | recorded in the following docs-only pointer commit |
| Documentation pointer | recorded in the following docs-only honesty tip |
| Implementation Draft | [#250](https://github.com/sepehrraeisi/ZAR/pull/250) Draft/unmerged |
| Exact-engineering CI pin | Draft [#251](https://github.com/sepehrraeisi/ZAR/pull/251) @ `383057c…` do-not-merge |
| Historical Draft #244 | Draft/unmerged; preserved at `3b6912d…` |
| Historical pins #245–#249 | preserved on their exact existing SHAs; accepted TX-14 pin #249 remains `7d1d31f…` |

Starting-boundary verification matched the authorized start. Tracked worktree was clean except pre-existing untracked helpers/shots, which were not committed.

---

## 3. Actual source routes reused

Existing code, not a replacement architecture:

| Route | Actual source |
| --- | --- |
| A. Physical inventory movement authority | `ZarPhysicalAssetMovement`; `cashboxQuantity` in `zar_accounting_ledger_store.dart` |
| B. Historical cutoff reconstruction | `asOf` on `cashboxQuantity` / reporting inventory valuation; confirmed vs operational scopes |
| C. WAC / SID ownership | homogeneous WAC pools; unique-piece SID; `owned` / `consignment` |
| D. Workspace / location scopes | workspace-scoped cashboxes; oracle location `vitrine-1` is a real cashbox |
| E. Canonical accounting writer | `ZarCanonicalLiveWriter` / `ZarPersistentAccountingRepository.runAtomic` / `POST /api/zar/accounting/post` — **not** used for stocktake |
| F. SQLite transaction boundaries | `ZarAccountingSqlite` schema 10; overlay table `zar_acct_stocktake_observations` |
| G. PocketBase hooks / authz / snapshot | `zar_accounting.js` snapshot + `zar_accounting_tx15.js` observe/list |
| H. Outbox / remap / replay | `stocktake_observation` drain after financial posts; exact-key replay |
| I. Product consumers | Cashbox DEV sheet; Home/Cashbox keep book quantity; reports overlay; Person financial state unchanged |
| J. Restricted reader | reports remain gated by `canViewSensitiveFinancial`; member cannot post stocktake |
| K. C4 lab isolation | `lab-c4-*` preserved; commercial transform still rejects |
| L. Legacy cash-count | remains `ZarCashEntryKind.adjustment`; not promoted |
| M. Exact decimal / native units | `ZarExactDecimal` / `ZarAssetPostingValidation` / server `zarTx15RequireObserved` |

---

## 4. Files changed and purposes

| Path | Purpose |
| --- | --- |
| `lib/domain/accounting/zar_stocktake_observation.dart` | Capture-only observation model, exact difference, fail-closed identity/unit/lineage |
| `lib/domain/accounting/zar_accounting.dart` | Barrel export |
| `lib/domain/accounting/zar_accounting_feature_flags.dart` | `stocktakeCaptureEnabled` default false |
| `lib/data/local/zar_accounting_ddl.dart` | Schema 10 additive overlay table |
| `lib/data/local/zar_accounting_sqlite_io.dart` | Persist/list/restore/pull/validate observations; schema 9 restore remains allowed |
| `lib/data/local/zar_accounting_sqlite_stub.dart` | Web stubs |
| `lib/data/local/zar_persistent_accounting_repository_impl.dart` | Owner-gated `recordStocktakeCapture`; never posts journals/movements |
| `lib/data/pocketbase/zar_pocketbase_repository.dart` | `POST /api/zar/accounting/stocktake/observe` |
| `lib/data/pocketbase/zar_cloud_offline_repository.dart` | Drain/lost-ack/replay for observational outbox rows |
| `lib/features/inventory/zar_observational_stocktake_sheet.dart` | DEV product sheet with Persian non-posting copy |
| `lib/features/inventory/cashbox_screen.dart` | Optional observational stocktake entry |
| `lib/features/reports/financial_reports_hub_screen.dart` | Observation overlay distinct from financial inventory |
| `lib/repository_phase_a2_app_v2.dart` | Wire Cashbox/Reports when flag+repo ready |
| `lib/main.dart` | Non-release lab dart-define enables capture |
| `server/pb_migrations/1793604716_zar_stocktake_observations.js` | Additive collection; hook-only writes; numbered below restore top |
| `server/pb_hooks/zar_accounting_tx15.js` | Independent server validation, book reconstruction, replay/conflict, adjust reject |
| `server/pb_hooks/zar_accounting.js` | Snapshot includes `stocktakeObservations` |
| `server/pb_hooks/zar_accounting_routes.pb.js` | Observe + adjust-reject routes; Record API deny |
| `test/accounting/zar_e2tx15_stocktake_capture_test.dart` | Local oracles and product-path widget |
| `test/accounting/zar_e2tx15_stocktake_http_test.dart` | Live disposable PocketBase HTTP |
| `test/accounting/zar_e2tx15_stocktake_http_recovery_test.dart` | Lost-ack, restore, corruption, H2 non-applicability |
| `test/accounting/zar_e2c5_disposable_pocketbase.dart` | Disposable TX-15 lab marker and non-owner member helper |
| `test/accounting/zar_e2h_bank_pos_check_http_recovery_test.dart` | Explicit timeouts on two E2-H HTTP recovery tests that timed out under full-suite load |
| `test/zar_domain_backup_v11_accounting_test.dart` / `test/zar_backup_v11_owner_auth_test.dart` | Backup fixtures include `stocktakeObservations` |

No second ledger, writer, reporting engine, or WAC/SID engine was added. No production migration. No workflow change.

---

## 5. Real product path

The DEV path is Cashbox → `ZarObservationalStocktakeSheet` → `recordStocktakeCapture`. The sheet shows موجودی دفتری, مقدار شمارش‌شده, اختلاف مشاهده‌شده, identity/unit/location/ownership/cutoff/reason, and the copy that recording a count does not adjust accounting inventory. Enabled actions labelled ثبت کسری / ثبت مازاد / اصلاح مانده / ثبت زیان ذوب are absent.

Feature remains disabled outside isolated tests and authorized non-release DEV lab (`ZAR_ACCOUNTING_FOUNDATION_LAB` and not release). GATE-06 remains OPEN. Professional UI was not redesigned.

Home and Cashbox continue to read movement-derived book inventory. Reports distinguish observation from financial inventory. Person financial projection is unchanged by a location count. Simple and Professional modes keep the same canonical financial source.

---

## 6. Independent numerical oracle matrix

Expected values are taken from the accepted scope, not from implementation outputs.

| Oracle | Independent expected | Dart/SQLite | PocketBase | Classification |
| --- | --- | --- | --- | --- |
| TX15-A | Book 75.000; counted 74.500; difference −0.500; on-hand 75.000; carrying 1,500,000,000; cash 100,000,000; journal/movement delta zero; same-key replay one observation | PASS | PASS | PASS |
| TX15-A2 | Later sale 1.000 g → book 74.000; remaining carrying 1,480,000,000; historical observation remains T_c / 75.000 / 74.500 / −0.500 after later movement, reopen, restore | PASS | PASS | PASS |
| TX15-B | Preserve C4 W2 lab oracle; commercial/display dest reject | PASS (preservation witness + C4 regressions) | C4 remains lab-only; no commercial PB C4 posting added | PASS |
| TX15-C | 100 g @740 → pure 74; 750-equivalent 98.666666666667; native gold:740 remains 100 g; no dest movement | PASS | N/A display-only | PASS |
| TX15-N1 | Direct overwrite 75.000 → 74.500 without movement rejects; financial identity unchanged | PASS | PASS (adjust route reject) | PASS |
| TX15-N2 | Shortage/surplus financial posting rejects because C4-D7 unresolved; observation remains valid | PASS | PASS | PASS |
| TX15-N3 | 100@740 → 98@750 process-loss posting rejects; C4-D6 unresolved | PASS | C4 lab poster remains fail-closed | PASS |

NEW E2-TX-15 witnesses: TX15-A, A2, N1, N2, capture negatives, positive/zero discrepancy, conflict replay, isolation, recovery.  
Preservation/regression witnesses: TX15-B, TX15-C, C4/C5, TX-14, E2-F/G/H.

---

## 7. Financial non-mutation proof

Local TX15-A compares full persistent financial identity before/after: events, journals, lines, movements, obligations, fulfilments, receipts, costBasis, accounts. Counts and hashes were not used as a substitute for that content comparison.

Observed TX15-A result:

- On-hand gold:750 on `vitrine-1` remains `75`
- Carrying remains `1500000000`
- Cash remains `100000000`
- Event/journal/movement counts unchanged
- Canonical financial identity JSON unchanged after capture and after same-key replay

HTTP TX15-A compares canonicalized snapshot financial identity before/after observe and replay. Observation rows and sync metadata are excluded from the financial-identity comparison and are asserted separately.

---

## 8. Authorization, isolation, historical cutoff

- Missing cutoff/reason/lineage, foreign location, wrong unit, invalid asset, FX, SKU-WAC, negative observed quantity, forged book, forged difference, member writer, anonymous HTTP, and foreign workspace reject atomically.
- Custody count on an owned-only till records book `0` and does not treat owned `75` as custody.
- Location `main` book basis is `0` when opening inventory is on `vitrine-1`.
- Two authorized workspaces on one disposable PocketBase cannot read or write each other's observations.
- Non-owner workspace member HTTP observe rejects; snapshot financial identity unchanged.
- Historical observation retains original cutoff, book, observed, difference, location and ownership after a later valid sale.
- Server reconstructs book quantity from movements at cutoff and rejects forged/stale client book.

---

## 9. Concurrency, recovery, backup, corruption

- Concurrent later sale does not rewrite the historical observation.
- Lost acknowledgement then exact replay yields one observation, zero financial effect, and empty pending outbox.
- SQLite reopen and backup/restore preserve original cutoff/book/observed/difference/identity/location/ownership/lineage.
- Corrupted difference or substituted identity/cutoff cannot become an accepted observation; pre-existing durable financial state remains intact.
- Accounting H2 checkpoints are event-post specific. Stocktake is not an `accounting_event` post, so those checkpoints are **not claimed**. The durable recovery boundary actually exercised is local persist + outbox drain + exact-key replay + snapshot pull.

---

## 10. Commands and classifications

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | PASS; 29 pre-existing infos; no errors/warnings |
| Focused local TX-15 `test/accounting/zar_e2tx15_stocktake_capture_test.dart` | PASS (11 tests) |
| Live TX-15 HTTP + recovery | PASS |
| Relevant C4 / TX-14 / backup / C5 / F / G / H local regressions | PASS |
| Live TX-14 / C5 / F / G / H HTTP regressions | PASS |
| C5 Dart parity | PASS 34/34 |
| C5 PB parity | PASS 34/34 |
| C5 corruption | PASS 13/13 |
| B5 sync lab / Dart shared / semantic negatives / PB parity | PASS |
| Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` | **1421 PASS / 1 SKIP** |
| Device QA | **NOT EXECUTED** |
| Production | **NOT EXECUTED** and unauthorized |

The SKIP is `test/zar_backup_v11_live_drain_test.dart` because `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` were unset. SKIP is not PASS.

### Intermediate failures and fixes

1. First full Flutter suite: **1418 PASS / 1 SKIP / 2 FAIL**. Failures were 30-second timeouts on E2-H recovery tests `plausible bank reallocation snapshot is rejected atomically` and `H-R5b collected-check same-aggregate snapshot is rejected atomically`. Isolated rerun of those two tests: **2 PASS**. Explicit 3-minute timeouts were added, matching other HTTP recovery tests. Assertions were not weakened.
2. Native-identity witness first failed because jewelry opening inventory is unsupported; the witness now counts an unacquired unique piece as book `0` and still rejects count `2`.
3. Non-owner member helper first failed with stale workspace epoch `0` vs `5`; the helper now reads the current epoch from the members list.
4. Earlier HTTP book reconstruction returned `0` until `zarTx15Plain` handled PocketBase JSONRaw without treating stringify byte arrays as payload. After that fix, TX15-A HTTP passed.
5. HTTP cashbox seed keys shorter than 16 characters were rejected; keys were lengthened.

---

## 11. Exact CI on engineering SHA

All five required checks SUCCESS on exact engineering SHA `383057cd70b49f9581003b76a2f54632d2827653`:

| Check | Conclusion | Check-run ID | Workflow / suite | head_sha |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | success | `161868275827` | suite `141517164667` | `383057cd70b49f9581003b76a2f54632d2827653` |
| flutter-checks | success | `161868258773` | Phase A2 Flutter CI `52336413466` | `383057cd70b49f9581003b76a2f54632d2827653` |
| pocketbase-authorization | success | `161868259472` | Phase A2 Flutter CI `52336413466` | `383057cd70b49f9581003b76a2f54632d2827653` |
| secrets-scan | success | `161868259323` | Supply Chain Checks `52336413481` | `383057cd70b49f9581003b76a2f54632d2827653` |
| dependency-sbom | success | `161868259762` | Supply Chain Checks `52336413481` | `383057cd70b49f9581003b76a2f54632d2827653` |

GitGuardian success was verified independently of the other checks. CI success is not independent acceptance. A documentation pointer is not a substitute for the engineering CI pin.

---

## 12. Requirement coverage

| ID | Product status | Bounded DEV evidence |
| --- | --- | --- |
| TX-15 | PLANNED | Capture-only observational stocktake implemented in isolated DEV; shortage/surplus/loss posting unimplemented |
| MLT-03 | PLANNED | C4 lab no-loss preserved; capture-only count does not complete melt-loss accounting |
| ACC-12 | BASELINE preserved | Exact decimal difference; no floating-point approximation |
| ACC-13 | BASELINE preserved | Native gram vs piece; silver distinct from gold; FX count rejected |
| ACC-14 | BASELINE preserved | Display equivalent remains non-posting; native gold:740 quantity unchanged |
| ACC-15 | BASELINE preserved | WAC/SID unchanged by observation |
| ACC-18 | PARTIAL preserved | Historical cutoff retained; no invented restatement policy |
| ACC-22 | BASELINE preserved | Home/Cashbox/Person/Reports keep canonical financial source |
| ACC-23 | PARTIAL preserved | Pending or confirmed count does not change confirmed or operational inventory |
| ACC-24 | PARTIAL preserved | Historical report cutoff retains original book quantity |
| RPT-14 | unchanged / incomplete | Observation overlay is distinct from financial inventory; product reporting incomplete |
| CAP / PRD / MIX / SYS related IDs | unchanged | Feature remains off outside isolated tests and non-release lab; no product-status promotion |

No invented requirement IDs. InitialStatus values unchanged.

---

## 13. Limitations

- TX-15 and MLT-03 remain PLANNED; this is bounded DEV evidence only.
- Shortage, surplus and process-loss posting remain blocked.
- C4-D6 / C4-D7 / C4-D8 remain unresolved.
- Commercial C4 remains unactivated.
- FX count is unsupported and rejected.
- SKU-WAC count remains deferred.
- Jewelry opening inventory remains unsupported; unique-piece capture uses existing purchase-derived identity.
- Product sheet currently defaults to gold:750 / gram / owned and current UTC cutoff; tests cover location/identity/cutoff explicitly.
- Feature flag remains off outside isolated tests and non-release lab.
- Device QA was not executed.
- Production was not executed.
- Live v11 backup drain SKIP is not PASS.
- Independent implementation review is pending. This package does not self-accept.

---

## 14. STOP

**STOP: E2-A THROUGH E2-H — ACCEPTED IN THEIR EXISTING BOUNDED DEV SCOPES.**  
**STOP: E2-TX-CORE DESIGN/SCOPE — ACCEPTED.**  
**STOP: E2-TX-14 IMPLEMENTATION — ACCEPTED — BOUNDED MANUFACTURED GOLD WAGE / DISCOUNT DEV SCOPE ONLY.**  
**STOP: E2-TX-15 IMPLEMENTATION — OWNER-AUTHORIZED IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**  
**STOP: E2-TX-16 / E3 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: C4-D6 / C4-D7 / C4-D8 — UNRESOLVED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next authorized action: independent implementation review of exact engineering snapshot `383057cd70b49f9581003b76a2f54632d2827653`. Do not start TX-16 or E3. Do not merge. Do not claim production readiness.
