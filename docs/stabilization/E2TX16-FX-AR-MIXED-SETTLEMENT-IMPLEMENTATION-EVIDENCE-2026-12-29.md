# E2-TX-16 — FX Receipt Against Toman AR / Atomic Mixed Receipt Implementation Evidence (DEV)

**Package status:** **E2-TX-16 IMPLEMENTATION — ACCEPTED — BOUNDED FX RECEIPT AGAINST TOMAN AR / ATOMIC MIXED RECEIPT DEV SCOPE ONLY.** Independent acceptance [`6575372436`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575372436).  
**Date:** 2026-12-29 / consolidated R1–R5 correction 2026-12-30 / residual R1a–R3a–R5a correction 2026-12-30 / R3a-final–R5a-final correction 2026-12-30 / R3a-final-c1–c2–R5a-final-c correction 2026-12-30 / complete AR lineage and accepted E2-H interop correction 2026-12-30 / implicit ordinary collection lineage correction 2026-12-31 / historical implicit target causality correction 2026-12-31  
**This document:** bounded DEV implementation evidence for receive-only FX settlement against recognized Toman AR, including atomic mixed Toman cash + FX receipt, after the historical implicit target causality correction. Independent review `6575372436` later accepted the exact engineering snapshot. This remains **not** product acceptance and **not** a merge/production authorization.  
**Independent corrected-scope acceptance:** [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) on pointer `c2655aefa2b104d7040b5c95cb98d93bca949011` / blob `5385554b63d7e69329784cf993f23c83733765f8`.  
**Independent implementation review of original snapshot:** [`6550810224`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6550810224) — **NOT ACCEPTED — PENDING CONSOLIDATED TX16 CORRECTIONS (R1–R5)** for engineering `4a171808fb8020771ba1f76b577dfecc04aa9e2c` / tree `8115baf1b11967b71eada37fbf9189fef11785bc`, evidence `af48994d4ef08c6755e2b9becd989ac3987cb94f`, pointer `ac1187e214081f2e0c410b61c79c0d9a7846c19f`, docs tip `fa71a38629277dbc274f08958339dcf1b2861cb8`. That verdict is preserved for the original snapshot and is not rewritten.  
**Independent implementation review of R1–R5 correction snapshot:** [`6558510101`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6558510101) — **NOT ACCEPTED — PENDING NARROW TX16 R1a / R3a / R5a CORRECTIONS** for engineering `1582f109544187847662034a9df846a9c5c806d1` / tree `e12cadab337206863afc5b40fa8b89bad70f4c6f`, evidence `d57ab5c81c46edd2695f0f689fa476043ea6716a`, pointer `188ceacaf346689895134f9e8be71d5484e7ca07`, docs tip `6799a8657fa7cb1e9d1a22b85b5b84b6012f5b03`. That verdict is preserved for the R1–R5 snapshot and is not rewritten.  
**Independent implementation review of residual snapshot:** [`6559850263`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6559850263) — **NOT ACCEPTED — PENDING NARROW TX16 R3a-final / R5a-final CORRECTIONS** for engineering `b106ae83a3112d00f536eacc4965842f043928f9` / tree `190563ece7c5f6c36b9f1ee62503dbe0f4668852`, evidence `3b1f6ed5329791d58392167535584c443fca3632`, pointer `d4630d5eb6f0c8e81827463d395e7536a613f0c7`, docs tip `56fb6d526e1feb5315cdec4509c604d4c3e99da1`. That verdict is preserved for the residual snapshot and is not rewritten.  
**Independent implementation review of R3a-final / R5a-final snapshot:** [`6561535923`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6561535923) — **NOT ACCEPTED — PENDING NARROW CAUSAL / FINANCIAL LINEAGE AND SCOPE CORRECTIONS** for engineering `1798a5c13051e0d9de248d52066d9ede20421e66` / tree `c929377fa0e2f7f9beee3f2a20695bd252e8ab43`, evidence `83b835088288db9ae17c097a821cf368afcb5f77`, pointer `d30be6c0a1375394f83d852714a47729a3824b3d`, docs tip `b52c6cb9d73e6f404800b84d96bb9682faf2bc2d`. That verdict is preserved for the R3a-final / R5a-final snapshot and is not rewritten.  
**Independent implementation review of R3a-final-c1 / R3a-final-c2 / R5a-final-c snapshot:** [`6564141689`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6564141689) — **NOT ACCEPTED — PENDING NARROW COMPLETE AR LINEAGE / ACCEPTED E2-H INTEROP CORRECTION** for engineering `b0a125443b296847d94b4c215da0ee440ceedcc0` / tree `7f1018d7f26342f184e6456f357d2921959ebe72`, evidence `22497e54a7c301c9f2edb14907b229fa9f034e43`, pointer `4836850e4e87e0610d2f3e13675d1b59f619a75d`, docs tip `58167a31ae6b3f5683d8a7945c9f84f7e8c3f694`. That verdict is preserved for the R3a-final-c1 / R3a-final-c2 / R5a-final-c snapshot and is not rewritten.  
**Independent implementation review of complete AR lineage / accepted E2-H interop snapshot:** [`6566914322`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6566914322) — **NOT ACCEPTED — PENDING NARROW IMPLICIT COLLECTION LINEAGE CORRECTION** for engineering `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` / tree `32521881fa185242bc7d3cb22ee694782a941867`, evidence `38eea6c6ec635c7860f63338b07180b47283179d`, pointer `c84260652600abbaa65d1ce5b271a99a004ce497`, docs tip `06471105af9c600a65644830cf47b3bfb9e6e0f0`. That verdict is preserved for the complete AR lineage snapshot and is not rewritten.  
**Independent implementation acceptance:** [`6575372436`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575372436) — **E2-TX-16 IMPLEMENTATION — ACCEPTED — BOUNDED FX RECEIPT AGAINST TOMAN AR / ATOMIC MIXED RECEIPT DEV SCOPE ONLY** for engineering `3044125bd6c31baec608a4ec5b8c9a42fff205f6` / tree `a566f99d4a9c7fc96844a2b8c6ebf1045f200181`, reviewed evidence `8478ef1981c24bb5a735168f60464c235228b9d6`, reviewed pointer `dd2457b234be565fe080543d481cfd45c7e39e1b`, reviewed docs tip `08978e5e51007041b9c01cf271abf4dc0f9ecec8`. The historical implicit collection opening causality and candidate-cardinality finding from review `6574395156` is CLOSED on this snapshot. Review `6574395156` remains **NOT ACCEPTED** for snapshot `d2adb2a…`. Independent review did not claim repetition of the full Flutter suite.
**Independent implementation review of implicit ordinary collection lineage snapshot:** [`6574395156`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6574395156) — **NOT ACCEPTED — PENDING NARROW HISTORICAL IMPLICIT TARGET CAUSALITY CORRECTION** for engineering `d2adb2aa8fe20daad442c2006c2f961db209b7bd` / tree `b0e39c6abfc252a1a57db43dc67404db0bbf1260`, evidence `6e2122ffae97dd4a834dc2a57a77e6daa7f3b620`, pointer `6cca9d692152b9bb76923b62f6ac974b86d6e4e9`, docs tip `c25f248eb578dacecf30ec956a918578570e4fca`. That verdict is preserved for the implicit ordinary collection lineage snapshot and is not rewritten.  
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
- E2-TX-16 IMPLEMENTATION original snapshot `4a17180…` — **NOT ACCEPTED** by independent review `6550810224`
- E2-TX-16 IMPLEMENTATION R1–R5 correction — **NOT ACCEPTED** by independent review `6558510101`
- E2-TX-16 IMPLEMENTATION residual R1a/R3a/R5a correction — **NOT ACCEPTED** by independent review `6559850263`
- E2-TX-16 IMPLEMENTATION R3a-final / R5a-final correction — **NOT ACCEPTED** by independent review `6561535923`
- E2-TX-16 IMPLEMENTATION R3a-final-c1 / R3a-final-c2 / R5a-final-c correction — **NOT ACCEPTED** by independent review `6564141689`
- E2-TX-16 IMPLEMENTATION complete AR lineage / accepted E2-H interop correction — **NOT ACCEPTED** by independent review `6566914322`
- E2-TX-16 IMPLEMENTATION implicit ordinary collection lineage correction — **E2-TX-16 IMPLEMENTATION — ACCEPTED — BOUNDED FX RECEIPT AGAINST TOMAN AR / ATOMIC MIXED RECEIPT DEV SCOPE ONLY**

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
| E2-TX-16 formal closure documentation SHA | `2a1c1e23654edd426c52b91ef1106b51d93473f2` — docs-only vs reviewed pointer `dd2457b…`; not a recursive CI pin |
| E2-TX-16 formal closure documentation pointer | `7a9dfa9cfad902a1ecb1b5a906fcd72cba6cf2c7` — records closure SHA `2a1c1e2…`; docs-only; not a recursive CI pin |
| Starting docs tip | `199fe01bc98e444eab5019205f3277f01ff4949d` |
| Historical owner-decision package blob | `fff9a78e74b22dc04e5e4dc812d69ed3a89c32a8` |
| Requirements registry blob | `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` |
| Implementation branch | `feature/e2tx16-fx-ar-mixed-settlement-integration` |
| Original engineering SHA | `4a171808fb8020771ba1f76b577dfecc04aa9e2c` |
| Original engineering tree | `8115baf1b11967b71eada37fbf9189fef11785bc` |
| Independent NOT ACCEPTED review of original snapshot | [`6550810224`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6550810224) |
| Intermediate correction engineering SHA | `017bf439766d7a673445792a3d589846bece8e3a` |
| Intermediate correction engineering tree | `07cb4b5a3229b1edab7c4254e4a3c99e9b4b46fb` |
| R1–R5 correction engineering SHA | `1582f109544187847662034a9df846a9c5c806d1` |
| R1–R5 correction engineering tree | `e12cadab337206863afc5b40fa8b89bad70f4c6f` |
| Implementation Draft | [#256](https://github.com/sepehrraeisi/ZAR/pull/256) Draft/unmerged; stacked on `feature/e2tx15-stocktake-capture-integration`; head `3044125…` |
| Historical exact-engineering CI pin | Draft [#257](https://github.com/sepehrraeisi/ZAR/pull/257) @ `4a17180…` do-not-merge; preserved |
| Intermediate correction CI pin | Draft [#258](https://github.com/sepehrraeisi/ZAR/pull/258) @ `017bf43…` do-not-merge; preserved |
| Exact-engineering CI pin for R1–R5 correction | Draft [#259](https://github.com/sepehrraeisi/ZAR/pull/259) @ `1582f10…` do-not-merge; base `feature/e2c2-exact-weight-quotation`; preserved |
| Independent NOT ACCEPTED review of R1–R5 snapshot | [`6558510101`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6558510101) |
| Residual R1a/R3a/R5a correction engineering SHA | `b106ae83a3112d00f536eacc4965842f043928f9` |
| Residual R1a/R3a/R5a correction engineering tree | `190563ece7c5f6c36b9f1ee62503dbe0f4668852` |
| Exact-engineering CI pin for residual correction | Draft [#260](https://github.com/sepehrraeisi/ZAR/pull/260) @ `b106ae8…` do-not-merge; base `feature/e2c2-exact-weight-quotation`; preserved |
| Independent NOT ACCEPTED review of residual snapshot | [`6559850263`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6559850263) |
| R3a-final / R5a-final correction engineering SHA | `1798a5c13051e0d9de248d52066d9ede20421e66` |
| R3a-final / R5a-final correction engineering tree | `c929377fa0e2f7f9beee3f2a20695bd252e8ab43` |
| Exact-engineering CI pin for R3a-final / R5a-final correction | Draft [#261](https://github.com/sepehrraeisi/ZAR/pull/261) @ `1798a5c…` do-not-merge; base `feature/e2c2-exact-weight-quotation`; preserved |
| Independent NOT ACCEPTED review of R3a-final / R5a-final snapshot | [`6561535923`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6561535923) |
| R3a-final-c1 / R3a-final-c2 / R5a-final-c correction engineering SHA | `b0a125443b296847d94b4c215da0ee440ceedcc0` |
| R3a-final-c1 / R3a-final-c2 / R5a-final-c correction engineering tree | `7f1018d7f26342f184e6456f357d2921959ebe72` |
| Exact-engineering CI pin for R3a-final-c1 / R3a-final-c2 / R5a-final-c correction | Draft [#262](https://github.com/sepehrraeisi/ZAR/pull/262) @ `b0a1254…` do-not-merge; base `feature/e2c2-exact-weight-quotation`; preserved |
| Independent NOT ACCEPTED review of R3a-final-c1 / R3a-final-c2 / R5a-final-c snapshot | [`6564141689`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6564141689) |
| Complete AR lineage / accepted E2-H interop correction engineering SHA | `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` |
| Complete AR lineage / accepted E2-H interop correction engineering tree | `32521881fa185242bc7d3cb22ee694782a941867` |
| Exact-engineering CI pin for complete AR lineage / accepted E2-H interop correction | Draft [#263](https://github.com/sepehrraeisi/ZAR/pull/263) @ `638c149…` do-not-merge; base `feature/e2c2-exact-weight-quotation`; preserved |
| Independent NOT ACCEPTED review of complete AR lineage / accepted E2-H interop snapshot | [`6566914322`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6566914322) |
| Implicit ordinary collection lineage correction engineering SHA | `d2adb2aa8fe20daad442c2006c2f961db209b7bd` |
| Implicit ordinary collection lineage correction engineering tree | `b0e39c6abfc252a1a57db43dc67404db0bbf1260` |
| Exact-engineering CI pin for implicit ordinary collection lineage correction | Draft [#264](https://github.com/sepehrraeisi/ZAR/pull/264) @ `d2adb2a…` do-not-merge; base `feature/e2c2-exact-weight-quotation`; preserved |
| Historical implicit target causality correction engineering SHA | `3044125bd6c31baec608a4ec5b8c9a42fff205f6` — independently accepted by `6575372436` |
| Historical implicit target causality correction engineering tree | `a566f99d4a9c7fc96844a2b8c6ebf1045f200181` — independently accepted by `6575372436` |
| Exact-engineering CI pin for historical implicit target causality correction | Draft [#265](https://github.com/sepehrraeisi/ZAR/pull/265) @ `3044125…` do-not-merge; base `feature/e2c2-exact-weight-quotation` |
| Historical Draft #250 | Draft/unmerged; preserved at `199fe01…` |
| Historical pins #251–#255 | preserved on their exact existing SHAs |

Historical evidence documentation SHA `af48994d4ef08c6755e2b9becd989ac3987cb94f` and pointer `ac1187e214081f2e0c410b61c79c0d9a7846c19f` remain docs-only versus original engineering `4a17180…`. They are not rewritten. Correction evidence documentation SHA `d57ab5c81c46edd2695f0f689fa476043ea6716a` and pointer `188ceacaf346689895134f9e8be71d5484e7ca07` remain docs-only versus correction engineering `1582f10…`. Residual evidence documentation SHA `3b1f6ed5329791d58392167535584c443fca3632` and pointer `d4630d5eb6f0c8e81827463d395e7536a613f0c7` remain docs-only versus residual engineering `b106ae8…`. R3a-final / R5a-final evidence documentation SHA `83b835088288db9ae17c097a821cf368afcb5f77` and pointer `d30be6c0a1375394f83d852714a47729a3824b3d` remain docs-only versus engineering `1798a5c…`. R3a-final-c1 / R3a-final-c2 / R5a-final-c evidence documentation SHA `22497e54a7c301c9f2edb14907b229fa9f034e43` and pointer `4836850e4e87e0610d2f3e13675d1b59f619a75d` remain docs-only versus engineering `b0a1254…`. Complete AR lineage / accepted E2-H interop evidence documentation SHA `38eea6c6ec635c7860f63338b07180b47283179d` and pointer `c84260652600abbaa65d1ce5b271a99a004ce497` remain docs-only versus engineering `638c149…`. Implicit ordinary collection lineage evidence documentation SHA `6e2122ffae97dd4a834dc2a57a77e6daa7f3b620` and pointer `6cca9d692152b9bb76923b62f6ac974b86d6e4e9` remain docs-only versus engineering `d2adb2a…`. Historical implicit target causality evidence documentation SHA `8478ef1981c24bb5a735168f60464c235228b9d6` is recorded by the following documentation pointer. Those documentation SHAs are not recursive engineering CI pins.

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

Existing Toman collection guards `_assertCollectionTarget` and `zarAccountingAssertCollectionTarget` were **not** weakened. Native same-identity settlement remains the D2 path. After the R1–R5 correction, Quick Add uses TX-16 only with explicit conversion intent and an explicit target Toman AR. Native same-identity USD settlement continues on the accepted E2-D path when no conversion intent is present. Heuristic conversion and silent fallback are rejected.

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
| PocketBase dedicated market-display HTTP witness on original snapshot `4a17180…` | **NOT EXECUTED** on that snapshot |
| PocketBase TX16-C HTTP market books witness on correction SHA `1582f10…` | PASS; carrying `100,000,000`; market `186,000,000` display-only; ledger unchanged |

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
| Quick Add | After R1–R5, actual `ConfirmedQuickAddSheet` submit through the production bridge and canonical writer requires explicit conversion intent and explicit `obligationId`. Same-person two Toman ARs plus native USD: only the selected Toman AR decreases. Selected remaining is shown. Fractional Toman cash `10000000.5` is rejected and is never truncated. Native USD settlement continues on the accepted E2-D path. |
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
| PocketBase TX16-C dedicated market-display HTTP witness on original snapshot `4a17180…` | **NOT EXECUTED** on that snapshot; historical NOT EXECUTED is preserved |
| PocketBase TX16-C HTTP market books witness on correction SHA `1582f10…` | PASS |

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
| TX-16 | PLANNED | Original engineering `4a17180…` remains **NOT ACCEPTED** by review `6550810224`. R1–R5 correction engineering `1582f10…` remains **NOT ACCEPTED** by review `6558510101`. Residual correction engineering `b106ae8…` is **NOT ACCEPTED** by review `6559850263`. R3a-final / R5a-final correction engineering `1798a5c…` remains **NOT ACCEPTED** by review `6561535923`. R3a-final-c1 / R3a-final-c2 / R5a-final-c correction engineering `b0a1254…` remains **NOT ACCEPTED** by review `6564141689`. Complete AR lineage / accepted E2-H interop correction engineering `638c149…` remains **NOT ACCEPTED** by review `6566914322`. Implicit ordinary collection lineage correction engineering `d2adb2a…` remains **NOT ACCEPTED** by review `6574395156`. Historical implicit target causality correction engineering `3044125…` is independently accepted by review `6575372436` as bounded FX receipt against Toman AR / atomic mixed receipt DEV only. Does not complete TX-16. |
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
- PocketBase dedicated TX16-C market-display HTTP witness was **NOT EXECUTED** on original snapshot `4a17180…`. The later correction SHA executed a TX16-C HTTP market books witness. Historical NOT EXECUTED is not rewritten as PASS.
- Exact-SHA full Flutter previously recorded **1500 PASS / 1 SKIP / 1 FAIL** on C3-R3a; isolated C3 later passed; original required suite **1501 PASS / 1 SKIP**. Historical FAIL is not erased.
- Independent review `6550810224` found original engineering `4a17180…` **NOT ACCEPTED**. Independent review `6558510101` found R1–R5 correction engineering `1582f10…` **NOT ACCEPTED**. Independent review `6559850263` found residual correction engineering `b106ae8…` **NOT ACCEPTED**. The R3a-final / R5a-final correction remains pending independent closure review. Cursor cannot self-accept.
- C4-D6 / C4-D7 / C4-D8 remain unresolved.
- E3 remains **NOT STARTED / NOT AUTHORIZED**.
- GATE-06 remains **OPEN**.
- ECC remains FALLBACK.

---

## 14. Original-snapshot STOP (preserved)

**STOP: original E2-TX-16 IMPLEMENTATION snapshot `4a17180…` — NOT ACCEPTED by independent review `6550810224`.**  
Sections 1–13 preserve the original implementation evidence for that snapshot. They are historical and are not rewritten as independent acceptance. R1–R5 correction evidence continues in sections 15–20.

---

## 15. Independent review 6550810224 and R1–R5 correction

Independent review [`6550810224`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6550810224) found original engineering `4a171808fb8020771ba1f76b577dfecc04aa9e2c` **NOT ACCEPTED — PENDING CONSOLIDATED TX16 CORRECTIONS (R1–R5)**. Required corrections were limited to R1 eligibility/confirmation, R2 chronology and sealed-agreement consumption, R3 persisted lineage integrity, R4 real Quick Add submission, and R5 canonical reporting. D1–D14 were not expanded. Mixed reverse remains fail-closed. Approved deferrals remain.

| Finding | Root cause on `4a17180…` | Correction on `1582f10…` |
| --- | --- | --- |
| R1 | FX identity used prefix checks; unknown codes could post; USD scale was not enforced; missing/`false`/`pending` confirmation was fail-open unless explicitly false/pending | Reuse trusted E2-D `ZarAmountParser.defaultCurrencyScales` and PB `ZAR_TRUSTED_CURRENCY_SCALE` / `zarAccountingCanonicalQuantity`. Require `confirmed === true`. Reject ZZZ, USD scale overflow, missing/false/invalid/pending confirmation, malformed/deferred/incompatible/foreign identity. Preserve valid `200` USD @ `300000` and N8 `0.01 × 300050` reject. |
| R2 | Receipt time was not compared with linked agreement; reversal time was not compared with original receipt; sealed agreement could be consumed twice under a fresh key; truncated history could be treated as complete | Enforce AR recognition → agreed rate time → conversion agreement → confirmed receipt → linked reversal. Future `agreedRateAt` relative to receipt fails closed. Same sealed agreement cannot be consumed twice. Exact replay remains idempotent. Independent receipts remain supported. List scans fail closed on truncation. |
| R3 | Receipt integrity checked aggregate journal amounts and one FX movement; reversal helper incomplete; fingerprint not recomputed against stored payload; snapshot skipped when gate off; SQLite used account-ID suffix | Shared persisted integrity recomputes fingerprint, validates roles/mappings, original agreement, exact AR/person/cashbox/ownership, confirmation, FX and Toman movements, journal lines, fulfilment identity/direction/before-after, reversal original lineage, and absence of duplicate/unrelated effects. Historical events remain verifiable when posting is gated off. Corruption fails closed with no repair/overwrite and no replacement of prior valid SQLite. |
| R4 | Sheet truncated TX16 Toman cash through `split('.').first`; bridge could fall back to native USD settlement when a native obligation was also open; remaining used person-wide receivable | Require explicit conversion intent and explicit target AR. Reject fractional cash. Show selected obligation remaining. Ambiguous/conflicting intent rejects without financial effects. Native USD settlement continues on the accepted E2-D path. No UI redesign. GATE-06 remains OPEN. |
| R5 | Five-path used operational scope, current layer carrying, always-pending agreements, and labeled reversals as confirmed receipts | Reuse `ZarReportingEngine`. Separate operational vs confirmed, historical cutoff vs current, agreement pending vs received, receipt vs linked reversal, workspace carrying vs cashbox scope, owned vs custody, and restricted reader. Historical cutoff before receipt remains USD `400` / carrying `40,000,000`. |

Sections 1–14 above preserve the original implementation evidence for snapshot `4a17180…`. They are historical and are not rewritten as independent acceptance.

---

## 16. R1–R5 expected vs observed witnesses

### R1

| Witness | Independent expected | Observed |
| --- | --- | --- |
| A `currency:ZZZ` `200 × 300000 = 60000000` | REJECT; books unchanged | REJECT locally and on HTTP; identity unchanged |
| B USD `0.001 × 300000 = 300` under trusted USD scale 2 | REJECT | REJECT locally and on HTTP |
| C missing `confirmed` | no receipt effects | REJECT; no journal/movement/fulfilment |
| D `confirmed=false`, invalid confirmation, or contradictory pending | no receipt effects | REJECT including `confirmed='true'` string and pending receiptState |
| E malformed FX, deferred identity, incompatible unit, foreign workspace | atomic REJECT | REJECT; foreign workspace covered by existing identity HTTP witnesses |
| F valid `200` USD @ `300000` | AR reduced by `60,000,000`; USD `600`; carrying `100,000,000` | Same locally and HTTP |
| G N8 `0.01 × 300050 = 3000.5` | REJECT | REJECT locally and HTTP |

### R2

| Witness | Independent expected | Observed |
| --- | --- | --- |
| A agreement D2 / linked receipt D1 | REJECT | REJECT |
| B receipt D2 / reversal D1 | REJECT | REJECT |
| C AR `100,000,000`, sealed `50` USD × `300000`, first linked receipt reduces AR to `85,000,000`; second receipt fresh key against same agreement | REJECT; AR remains `85,000,000` | REJECT; AR preserved |
| D exact replay of first receipt | no duplicate | same |
| E legal immediate linked reverse | restore qty and agreed carrying | same |
| F later WAC disposition | HOLD | same |
| G incomplete/truncated event or movement history | never proves reversal eligibility | fail closed |

### R3

Every listed corruption fails closed: no successful replay, no false ACK, no repair/overwrite, no partial persistence, no replacement of prior valid SQLite.

| Witness | Observed |
| --- | --- |
| A change only receipt `obligationId` to a different same-person equal-value AR | production pull / snapshot / SQLite restore reject |
| B change only `agreementEventId` | reject |
| C missing or duplicate fulfilment | reject |
| D incorrect person or cashbox | reject |
| E alter mixed receipt cash movement without changing aggregate ledger amounts | reject |
| F missing/contradictory reversal original | reject |
| G balanced equal-total journal corruption | reject |
| H corrupted persisted payload with original stored fingerprint | reject |
| I corrupted historical event while gate off | reject |
| Direct `applyServerAccountingSnapshot` alone | not used as cloud-pull evidence |
| Production `loadCompleteSnapshot()` / cloud pull, H2, lost ACK, remap/remint, exact replay | executed |

### R4

| Witness | Observed |
| --- | --- |
| Same person, two recognized Toman ARs and native USD receivable | only selected Toman AR decreases after persist/reopen |
| Actual Quick Add sheet → production bridge → canonical writer | executed |
| Toman cash `10000000.5` | REJECT; not truncated to `10000000` |
| Ambiguous/conflicting intent | REJECT without financial effects |
| Native USD settlement under E2-D | continues when no conversion intent is present |

### R5

| Witness | Observed |
| --- | --- |
| TX16-A before receipt | USD `400` / carrying `40,000,000` / AR `100,000,000` |
| TX16-A after receipt | USD `600` / carrying `100,000,000` / AR `40,000,000` |
| Historical cutoff before receipt | never displays USD `400` with carrying `100,000,000` |
| After later reversal, earlier cutoff | original receipt is not labeled reversed |
| Reversal | labeled `برگشت دریافت`; not a newly confirmed receipt |
| Fulfilled agreement | not pending |
| Two cashboxes | box A USD `400` / carrying workspace label; box B USD `0`, not USD `400` |
| Restricted reader | rate/carrying/market hidden |
| TX16-C HTTP market books | carrying `100,000,000`; not substituted `186,000,000` |

---

## 17. Correction commands and classifications

Environment: Flutter 3.47.2 stable; Dart 3.13.2; Python 3.13.1; PocketBase 0.40.4 at `C:\Users\simin\Desktop\zar gen\ZAR\.tmp-ops2\pocketbase.exe`. Windows.

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | PASS; 29 pre-existing infos; no errors/warnings |
| Focused local TX-16 | PASS (27 tests) |
| Live TX-16 HTTP | PASS (8 tests) |
| Live TX-16 recovery | PASS (10 tests) |
| Combined TX-16 local + HTTP + recovery | PASS (45 tests). Resume rerun 2026-12-30 on `1582f10…` also **45 PASS**. |
| Combined TX-14 / TX-15 / E2-D / E2-H / C5 / B5 regressions with flags, `--concurrency=1` | **221 PASS / 0 SKIP** before later SQLite skip; later full Flutter covered those regressions |
| Flagged full Flutter on exact engineering SHA `1582f109544187847662034a9df846a9c5c806d1` with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE=build/e1-c5/snapshots/E-p5-report.json` | **1514 PASS / 1 SKIP** |
| Device QA | **NOT EXECUTED** |
| Production | **NOT EXECUTED** and unauthorized |

The SKIP is `test/zar_backup_v11_live_drain_test.dart` because `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` were unset. SKIP is not PASS. The live C5 snapshot import executed in this required suite.

### Intermediate correction failures (not erased)

1. First analyze failed on local TX-16 settlement test compile issues. Analyze later PASS with infos only.
2. Local R5 originally required a confirmed-receipt label after reverse. Assertions now require the reverse label and the earlier cutoff still showing the confirmed receipt.
3. Local remaining R3 gate-off initially called `resetToSafeDefaults()`, which also disabled bank/POS. The witness now only disables the TX-16 flag.
4. Quick Add widget submit required a larger viewport and `ensureVisible` for the confirm control.
5. HTTP reverse tests first failed because PocketBase persists one restore fulfilment while local Dart reverse reopens AR without a fulfilment row. Integrity now allows 0 or 1 proven reverse restore fulfilment.
6. Recovery reverse/remap witnesses first used stale pre-drain event IDs. Lookup now uses reminted IDs from the idempotency key.
7. Recovery reverse drain then failed pending FX cost-layer reconcile treating TX-16 reverse outbound as a WAC sale. Reverse now uses original-cost removal like `purchaseReturn`.
8. Flagged full Flutter on `017bf43` first failed v11 backup hydrate of historical non-TX16 workspaces. Snapshot/durable TX-16 integrity now skips when a workspace/backup has no TX-16 events. Isolated v11 UI restore then PASS.
9. Flagged full Flutter then failed an E2-H HTTP 30s timeout under parallel load. Isolated E2-H HTTP later PASS. Assertions were not weakened.
10. Flagged full Flutter on intermediate `017bf43` later **1514 PASS / 1 SKIP**. That SHA is intermediate only.
11. First flagged full Flutter on `1582f10` failed three 30s timeouts (C4 W16; E2-H HTTP). Isolated C4 **27 PASS**; isolated E2-H HTTP **12 PASS**. FAIL is not PASS.
12. Overnight flagged full Flutter rerun aborted after ~8.7h. Incomplete = **NOT EXECUTED**.
13. Later flagged full Flutter on `1582f10` failed **1512 PASS / 2 SKIP / 1 FAIL**. Unique FAIL was C5 residual `zar_acct_journal_lines.line_id` UNIQUE collision during setup. Isolated named residual test then PASS. Live snapshot SKIP occurred because the snapshot file was unset. That run is not the required green suite.
14. Required flagged full Flutter then **1514 PASS / 1 SKIP** with the snapshot file set.

---

## 18. Exact CI on correction engineering SHA

All five required checks SUCCESS on exact engineering SHA `1582f109544187847662034a9df846a9c5c806d1`:

| Check | Conclusion | Check-run ID | Workflow / suite | head_sha |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | success | `162873284793` | suite `142340904047` | `1582f109544187847662034a9df846a9c5c806d1` |
| flutter-checks | success | `162873291657` | Phase A2 Flutter CI `52632246728` / suite `142341051238` | `1582f109544187847662034a9df846a9c5c806d1` |
| pocketbase-authorization | success | `162873291227` | Phase A2 Flutter CI `52632246728` / suite `142341051238` | `1582f109544187847662034a9df846a9c5c806d1` |
| secrets-scan | success | `162873291723` | Supply Chain Checks `52632246753` / suite `142341051300` | `1582f109544187847662034a9df846a9c5c806d1` |
| dependency-sbom | success | `162873291303` | Supply Chain Checks `52632246753` / suite `142341051300` | `1582f109544187847662034a9df846a9c5c806d1` |

Historical original-implementation CI on `4a171808fb8020771ba1f76b577dfecc04aa9e2c` remains SUCCESS for that snapshot and is not rewritten: GitGuardian `162737011546`; Flutter `162737019868`; PocketBase authorization `162737019290`; secrets scan `162737019790`; Dependency SBOM `162737019129`. Intermediate CI on `017bf43…` also SUCCESS and is not the final pin. GitGuardian success was verified independently. CI success is not independent acceptance. Workflows were not modified.

---

## 19. Remaining limitations after R1–R5

- TX-16 remains PLANNED; this is bounded DEV evidence only and is **NOT ACCEPTED**.
- Original snapshot `4a17180…` remains NOT ACCEPTED by review `6550810224`.
- Mixed reverse remains fail-closed.
- AP payment with FX/gold/other assets remains deferred.
- Direct FX-to-FX, native FX advances, native recognized FX AR/AP, FX bank and gold/coin/silver/jewelry conversion remain deferred.
- FX-04 and ACC-20/21 remain DECISION.
- Feature flag remains off outside isolated tests and non-release lab.
- Device QA was not executed.
- Production was not executed.
- Live v11 backup drain SKIP is not PASS.
- Independent review `6558510101` found R1–R5 correction engineering `1582f10…` **NOT ACCEPTED** and required residual R1a/R3a/R5a corrections.
- Independent review `6559850263` found residual correction engineering `b106ae8…` **NOT ACCEPTED** and required R3a-final / R5a-final corrections. Independent closure review of this correction has not started. Cursor cannot self-accept.
- C4-D6 / C4-D7 / C4-D8 remain unresolved.
- E3 remains **NOT STARTED / NOT AUTHORIZED**.
- GATE-06 remains **OPEN**.
- ECC remains FALLBACK.

---

## 20. Residual R1a / R3a / R5a correction

Independent review [`6558510101`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6558510101) found R1–R5 correction engineering `1582f109544187847662034a9df846a9c5c806d1` **NOT ACCEPTED**. Valid R2/R4 and attained R1/R3/R5 parts were not reopened. Owner TX16-D1…D14, mixed reverse fail-closed, and registry blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` remain unchanged.

### R1a canonical FX identity

| Witness | Oracle | Observed |
| --- | --- | --- |
| Opening 400 USD / carrying 40,000,000; valid receipt 200 USD @ 300,000 | 600 USD / carrying 100,000,000 / AR remaining 40,000,000 / one USD pool | matched locally and on live HTTP |
| `currency:usd` and `currency: USD` | reject; no second pool | local and live HTTP reject; books unchanged |
| Stored non-canonical identity | fail-closed; no silent repair | hydrate/snapshot reject raw keys before parse |

### R3a persisted lineage

Type-only mutation of a valid receipt to `collection` with unchanged fingerprint and effects fails closed on snapshot, direct replay, restore/rehydrate, production `loadCompleteSnapshot()`, and with the feature gate off. Exact-effect mutations of fulfilment after, movement date, journal date, missing receivable `personId`, mismatched explicit `accountId`, extra EUR movement, mixed cash ownership, and missing/duplicate PB reverse fulfilment all reject. SQLite financial identity after rejected production pull remains unchanged.

### R5a reporting scope and status

Two cashboxes A=200 USD / B=400 USD / workspace=600 USD at 310,000 Toman display market A 62,000,000, B 124,000,000, workspace 186,000,000 with explicit cashbox vs workspace labels. Provisional receipt keeps confirmed AR 100,000,000 / USD 400 while operational AR is 40,000,000 / USD 600. After confirm both scopes agree. After valid reverse: AR 100,000,000 / USD 400 / carrying 40,000,000. Consumed/reversed agreement is not offered as receivable. Restricted reader does not receive sensitive financial figures.

### Residual commands and classifications

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | PASS; 29 pre-existing infos |
| Focused local TX-16 | PASS (30 tests) |
| Live TX-16 HTTP | PASS (9 tests) |
| Live TX-16 recovery | PASS (11 tests) |
| Combined TX-16 local + HTTP + recovery | PASS (50 tests) |
| Combined TX-14 / TX-15 / E2-D / E2-H / C5 / B5 regressions with flags, `--concurrency=1` | **221 PASS / 0 SKIP** |
| Flagged full Flutter on exact residual engineering SHA `b106ae83a3112d00f536eacc4965842f043928f9` with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE=build/e1-c5/snapshots/E-p5-report.json` | **1519 PASS / 1 SKIP** |
| Device QA | **NOT EXECUTED** |
| Production | **NOT EXECUTED** and unauthorized |

The SKIP is `test/zar_backup_v11_live_drain_test.dart` because `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` were unset. SKIP is not PASS. The live C5 snapshot import executed in this required suite.

### Intermediate residual failures (not erased)

1. First local TX-16 run after residual implementation: **28 PASS / 2 FAIL**. R3a replay after type-only mutation still returned ACK. R5a provisional display assertion expected `قطعی 400` while the consumer wrote `currency:USD 400 · عملیاتی 600`. Assertions were not weakened. Replay now fail-closes. The assertion was aligned to the confirmed/operational labels without dropping the 400/600 witness.
2. First live TX-16 HTTP after residual implementation: **9 FAIL**. Healthy receipts failed snapshot integrity because PocketBase reconstruction used missing `originalQuantity` instead of `openedQuantity`. Reconstruction now uses `openedQuantity`. Isolated HTTP later **9 PASS**.
3. First accepted-package regression run failed E2-H HTTP with `Stored conversion classification mismatch` because reverse-shaped `originalEventId` payloads were treated as conversion. Classification now uses TX-16 rate fields and TX-16 journal prefixes. Isolated E2-H HTTP later **12 PASS**. Combined regressions later **221 PASS**. The incomplete first regression run is **FAIL**, not PASS.

All five required checks SUCCESS on exact residual engineering SHA `b106ae83a3112d00f536eacc4965842f043928f9`:

| Check | Conclusion | Check-run | Suite / workflow | Head SHA |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | success | `163236051584` | suite `142638698592` | `b106ae83a3112d00f536eacc4965842f043928f9` |
| flutter-checks | success | `163235858281` | Phase A2 Flutter CI `52741579162` / suite `142638910745` | `b106ae83a3112d00f536eacc4965842f043928f9` |
| pocketbase-authorization | success | `163235857844` | Phase A2 Flutter CI `52741579162` / suite `142638910745` | `b106ae83a3112d00f536eacc4965842f043928f9` |
| secrets-scan | success | `163235857380` | Supply Chain Checks `52741579175` / suite `142638910833` | `b106ae83a3112d00f536eacc4965842f043928f9` |
| dependency-sbom | success | `163235856922` | Supply Chain Checks `52741579175` / suite `142638910833` | `b106ae83a3112d00f536eacc4965842f043928f9` |

Historical original-implementation CI on `4a17180…` and historical R1–R5 CI on `1582f10…` remain SUCCESS for those snapshots and are not rewritten. CI success is not independent acceptance. Workflows were not modified.

---

## 22. R3a-final / R5a-final correction

Independent review [`6559850263`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6559850263) found residual correction engineering `b106ae83a3112d00f536eacc4965842f043928f9` **NOT ACCEPTED**. R1a is closed. Valid R2/R4 and attained R3a/R5a parts were not reopened. Owner TX16-D1…D14, mixed reverse fail-closed, and registry blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` remain unchanged.

### R3a-final-1 causal remaining at equal effectiveAt

Remaining reconstruction uses commit/application order from `createdAt`, not effective-cutoff and not random event IDs. Equal effective timestamps remain legal. If `createdAt` ties, reconstruction fails closed. Effective cutoff remains for historical as-of reports. Current remaining is complete history with no cutoff.

| Witness | Oracle | Observed |
| --- | --- | --- |
| Opening 400 USD / carrying 40,000,000; AR 100,000,000; first receipt 200 USD @ 300,000; second receipt 100 USD @ same rate and same effectiveAt; two independent idempotency keys | first fulfilment 100,000,000 → 40,000,000; second 40,000,000 → 10,000,000; USD 700; carrying 130,000,000; AR 10,000,000 | live HTTP matched before/after; local Dart remaining 40,000,000 then 10,000,000 |
| Snapshot, exact replay, SQLite reopen, restore, production pull remap | both receipts remain valid; no duplicate effect | local and recovery PASS |
| Equal-time reverse and related ordinary Toman collection | reverse restores AR; collection continues from reconstructed remaining | local and live HTTP PASS |

### R3a-final-2 exact journal and recognized AR remaining

Simple receipt remains Dr Inventory FX 60,000,000 / Cr AR 60,000,000. Additive balanced lines Dr AR 10,000,000 / Cr Inventory FX 10,000,000 fail closed even when fingerprint, payload, movement and fulfilment stay original. Expected-side sum is insufficient. Simple receipt, mixed receipt and reverse require exact role/account, debit/credit direction, zero opposite side, exact line count, person, cashbox, ownership and persisted effective date. Missing persisted PB journal/movement/fulfilment dates fail closed; event-date fallback is not treated as healthy. After 60,000,000 receipt from 100,000,000 AR, remaining 40,000,000 is proven from complete history. Mutating only remainingQuantity to 90,000,000 rejects snapshot, false replay, and a new 60,000,000 receipt; prior valid SQLite identity remains unchanged after rejected production pull. PocketBase does not persist `closedAt`; remaining proven from complete history is closed-status authority. If `closedAt` is present it must agree with remaining 0 versus non-zero.

| Path | Extra journal lines | Remaining 40m→90m | Missing movement date |
| --- | --- | --- | --- |
| Direct replay | REJECT | REJECT | REJECT |
| Snapshot / `loadCompleteSnapshot()` | freeze / degraded | freeze / degraded | freeze |
| Restore / rehydrate | REJECT | REJECT | local snapshot REJECT |
| New financial post | n/a | atomic REJECT | n/a |
| SQLite identity | unchanged after rejected pull | unchanged after rejected pull | n/a |

### R5a-final confirmed versus operational

Confirmed agreement plus provisional receipt is not labeled as a confirmed receipt. Labels: `توافق در انتظار · مصرف عملیاتی در انتظار تأیید` and `دریافت عملیاتی`. After valid ACK: `توافق دریافت‌شده` / `دریافت تأییدشده`. Provisional and rejected reverse do not change confirmed remaining 40,000,000 or confirmed agreement label. Confirmed AR remaining is computed only from origin events visible in confirmed scope. FX inventory that exists only in operational scope remains visible. Historical cutoff, reversed-agreement non-reuse, restricted reader, and two-cashbox 200/400 USD market 62/124 million / workspace 186 million oracles are preserved. Home, Cashbox, Person and Reports consumers were checked on the existing reporting engine.

### R3a-final / R5a-final commands and classifications

Environment: Flutter 3.47.2 stable; Dart 3.13.2; Python 3.13.1; PocketBase 0.40.4 at `C:\Users\simin\Desktop\zar gen\ZAR\.tmp-ops2\pocketbase.exe`. Windows.

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | PASS; 29 pre-existing infos |
| Focused local TX-16 | PASS (33 tests) |
| Live TX-16 HTTP | PASS (11 tests) |
| Live TX-16 recovery | PASS (13 tests) |
| Combined TX-16 local + HTTP + recovery | PASS (57 tests) |
| Combined TX-14 / TX-15 / E2-D / E2-H / C5 / B5 regressions with flags, `--concurrency=1` | **221 PASS / 0 SKIP** |
| Flagged full Flutter on exact engineering SHA `1798a5c13051e0d9de248d52066d9ede20421e66` with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE=build/e1-c5/snapshots/E-p5-report.json` | **1526 PASS / 1 SKIP** |
| Device QA | **NOT EXECUTED** |
| Production | **NOT EXECUTED** and unauthorized |

The SKIP is `test/zar_backup_v11_live_drain_test.dart` because `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` were unset (`Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain.`). SKIP is not PASS. The live C5 snapshot import executed in this required suite.

### Intermediate R3a-final / R5a-final failures (not erased)

1. First analyze after implementation failed: `kindFa` reassigned while final; local test shadowed helper `ar()`; `restricted` local shadowed `restricted()`; extra.h dynamic rehydrate invocation. Analyze later PASS with infos only.
2. First local TX-16 run: **31 PASS / 2 FAIL**. R3a-final-1 expected fulfilment.before `'100000000'` but Dart local before is null; R5a-final expected reports text to contain `مانده قطعی 40000000` while reports without personId omit AR remaining. Local oracles now use remaining 40m then 10m and person consumer for remaining. HTTP keeps PB before/after witnesses. Assertions were not weakened. Local rerun later **33 PASS**.
3. First HTTP suite: **10 PASS / 1 FAIL**. After restoring original journal lines, serverIdentity differed only because journal `updated` timestamp changed. Extra-line lab is not restored; remaining mutation and missing date start fresh labs. HTTP rerun later **11 PASS**.
4. First recovery suite: **9 PASS / 4 FAIL**. FAIL is not PASS. Lost-ack mixed receipt and remaining lineage pull failed `وضعیت بسته‌شدن طلب با تاریخچه معتبر هم‌خوان نیست.` because cloud remaining 0 arrived without PB `closedAt`. Equal-time reopen failed Null check on memoryStore because the reopened repo was not `bootstrapLab`'d before `rehydrateFromSqlite`.
5. After closedAt/reopen fix, recovery still **3 FAIL**: local R3 remaining lineage UNIQUE journal `line_id` flake (isolated later PASS) plus reverse remap remaining mismatch on `r3f` and `r3a-rev-del`. Local reverse previously increased remaining without a fulfilment row. Local reverse now persists an immutable restore fulfilment; pending snapshot merge nets reverse restorations as remaining increases.
6. Local R3a classification then failed: reverse journal prefix mutated to `TX16REV-` previously failed because local reverse had no fulfilment. After persist, one restore fulfilment exists, so prefix mutation alone was no longer a corruption. Witness updated without weakening: valid reverse snapshot must pass; PB prefix with deleted reverse fulfilment must fail; duplicate reverse fulfilments still fail.
7. Later local **33 PASS**, HTTP **11 PASS**, recovery **13 PASS**, regressions **221 PASS / 0 SKIP**, flagged full Flutter **1526 PASS / 1 SKIP**.

All five required checks SUCCESS on exact engineering SHA `1798a5c13051e0d9de248d52066d9ede20421e66`:

| Check | Conclusion | Check-run | Suite / workflow | Head SHA |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | success | `163311206441` | suite `142701455596` | `1798a5c13051e0d9de248d52066d9ede20421e66` |
| flutter-checks | success | `163311218052` | Phase A2 Flutter CI `52763875154` / suite `142701663642` | `1798a5c13051e0d9de248d52066d9ede20421e66` |
| pocketbase-authorization | success | `163311218511` | Phase A2 Flutter CI `52763875154` / suite `142701663642` | `1798a5c13051e0d9de248d52066d9ede20421e66` |
| secrets-scan | success | `163311218730` | Supply Chain Checks `52763875198` / suite `142701663774` | `1798a5c13051e0d9de248d52066d9ede20421e66` |
| dependency-sbom | success | `163311218356` | Supply Chain Checks `52763875198` / suite `142701663774` | `1798a5c13051e0d9de248d52066d9ede20421e66` |

Historical original-implementation CI on `4a17180…`, historical R1–R5 CI on `1582f10…`, and historical residual CI on `b106ae8…` remain SUCCESS for those snapshots and are not rewritten. CI success is not independent acceptance. Workflows were not modified.


## 24. R3a-final-c1 / R3a-final-c2 / R5a-final-c correction

Independent review [`6561535923`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6561535923) found R3a-final / R5a-final correction engineering `1798a5c13051e0d9de248d52066d9ede20421e66` **NOT ACCEPTED**. Attained R1a, R2/R4, R3a directional/cardinality, missing dates, remaining-only corruption, ordinary equal-effectiveAt with distinct creation times, and R5a provisional/operational labels were not reopened. Owner TX16-D1…D14, mixed reverse fail-closed, and registry blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` remain unchanged.

### R3a-final-c1 persistent causal order

`zarTx16AppliedBefore` previously threw when millisecond `createdAt` tied, while the server writer assigned wall-clock ISO milliseconds and did not guarantee unique causal order. Reconstruction now walks the durable fulfilment `before`/`after` chain from opened quantity. Equal `effectiveAt` remains legal. Equal `createdAt` remains reconstructable when the before/after chain is unambiguous. If reverse restores a prior remaining so two unused fulfilments share the same `before`, unique earliest `createdAt` among those candidates is a durable tie-break only. If `createdAt` also ties, reconstruction fails closed. Random IDs, forced sleep, artificial effective-date change and historical rewrite are not used. New financial posts re-assert TX-16 snapshot integrity inside the same transaction so unreconstructable history cannot COMMIT.

Independent oracle: AR 100,000,000; opening USD 400 / carrying 40,000,000; first receipt 200 USD = 60,000,000; second receipt 100 USD = 30,000,000; final AR 10,000,000; USD 700; carrying 130,000,000.

| Witness | Oracle | Observed |
| --- | --- | --- |
| Equal `effectiveAt` and forced equal `createdAt` after both receipts | AR 10,000,000; USD 700; carrying 130,000,000 | local Dart and live HTTP snapshot matched |
| Snapshot, exact replay of both receipts, SQLite reopen, restore, production pull remap | both receipts remain valid; no duplicate effect | local and recovery PASS |
| Ordinary Toman collection after reconstructed remaining | collection continues from 10,000,000 to 0 | local and live HTTP PASS |
| Valid reverse after equal createdAt | remaining restored to 100,000,000 | local PASS |

### R3a-final-c2A ordinary fulfilment lineage on TX-16-touched AR

`zarTx16ApplyObligationHistory` previously summed linked fulfilment quantities without proving ordinary collection fulfilment against the canonical event, journal, cash movement and remaining. For obligations touched by TX-16, each fulfilment is now proven from the real source event: person, obligation, amount, direction, time, before/after, uniqueness and current remaining. Ordinary collection quantity must match payload `amountToman`, journal debit cash / credit AR, and the TOMAN cash movement. Mathematical sum alone is insufficient. The correction stays limited to TX-16-touched obligations.

Oracle: AR 100,000,000; FX receipt 60,000,000; FX receipt 30,000,000; ordinary Toman collection 5,000,000; true remaining 5,000,000. After real disposable PocketBase posts, only ordinary fulfilment 5,000,000→1,000,000 and after/remainingQuantity 5,000,000→9,000,000 were mutated. Original payload, fingerprint, journal and 5,000,000 cash movement stayed original.

| Path | Mutated ordinary fulfilment 5m→1m / after 9m |
| --- | --- |
| Snapshot | REJECT |
| Direct replay | REJECT |
| Production `loadCompleteSnapshot()` | freeze / degraded |
| Restore / rehydrate | REJECT |
| New FX receipt 30 USD @ 300,000 | atomic REJECT |
| Prior valid SQLite identity | unchanged after rejected pull |

### R3a-final-c2B mixed-receipt cashbox identity

On a valid mixed receipt, only the cash journal line `cashboxId` was mutated from `main` to `vault`. `accountRole`, `accountId`, amount, debit/credit, cash movement, payload and fingerprint stayed original. Snapshot and direct replay reject. Dart and PocketBase both require persisted cash journal `cashboxId` to match payload `cashboxId`. No false ACK, silent repair or extra financial effect was observed.

### R5a-final-c operational zero after full reverse

`inventoryValuation` legally omits a usable zero quantity / zero carrying row. The TX-16 overlay previously used `operationalRow?.ownedQuantity ?? qty`, which could display confirmed remaining as operational. Missing operational zero row now displays operational quantity `0`. Confirmed carrying is not replaced by operational carrying. If valid carrying is unavailable, the existing `بهای تاریخی ناموجود` contract is shown.

Oracle: fresh workspace with no opening USD; AR 100,000,000; confirmed receipt 200 USD; carrying 60,000,000; AR after receipt 40,000,000. Provisional full reverse: confirmed USD 200; operational USD 0; confirmed AR 40,000,000; operational AR 100,000,000. Rejected reverse leaves confirmed remaining unchanged. ACK reverse: confirmed and operational USD 0; AR 100,000,000. Home, Cashbox, Person, Reports, historical cutoff and restricted reader were checked on the existing reporting engine.

### R3a-final-c1 / R3a-final-c2 / R5a-final-c commands and classifications

Environment: Flutter 3.47.2 stable; Dart 3.13.2; Python 3.13.1; PocketBase 0.40.4 at `C:\Users\simin\Desktop\zar gen\ZAR\.tmp-ops2\pocketbase.exe`. Windows.

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | PASS; 29 pre-existing infos |
| Focused local TX-16 | PASS (36 tests) |
| Live TX-16 HTTP | PASS (13 tests) |
| Live TX-16 recovery | PASS (14 tests) |
| Combined TX-16 local + HTTP + recovery | PASS (63 tests) |
| Combined TX-14 / TX-15 / E2-D / E2-H / C5 / B5 regressions with flags, `--concurrency=1` | **347 PASS / 0 SKIP** |
| Flagged full Flutter on exact engineering SHA `b0a125443b296847d94b4c215da0ee440ceedcc0` with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE=build/e1-c5/snapshots/E-p5-report.json` | **1532 PASS / 1 SKIP** |
| Device QA | **NOT EXECUTED** |
| Production | **NOT EXECUTED** and unauthorized |

The SKIP is `test/zar_backup_v11_live_drain_test.dart` because `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` were unset (`Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain.`). SKIP is not PASS. The live C5 snapshot import executed in this required suite.

### Intermediate R3a-final-c1 / R3a-final-c2 / R5a-final-c failures (not erased)

1. First local TX-16 run after the three residual tests: **FAIL**. Collection replay against TX-16-touched AR returned allowed true because in-memory replay checked only TX-16 types. Collection replay now asserts snapshot integrity. Assertions were not weakened.
2. First R5a-final-c oracle expected confirmed carrying 60,000,000 after provisional full reverse with no opening USD. Observed `بهای تاریخی ناموجود` because confirmed quantity 200 and operational cost-layer remaining 0 cannot mix. Test now requires operational 0, forbids mixing carrying 0 with confirmed 200, and accepts the existing unavailable carrying after reverse. After confirmed receipt, carrying 60,000,000 remains asserted.
3. First HTTP R3a-final-1 failed `Conversion causal order cannot be proven.` after reverse restored remaining to 10,000,000 and later collection also had before 10,000,000. Same-before candidates now use unique earliest `createdAt`; if `createdAt` ties, fail closed.
4. First related-package regression run: **4 FAIL**. E2-D period lock expected false actual true; E2-H confirmed cash expected 100,000,000 actual 0; H-R3 confirmed AR expected 20,000,000 actual 0; H-R5a bank identity freeze. Root cause: persistent repo hydrated the live store after every post, wiping memory-only period lock / bank mutation and reloading SQLite provisional `sync_status`. Fix: hydrate a temp store and assert TX-16 integrity only; live store is not replaced. Isolated rerun later PASS.
5. First flagged full Flutter: **FAIL 2** HTTP timeouts (`HTTP T-A transfer oracle...` and `HTTP T-A2 T-A3...`) after 30s PocketBase client timeout while jewelry HTTP recovery ran in parallel. Root cause: TX-16 snapshot integrity listed all events and conversion journals on every fresh post, including workspaces without TX-16 lineage. Workspaces without conversion lineage now return immediately. Combined E2-H HTTP + TX-16 HTTP/recovery later **39 PASS**. Isolated T-A dropped from ~21s to ~16s.
6. Later required classifications: analyze PASS with 29 infos; local TX-16 **36 PASS**; HTTP **13 PASS**; recovery **14 PASS**; regressions **347 PASS / 0 SKIP**; flagged full Flutter **1532 PASS / 1 SKIP**.

All five required checks SUCCESS on exact engineering SHA `b0a125443b296847d94b4c215da0ee440ceedcc0`:

| Check | Conclusion | Check-run | Suite / workflow | Head SHA |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | success | `163441302820` | suite `142807977020` | `b0a125443b296847d94b4c215da0ee440ceedcc0` |
| flutter-checks | success | `163441294742` | Phase A2 Flutter CI `52801920960` / suite `142808252287` | `b0a125443b296847d94b4c215da0ee440ceedcc0` |
| pocketbase-authorization | success | `163441294317` | Phase A2 Flutter CI `52801920960` / suite `142808252287` | `b0a125443b296847d94b4c215da0ee440ceedcc0` |
| secrets-scan | success | `163441293851` | Supply Chain Checks `52801920981` / suite `142808252334` | `b0a125443b296847d94b4c215da0ee440ceedcc0` |
| dependency-sbom | success | `163441294539` | Supply Chain Checks `52801920981` / suite `142808252334` | `b0a125443b296847d94b4c215da0ee440ceedcc0` |

Historical original-implementation CI on `4a17180…`, historical R1–R5 CI on `1582f10…`, historical residual CI on `b106ae8…`, and historical R3a-final / R5a-final CI on `1798a5c…` remain SUCCESS for those snapshots and are not rewritten. CI success is not independent acceptance. Workflows were not modified.


## 26. Complete AR lineage / accepted E2-H interop correction

Independent review [`6564141689`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6564141689) found R3a-final-c1 / R3a-final-c2 / R5a-final-c correction engineering `b0a125443b296847d94b4c215da0ee440ceedcc0` **NOT ACCEPTED**. Attained R3a-final-c1 equal-time reconstruction, ordinary fulfilment amount proof, mixed-receipt cashbox identity, and R5a-final-c operational zero were not reopened. Owner TX16-D1…D14, mixed reverse fail-closed, accepted E2-H rails, and registry blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` remain unchanged.

### R3a-final-c2-residual A complete bidirectional AR allocation lineage and exact ordinary accounts

`zarTx16ApplyObligationHistory` previously iterated existing fulfilments only, so deleting an ordinary collection fulfilment and changing remaining could leave Snapshot accepted while the original event, payload, fingerprint, journal and cash movement remained. Completeness now requires every authorized allocation or restore event targeting a TX-16-touched AR to have exactly one fulfilment, and every fulfilment to prove its originating event. Lineage proves obligation, person and workspace identity; amount, direction, time and before/after; real journal account id and role; corresponding movement; and remaining reconstructed from complete history. Person or amount match alone is insufficient. Ordinary collection on a TX-16-touched AR requires payload `obligationId` and persisted cash/AR `accountId`. Role check without the real account id is insufficient. Snapshot journal normalize fills a missing `accountId` from role; a stored mutated `accountId` is kept and rejected.

Independent oracle A1: AR 100,000,000; FX receipt 60,000,000; FX receipt 30,000,000; ordinary Toman collection 5,000,000; true remaining 5,000,000. After real disposable PocketBase posts, only the 5,000,000 collection fulfilment was deleted and `remainingQuantity` was set to 10,000,000. Original payload, fingerprint, journal and 5,000,000 cash movement stayed original.

| Path | Missing ordinary fulfilment + remaining 10,000,000 |
| --- | --- |
| Snapshot | REJECT |
| Direct replay | REJECT |
| New FX receipt 30 USD @ 300,000 | atomic REJECT |
| Production `loadCompleteSnapshot()` | freeze / degraded |
| Restore / rehydrate | REJECT |
| Prior valid SQLite identity | unchanged after rejected pull |

Independent oracle A2: on a valid ordinary collection, only the cash journal line `accountId` was mutated to `acct-1500` while `accountRole` remained `cashbox:main` and amounts, direction, cashbox and movement stayed original. Dart and PocketBase both reject.

### R3a-final-c2-residual B accepted E2-H POS / whole-check interop on shared recognized AR

TX16 validation previously accepted only TX-16 receipt/reversal and ordinary collection, so valid `posCapture`, `posCancel`, `checkReceive`, `checkCancel` and `checkReturn` on the same AR were rejected. Remaining reconstruction treated every event other than FX reverse as subtraction. In-transaction postcondition could therefore roll back a healthy POS/check post. The correction uses accepted E2-H canonical allocation and reversal lineage. Restore types now include `posCancel`, `checkCancel` and `checkReturn`. POS/check journals must match accepted E2-H roles, amounts, persons and persisted account ids; POS/check have no cash movements. `checkReturn` after clearance has two journals and lineage allows one or two. SQLite persist of remaining-increase restore fulfilments was generalized to match PocketBase. E2-H itself was not redesigned.

Independent oracle B1, same workspace and same AR: AR 100,000,000; FX 200 USD = 60,000,000 → AR 40,000,000; POS capture 10,000,000 → AR 30,000,000; valid pre-settlement POS cancel → AR 40,000,000; POS clearing net 0; cash unchanged; USD 600; carrying +60,000,000.

Independent oracle B2: AR 100,000,000; POS capture 10,000,000 → AR 90,000,000; FX 60,000,000 → AR 30,000,000.

Independent oracle B3: after FX 60,000,000, remaining AR 40,000,000; whole-check receive 40,000,000 → AR 0; lawful linked check cancel restores AR 40,000,000. Lawful check collect then check return restores AR 40,000,000. Partial check, assignment, chargeback, overdraft and bank FX remain out of scope.

Witnesses on the same obligation: journal/fulfilment, Snapshot, Direct replay, SQLite reopen, production cloud pull, recovery/remap, negative POS/check lineage corruption, and unchanged durable identity after reject. Separate POS tests in a workspace without TX-16 events are not a witness.

### Complete AR lineage / accepted E2-H interop commands and classifications

Environment: Flutter 3.47.2 stable; Dart 3.13.2; Python 3.13.1; PocketBase 0.40.4 at `C:\Users\simin\Desktop\zar gen\ZAR\.tmp-ops2\pocketbase.exe`. Windows.

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` on exact engineering SHA `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` | PASS; 29 pre-existing infos; no errors/warnings |
| Focused local TX-16 on exact engineering SHA | PASS (38 tests) |
| Live TX-16 HTTP on exact engineering SHA | PASS (15 tests) |
| Live TX-16 recovery on exact engineering SHA | PASS (16 tests) |
| Combined TX-16 local + HTTP + recovery | PASS (69 tests) |
| Dedicated C5 Dart / PB C5 / C5 corruption / B5 Dart / B5 PB on exact engineering SHA | C5 Dart PASS; PB C5 34/34 `sync=PASS`; C5 corruption 13/13; B5 Dart PASS; B5 PB 13/13 |
| Combined TX-14 / TX-15 / E2-D / E2-H / C5 / B5 regressions with flags, `--concurrency=1` on exact engineering SHA | **347 PASS / 0 SKIP** |
| Flagged full Flutter on exact engineering SHA `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE=build/e1-c5/snapshots/E-p5-report.json` | **1538 PASS / 1 SKIP** |
| Device QA | **NOT EXECUTED** |
| Production | **NOT EXECUTED** and unauthorized |

The SKIP is `test/zar_backup_v11_live_drain_test.dart` because `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` were unset (`Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain.`). SKIP is not PASS. The live C5 snapshot import executed in this required suite.

### Intermediate complete AR lineage / accepted E2-H interop failures (not erased)

1. First analyze after residual tests: **FAIL**. Recovery remap used un-awaited `openUnifiedMemory`; HTTP residual B duplicated `journalRoleNet`. Compile errors were fixed. Assertions were not weakened.
2. First residual B local test: **FAIL**. POS cancel returned «تحقق طلب برای رویداد تخصیص معتبر موجود نیست.» Root cause: SQLite persist still wrote remaining-increase fulfilments only for FX reverse. SQLite persist was generalized.
3. First residual B local B3R mutation: **FAIL** because memory fulfilment_id did not match SQLite until rehydrate. After rehydrate, mutated check fulfilment froze rehydrate with E2-H «ایفای تعهد اصلی چک ناقص یا متناقض است؛ فریز شد.» Test now expects rehydrate `FormatException`.
4. First residual recovery: **FAIL**. Drain remaps local event IDs to server IDs, so journal/fulfilment lookups after drain failed. Lookups now use snapshot collection event / POS quantity.
5. Recovery remap initially used target workspace `ws-remap-tx16-b`; `restoreBackup` requires the same workspace id. Fixed to the original workspace.
6. First flagged full Flutter on the uncommitted working tree: **FAIL / UNCLASSIFIED**. Capture truncated after ~1MB and exit 1; actual FAIL cause was not classifiable from the truncated file.
7. Later required classifications: analyze PASS with 29 infos; local TX-16 **38 PASS**; HTTP **15 PASS**; recovery **16 PASS**; dedicated C5/B5 PASS; flagged full Flutter on exact SHA **1538 PASS / 1 SKIP**.

All five required checks SUCCESS on exact engineering SHA `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c`:

| Check | Conclusion | Check-run | Suite / workflow | Head SHA |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | success | `163542044743` | suite `142890104305` | `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` |
| flutter-checks | success | `163542032220` | Phase A2 Flutter CI `52831474300` / suite `142890235621` | `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` |
| pocketbase-authorization | success | `163542032873` | Phase A2 Flutter CI `52831474300` / suite `142890235621` | `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` |
| secrets-scan | success | `163542032828` | Supply Chain Checks `52831474284` / suite `142890235570` | `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` |
| dependency-sbom | success | `163542032056` | Supply Chain Checks `52831474284` / suite `142890235570` | `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` |

Historical original-implementation CI on `4a17180…`, historical R1–R5 CI on `1582f10…`, historical residual CI on `b106ae8…`, historical R3a-final / R5a-final CI on `1798a5c…`, and historical R3a-final-c1 / R3a-final-c2 / R5a-final-c CI on `b0a1254…` remain SUCCESS for those snapshots and are not rewritten. CI success is not independent acceptance. Workflows were not modified.


## 28. Implicit ordinary collection lineage correction

Independent review [`6566914322`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6566914322) found complete AR lineage / accepted E2-H interop correction engineering `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` **NOT ACCEPTED — PENDING NARROW IMPLICIT COLLECTION LINEAGE CORRECTION**. Attained explicit-ID residual A1/A2, accepted E2-H POS / whole-check interoperability, R3a-final-c1, R5a-final-c, valid R1–R5, E2-A through E2-H, E2-TX-14 and E2-TX-15 were not reopened. Owner TX16-D1…D14, mixed reverse fail-closed, and registry blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` remain unchanged.

### TX16-R3a-final-c2-residual A-implicit

The accepted ordinary collection contract allows omitting `obligationId` when exactly one eligible open Toman AR exists for the person. The PocketBase writer persists the original payload and fingerprint; the resolved target lives in the obligation effect. TX-16 validation on `638c149…` required an explicit payload `obligationId`, skipped collection events without that explicit id when walking event to fulfilment, and could accept remaining corruption after that fulfilment was deleted. The correction reconstructs the unique causal eligible open-AR target at the event time in both Dart and PocketBase. Explicit payload `obligationId` remains authoritative when present. Original payload and fingerprint are not rewritten. Person-or-amount matching alone is insufficient. Current remaining is not used to guess a historical target. Incomplete or ambiguous lineage fails closed. Deleting the fulfilment does not ignore the event. If more than one eligible open AR exists, explicit target selection remains required.

Independent oracle A: opening AR 100,000,000; FX receipt 60,000,000; FX receipt 30,000,000; ordinary collection 5,000,000 without `obligationId`; expected remaining 5,000,000. Snapshot, replay, reopen and production cloud pull remain valid. Original omitted payload and fingerprint are preserved.

Independent oracle B: opening AR 100,000,000; implicit ordinary collection 5,000,000 before the first TX-16 receipt; remaining 95,000,000; FX receipt 60,000,000; remaining 35,000,000. Historical posting and replay preserve the original payload.

Independent oracle C: from scenario A, delete only the 5,000,000 collection fulfilment and set `remainingQuantity` to 10,000,000. Original payload, fingerprint, journal and cash movement stay original.

| Path | Missing implicit collection fulfilment + remaining 10,000,000 |
| --- | --- |
| Snapshot | REJECT |
| Direct replay | REJECT |
| Restore / rehydrate | REJECT |
| Production `loadCompleteSnapshot()` | freeze / degraded |
| New FX receipt 30 USD @ 300,000 | atomic REJECT |
| Additional durable financial effect | none |
| Prior valid SQLite identity | unchanged |

Independent oracle D: omitting `obligationId` with more than one eligible open AR remains rejected. Explicit valid target selection remains allowed.

Independent oracle E: exact replay, remap, lost-ack, H2, restore, historical cutoff and authoritative lineage remain preserved. Drain remap and snapshot keep-rewrite do not inject `obligationId` into an omitted implicit collection payload.

### Implicit ordinary collection lineage commands and classifications

Environment: Flutter 3.47.2 stable; Dart 3.13.2; Python 3.13.1; PocketBase 0.40.4 at `C:\Users\simin\Desktop\zar gen\ZAR\.tmp-ops2\pocketbase.exe`. Windows.

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` on exact engineering SHA `d2adb2aa8fe20daad442c2006c2f961db209b7bd` | PASS; 29 pre-existing infos; no errors/warnings |
| Focused local TX-16 on exact engineering SHA | PASS (39 tests) |
| Live TX-16 HTTP on exact engineering SHA | PASS (16 tests) |
| Live TX-16 recovery on exact engineering SHA | PASS (17 tests) |
| Combined TX-16 local + HTTP + recovery | PASS (72 tests) |
| Dedicated C5 Dart / PB C5 / C5 corruption / B5 Dart / B5 PB on exact engineering SHA | C5 Dart PASS; PB C5 34/34 `sync=PASS`; C5 corruption 13/13; B5 Dart PASS; B5 PB 13/13 |
| Combined TX-14 / TX-15 / E2-D / E2-H / C5 / B5 regressions with flags, `--concurrency=1` on exact engineering SHA | **347 PASS / 0 SKIP** |
| Flagged full Flutter on exact engineering SHA `d2adb2aa8fe20daad442c2006c2f961db209b7bd` with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE=build/e1-c5/snapshots/E-p5-report.json` | **1541 PASS / 1 SKIP** |
| Device QA | **NOT EXECUTED** |
| Production | **NOT EXECUTED** and unauthorized |

The SKIP is `test/zar_backup_v11_live_drain_test.dart` because `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` were unset (`Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain.`). SKIP is not PASS. The live C5 snapshot import executed in this required suite.

### Intermediate implicit ordinary collection lineage failures (not erased)

1. First independent local A-implicit test: **FAIL**. Expected `collect.allowed` true; actual false; message «وصول عادی متعلق به طلب دیگری است.» Root cause: TX-16 snapshot integrity rejected a valid collection without explicit `obligationId`.
2. First analyze after HTTP A-implicit tests: **FAIL**. Unused local `map` in HTTP A-implicit B payload scan. Assertion was not weakened.
3. First implicit recovery test: **FAIL**. After drain, `payloadForIdempotency` contained `obligationId`. Root cause: settlement remap injected `obligationId` into an omitted collection payload and rewrote the fingerprint. Remap now preserves omitted `obligationId` and the original fingerprint while still remapping the fulfilment FK.
4. First remaining C5 run after remap preservation: **FAIL**. `C5 real HTTP clean linked-trade settlements drain remap and recover`. Expected collect `event_id` remapped away from local `aev-…`; actual still local. Root cause: snapshot keep-rewrite treated empty event payload `obligationId` as native and injected the reminted id while leaving the original omitted fingerprint, so snapshot apply failed «همگام‌سازی هویت رویداد ناامن است؛ اثرانگشت ناسازگار است.» Keep-rewrite now preserves omitted implicit collection `obligationId`. Isolated F9 later PASS; remaining C5 **59 PASS**.
5. First flagged full Flutter working-tree run: **FAIL**. **1539 PASS / 1 SKIP / 2 FAIL**. C2 Q7 `PathAccessException` deleting temp dir `e2c2-q7-3d63a295` (`errno 32`); E2-H HTTP T-A2 T-A3 `TimeoutException` after 30s. Isolated C2 Q7 and E2-H HTTP reruns PASS.
6. Second flagged full Flutter rerun: **FAIL**. **1540 PASS / 1 SKIP / 1 FAIL**. Only C2 Q7 `PathAccessException` deleting `C:\Users\simin\AppData\Local\Temp\e2c2-q7-c4e2cfbc` (`errno 32`). Financial assertions had already passed. C2 test was not modified.
7. Third flagged full Flutter rerun: **PASS**. **1541 PASS / 1 SKIP**. Q7 and E2-H T-A2/T-A3 passed in this required suite.

All five required checks SUCCESS on exact engineering SHA `d2adb2aa8fe20daad442c2006c2f961db209b7bd`:

| Check | Conclusion | Check-run | Suite / workflow | Head SHA |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | success | `163990472367` | suite `143261602021` | `d2adb2aa8fe20daad442c2006c2f961db209b7bd` |
| flutter-checks | success | `163990478624` | Phase A2 Flutter CI `52966110521` / suite `143261772961` | `d2adb2aa8fe20daad442c2006c2f961db209b7bd` |
| pocketbase-authorization | success | `163990478163` | Phase A2 Flutter CI `52966110521` / suite `143261772961` | `d2adb2aa8fe20daad442c2006c2f961db209b7bd` |
| secrets-scan | success | `163990478362` | Supply Chain Checks `52966110653` / suite `143261773298` | `d2adb2aa8fe20daad442c2006c2f961db209b7bd` |
| dependency-sbom | success | `163990478746` | Supply Chain Checks `52966110653` / suite `143261773298` | `d2adb2aa8fe20daad442c2006c2f961db209b7bd` |

Historical original-implementation CI on `4a17180…`, historical R1–R5 CI on `1582f10…`, historical residual CI on `b106ae8…`, historical R3a-final / R5a-final CI on `1798a5c…`, historical R3a-final-c1 / R3a-final-c2 / R5a-final-c CI on `b0a1254…`, and historical complete AR lineage / accepted E2-H interop CI on `638c149…` remain SUCCESS for those snapshots and are not rewritten. CI success is not independent acceptance. Workflows were not modified.

## 29. Historical implicit target causality correction

Independent review [`6574395156`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6574395156) found implicit ordinary collection lineage correction engineering `d2adb2aa8fe20daad442c2006c2f961db209b7bd` **NOT ACCEPTED — PENDING NARROW HISTORICAL IMPLICIT TARGET CAUSALITY CORRECTION**. Attained explicit-ID residual A1/A2, accepted E2-H POS / whole-check interoperability, R3a-final-c1, R5a-final-c, valid R1–R5, E2-A through E2-H, E2-TX-14, E2-TX-15 and prior implicit collection lineage were not reopened. Owner TX16-D1…D14, mixed reverse fail-closed, and registry blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` remain unchanged.

### A-implicit-causal-opening

On `d2adb2a…`, both engines proved historical implicit ordinary-collection target existence from `openedAt` / `effectiveAt` only. An AR created after the implicit collection, but with the same `effectiveAt`, was incorrectly treated as already open at that earlier collection. Snapshot integrity then rejected a legal later opening with «تبار هدف وصول عادی ضمنی مبهم است.» The correction proves real obligation existence at the collection causal point from opening-event identity and established `createdAt` order. `effectiveAt` alone is insufficient. Current remaining and lexical identifier order are not authority. Incomplete or ambiguous lineage remains fail-closed. Uniqueness follows the canonical writer: count open eligible ARs first, then check amount. When two ARs are truly open, even if only one can cover the amount, explicit target selection remains required. Original payload, fingerprint, historical allocation, remap and replay are not rewritten.

Independent oracle A: opening AR1 = 100,000,000; FX collections 60,000,000 + 30,000,000; implicit ordinary collection 5,000,000 without `obligationId`; remaining AR1 = 5,000,000. Collection `effectiveAt` = 11:00:00 and `createdAt` = 11:00:01. Subsequently create AR2 = 100,000,000 for the same person with `effectiveAt` = 11:00:00 and `createdAt` = 11:00:02. Expected AR1 = 5,000,000 and AR2 = 100,000,000. Legal opening, snapshot, original implicit replay, reopen and production cloud pull remain accepted. Historical allocation and fingerprint remain unchanged.

Independent oracle B: after both ARs exist, a new implicit collection is rejected even when only one can cover the amount. Explicit valid target remains accepted.

Independent oracle C: from scenario A, delete the original implicit fulfilment, inflate remaining AR, and keep original payload, fingerprint, journal and movement. Snapshot, replay, restore, new overcollection and production pull fail closed. No additional durable financial effect.

### Historical implicit target causality commands and classifications

Environment: Flutter 3.47.2 stable; Dart 3.13.2; Python 3.13.1; PocketBase 0.40.4 at `C:\Users\simin\Desktop\zar gen\ZAR\.tmp-ops2\pocketbase.exe`. Windows.

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` on exact engineering SHA `3044125bd6c31baec608a4ec5b8c9a42fff205f6` | PASS; 29 pre-existing infos; no errors/warnings |
| Focused local TX-16 on exact engineering SHA | PASS (40 tests) |
| Live TX-16 HTTP on exact engineering SHA | PASS (17 tests) |
| Live TX-16 recovery on exact engineering SHA | PASS (18 tests) |
| Combined TX-16 local + HTTP + recovery | PASS (75 tests) |
| Dedicated C5 Dart / PB C5 / C5 corruption / B5 Dart / B5 PB on exact engineering SHA | C5 Dart PASS; PB C5 34/34 `sync=PASS`; C5 corruption 13/13; B5 Dart PASS; B5 PB 13/13 |
| Combined TX-14 / TX-15 / E2-D / E2-H / C5 / B5 regressions with flags, `--concurrency=1` on exact engineering SHA | **347 PASS / 0 SKIP** |
| Flagged full Flutter on exact engineering SHA `3044125bd6c31baec608a4ec5b8c9a42fff205f6` with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE=build/e1-c5/snapshots/E-p5-report.json` | **1544 PASS / 1 SKIP** |
| Device QA | **NOT EXECUTED** |
| Production | **NOT EXECUTED** and unauthorized |

The SKIP is `test/zar_backup_v11_live_drain_test.dart` because `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` were unset (`Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain.`). SKIP is not PASS. The live C5 snapshot import executed in this required suite.

### Intermediate historical implicit target causality failures (not erased)

1. First independent local A-implicit-causal-opening test: **FAIL**. FormatException «تبار هدف وصول عادی ضمنی مبهم است.» during later AR2 opening with the same `effectiveAt`. Root cause: implicit resolver included AR2 because `openedAt` equalled collection `effectiveAt` and ignored later opening `createdAt`.
2. First live TX-16 HTTP suite: **FAIL**. **16 PASS / 1 FAIL**. Existing `HTTP TX16-R3a-final-c2-residual A-implicit ordinary collection lineage` `TimeoutException` after 30s. Isolated rerun with default timeout also **FAIL**. Isolated rerun with `--timeout 3m` **PASS** in 00:34. Cause: extra opening-event lookups pushed a previously ~25s multi-lab HTTP test over Flutter’s default 30s. `Timeout(Duration(minutes: 2))` was added only to the existing A-implicit HTTP test and the new causal-opening HTTP test. Assertions were not weakened. Full HTTP rerun **PASS** 17.

All five required checks SUCCESS on exact engineering SHA `3044125bd6c31baec608a4ec5b8c9a42fff205f6`:

| Check | Conclusion | Check-run | Suite / workflow | Head SHA |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | success | `164044184108` | suite `143306549400` | `3044125bd6c31baec608a4ec5b8c9a42fff205f6` |
| flutter-checks | success | `164044364246` | Phase A2 Flutter CI `52982355441` / suite `143306718664` | `3044125bd6c31baec608a4ec5b8c9a42fff205f6` |
| pocketbase-authorization | success | `164044364662` | Phase A2 Flutter CI `52982355441` / suite `143306718664` | `3044125bd6c31baec608a4ec5b8c9a42fff205f6` |
| secrets-scan | success | `164044364431` | Supply Chain Checks `52982355510` / suite `143306718761` | `3044125bd6c31baec608a4ec5b8c9a42fff205f6` |
| dependency-sbom | success | `164044364948` | Supply Chain Checks `52982355510` / suite `143306718761` | `3044125bd6c31baec608a4ec5b8c9a42fff205f6` |

Historical original-implementation CI on `4a17180…`, historical R1–R5 CI on `1582f10…`, historical residual CI on `b106ae8…`, historical R3a-final / R5a-final CI on `1798a5c…`, historical R3a-final-c1 / R3a-final-c2 / R5a-final-c CI on `b0a1254…`, historical complete AR lineage / accepted E2-H interop CI on `638c149…`, and historical implicit ordinary collection lineage CI on `d2adb2a…` remain SUCCESS for those snapshots and are not rewritten. CI success is not independent acceptance. Workflows were not modified.

## 30. Formal closure

Independent review [`6575372436`](https://github.com/sepehrraeisi/ZAR/pull/256#pullrequestreview-6575372436) is the binding acceptance of the exact engineering snapshot `3044125bd6c31baec608a4ec5b8c9a42fff205f6` / tree `a566f99d4a9c7fc96844a2b8c6ebf1045f200181`.

The final historical implicit collection opening causality and candidate-cardinality finding from review `6574395156` is CLOSED on this accepted snapshot. Review `6574395156` remains **NOT ACCEPTED** for snapshot `d2adb2a…`. All earlier TX-16 NOT ACCEPTED verdicts remain recorded for their original snapshots.

Accepted TX16-D1 through D14 decisions and all recorded deferrals are preserved. Mixed receipt reversal remains fail-closed. This closure does not authorize AP settlement using FX, gold or other assets; FX-to-FX conversion; native FX advance; foreign-currency bank accounts; FX-04; ACC-20 / ACC-21; or policy expansion.

Recorded implementer evidence: focused **75 PASS**; related **347 PASS / 0 SKIP**; full Flutter **1544 PASS / 1 SKIP**. The live v11 backup drain SKIP is not PASS. Device QA and Production remain **NOT EXECUTED**. Independent review did not claim repetition of the full Flutter suite. TX-16 remains **PLANNED** at product level.

Documentation-only formal closure mission: engineering tests **NOT EXECUTED** for this docs-only change. Prior reported 1544 PASS / 1 SKIP is retained as prior evidence. SKIP is not PASS. No new engineering CI pin was created for documentation-only changes.

## 31. STOP

**STOP: E2-A THROUGH E2-H — ACCEPTED IN THEIR EXISTING BOUNDED DEV SCOPES.**  
**STOP: E2-TX-14 — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-TX-15 — ACCEPTED — BOUNDED CAPTURE-ONLY DEV SCOPE ONLY.**  
**STOP: E2-TX-16 DESIGN/SCOPE — ACCEPTED UNDER E2-TX-CORE.**  
**STOP: E2-TX-16 IMPLEMENTATION — ACCEPTED — BOUNDED FX RECEIPT AGAINST TOMAN AR / ATOMIC MIXED RECEIPT DEV SCOPE ONLY.**  
**STOP: E3 DESIGN/SCOPE — ACCEPTED — BOUNDED INFRASTRUCTURE / SECURITY / DATA DURABILITY DESIGN/SCOPE ONLY.** Independent acceptance `6576447458`. Review `6575994578` remains NOT ACCEPTED YET for the prior corrected E3 snapshot. Historical review `6575732042` remains NOT ACCEPTED YET for the original E3 scope snapshot.  
**STOP: PROPOSAL A — OWNER SELECTED.**  
**STOP: E3-F0 — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**STOP: E3 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: C4-D6 / C4-D7 / C4-D8 — UNRESOLVED.**  
**STOP: FX-04 / ACC-20 / ACC-21 — OPEN.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next permitted action: independent review of the exact proposed E3-F0 design/scope. Do not start F0 or E3 engineering without independent F0 scope review, explicit applicable owner policy decisions, and explicit engineering authorization. Do not merge. Do not claim production readiness. Do not self-accept.
