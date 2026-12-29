# E2-TX-16 — FX Receipt Against Toman AR / Atomic Mixed Receipt Implementation Evidence (DEV)

**Package status:** **E2-TX-16 IMPLEMENTATION — OWNER-AUTHORIZED BOUNDED DEV IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT IMPLEMENTATION REVIEW.**  
**Date:** 2026-12-29  
**This document:** bounded DEV implementation evidence for receive-only FX settlement against recognized Toman AR, including atomic mixed Toman cash + FX receipt. It is **not** independent acceptance, **not** product acceptance, and **not** a merge/production authorization.  
**Independent corrected-scope acceptance:** [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) on pointer `c2655aefa2b104d7040b5c95cb98d93bca949011` / blob `5385554b63d7e69329784cf993f23c83733765f8`.  
**Accepted E2-TX-15 engineering:** `963185aae8c25cf6ebdce624d88d1d7ce515adcd` / tree `f1b96dbd487c07944cdf45eeba8529b1c82b1dcf`; independent acceptance [`6542358749`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6542358749).  
**Accepted scope document:** `docs/stabilization/E2TX-CORE-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-27.md`.  
**Owner decision package:** `docs/stabilization/E2TX16-OWNER-DECISION-PACKAGE-2026-12-29.md`. Historical prepared-only blob `fff9a78e74b22dc04e5e4dc812d69ed3a89c32a8` is preserved as the pre-authorization snapshot.  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **TX-16**. Related preserved: **FX-01 / FX-02 / FX-03** remain PARTIAL. **FX-04** and **ACC-20/21** remain DECISION. **TX-14 / TX-15 / TX-17 / TX-18** remain PLANNED.  
**Remain product-incomplete / open:** **TX-16** stays PLANNED. **GATE-06** OPEN.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

**Bounded implementation label:** receive-only FX against recognized Toman AR, plus atomic mixed Toman cash + FX receipt. AP payment with FX/gold/other assets, direct FX-to-FX, native FX advances, native recognized FX AR/AP, FX bank, gold/coin/silver/jewelry conversion settlement, official revaluation, E3 and GATE-06 are **not** included.

---

## 1. Explicit owner authorization

The owner explicitly approved:

| Decision | Selection |
| --- | --- |
| TX16-D1 | **A** — receive eligible FX against recognized Toman AR |
| TX16-D2 | **A** — keep native obligation identity; reject implicit Toman close |
| TX16-D3 | **A** — explicit agreed rate and rate time |
| TX16-D4 | **A** — defer direct FX-to-FX |
| TX16-D5 | **B** — atomic mixed Toman + FX receipt |
| TX16-D6 | **C + residual rule A** — reject fractional Toman; exact remainder stays on original Toman AR |
| TX16-D7 | **A** — market quote is display only |
| TX16-D8 | **A** — incoming FX carrying equals agreed Toman equivalent |
| TX16-D9 | **A** — no native FX advance expansion |
| TX16-D10 | **A** — linked original-cost reverse while pool remains intact |
| TX16-D11 | **A** — preserve accepted E2-H Toman rails |
| TX16-D12 | **B** — defer outgoing AP conversion |
| TX16-D13 | **A** — agreement is not receipt |
| TX16-D14 | **A** — fail-closed after WAC disposition |

The owner authorized integrated engineering of **E2-TX-16 ONLY**, within the independently accepted bounded DEV scope and the approved deferrals.

Preserved distinction:

- E2-TX-16 DESIGN/SCOPE — **ACCEPTED** under E2-TX-core
- E2-TX-16 IMPLEMENTATION — **OWNER-AUTHORIZED BOUNDED DEV IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT IMPLEMENTATION REVIEW**

This authorization does **not** include AP payment with FX/gold/other assets, direct FX-to-FX, native FX advances, native recognized FX AR/AP, FX bank, gold/coin/silver/jewelry conversion, FX-04, ACC-20/21, official revaluation, tax/translation, Rial migration, C4 shortage/surplus/process-loss, C4-D6/D7/D8, E3 or GATE-06.

