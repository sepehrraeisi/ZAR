# E2-TX-15 — Bounded Capture-Only Stocktake Implementation Evidence (DEV)

**Package status:** **E2-TX-15 IMPLEMENTATION — ACCEPTED — BOUNDED OBSERVATIONAL STOCKTAKE CAPTURE-ONLY DEV SCOPE ONLY.**  
**Date:** 2026-12-28 / independent bounded DEV acceptance 2026-12-29  
**This document:** bounded DEV implementation evidence for capture-only observational stocktake after the narrow sealed-replay consistency correction. Independent review `6542358749` accepted this bounded DEV package. It is **not** product acceptance and **not** a merge/production authorization.  
**Independent corrected-scope acceptance:** [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) on pointer `c2655aefa2b104d7040b5c95cb98d93bca949011` / blob `5385554b63d7e69329784cf993f23c83733765f8`.  
**Independent implementation review of original snapshot:** [`6533506445`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6533506445) — **NOT ACCEPTED** for engineering `383057cd70b49f9581003b76a2f54632d2827653`. That verdict is preserved for the original snapshot and is not rewritten.  
**Independent implementation review of R1–R5 correction:** [`6534948795`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6534948795) — **NOT ACCEPTED — PENDING NARROW RESIDUAL CORRECTIONS** for engineering `cc9fd1fbdec62e194d1a9545384a3d8998bbc9d2`. That verdict is preserved for the R1–R5 snapshot and is not rewritten.  
**Independent implementation review of R1a/R3a/R4a residual:** [`6536338308`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6536338308) — **NOT ACCEPTED — PENDING TWO NARROW REMAINING AUTHORITY/BASIS CORRECTIONS** for engineering `550320b9f560f91b929da51f5016aeabbd9d9753`. That verdict is preserved for the residual snapshot and is not rewritten.  
**Independent implementation review of R3a-final/R4a-final:** [`6537204502`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6537204502) — **NOT ACCEPTED — PENDING NARROW SEALED-REPLAY CONSISTENCY CORRECTION** for engineering `d92dcdefc4efaf1ffb1beb3bce98d9cec4d3c772`. That verdict is preserved for the final-narrow snapshot and is not rewritten.  
**Independent closure acceptance of engineering `963185a…`:** [`6542358749`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6542358749) — **ACCEPTED — BOUNDED OBSERVATIONAL STOCKTAKE CAPTURE-ONLY DEV SCOPE ONLY** on accepted engineering `963185aae8c25cf6ebdce624d88d1d7ce515adcd` / tree `f1b96dbd487c07944cdf45eeba8529b1c82b1dcf`, reviewed evidence `a6c5fe0ec6135311b6b6cf6f55953209182fe9ca`, reviewed pointer `34016bc45b3e6a11dcc5754ca4f0a6ead300d97e`, reviewed docs tip `8c51df8e0c2625165209dc3bba96c0aa3b786177`. Sealed-replay residual CLOSED.  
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
- E2-TX-15 IMPLEMENTATION — **ACCEPTED — BOUNDED OBSERVATIONAL STOCKTAKE CAPTURE-ONLY DEV SCOPE ONLY** by independent review `6542358749`

This authorization does **not** include shortage posting, surplus posting, process-loss accounting, commercial C4 activation, TX-16 or E3. C4-D6 / C4-D7 / C4-D8 remain unresolved and are not TX15-D6 / TX15-D7.

---

## 2. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Accepted design/scope pointer | `c2655aefa2b104d7040b5c95cb98d93bca949011` |
| Accepted scope blob | `5385554b63d7e69329784cf993f23c83733765f8` |
| Independent scope acceptance | [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) |
| Accepted E2-TX-14 engineering SHA | `7d1d31f15e9c7d80cdfb70e7f7e07012e6d2e446` |
| Independent E2-TX-14 acceptance | [`6530202273`](https://github.com/sepehrraeisi/ZAR/pull/244#pullrequestreview-6530202273) |
| E2-TX-15 branch starting point | `3b6912d0b38013caf31bb1c5ac5a9f6a39b23b7f` |
| Requirements registry blob | `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` |
| Original reviewed engineering SHA | `383057cd70b49f9581003b76a2f54632d2827653` |
| Original reviewed engineering tree | `f8b04ea8567dfdfc3c739dcd005f6a7ec1b0687c` |
| Original reviewed evidence | `f865fb892909d544144cd868e319007354badc91` |
| Original reviewed pointer | `da70a765f3eece3d3527d8832fa700bec279ee1d` |
| Original reviewed docs tip | `5d0b2d269d5f466ed71ce80f738f85fa635a7235` |
| Independent NOT ACCEPTED review | [`6533506445`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6533506445) |
| Historical exact-engineering CI pin | Draft [#251](https://github.com/sepehrraeisi/ZAR/pull/251) @ `383057c…` preserved |
| Correction engineering SHA | `cc9fd1fbdec62e194d1a9545384a3d8998bbc9d2` |
| Correction engineering tree | `8d705f1115c940d46c880bfc17fa2b318df84db6` |
| Correction evidence documentation SHA | `6e5b1736de32e5ae16bf1dfdc029325bc1543015` |
| Correction documentation pointer | `965c9f98b27e7631722389b6820666e5695700c3` |
| Implementation Draft | [#250](https://github.com/sepehrraeisi/ZAR/pull/250) Draft/unmerged |
| Correction exact-engineering CI pin | Draft [#252](https://github.com/sepehrraeisi/ZAR/pull/252) @ `cc9fd1f…` do-not-merge |
| Independent NOT ACCEPTED review of R1–R5 correction | [`6534948795`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6534948795) |
| Residual engineering SHA | `550320b9f560f91b929da51f5016aeabbd9d9753` |
| Residual engineering tree | `cf36c71581e017283e08d269e360dd24d16643da` |
| Residual exact-engineering CI pin | Draft [#253](https://github.com/sepehrraeisi/ZAR/pull/253) @ `550320b…` do-not-merge |
| Residual evidence documentation SHA | `90e54eadfb46b435dfc97045c8098093abf4cb08` |
| Residual documentation pointer | `adec02543df96926393c30eb60595fbc2f6a8cfc` |
| Residual docs tip | `5890756528d203814264adf147fda7e1c9d62c8d` |
| Independent NOT ACCEPTED review of residual | [`6536338308`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6536338308) |
| Final-narrow engineering SHA | `d92dcdefc4efaf1ffb1beb3bce98d9cec4d3c772` |
| Final-narrow engineering tree | `6db48741c65a22eb01a2ca9c6f953fe95ebe92bf` |
| Final-narrow exact-engineering CI pin | Draft [#254](https://github.com/sepehrraeisi/ZAR/pull/254) @ `d92dcde…` do-not-merge |
| Final-narrow evidence documentation SHA | `5bc182726d0ee6b298a8b14786bf90030056d6c4` |
| Final-narrow documentation pointer | `38e61fdec3475274826def94b08b587122128d70` |
| Final-narrow docs tip | `3e0298a9d609a45e76b4c27091da86f7f7eed4ba` |
| Independent NOT ACCEPTED review of final-narrow | [`6537204502`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6537204502) |
| Accepted engineering SHA | `963185aae8c25cf6ebdce624d88d1d7ce515adcd` — independently accepted by `6542358749` |
| Accepted engineering tree | `f1b96dbd487c07944cdf45eeba8529b1c82b1dcf` |
| Accepted exact-engineering CI pin | Draft [#255](https://github.com/sepehrraeisi/ZAR/pull/255) @ `963185a…` do-not-merge — preserved |
| Reviewed evidence documentation SHA at acceptance | `a6c5fe0ec6135311b6b6cf6f55953209182fe9ca` |
| Reviewed documentation pointer at acceptance | `34016bc45b3e6a11dcc5754ca4f0a6ead300d97e` |
| Reviewed docs tip at acceptance | `8c51df8e0c2625165209dc3bba96c0aa3b786177` |
| Independent implementation acceptance | [`6542358749`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6542358749) |
| Formal closure documentation SHA | recorded by the following documentation pointer commit |
| Formal closure documentation pointer | recorded by the following honesty tip |
| Historical Draft #244 | Draft/unmerged; preserved at `3b6912d…` |
| Historical pins #245–#249 | preserved on their exact existing SHAs; accepted TX-14 pin #249 remains `7d1d31f…` |

Evidence documentation SHA and documentation pointer are recorded in the later docs-only pointer commits. Those documentation SHAs are not recursive engineering CI pins.

---

## 3a. Narrow residual corrections after review 6534948795

Independent review `6534948795` required three residual groups only. Validated R2/R5 and validated portions of R1/R3/R4 were preserved. No restatement policy was invented.

| Group | Root cause | Independent expected | Observed after correction |
| --- | --- | --- | --- |
| TX15-R1a | Operational JS path counted orphan movements and treated missing `quantityDelta` as zero | Both confirmed and operational fail closed on incomplete provenance, invalid status, or missing delta; opening 75 g + orphan +25 g + observed 74.5 g must not commit book 100 / difference −25.5 | Fail-closed in Dart, SQLite backup reconstruction and PocketBase; no observation committed; financial identity unchanged |
| TX15-R3a | Outer/inner ID equality accepted an arbitrary matching replacement ID; recordedAt/lineage after authority could mutate; reconstruction recomputed current history | Canonical ID from workspace+key; reject matching replacement IDs; distinguish provisional local time from authoritative ACK time; preserve sealed capture-time basis | Restore, production `loadCompleteSnapshot()`, existing acknowledged observation and fresh local import reject/freeze; original observation unchanged |
| TX15-R4a | Replay ignored claimed difference / supplied unit / invalid explicit scope; ACK compared only eight fields; same-type outbox row reused without payload check | Same key with claimedDifference 99 rejects; incomplete matching ACK map cannot ACK; contradictory outbox payload fails closed | Dart and PocketBase reject contradictory replay; drain negatives A–E keep provisional row and recoverable outbox; exact committed replay remains idempotent |

Historical-basis finding: a later accepted +25 g movement effective before the historical cutoff is allowed by existing accounting. Exact replay, backup restore and production pull preserve the original sealed observation book 75 / difference −0.5 using capture-time event keys. A later valid `rejected` status on a sealed event also preserves the committed observation. No historical observation was rewritten. No otherwise-valid accounting transaction was prohibited.

Legitimate local provisional `recordedAt` and server acknowledgement `recordedAt` may differ. After authority is established, mutation of authoritative recording time/lineage is rejected.

## 3b. Final narrow authority and basis corrections after review 6536338308

Independent review `6536338308` required two remaining groups only. Validated R1a/R2/R5 and validated portions of R3a/R4a were preserved. No restatement, reseal, ledger, outbox, or feature-policy expansion was introduced.

| Group | Root cause | Independent expected | Observed after correction |
| --- | --- | --- | --- |
| TX15-R3a-final | Authoritative `recordedAt` was parse-checked but not independently sealed; snapshot and committed replay returned a mutated time; fresh restore/pull lacked a prior local row; interrupted ACK replay could overwrite an already acknowledged time | Bind authoritative recording time to a separate authority seal over observation identity, payload fingerprint and recording-time milliseconds; keep provisional local time out of the request fingerprint; after ACK, original time is immutable | Snapshot, committed replay, fresh backup restore, fresh production `loadCompleteSnapshot()` and interrupted ACK replay reject/hold contradictory time; original observation and finance unchanged; legitimate first ACK still accepts different local/server times |
| TX15-R4a-final | First POST computed its own capture basis and ignored supplied client basis/fingerprint; replay ignored contradictory basis even with the original fingerprint; outbox reuse did not compare capture basis | Validate explicitly supplied canonical capture basis and sealed claims before first commit; compare replay claims to the original committed sealed basis; reject capture-basis-only contradiction | Fresh contradictory POST rejects before commit with zero server observations; equal-net +25g/−25g pending drain holds without false ACK; capture-basis-only replay and outbox/drain corruption fail closed; exact historical replay keeps original basis |

Authority seal is a minimal existing SHA-256 binding of `observationId`, `payloadFingerprint` and `recordedAtMs`. It is not added to the request fingerprint, so provisional local recording time and authoritative server recording time can still differ on first synchronization. Direct HTTP observe without a client seal remains allowed where the accepted contract already permitted it. If claims are supplied, they are validated before commit.

## 3c. Narrow sealed-replay consistency correction after review 6537204502

Independent review `6537204502` required one remaining group only. Validated R3a-final/R4a-final corrections and previously closed findings were preserved. No restatement, reseal, silent repair, second engine, or accounting-policy expansion was introduced.

| Group | Root cause | Independent expected | Observed after correction |
| --- | --- | --- | --- |
| Sealed-replay stored-content consistency | Existing-row `zarTx15Observe` checked canonical ID/workspace and `zarTx15RequireAuthoritySeal`, but did not recompute the fingerprint from the actual persisted sealed content. `zarTx15List` did. Capture 75 / 74.5 / −0.5 with original fingerprint and authority seal, then mutate only stored `captureBasis` to `["key-corrupted"]`, rejected snapshot and still returned HTTP 200 replay of the corrupted basis | One shared persisted-row integrity validation for snapshot and replay: outer/inner workspace, canonical observationId, outer/inner key, captureBasis structure, lineage, acknowledgement, outer/inner fingerprint, independent fingerprint recompute from actual stored sealed content, authority seal and recordedAt. Fail closed. Do not recompute historical basis from current movements. Do not make optional client claims mandatory | Snapshot and direct replay without optional seal/basis both reject. Durable mutated row is unchanged. Healthy exact replay and historical replay after later movement preserve original identity, time, basis and seals |

Shared helper: `zarTx15RequirePersistedObservationIntegrity`. Replay does not recompute cutoff basis from current inventory or movements.

### Sealed-replay negative and positive witnesses

| Witness | Independent expected | Actual observed | Server observation identity | Financial identity |
| --- | --- | --- | --- | --- |
| A. Valid 75 / 74.5 / −0.5 observation; mutate only stored `captureBasis` to `["key-corrupted"]`; keep original fingerprint and authority seal | Snapshot rejects; direct HTTP replay with the same key and without optional seal/basis rejects; durable content remains the corrupted basis plus original seals; no extra row; zero financial effect | Snapshot and replay throw; sqlite row still has `["key-corrupted"]` plus original fingerprint/seal/id/recordedAt; observation count remains 1 | Identity preserved; mutation remains stored and is not re-served as valid | Accounting events/journals/movements/obligations/fulfilments dump unchanged after both rejections |
| B. Healthy exact replay without optional fingerprint/basis | `replayed: true`; same observationId, recordedAt, captureBasis, payloadFingerprint and authoritySeal; one row | Replay returns original authority fields; snapshot observation count remains 1 | Original identity preserved | N/A stocktake-only replay |
| C. Exact replay after later accepted movement or status change | Original historical basis and recording time remain; no rewrite or recompute | Existing R4a-final F and TX15-A2 remain green; replay keeps original basis/time/id/fingerprint | Original committed identity preserved | Later movement is a valid accounting change; stocktake replay does not rewrite the sealed observation |

### R3a-final / R4a-final negative witnesses

| Witness | Independent expected | Actual observed | Server observation identity | Local observation identity | Outbox | Financial identity |
| --- | --- | --- | --- | --- | --- | --- |
| R3a-final A. `recordedAt`-only server snapshot/replay corruption to `2030-01-01T00:00:00.000Z`; original seal and fingerprint unchanged | Snapshot and committed replay reject; corrupted stored time cannot become valid authority | Snapshot and replay throw; stored row still has mutated time plus original seal/fingerprint/id | Identity preserved; mutation remains stored and is not re-served as valid | N/A HTTP-only witness | N/A | Snapshot financial identity captured before mutation and unchanged by the failed reads |
| R3a-final B. Fresh local backup restore of mutated authoritative `recordedAt`; original seal and fingerprint unchanged | Restore rejects; fresh store remains empty | `restoreBackup` throws; fresh observations empty; valid backup later restores original time | N/A local restore | Fresh local observations empty after rejection; original time restored only from valid backup | N/A | Restored finance matches original financial identity |
| R3a-final C. Fresh production `loadCompleteSnapshot()` after server `recordedAt`-only mutation | Pull holds/degrades; fresh device does not import corrupted time as valid | `accountingSyncError` set; fresh observations empty | Server identity preserved on the stored row | Fresh local observation list empty | N/A | No local financial rewrite |
| R3a-final D. Already acknowledged local observation after interrupted ACK/outbox removal, then replay with contradictory `recordedAt` and a newly computed seal | Reject/hold; original authoritative time preserved; no false overwrite | Drain holds; original recordedAt/seal/id preserved; pending outbox remains | Server observation remains the original committed row | Local remains acknowledged with original time/seal/id | Pending remains | Local financial identity unchanged |
| R4a-final A. Fresh POST with contradictory capture basis `[key-other]` but same book/count/difference | Reject before commit; zero server observations | Observe throws; snapshot observation list empty | Zero server observations before and after | N/A | N/A | Snapshot financial identity unchanged |
| R4a-final B. Local pending observation, then valid +25g/−25g movements effective before cutoff, equal net quantity, different capture-time basis | No silent conflicting server commit; no false ACK; local pending held under existing parked/rejected hold | Drain parks with capture-basis error; local remains provisional; zero server observations | Zero server observations | Original pending identity/fingerprint/basis preserved | Parked with last_error containing capture basis | Local finance recorded after the legitimate +25/−25 movements and unchanged by the rejected stocktake drain |
| R4a-final C. Valid committed observation, original fingerprint, same key, changed capture basis | Reject contradictory replay; original committed observation preserved | Replay throws; one original observation remains | Original id/fingerprint/recordedAt preserved | N/A | N/A | Snapshot financial identity unchanged |
| R4a-final D. Same-type outbox row with ONLY capture basis modified; fingerprint unchanged | Detect semantic payload conflict before reuse | `recoverStrandedStocktakeObservations` throws; local observation basis/fingerprint preserved; pending remains | N/A | Original local identity preserved | Pending remains | Unchanged |
| R4a-final E. Direct production drain of capture-basis-only outbox corruption | Detect before network send or ACK; no false ACK | Drain does not ACK; rehydrate fail-closes; local remains unacknowledged; pending remains | Zero new server observation | Original local identity preserved | Pending remains | Local financial identity unchanged |
| R4a-final F. Exact replay after later accepted historical movement | Original committed basis remains unchanged | Replay returns original committed basis/fingerprint | Original committed identity preserved | N/A | N/A | Later movement is a valid accounting change; stocktake replay does not rewrite the sealed observation |

Positives preserved: legitimate different local/server recording times; first successful ACK; exact committed replay; lost ACK recovery; historical observation after later backdated movement and event status change.

## 3. Independent review findings and corrections

Independent review `6533506445` required five material groups. This correction addresses those groups only.

| Group | Original defect | Correction |
| --- | --- | --- |
| TX15-R1 | `zarTx15BookQuantity` read at most 5000 movements; missing confirmed provenance could silently exclude a movement; book validation sat outside the observation write transaction; concurrency witness raced a trade agreement | Paginate the complete movement basis or fail closed; missing event provenance is not treated as zero; workspace/permission/location/cutoff/book/idempotency are validated inside the authoritative transaction; actual inventory delivery/movement race is exercised |
| TX15-R2 | JS accepted `gold:750:other`, `jewelry:piece:`, `mgold:piece:a:b`; unique-piece book used alloy grams against a piece observation; fixed decimal padding produced incorrect subtraction | Reuse canonical identity/native-unit contracts; unique-piece book is presence count `0`/`1`; exact decimal uses actual scale; Dart/PocketBase parity witnesses added |
| TX15-R3 | Arithmetic-only validation; outer/inner workspace overwrite; snapshot read errors could look like empty lists; same-key pending rows could skip content comparison | Bind and verify sealed observation lineage; outer/inner identity agreement; read error is not an empty list; acknowledged same-key conflict rejects; production `loadCompleteSnapshot()` is the cloud-pull evidence path |
| TX15-R4 | Local observation persisted before separate outbox enqueue; raw keys could collide; physical IDs were not workspace-safe; effect scope omitted from fingerprint; ACK/removal preceded complete response validation | Atomic persist+outbox on unified SQLite plus stranded-row recovery; scoped outbox/physical IDs; fingerprint includes effect scope and sealed basis; response identity/content validated before ACK/removal |
| TX15-R5 | Production callback hard-coded `gold:750` / gram / owned / current cutoff | Bounded DEV sheet uses eligible persisted inventory, derived native unit, ownership/custody and explicit cutoff; Cashbox production entry is exercised; restricted-reader overlay is gated by existing `canViewSensitiveFinancial` |

Documentation claims corrected:

- A trade-agreement race is not a movement race.
- Direct `applyServerAccountingSnapshot` is not corrupted production cloud-pull proof.
- Non-owner write rejection alone is not restricted-read output proof.
- A zero-balance unacquired piece is not positive acquired-piece inventory evidence.

---

## 4. Actual source routes reused

Existing code, not a replacement architecture:

| Route | Actual source |
| --- | --- |
| A. Physical inventory movement authority | `ZarPhysicalAssetMovement`; complete movement pagination in `zar_accounting_tx15.js` |
| B. Historical cutoff reconstruction | `bookQuantityAtCutoff` / `zarTx15BookQuantity`; confirmed vs operational scopes |
| C. WAC / SID ownership | homogeneous WAC pools; unique-piece SID; `owned` / `consignment` |
| D. Workspace / location scopes | workspace-scoped cashboxes; oracle location `vitrine-1` is a real cashbox |
| E. Canonical accounting writer | `ZarCanonicalLiveWriter` / `POST /api/zar/accounting/post` — **not** used for stocktake |
| F. SQLite transaction boundaries | schema 10 overlay `zar_acct_stocktake_observations`; atomic persist+outbox |
| G. PocketBase hooks / authz / snapshot | `zar_accounting.js` snapshot + `zar_accounting_tx15.js` observe/list |
| H. Outbox / remap / replay | scoped `stocktake:<workspace>:<key>` drain; exact committed replay vs fresh post |
| I. Product consumers | Cashbox DEV sheet; Home/Cashbox keep book quantity; reports overlay; Person financial state unchanged |
| J. Restricted reader | reports overlay gated by `canViewSensitiveFinancial`; member cannot post stocktake |
| K. C4 lab isolation | `lab-c4-*` preserved; commercial transform still rejects |
| L. Legacy cash-count | remains `ZarCashEntryKind.adjustment`; not promoted |
| M. Exact decimal / native units | `ZarExactDecimal` / canonical identity parse / unique-piece native unit `piece` |

No second ledger, writer, reporting engine, or WAC/SID engine was added. No production migration. No workflow change. Gram-based manufacturing movements and SID carrying were not rewritten.

---

## 5. Real product path

The DEV path is Cashbox → `ZarObservationalStocktakeSheet` → `recordStocktakeCapture`. The production callback no longer hard-codes `gold:750`, gram, owned, or a forced identity. The sheet uses the authorized workspace and selected cashbox/location, eligible identities derived from persisted movements at that location, the derived native unit, ownership/custody, explicit cutoff, authoritative book quantity, counted quantity, exact difference, reason and permission.

The focused product-path witness opens the real Cashbox production entry and records `silver:925` from persisted inventory. A standalone sheet harness is not treated as shell-integration proof.

Feature remains disabled outside isolated tests and authorized non-release DEV lab. GATE-06 remains OPEN. Professional UI was not redesigned.

Home and Cashbox continue to read movement-derived book inventory. Reports distinguish observation from financial inventory and hide the overlay from restricted readers. Person financial projection is unchanged by a location count. Simple and Professional modes keep the same canonical financial source.

---

## 6. Independent numerical oracle matrix

Expected values are taken from the accepted scope and the independent review, not from implementation outputs.

| Oracle | Independent expected | Dart/SQLite | PocketBase | Classification |
| --- | --- | --- | --- | --- |
| TX15-A | Book 75.000; counted 74.500; difference −0.500; on-hand 75.000; carrying 1,500,000,000; cash 100,000,000; journal/movement delta zero; same-key replay one observation | PASS | PASS | PASS |
| TX15-A2 | Later sale 1.000 g → book 74.000; remaining carrying 1,480,000,000; historical observation remains T_c / 75.000 / 74.500 / −0.500 | PASS | PASS | PASS |
| TX15-R1 completeness | Opening 75 g + 4999 unrelated valid movements + relevant 25 g receipt before cutoff → independent book 100 g; never accept incomplete 75 g | PASS | PASS | PASS |
| TX15-R1 stale book | Initial book 75 g; observed 74.5 g; concurrent/valid 1 g delivery effective before cutoff → authoritative book 74 g; stale claimed book 75 g rejects; new count on 74 g has difference +0.5 g | PASS | PASS | PASS |
| TX15-R1 later movement | Movement effective AFTER cutoff: historical observation retains book 75 g / observed 74.5 g / difference −0.5 g | PASS | PASS | PASS |
| TX15-R2 unique piece | Recognized manufactured piece P-A, sealed alloy 4.5 g, present at cutoff: native unit piece; book 1; observed 1; difference 0. Absent piece: book 0 | PASS | N/A local identity witness; HTTP negatives PASS | PASS |
| TX15-R2 jewelry piece | Acquired jewelry piece P-A present at cutoff: book 1 / observed 1 / difference 0 | PASS | HTTP identity negatives PASS | PASS |
| TX15-R2 exact decimal | Book 75; observed 0.000000000000001 → difference −74.999999999999999; old JS −0.074999999999999 is rejected | PASS | PASS | PASS |
| TX15-B | Preserve C4 W2 lab oracle; commercial/display dest reject | PASS | C4 remains lab-only | PASS |
| TX15-C | 100 g @740 → pure 74; 750-equivalent 98.666666666667; native gold:740 remains 100 g; no dest movement | PASS | N/A display-only | PASS |
| TX15-N1 | Direct overwrite 75.000 → 74.500 without movement rejects; financial identity unchanged | PASS | PASS | PASS |
| TX15-N2 | Shortage/surplus financial posting rejects because C4-D7 unresolved; observation remains valid | PASS | PASS | PASS |
| TX15-N3 | 100@740 → 98@750 process-loss posting rejects; C4-D6 unresolved | PASS | C4 lab poster remains fail-closed | PASS |
| TX15-R1a orphan operational | Opening 75 g + orphan +25 g before cutoff; observed 74.5 g; must not book 100 / difference −25.5 | PASS fail-closed | PASS fail-closed | PASS |
| TX15-R1a missing delta / invalid status | Missing `quantityDelta` is not zero; invalid event status rejects in both scopes | PASS | PASS | PASS |
| TX15-R3a replaced matching IDs | Change only both outer and inner IDs; keep key, quantities, fingerprint, finance | PASS restore/import | PASS production pull freeze | PASS |
| TX15-R3a later backdate | Later accepted +25 g before cutoff preserves sealed book 75 / difference −0.5 | PASS restore/replay | PASS pull/restore | PASS |
| TX15-R4a claimedDifference 99 | Same key, original 75 / 74.5 / −0.5, claimedDifference 99 rejects | PASS | PASS | PASS |
| TX15-R3a-final recordedAt-only | Mutate only authoritative `recordedAt` to `2030-01-01T00:00:00.000Z`; original identity/basis/fingerprint/finance unchanged | PASS restore | PASS snapshot/replay/pull/ACK hold | PASS |
| TX15-R4a-final capture basis | Contradictory supplied basis with same 75 / 74.5 / −0.5 rejects before commit; capture-basis-only replay/outbox/drain fail closed | PASS outbox/drain | PASS POST/replay | PASS |
| Sealed-replay captureBasis-only stored corruption | Mutate only stored captureBasis to `["key-corrupted"]`; keep original fingerprint and authority seal; snapshot and direct replay without optional claims reject; durable content unchanged; zero financial effect | N/A HTTP-only witness | PASS snapshot/replay | PASS |

---

## 7. Financial non-mutation proof

Local TX15-A compares full persistent financial identity before/after: events, journals, lines, movements, obligations, fulfilments, receipts, costBasis, accounts.

Observed TX15-A result:

- On-hand gold:750 on `vitrine-1` remains `75`
- Carrying remains `1500000000`
- Cash remains `100000000`
- Event/journal/movement counts unchanged
- Canonical financial identity JSON unchanged after capture and after same-key replay

HTTP TX15-A compares canonicalized snapshot financial identity before/after observe and replay. Observation rows and sync metadata are excluded from the financial-identity comparison and are asserted separately.

R1 rejection after a before-cutoff delivery preserves the original observation identity and does not rewrite the stale claimed book into an accepted observation.

---

## 8. Authorization, isolation, historical cutoff

- Missing cutoff/reason/lineage, foreign location, wrong unit, invalid asset, FX, SKU-WAC, negative observed quantity, forged book, forged difference, member writer, anonymous HTTP, and foreign workspace reject atomically.
- Negative identity witnesses reject: `gold:750:other`, `jewelry:piece:`, `mgold:piece:a:b`, incompatible native unit, fractional indivisible piece count, unique-piece count above 1, unauthorized FX and SKU-WAC, invalid precision.
- Custody count on an owned-only till records book `0` and does not treat owned `75` as custody.
- Two authorized workspaces on one disposable PocketBase cannot read or write each other's observations. Identical logical stocktake keys in two workspaces produce independent records and physical IDs.
- Non-owner workspace member HTTP observe rejects; snapshot financial identity unchanged.
- Restricted reader does not receive the reports observation overlay.
- Historical observation retains original cutoff, book, observed, difference, location and ownership after a later valid sale.
- Server reconstructs book quantity from the complete movement basis at cutoff and rejects forged/stale client book.

---

## 9. Integrity, recovery, backup, corruption

Mandatory isolated corruption witnesses:

| Witness | Result |
| --- | --- |
| A. Identity-only change `gold:750` → `gold:740` with arithmetic unchanged | reject/hold; original observation preserved |
| B. Cutoff-only change with quantity and difference unchanged | reject/hold; original observation preserved |
| C. Location or ownership change with arithmetic unchanged | reject/hold |
| D. Book 70 / difference +4.5 with counted 74.5 | reject/hold; arithmetic agreement is not provenance |
| E. Foreign outer/inner workspace discrepancy | reject/hold |
| F. Same-key conflicting acknowledged record | reject; no silent replacement |
| G. Failed/incomplete observation snapshot or omitted known acknowledged observation | fail closed on production `ZarCloudOfflineRepository.loadCompleteSnapshot()` |

Recovery witnesses:

| Witness | Result |
| --- | --- |
| A. Interrupt after local persist before outbox enqueue; reopen same SQLite | exactly one durable observation; zero finance mutation; no stranded provisional row |
| B. Lost server ACK and exact replay | exactly one committed observation |
| C. Interrupt ACK/outbox-removal boundary | recover without duplicate or lost record |
| D. EffectScope-only conflicting same key | reject |
| E. Identical logical key in two authorized workspaces | independent records and physical IDs |
| F. Stocktake raw key colliding with unrelated pending financial outbox key | no overwrite or loss of the financial request |
| G. Incomplete/conflicting authoritative response | no false ACK; necessary outbox work remains |
| H. R3a-final fresh production pull of recordedAt-only corruption | hold/degrade; fresh device does not import corrupted time |
| I. R3a-final interrupted ACK replay with contradictory recordedAt | original authoritative time preserved; pending remains |
| J. R4a-final production drain of capture-basis-only outbox corruption | no false ACK; pending/hold remains |

Accounting H2 checkpoints remain event-post specific. Stocktake is not an `accounting_event` post, so those checkpoints are **not claimed**. The durable recovery boundary actually exercised is atomic local persist+outbox, stranded-row recovery, exact-key replay, response validation, and production snapshot pull.

---

## 10. Commands and classifications

| Command | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | PASS; 29 pre-existing infos; no errors/warnings |
| Focused local TX-15 `test/accounting/zar_e2tx15_stocktake_capture_test.dart` | PASS (27 tests) |
| Live TX-15 HTTP `test/accounting/zar_e2tx15_stocktake_http_test.dart` | PASS (19 tests) |
| Live TX-15 HTTP + recovery | HTTP 19 PASS; recovery 23 PASS |
| Combined TX-15 local + HTTP + recovery | PASS (69 tests by separate suite totals; not re-executed as one combined command) |
| C4 / TX-14 / C5 local + F / G / H local preservation | PASS (192 tests) |
| Live TX-14 / C5 / F / G / H / B5 batch | PASS (146 tests) / 0 SKIP |
| Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` | **1469 PASS / 1 SKIP** |
| Device QA | **NOT EXECUTED** |
| Production | **NOT EXECUTED** and unauthorized |

The SKIP is `test/zar_backup_v11_live_drain_test.dart` because `ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD` were unset. SKIP is not PASS.

### Intermediate failures and fixes

1. First correction full Flutter suite: **1440 PASS / 1 SKIP / 1 FAIL**. Failure was a 30-second timeout on E2-H HTTP `T-A2 T-A3` under full-suite load. Isolated rerun of `zar_e2h_bank_pos_check_http_test.dart`: **12 PASS**. Assertions were not weakened. Final full Flutter on the correction engineering tree: **1441 PASS / 1 SKIP**.
2. Local 4999-row completeness witness hung when posting 4999 full opening-inventory commands; the witness now inserts 4999 sqlite event/movement rows, then rehydrates.
3. HTTP 4999-row completeness and omitted-observation fixtures cannot use Record API writes/deletes because accounting Record API is hook-denied; disposable lab fixtures insert/delete via sqlite on the disposable PocketBase data file.
4. Two-workspace HTTP isolation first failed because `createAdditionalAuthorizedWorkspace` already seeded cashbox `vitrine1ws2`; the extra upsert was removed.
5. Recovery tests first expected `drainOutbox` to throw; drain swallows the error and keeps the pending row. Tests now assert pending remains and no false ACK.
6. C4 synthetic snapshots lacked `stocktakeObservations`. Missing key is allowed only when no local acknowledged observations exist; a present non-list or omitted acknowledged observation still fail-closes.
7. Analyze initially failed on unnecessary casts and an unused import; those were removed. Analyze now PASS with infos only.
8. R3a production pull first appeared to succeed after both observation IDs were replaced, because `_pullAuthoritativeAccounting` degrades rather than rethrowing a non-transport snapshot fault. The witness now asserts server snapshot rejection, production `loadCompleteSnapshot()` freeze, original observation identity, and unchanged financial identity.
9. First residual full Flutter suite: **1454 PASS / 1 SKIP / 2 FAIL**. Failures were 30-second timeouts on C3-R4b and C4 W16 under full-suite load. Isolated reruns: **PASS**. Assertions were not weakened. Final full Flutter on the residual engineering tree: **1456 PASS / 1 SKIP**.
10. First final-narrow recovery suite: **21 PASS / 2 FAIL**. Witness B expected `pendingCount > 0` after drain, but existing hold maps rejected stocktake rows to `parked` with last_error `Supplied capture basis does not match authoritative cutoff basis.` The test now asserts parked/pending/rejected/conflict, capture-basis last_error, no false ACK, original identity, unchanged local finance, and zero server observations. Witness E expected rehydrate to succeed after drain; `rehydrateFromSqlite` calls `recoverStrandedStocktakeObservations`, which fail-closes on capture-basis-only outbox mutation. The test now expects that fail-closed rehydrate and lists observations from sqlite.
11. Isolated R4a-final pending rerun after the first B assertion patch still failed because the intermediate patch omitted `parked`. After the parked hold was asserted, the diagnostic print was removed. Combined TX-15 local+HTTP+recovery then **67 PASS**. Assertions were not weakened.
12. Sealed-replay focused HTTP witnesses A/B plus R3a-final/R4a-final HTTP: **6 PASS**. Full live TX-15 HTTP then **19 PASS**. Live recovery **23 PASS**. Local TX-15 **27 PASS**. No assertion was weakened. Combined TX-15 was not re-executed as a single command; the separate suite totals are 27 + 19 + 23 = 69.

---

## 11. Exact CI on sealed-replay engineering SHA

All five required checks SUCCESS on exact sealed-replay engineering SHA `963185aae8c25cf6ebdce624d88d1d7ce515adcd`:

| Check | Conclusion | Check-run ID | Workflow / suite | head_sha |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | success | `162358370429` | suite `141920839285` | `963185aae8c25cf6ebdce624d88d1d7ce515adcd` |
| flutter-checks | success | `162358379121` | Phase A2 Flutter CI `52481923394` | `963185aae8c25cf6ebdce624d88d1d7ce515adcd` |
| pocketbase-authorization | success | `162358378705` | Phase A2 Flutter CI `52481923394` | `963185aae8c25cf6ebdce624d88d1d7ce515adcd` |
| secrets-scan | success | `162358379808` | Supply Chain Checks `52481923464` | `963185aae8c25cf6ebdce624d88d1d7ce515adcd` |
| dependency-sbom | success | `162358379395` | Supply Chain Checks `52481923464` | `963185aae8c25cf6ebdce624d88d1d7ce515adcd` |

GitGuardian success was verified independently of the other checks. CI success is not independent acceptance. Historical pins Draft #251 @ `383057c…`, Draft #252 @ `cc9fd1f…`, Draft #253 @ `550320b…` and Draft #254 @ `d92dcde…` remain unchanged. A documentation pointer is not a substitute for the engineering CI pin.

Historical final-narrow CI on `d92dcdefc4efaf1ffb1beb3bce98d9cec4d3c772` remains SUCCESS for that snapshot and is not rewritten: GitGuardian `162064874661`; Flutter `162064883800`; PocketBase authorization `162064884252`; secrets scan `162064883326`; Dependency SBOM `162064882967`.

Historical residual CI on `550320b9f560f91b929da51f5016aeabbd9d9753` remains SUCCESS for that snapshot and is not rewritten: GitGuardian `162014782339`; Flutter `162014790758`; PocketBase authorization `162014789243`; secrets scan `162014789390`; Dependency SBOM `162014788833`.

Historical R1–R5 correction CI on `cc9fd1fbdec62e194d1a9545384a3d8998bbc9d2` remains SUCCESS for that snapshot and is not rewritten: GitGuardian `161921924199`; Flutter `161921902499`; PocketBase authorization `161921901968`; secrets scan `161921902993`; Dependency SBOM `161921903563`.

---

## 12. Requirement coverage

| ID | Product status | Bounded DEV evidence |
| --- | --- | --- |
| TX-15 | PLANNED | Capture-only observational stocktake independently accepted by `6542358749` as bounded capture-only DEV only; shortage/surplus/loss posting unimplemented; original implementation `383057c…` remains NOT ACCEPTED by `6533506445`; R1–R5 correction `cc9fd1f…` remains NOT ACCEPTED by `6534948795`; residual `550320b…` remains NOT ACCEPTED by `6536338308`; final-narrow `d92dcde…` remains NOT ACCEPTED by `6537204502` |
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
- Jewelry opening inventory remains unsupported; unique-piece capture uses existing purchase-derived identity and location/ownership history.
- Feature flag remains off outside isolated tests and non-release lab.
- Device QA was not executed.
- Production was not executed.
- Live v11 backup drain SKIP is not PASS.
- Independent implementation review `6542358749` accepted the bounded DEV package on engineering `963185a…`. This is not product acceptance. Cursor cannot self-accept.
- Documentation-only formal closure mission: engineering tests **NOT EXECUTED** for this docs-only change. Prior reported 1469 PASS / 1 SKIP is retained as prior evidence. SKIP is not PASS. Device QA and Production remain **NOT EXECUTED**.
- Original snapshot `383057c…` remains NOT ACCEPTED by review `6533506445`.
- R1–R5 correction snapshot `cc9fd1f…` remains NOT ACCEPTED by review `6534948795`.
- Residual snapshot `550320b…` remains NOT ACCEPTED by review `6536338308`.
- Final-narrow snapshot `d92dcde…` remains NOT ACCEPTED by review `6537204502`.

---

## 14. STOP

**STOP: E2-A THROUGH E2-H — ACCEPTED IN THEIR EXISTING BOUNDED DEV SCOPES.**  
**STOP: E2-TX-CORE DESIGN/SCOPE — ACCEPTED.**  
**STOP: E2-TX-14 IMPLEMENTATION — ACCEPTED — BOUNDED MANUFACTURED GOLD WAGE / DISCOUNT DEV SCOPE ONLY.**  
**STOP: E2-TX-15 DESIGN/SCOPE — ACCEPTED.**  
**STOP: E2-TX-15 IMPLEMENTATION — ACCEPTED — BOUNDED OBSERVATIONAL STOCKTAKE CAPTURE-ONLY DEV SCOPE ONLY.**  
**STOP: E2-TX-16 OWNER DECISION PACKAGE PREPARED ONLY — PENDING EXPLICIT OWNER AUTHORIZATION.**  
**STOP: E2-TX-16 ENGINEERING / E3 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: C4-D6 / C4-D7 / C4-D8 — UNRESOLVED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next authorized action: owner review of the prepared E2-TX-16 decision package. Do not start TX-16 engineering or E3 without explicit owner authorization. Do not merge. Do not claim production readiness.