---

## 2. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Accepted design/scope pointer | `c2655aefa2b104d7040b5c95cb98d93bca949011` |
| Accepted scope blob | `5385554b63d7e69329784cf993f23c83733765f8` |
| Independent scope acceptance | [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) |
| Accepted E2-TX-15 engineering SHA | `963185aae8c25cf6ebdce624d88d1d7ce515adcd` |
| Accepted E2-TX-15 engineering tree | `f1b96dbd487c07944cdf45eeba8529b1c82b1dcf` |
| Independent E2-TX-15 acceptance | [`6542358749`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6542358749) |
| E2-TX-15 formal closure documentation SHA | `1ee6cab05cda6c437f5105737699ce6f073bc57e` |
| E2-TX-15 formal closure documentation pointer | `507f81935e8dd0fcbd489b51845153be0525feef` |
| Starting docs tip | `199fe01bc98e444eab5019205f3277f01ff4949d` |
| Historical owner-decision package blob | `fff9a78e74b22dc04e5e4dc812d69ed3a89c32a8` |
| Requirements registry blob | `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` |
| Implementation branch | `feature/e2tx16-fx-ar-mixed-settlement-integration` |
| Engineering SHA | `4a171808fb8020771ba1f76b577dfecc04aa9e2c` |
| Engineering tree | `8115baf1b11967b71eada37fbf9189fef11785bc` |
| Implementation Draft | [#256](https://github.com/sepehrraeisi/ZAR/pull/256) Draft/unmerged; stacked on `feature/e2tx15-stocktake-capture-integration` |
| Exact-engineering CI pin | Draft [#257](https://github.com/sepehrraeisi/ZAR/pull/257) @ `4a17180…` do-not-merge; base `feature/e2c2-exact-weight-quotation` |
| Historical Draft #250 | Draft/unmerged; preserved at `199fe01…` |
| Historical pins #251–#255 | preserved on their exact existing SHAs |

Evidence documentation SHA `af48994d4ef08c6755e2b9becd989ac3987cb94f` is docs-only versus engineering `4a17180…`. The later documentation pointer records that evidence SHA. Those documentation SHAs are not recursive engineering CI pins.

---

## 3. Architecture

One ledger, one canonical writer, one `ZarReportingEngine`. No parallel accounting engine.

| Surface | Implementation |
| --- | --- |
| Canonical command types | `fxArConversionAgreement`, `fxArConversionReceipt`, `fxArConversionReceiptReversal` |
| Dart posting | `ZarTx16Conversion` + `ZarTx16ConversionPosting` called from `ZarPostAccountingEvent._buildEffects` |
| Writer | `ZarCanonicalLiveWriter.postTx16`, gated by `ZarAccountingFeatureFlags.fxArConversionSettlementEnabled` default **false** |
| SQLite | Existing atomic persist; replay/snapshot stored-content integrity; identity remap of `originalEventId` / `agreementEventId` |
| PocketBase | `server/pb_hooks/zar_accounting_tx16.js` on the existing `zar_accounting.js` post/snapshot/replay path; lab marker `ZAR_TX16_FX_AR_CONVERSION_DEV` / `meta.zarTx16FxArConversionDevEnabled` |
| WAC | Incoming acquire at agreed Toman equivalent; reverse subtracts original quantity and original carrying; current WAC is not substituted |
| CoA | Workspace `inventoryFx` `acct-1300` / `ar_control` `acct-1500` / cashbox cash. No revenue or COGS lines on conversion receipt |
| Five-path | Quick Add production bridge + Home / Cashbox / Person / Reports consumers |
| Feature gate | Isolated tests and non-release lab dart-define / disposable PB marker only. Release remains off |

Existing Toman collection guards `_assertCollectionTarget` and `zarAccountingAssertCollectionTarget` were **not** weakened. Native same-identity settlement remains the D2 path. Quick Add uses TX-16 only when an open recognized Toman AR exists and no native same-identity receive obligation is open.

Mixed reverse of an original receipt that included a Toman cash component stays **fail-closed** because D10 does not define a multi-component reverse contract.

---

## 4. D1–D14 implementation matrix

| Decision | Implemented bounded DEV behavior |
| --- | --- |
| D1 | Confirmed FX receipt against recognized `currency:TOMAN` AR posts Dr FX Inventory / Cr AR for the exact agreed Toman equivalent. Native FX identity is preserved. Obligation identity remains `currency:TOMAN`. |
| D2 | Native USD/gold obligations cannot be closed by Toman collection. Existing same-identity guards remain. |
| D3 | Agreed rate and rate time are required and stored. Market / last-trade / WAC / default substitution is rejected. Sealed agreement mutation or forged equivalent is rejected. |
| D4 | Direct FX-to-FX and fulfilment of a native USD obligation with EUR are rejected. Independent pools stay untouched. |
| D5 | Mixed Toman cash + FX receipt is one canonical event. Any invalid component rejects the whole event. Mixed AP payment is rejected. |
| D6 | Quantity × rate uses exact decimal arithmetic. Fractional Toman fail-closes. Exact integer remainder stays on the original Toman AR. Over-receipt is rejected. |
| D7 | Market quote is managerial display only. Missing quote is unavailable, not carrying substitution. Journals ignore market. |
| D8 | Received FX carrying equals agreed Toman equivalent and enters the real FX WAC pool. No sale revenue or revaluation P&amp;L. |
| D9 | Receipt without a recognized Toman AR is rejected. No native FX advance is created. |
| D10 | Immediate linked reverse restores original quantity, original carrying, original AR and original rate/time. Duplicate reverse is rejected. Mixed reverse fail-closes. |
| D11 | E2-H Toman POS remains Dr POS Clearing / Cr AR. FX bank is rejected. |
| D12 | Outgoing AP conversion remains rejected. No invented income/loss. |
| D13 | Agreement posts no journal or movement. Confirmed receipt is required before AR/FX change. |
| D14 | Reverse after intervening WAC sale holds/fail-closes if original quantity or original carrying is unavailable. |

---

## 5. Independent numerical oracles

Expected values were defined before engine execution. Observed values were not used as expected values.

### TX16-A — FX receipt

Opening: Toman AR `100,000,000`; USD `400`; carrying `40,000,000`; cash `50,000,000`; Bank A `50,000,000`. Agreement: receive `200` USD @ `300,000` = `60,000,000`.

| Cutoff | Independent expected | Dart / SQLite observed | PocketBase HTTP observed |
| --- | --- | --- | --- |
| T1 agreement only | AR `100,000,000`; USD `400`; carrying `40,000,000`; no journal/movement | Same | Same; journal count unchanged |
| T2 confirmed receipt | AR `40,000,000`; USD `600`; carrying `100,000,000`; cash/bank unchanged; revenue/COGS/FX P&amp;L `0`; Dr FX Inventory `60,000,000` / Cr AR `60,000,000` | Same; journal balanced; `acct-1300` debit `60,000,000`; `acct-1500` credit `60,000,000` | Same remaining/qty/carrying/cash/bank; `inventory_fx` net `100,000,000`; `ar_control` net `40,000,000`; `revenue_fx` `0` |
| T3 independent Toman collection `40,000,000` | AR `0`; cash `90,000,000`; T1/T2 historical cutoffs remain | Same; AR asOf T1 `100,000,000`; asOf T2 `40,000,000`; USD asOf T1 `400`; asOf T2 `600` | Same remaining `0` and cash `90,000,000` |

### TX16-B — Atomic mixed receipt

One event: `40,000,000` Toman cash + `200` USD × `300,000`.

| Independent expected | Dart / SQLite observed | PocketBase HTTP observed |
| --- | --- | --- |
| AR `0`; cash `90,000,000`; USD `600`; carrying `100,000,000`; revenue/COGS/FX P&amp;L `0`; Dr Cash `40,000,000` / Dr FX Inventory `60,000,000` / Cr AR `100,000,000`; one atomic journal | Same; one journal; debit = credit = `100,000,000` | Same remaining `0`; cash `90,000,000`; USD `600`; carrying `100,000,000` |

### TX16-C — Market display

After TX16-A: USD `600`; carrying `100,000,000`; market `310,000`; display `186,000,000`; no journal change; missing quote = unavailable.

| Path | Observed |
| --- | --- |
| Dart reporting / five-path | Missing quote text `ارزش بازار ناموجود`; quoted display `186000000`; `inventoryValuation` market `186,000,000`; financial identity unchanged; carrying `100,000,000`; net profit `0` |
| PocketBase dedicated market-display HTTP witness | **NOT EXECUTED** |

### TX16-D — Immediate linked reverse

After TX16-A T2 with intact pool: reverse original `200` USD / `60,000,000`.

| Independent expected | Dart / SQLite observed | PocketBase HTTP observed |
| --- | --- | --- |
| USD `400`; carrying `40,000,000`; AR `100,000,000`; cash/bank/revenue/COGS unchanged; Dr AR `60,000,000` / Cr FX Inventory `60,000,000`; duplicate reverse rejected | Same | Same USD/carrying/AR/cash; duplicate reverse rejected |

### Negative oracles

| Oracle | Independent expected | Dart / SQLite observed | PocketBase HTTP observed |
| --- | --- | --- | --- |
| N1 native USD remaining `600`; Toman collection | REJECT; remaining still `600` | REJECT; remaining `600`; books unchanged | REJECT; remaining `600`; server identity unchanged |
| N2 missing rate/time or market substitution | REJECT; no financial effect | REJECT; identity unchanged | REJECT for empty rate and `useMarketRate`; books unchanged |
| N3 USD fulfilment with EUR / direct USD→EUR | REJECT; pools untouched | REJECT; USD remaining `50`; EUR qty unchanged | REJECT of EUR receipt against native USD obligation |
| N4 200 USD advance without recognized AR | REJECT; cash/USD/AR unchanged | REJECT; identity unchanged | REJECT of missing AR target |
| N5 existing Toman POS | Dr POS Clearing / Cr AR unchanged | Same | Same; remaining AR after `10,000,000` POS = `90,000,000` |
| N6 `199` USD × `300,000` = `59,700,000` | Remaining AR `40,300,000`; over-receipt rejected | Same | Same remaining `40,300,000`; later `200` USD receipt rejected |
| N7 pay AP with FX | REJECT; no invented P&amp;L | REJECT of pay direction; identity unchanged | REJECT of pay direction |
| N8 `0.01` USD × `300,050` = `3,000.5` | REJECT; AR/qty/carrying/journals unchanged | REJECT; identity unchanged | REJECT; books unchanged |
| N9 mixed receipt with invalid FX component | REJECT ENTIRE EVENT; no cash-only partial | REJECT; cash remains `50,000,000`; identity unchanged | REJECT; cash remains `50,000,000`; server identity unchanged |
| N10 agreement before confirmed receipt | AR `100,000,000`; USD `400`; carrying `40,000,000`; no receipt journal | Same | Same; journal count unchanged |
| N11 reverse after sale of `300` USD | Remaining USD `300` / carrying `50,000,000`; reverse HOLD; AR unchanged | Same; remaining AR after N11 is not restored; financial identity unchanged | Same qty/carrying; reverse rejected; server identity unchanged |

---

## 6. Five-path product witnesses

One canonical DEV path is consumed by Quick Add, Home, Cashbox, Person and Reports under the isolated DEV gate. Harness-only submission is not claimed as complete product integration.

| Path | Observed |
| --- | --- |
| Quick Add | Production `postQuickAdd` with explicit confirmation, agreed rate/time and Toman AR target posted the TX-16 receipt: AR `40,000,000`; USD `600`; carrying `100,000,000`. Confirmation text includes person, target AR, FX identity/qty, rate/time, equivalent, optional cash and remaining AR. Agreement without confirmation is rejected. Native same-identity receive obligation keeps the accepted D2 path. |
| Home / Cashbox | After the Quick Add receipt, consumers report USD qty `600` and carrying `100,000,000`. |
| Person | Distinguishes original Toman AR `100,000,000`, remaining `40,000,000`, received FX identity/qty, and asOf T1/T2 remaining. Pending vs confirmed is distinct because agreement posts no fulfilment. |
| Reports | Consume canonical journal/movement. Revenue remains `0`. Restricted reader does not receive rate `300000` or carrying text. |
| Simple / Professional | Both UI modes consume the same production consumers. Professional redesign is out of scope. GATE-06 remains OPEN. |

Device QA of the Android UI is **NOT EXECUTED**.

---

## 7. Journal and WAC integrity

Valid FX receipt: Dr FX Inventory / Cr AR for the exact agreed Toman equivalent. Valid mixed receipt: Dr Cash + Dr FX Inventory / Cr AR. Reverse: Dr AR / Cr FX Inventory at original carrying. Total debits equal total credits. AR reduction equals authorized Toman consideration. No artificial FX P&amp;L, duplicate sale revenue, hidden write-off, or financial effect from market-only display.

Rejected events leave durable financial identity unchanged on the executed Dart and HTTP witnesses.

---

## 8. Persistence / replay / concurrency

| Witness | Observed |
| --- | --- |
| A. Exact FX receipt replay | Zero additional financial effect locally and after drain |
| B. Exact mixed receipt replay | Cash and FX did not duplicate after drain |
| C. Lost server ACK | Mixed receipt recovered once; no duplicate cash or FX |
| D. Crash / H2 | Distinct durable checkpoints `after_lot_before_accounting`, `after_accounting_before_lot`, `before_ops`, `after_ops`, `before_commit` were exercised; same database reopened; no half-applied conversion |
| E. Concurrent collection against same AR | Stale conversion receipt rejected atomically; independent AR/FX activity remained valid; server identity captured before and after rejected POST |
| F. Concurrent FX sale and conversion reverse | Reverse after intervening sale rejected; original qty/carrying checks remained inside the financial transaction |
| G. Restore / hydration | Original rate, time, identity, amount, movement, fulfilment and journal lineage preserved after drain/remap lookup by idempotency key |
| H. Cost/lineage corruption | Production `loadCompleteSnapshot()` rejected mutated conversion payload. Direct `applyServerAccountingSnapshot` alone was not used as cloud-pull evidence |
| I. Replay integrity | Mutated stored conversion content rejected before successful replay; corrupt stored record was not served as a healthy ACK |

No global financial-lineage rewrite was performed during remap. Only proven original event/obligation identity was remapped.

---

## 9. Additional material negatives

Executed on local and/or authoritative HTTP paths: wrong person, wrong AR target, native identity mismatch, unsupported gold identity, zero quantity, missing rate, forged equivalent, pay direction, FX bank payload, unauthorized/unauthenticated post, other workspace, flag off, duplicate fulfilment/reverse, conflicting identity, silent native conversion, deferred outgoing conversion. Each executed negative preserved durable financial identity.

Not every listed negative was separately executed as a dedicated HTTP case. Conflicting idempotency reuse and tampered original event/fulfilment lineage are covered by local replay mutation and production pull corruption witnesses. Restricted-reader omission is covered by the local five-path witness.

---

## 10. Commands and classifications

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | PASS; 29 pre-existing infos; no errors/warnings |
| Focused local TX-16 `test/accounting/zar_e2tx16_fx_ar_mixed_settlement_test.dart` | PASS (20 tests) |
| Live TX-16 HTTP `test/accounting/zar_e2tx16_fx_ar_mixed_http_test.dart` | PASS (5 tests) |
| Live TX-16 recovery `test/accounting/zar_e2tx16_fx_ar_mixed_http_recovery_test.dart` | PASS (7 tests) |
| Combined TX-16 HTTP + recovery | PASS (12 tests) |
| Local accepted regression slice | **233 PASS / 1 FAIL**. Failure was a 30-second C4 W16 PocketBase timeout under parallel load. Isolated rerun of `zar_e2c4_noloss_transformation_lab_test.dart`: **27 PASS**. Assertions were not weakened. |
| Live HTTP/sync regressions with C5/B5 flags, `--concurrency=1` | **126 PASS / 0 SKIP** |
| Isolated C3 suite after the exact-SHA full-suite C3-R3a failure | **41 PASS** |
| First flagged full Flutter, pre-cleanup working tree | **1501 PASS / 1 SKIP** |
| Second flagged full Flutter on exact engineering SHA | **1500 PASS / 1 SKIP / 1 FAIL**. Unique failure: C3-R3a `recv.allowed` false with `تعهد تحویل پیوندخورده برای احراز صنفی موجود نیست.` Isolated C3-R3a and full C3 suite later **PASS**. Assertions were not weakened. FAIL is not PASS. |
| Final flagged full Flutter on exact engineering SHA `4a171808fb8020771ba1f76b577dfecc04aa9e2c` with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` | **1501 PASS / 1 SKIP** |
| Device QA | **NOT EXECUTED** |
| Production | **NOT EXECUTED** and unauthorized |
| PocketBase TX16-C dedicated market-display HTTP witness | **NOT EXECUTED** |

The SKIP is `test/zar_backup_v11_live_drain_test.dart` because `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` were unset. SKIP is not PASS.

### Intermediate failures and fixes

1. Local replay mutated-content test first expected a throw; `_captureDomainWrite` returns a denied result. The test now asserts denial and unchanged identity. `writer.postTx16` still throws `FormatException`.
2. N3 originally posted a valid same-identity USD receive. The witness now attempts TX-16 against a native USD obligation with EUR and requires both pools unchanged.
3. Quick Add widget test required a Material ancestor. The sheet is wrapped in `Scaffold`.
4. HTTP snapshot identity compares flaked on unstable map/list order. Comparisons now canonicalize keys and list order. Assertions were not weakened.
5. Other-workspace HTTP post can surface `ZarMembershipRevokedException` rather than `ZarPocketBaseException`. The test accepts either rejection and still proves original books unchanged.
6. Recovery receipt payload first used the cash amount as `cashboxId`. The payload now uses `main`.
7. Drain remaps local event IDs to server IDs. Hydration lookup uses the idempotency key.
8. Analyze first failed on hydrate/class/switch/unused-import issues. Those were fixed. Analyze now PASS with infos only.
9. Unflagged full Flutter was stopped because required C5/B5 flags were missing. That run is **NOT** the required suite.
10. Exact-SHA full Flutter first failed C3-R3a under full-suite load. Isolated C3 passed. Final required full Flutter then **1501 PASS / 1 SKIP**. Historical FAIL remains recorded.

---

## 11. Exact CI on engineering SHA

All five required checks SUCCESS on exact engineering SHA `4a171808fb8020771ba1f76b577dfecc04aa9e2c`:

| Check | Conclusion | Check-run ID | Workflow / suite | head_sha |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | success | `162737011546` | suite `142229374660` | `4a171808fb8020771ba1f76b577dfecc04aa9e2c` |
| flutter-checks | success | `162737019868` | Phase A2 Flutter CI `52592406852` / suite `142229884226` | `4a171808fb8020771ba1f76b577dfecc04aa9e2c` |
| pocketbase-authorization | success | `162737019290` | Phase A2 Flutter CI `52592406852` / suite `142229884226` | `4a171808fb8020771ba1f76b577dfecc04aa9e2c` |
| secrets-scan | success | `162737019790` | Supply Chain Checks `52592406817` / suite `142229884138` | `4a171808fb8020771ba1f76b577dfecc04aa9e2c` |
| dependency-sbom | success | `162737019129` | Supply Chain Checks `52592406817` / suite `142229884138` | `4a171808fb8020771ba1f76b577dfecc04aa9e2c` |

GitGuardian success was verified independently of the other checks. CI success is not independent acceptance. A documentation pointer is not a substitute for the engineering CI pin. Workflows were not modified.

---

## 12. Requirement coverage

| ID | Product status | Bounded DEV evidence |
| --- | --- | --- |
| TX-16 | PLANNED | Owner-authorized bounded DEV receipt/mixed receipt implemented on engineering `4a17180…`; **NOT ACCEPTED**; pending independent implementation review |
| FX-01 / FX-02 / FX-03 | PARTIAL preserved | E2-D same-identity FX unchanged; TX-16 does not complete FX product IDs |
| FX-04 | DECISION preserved | Market remains display-only; official FX open |
| ACC-20 / ACC-21 | DECISION preserved | No official revaluation or recognition-policy change |
| TX-14 / TX-15 / TX-17 / TX-18 | PLANNED preserved | Unchanged |
| GATE-06 | OPEN | Professional UI redesign out of scope |

No invented requirement IDs. InitialStatus values unchanged.

---

## 13. Limitations

- TX-16 remains PLANNED; this is bounded DEV evidence only and is **NOT ACCEPTED**.
- Mixed reverse remains fail-closed because D10 has no multi-component reverse contract.
- AP payment with FX/gold/other assets remains deferred.
- Direct FX-to-FX, native FX advances, native recognized FX AR/AP, FX bank and gold/coin/silver/jewelry conversion remain deferred.
- FX-04 and ACC-20/21 remain DECISION.
- Feature flag remains off outside isolated tests and non-release lab.
- Device QA was not executed.
- Production was not executed.
- Live v11 backup drain SKIP is not PASS.
- PocketBase dedicated TX16-C market-display HTTP witness was not executed.
- Exact-SHA full Flutter previously recorded **1500 PASS / 1 SKIP / 1 FAIL** on C3-R3a; isolated C3 later passed; final required suite **1501 PASS / 1 SKIP**. Historical FAIL is not erased.
- Independent implementation review has not started. Cursor cannot self-accept.
- C4-D6 / C4-D7 / C4-D8 remain unresolved.
- E3 remains **NOT STARTED / NOT AUTHORIZED**.
- GATE-06 remains **OPEN**.
- ECC remains FALLBACK.

---

## 14. STOP

**STOP: E2-A THROUGH E2-H — ACCEPTED IN THEIR EXISTING BOUNDED DEV SCOPES.**  
**STOP: E2-TX-14 — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-TX-15 — ACCEPTED — BOUNDED OBSERVATIONAL STOCKTAKE CAPTURE-ONLY DEV SCOPE ONLY.**  
**STOP: E2-TX-16 DESIGN/SCOPE — ACCEPTED UNDER E2-TX-CORE.**  
**STOP: E2-TX-16 IMPLEMENTATION — OWNER-AUTHORIZED BOUNDED DEV IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT IMPLEMENTATION REVIEW.**  
**STOP: E3 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: C4-D6 / C4-D7 / C4-D8 — UNRESOLVED.**  
**STOP: FX-04 / ACC-20 / ACC-21 — OPEN.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next permitted action: independent implementation review of the exact E2-TX-16 engineering SHA `4a171808fb8020771ba1f76b577dfecc04aa9e2c` and this evidence. Do not merge. Do not claim production readiness. Do not self-accept.
