# E2-TX-16 — Owner Decision Package (receive-only Toman AR conversion settlement)

**Date:** 2026-12-29  
**Package status:** **E2-TX-16 IMPLEMENTATION — ACCEPTED — BOUNDED FX RECEIPT AGAINST TOMAN AR / ATOMIC MIXED RECEIPT DEV SCOPE ONLY.**  
**Owner authorization:** TX16-D1=A, D2=A, D3=A, D4=A, D5=B, D6=C + residual rule A, D7=A, D8=A, D9=A, D10=A, D11=A, D12=B, D13=A, D14=A. Historical prepared-only blob `fff9a78e74b22dc04e5e4dc812d69ed3a89c32a8` is preserved as the pre-authorization snapshot.  
**This document:** owner decision record for TX16-D1 through TX16-D14. It reuses the independently accepted corrected E2-TX-core scope. The owner later approved the recorded selections and authorized bounded DEV implementation only. Independent review `6575372436` later accepted the exact engineering snapshot. This remains **not** product acceptance and **not** a merge/production authorization.  
**Accepted E2-TX-core scope:** `docs/stabilization/E2TX-CORE-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-27.md`. Independent scope acceptance [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) on pointer `c2655aefa2b104d7040b5c95cb98d93bca949011` / blob `5385554b63d7e69329784cf993f23c83733765f8`.  
**E2-TX-14 bounded DEV closure:** independent acceptance [`6530202273`](https://github.com/sepehrraeisi/ZAR/pull/244#pullrequestreview-6530202273). TX-14/GLD-03 remain product **PLANNED**.  
**E2-TX-15 bounded DEV closure:** independent acceptance [`6542358749`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6542358749). TX-15/MLT-03 remain product **PLANNED**.  
**Registry:** 153 IDs; blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` unchanged. TX-16 remains **PLANNED**. FX-01/02/03 remain **PARTIAL**. FX-04 and ACC-20/21 remain **DECISION**. GATE-06 remains **OPEN**.  
**ECC:** FALLBACK.

The owner approved TX16-D1 through TX16-D14 and authorized bounded DEV implementation of E2-TX-16 only. Original implementation engineering SHA `4a171808fb8020771ba1f76b577dfecc04aa9e2c` remains **NOT ACCEPTED** by independent review `6550810224`. R1–R5 correction engineering SHA `1582f109544187847662034a9df846a9c5c806d1` remains **NOT ACCEPTED** by independent review `6558510101`. Residual correction engineering SHA `b106ae83a3112d00f536eacc4965842f043928f9` remains **NOT ACCEPTED** by independent review `6559850263`. R3a-final / R5a-final correction engineering SHA `1798a5c13051e0d9de248d52066d9ede20421e66` remains **NOT ACCEPTED** by independent review `6561535923`. R3a-final-c1 / R3a-final-c2 / R5a-final-c correction engineering SHA `b0a125443b296847d94b4c215da0ee440ceedcc0` remains **NOT ACCEPTED** by independent review `6564141689`. Complete AR lineage / accepted E2-H interop correction engineering SHA `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` remains **NOT ACCEPTED** by review `6566914322`. Implicit ordinary collection lineage correction engineering SHA `d2adb2aa8fe20daad442c2006c2f961db209b7bd` remains **NOT ACCEPTED** by review `6574395156`. Historical implicit target causality correction engineering SHA `3044125bd6c31baec608a4ec5b8c9a42fff205f6` is **ACCEPTED — BOUNDED FX RECEIPT AGAINST TOMAN AR / ATOMIC MIXED RECEIPT DEV SCOPE ONLY** by independent review `6575372436`. E2-H Toman bank/POS/check rails remain unchanged. This is not product acceptance.

---

## 1. Real existing behavior in Dart / SQLite / PocketBase

Inspection of the accepted engineering tree `963185aae8c25cf6ebdce624d88d1d7ce515adcd` shows the following starting behavior. These facts are source observations of the pre-implementation snapshot. Original bounded DEV implementation `4a171808fb8020771ba1f76b577dfecc04aa9e2c` is recorded separately and remains **NOT ACCEPTED** by review `6550810224`. R1–R5 correction `1582f109544187847662034a9df846a9c5c806d1` is recorded separately and remains **NOT ACCEPTED** by review `6558510101`. Residual correction `b106ae83a3112d00f536eacc4965842f043928f9` is recorded separately and remains **NOT ACCEPTED** by review `6559850263`. R3a-final / R5a-final correction `1798a5c13051e0d9de248d52066d9ede20421e66` is recorded separately and remains **NOT ACCEPTED** by review `6561535923`. R3a-final-c1 / R3a-final-c2 / R5a-final-c correction `b0a125443b296847d94b4c215da0ee440ceedcc0` is recorded separately and remains **NOT ACCEPTED** by review `6564141689`. Complete AR lineage / accepted E2-H interop correction `638c149d5a9d44349c6ca31ac9bb86b8ff6bf43c` is recorded separately and remains **NOT ACCEPTED** by review `6566914322`. Implicit ordinary collection lineage correction `d2adb2aa8fe20daad442c2006c2f961db209b7bd` is recorded separately and remains **NOT ACCEPTED** by review `6574395156`. Historical implicit target causality correction `3044125bd6c31baec608a4ec5b8c9a42fff205f6` is recorded separately and is **ACCEPTED — BOUNDED FX RECEIPT AGAINST TOMAN AR / ATOMIC MIXED RECEIPT DEV SCOPE ONLY** by independent review `6575372436`.

| Surface | Current behavior |
| --- | --- |
| Canonical collection | `ZarCanonicalLiveWriter.postCollection` posts `economicType: collection` with `personId`, `cashboxId`, integer `amountToman`, optional `obligationId`. There is no FX quantity, agreed conversion rate, or rate-time field. |
| Dart collection target | `_assertCollectionTarget` requires `direction == receive`, `assetIdentity.key == 'currency:TOMAN'`, and recognized receivable. A non-Toman obligation throws `هویت دارایی تعهد با وصول تومان سازگار نیست.` Auto-target search also filters `assetIdentity.key == 'currency:TOMAN'`. |
| SQLite Toman AR | `personReceivableToman` sums remaining quantity only where `asset_identity_key = 'currency:TOMAN'`. Native FX remaining is not included in Toman AR. |
| PocketBase collection target | `zarAccountingAssertCollectionTarget` requires `direction === 'receive'`, `assetIdentityKey === 'currency:TOMAN'`, and `economicKind === 'recognizedReceivable'`. A non-Toman obligation throws `obligation asset identity mismatch.` |
| Same-identity native settlement | Accepted C3/D/E/F/G paths receive or deliver the original native identity. Implicit conversion of a native gold/USD obligation into Toman collection is rejected. |
| E2-D FX buy/sell | Same-identity FX purchase/sale, Toman consideration, exact agreed trade ratio, independent currency cost pools, and display-only market quotes exist. Those are **not** TX-16 conversion settlement. |
| FX-to-FX | Cross-currency fulfilment is rejected. Direct USD→EUR conversion poster is absent. |
| Conversion settlement poster | Absent on accepted E2-TX-15 tree `963185a…`. Original bounded DEV implementation `4a17180…` is **NOT ACCEPTED** by review `6550810224`. R1–R5 correction `1582f10…` remains **NOT ACCEPTED** by review `6558510101`. Residual correction `b106ae8…` remains **NOT ACCEPTED** by review `6559850263`. R3a-final / R5a-final correction `1798a5c…` remains **NOT ACCEPTED** by review `6561535923`. R3a-final-c1 / R3a-final-c2 / R5a-final-c correction `b0a1254…` remains **NOT ACCEPTED** by review `6564141689`. Complete AR lineage / accepted E2-H interop correction `638c149…` remains **NOT ACCEPTED** by review `6566914322`. Implicit ordinary collection lineage correction `d2adb2a…` remains **NOT ACCEPTED** by review `6574395156`. Historical implicit target causality correction `3044125…` is independently accepted by review `6575372436` as bounded DEV only. |
| Mixed Toman + USD receipt | Non-operational on the accepted E2-TX-15 tree. Original bounded DEV atomic mixed receipt on `4a17180…` is **NOT ACCEPTED** by review `6550810224`. R1–R5 correction `1582f10…` remains **NOT ACCEPTED** by review `6558510101`. Residual correction `b106ae8…` remains **NOT ACCEPTED** by review `6559850263`. R3a-final / R5a-final correction `1798a5c…` remains **NOT ACCEPTED** by review `6561535923`. R3a-final-c1 / R3a-final-c2 / R5a-final-c correction `b0a1254…` remains **NOT ACCEPTED** by review `6564141689`. Complete AR lineage / accepted E2-H interop correction `638c149…` remains **NOT ACCEPTED** by review `6566914322`. Implicit ordinary collection lineage correction `d2adb2a…` remains **NOT ACCEPTED** by review `6574395156`. Historical implicit target causality correction `3044125…` is independently accepted by review `6575372436` as bounded DEV only. |
| Native FX advance / recognized native AR | Blocked. Advances remain Toman-only. |
| E2-H rails | Toman bank/POS/whole-check posting is independently accepted bounded DEV. FX/gold bank remains deferred (H-D15). |
| Journals | Toman financial lines exist. Conversion-settlement lineage of agreed rate/time was absent on the accepted E2-TX-15 tree. |
| Reversal | TX-13 original-cost returns exist for accepted industry paths. Conversion reverse was absent on the accepted E2-TX-15 tree. |

Forbidden current shortcuts remain forbidden: hidden netting, unapproved auto rates, fake identity, fabricated income/loss, and weakening same-identity collection rejects in order to “make conversion work.”

---

## 2. Presented TX16-D1 through TX16-D14

Recommended selections below were copied from the independently accepted E2-TX-core scope, aligned with the proposed first-slice direction. The table records the later owner-approved selections. This package is not independent implementation acceptance.

| ID | Topic | Current engine | Presented options | Recommended first-slice selection | Why | Accounting / obligation effect if later authorized | Include / defer |
| --- | --- | --- | --- | --- | --- | --- | --- |
| TX16-D1 | Close Toman AR by **receiving** FX | Rejected | A allow receipt at explicit agreed rate/time; B forbid; C require two trades | **A** receive-only | Iranian mixed receipt need; identities remain real | Toman AR decreases; FX inventory increases at agreed carrying; no sale revenue | Include if owner selects A |
| TX16-D2 | Close native USD/gold obligation with Toman | Rejected | A keep reject; B allow conversion | **A** | Native obligation identity is the accepted contract | Prevents implicit conversion | Include as invariant |
| TX16-D3 | Rate authority | Trade rate exact; market display-only | A agreed settlement rate + time; B original trade rate; C live market | **A** | TX-16 requires rate at the conversion event | Market difference stays managerial | Include |
| TX16-D4 | FX-to-FX | Rejected | A two Toman-legged trades; B direct conversion poster | **A** defer direct poster | E2-D deferred FX-to-FX; cost and identity rules unset | Independent pools preserved | Defer |
| TX16-D5 | Mixed Toman + USD **receipt** against one Toman AR | Non-operational | A sequenced same-event lines; B atomic mixed event; C defer | **B** only after D1/D3; otherwise **C**. Mixed payment deferred | Need exact allocation of one AR and no half-applied effect | One canonical event; any component failure rejects all; revenue remains zero | Propose receipt only; do not treat as approved |
| TX16-D6 | Conversion remainder / rounding | No conversion remainder policy | A residual stays on original Toman AR and exact integer conversion is required; B force full close; C reject fractional Toman in first slice | **C** recommended for first slice; residual after exact integer conversion stays on original AR under **A** | `0.01 × 300,050 = 3,000.5` is a real fractional Toman | Reject inexact Toman; remaining AR exact; no silent write-off or over-settlement | Include reject + residual rule |
| TX16-D7 | Agreed vs market / realized conversion difference | Managerial only | A display only; B post managerial difference; C official FX | **A** | FX-04 / ACC-21 open; no fabricated P&L | Journals ignore market quote | Include as invariant |
| TX16-D8 | Conversion carrying of **received** FX | N/A | A agreed Toman equivalent; B current pool WAC; C market | **A** | Received FX cost must have lineage to the agreed conversion | Received FX carrying = agreed Toman closed. Gold/other-asset carrying deferred with TX16-D12 | Include for FX receipt |
| TX16-D9 | Native advances / recognized native AR | Blocked / Toman-only advances | A keep Toman advances; B add native advances | **A** for first slice | Avoids new obligation identities | Partial Toman settlement remains | Defer native advances |
| TX16-D10 | Conversion reversal | Absent | A linked reverse restoring original identities and original agreed cost while the received pool remains intact; B restated market reverse; C current-WAC reverse | **A** | TX-13 original identity/cost | Immediate reverse reopens original Toman remaining | Include immediate reverse |
| TX16-D11 | E2-H interaction | Toman instruments accepted | A reuse E2-H unchanged; B add FX bank | **A** | H-D15 deferred FX/gold bank | Bank/POS/check not redesigned | Include as invariant |
| TX16-D12 | Pay Toman AP with owned FX / gold / other assets | Rejected / absent | A later explicit outgoing policy with balanced journals, WAC/SID, unit, identity, positive/negative oracles; B keep deferred | **B** defer | Without a chosen policy, WAC exit can differ from agreed Toman extinguished and cannot post an unexplained difference | AP payment with FX cannot be approved from this document | Defer |
| TX16-D13 | Agreement versus actual receipt | Conversion command absent | A agreement without control transfer posts nothing; pending stays pending; confirmed posts only after receipt | **A** | Agreement is not receipt | No AR reduction or inventory increase before control transfer | Include |
| TX16-D14 | Reverse after intervening WAC disposition | Absent | A fail-closed/hold if original quantity or original carrying unavailable; B substitute current WAC; C restated market reverse | **A** | Current WAC must not replace original cost; negative carrying forbidden | Immediate valid reverse preserved; later reverse held | Include |

The owner later approved the recommended selections above: TX16-D1=A, D2=A, D3=A, D4=A, D5=B, D6=C + residual rule A, D7=A, D8=A, D9=A, D10=A, D11=A, D12=B, D13=A, D14=A. Historical table wording that said “proposed” or “if later approved” is preserved as the pre-authorization record.

---

## 3. Proposed first-slice contract from the accepted scope

The owner later authorized the first E2-TX-16 slice below. Historical “if later authorized” wording is preserved as the pre-authorization contract:

- Keep same-identity native settlement unchanged.
- Receive a real **FX** identity against a recognized **Toman AR** at an explicit agreed rate and rate time. Direction is receipt, not payment.
- Mixed Toman + FX **receipt** against one Toman AR may be included only if TX16-D5 is later approved as atomic mixed receipt; otherwise deferred.
- Native remaining of a USD or gold obligation still cannot be closed by Toman collection.
- Received FX carrying uses the documented agreed Toman equivalent. Rate/cost difference is not silently converted into income or loss.
- Agreement without transfer of control creates no receipt journal. Pending, confirmed, and cutoff remain distinct.
- Fractional Toman from quantity × rate is rejected in the recommended first slice. Residual after exact integer conversion stays on the original Toman AR. Over-settlement and silent write-off are rejected.
- If mixed receipt is later included, one canonical event allocates exactly one obligation; any component failure rejects the whole event.
- Immediate linked reverse restores original quantity and original agreed carrying while the received pool remains intact. If intervening WAC disposition makes original quantity or original carrying unavailable, reverse fail-closes or holds. Current WAC must not replace original cost.
- E2-H bank/POS/check remains the Toman instrument path; conversion settlement must not recognize sale revenue again.

Explicitly deferred from the first slice:

- Pay Toman AP with owned FX, gold, or other assets
- FX-to-FX
- Native recognized FX AR/AP and native advances
- FX bank
- Implicit conversion of a native obligation
- Official FX translation / FX-04
- ACC-20 / ACC-21 policy posting
- Coin / silver / jewelry conversion unless separately included

---

## 4. Independent numerical oracles

These oracles are copied from the independently accepted E2-TX-core scope. They are **not** executed by this documentation task and are **not** PASS. Amounts are integer Toman. Native quantities are exact decimal. None of these oracles is owner-approved policy. Expected values must not be taken from future engine output.

### Oracle TX16-A — receive USD against recognized Toman AR at explicit rate

Mission oracle: AR تومانی `100,000,000`; receive `200 USD`; agreed rate `300,000` Toman; agreed equivalent `60,000,000` Toman; remaining AR `40,000,000`; USD inventory `400 → 600`.

Opening: C1 recognized Toman AR `100,000,000`; USD owned `400.00`; USD carrying `40,000,000`; cash `50,000,000`; Bank A `50,000,000`.

T1 agreement only: settle `60,000,000` of C1 AR with `200.00` USD at agreed `300,000` Toman per USD; rate time T1. Exact ratio `200.00 × 300,000 = 60,000,000`. Agreement without transfer of control:

- USD owned remains `400.00`
- USD carrying remains `40,000,000`
- C1 AR remains `100,000,000`
- No receipt journal

T2 confirmed receive `200.00` USD:

- USD owned `600.00`
- USD carrying `100,000,000` if TX16-D8-A
- C1 AR `40,000,000`
- Cash `50,000,000`; Bank A `50,000,000`
- Revenue `0`; COGS `0`; no FX gain/loss
- Pending/unconfirmed T2 posts nothing

T3 collect remaining `40,000,000` Toman: cash `90,000,000`; AR `0`.

Cutoff after T1: AR `100,000,000`; USD `400.00`.  
Cutoff after T2: AR `40,000,000`; USD `600.00`.

Journals T2 recommended: Dr USD inventory `60,000,000` / Cr AR `60,000,000`, with native movement `+200.00` `currency:USD` and lineage to T1 rate/time, original event, fulfilment, and financial lines.

Negative:

- Use market `310,000` automatically: reject.
- Collect Toman against a remaining native USD obligation: reject; native remaining unchanged.
- Hidden netting of unrelated gold grams: reject.
- Same-key replay: zero additional effect.
- Workspace W2 cannot settle W1 AR.
- Treat T1 agreement as receipt: reject / post nothing.

### Oracle TX16-B — mixed Toman cash + USD against one AR

Opening: C1 AR `100,000,000`; cash `50,000,000`; USD owned `400.00`; carrying `40,000,000`.

T1: one canonical mixed **receipt** event: receive `40,000,000` Toman cash **and** `200.00` USD @ `300,000`, allocating exactly the one C1 AR `100,000,000`.  
Result: cash `90,000,000`; USD `600.00`; carrying `100,000,000`; AR `0`; revenue `0`.

If the USD component is invalid, the cash component also has zero effect. No half-applied AR reduction, cash increase, or USD increase.

If the owner later selects sequenced rather than atomic mixed receipt, the same ending numbers must hold after both authorized steps, with remaining AR `60,000,000` after the cash step.

Reject: treating the USD receipt as a USD sale; recognizing `60,000,000` revenue; mixed **payment** of AP.

### Oracle TX16-C — agreed versus market

After TX16-A T2, market sell quote `310,000`. Managerial display may show USD `600.00 × 310,000 = 186,000,000` versus book `100,000,000`. Journals unchanged. Missing quote → unavailable, not book substitution. No official FX P&L.

### Oracle TX16-D — immediate reverse conversion settlement while the pool remains intact

After TX16-A T2, with no intervening USD sale, linked reverse of the USD receipt:

- USD owned `400.00`; carrying `40,000,000`
- C1 AR `100,000,000`
- Cash unchanged
- Original agreed rate/time, original carrying `60,000,000`, original event, fulfilment, asset movement, and financial lines remain in lineage
- Duplicate reverse reject

Reject: reverse at a new market rate; reverse that leaves native USD and still reduces AR; reverse that substitutes current WAC for original agreed carrying.

### Oracle TX16-N1 — native obligation identity

USD remaining `600` after partial native receipt. Toman collection against that USD obligation: reject; remaining `600`.

### Oracle TX16-N2 — unapproved auto rate

Conversion command without explicit agreed rate or rate time: reject; AR and USD unchanged.

### Oracle TX16-N3 — FX-to-FX

USD obligation fulfilment from EUR stock: reject. Direct USD→EUR conversion poster: absent / reject in first slice.

### Oracle TX16-N4 — native advance

Customer pays `200.00` USD as advance against future Toman sale: reject in first slice; cash/USD/AR unchanged.

### Oracle TX16-N5 — E2-H rail unchanged

Accepted POS capture of Toman AR still Dr POS-clearing / Cr AR. Conversion settlement must not be implemented by rewriting POS capture. FX bank remains deferred.

### Oracle TX16-N6 — exact integer residual, not a fractional-Toman case

AR `100,000,000`; receive `199.00` USD @ `300,000` = `59,700,000` exactly. Remaining AR `40,300,000` after exact integer conversion. Reject silent write-off of `300,000`. Reject over-receipt that would drive AR negative.

### Oracle TX16-N7 — pay Toman AP with owned FX is deferred and not approvable from this document

Opening: USD owned `400.00`; carrying `40,000,000`; S1 Toman AP `60,000,000`.

Attempted payment: deliver `200.00` USD at agreed `300,000`. Agreed Toman extinguished would be `60,000,000`. WAC exit of `200.00` USD would be `20,000,000`. Unexplained difference `40,000,000`.

Without an explicit owner policy, accounts, balanced journal, WAC/SID, unit, identity, and independent positive/negative oracles, this command is deferred / reject. No hidden conversion of the `40,000,000` difference into income or loss. FX-04 and ACC-20/21 stay open.

### Oracle TX16-N8 — true fractional Toman

Receive `0.01` USD at `300,050` Toman per USD:

`0.01 × 300,050 = 3,000.5` Toman.

Recommended result: REJECT, because the converted Toman is not an integer. AR, USD quantity, and carrying unchanged. Do not silently round, truncate, allocate a residual half-Toman, or write off the fraction unless a later explicit owner policy selects a rounding rule. Rate ratio and rate time remain exact lineage fields.

### Oracle TX16-N9 — mixed receipt component failure

TX16-B mixed receipt where the USD leg fails identity/quantity/rate validation: whole event reject. Cash, USD, AR, and journals unchanged. No cash-only partial close.

### Oracle TX16-N10 — agreement is not receipt

TX16-A T1 recorded; customer has not transferred USD: confirmed AR remains `100,000,000`; owned USD remains `400.00`. Pending command is not confirmed receipt. Cutoff before T2 still shows open AR.

### Oracle TX16-N11 — reverse after WAC pool exit must not create negative carrying

After TX16-A T2: USD `600.00` / carrying `100,000,000`.

Intervening valid USD sale: `300.00` USD with COGS `50,000,000`. Remaining USD `300.00` / carrying `50,000,000`.

Attempted reverse of the original receipt `200.00` USD / original carrying `60,000,000`:

- Quantity `200.00` is available, but original carrying `60,000,000` is not available from remaining carrying `50,000,000`.
- A WAC reverse would create carrying `50,000,000 − 60,000,000 = −10,000,000`.
- First-slice outcome: fail-closed or hold. Remaining stays `300.00` / `50,000,000`. Original AR reduction is not silently undone by substituting current WAC.
- Immediate reverse of TX16-D remains valid only while original quantity and original carrying remain intact.

Lineage that must remain readable: original event, fulfilment, agreed rate/time, asset movement, financial lines, duplicate-reverse prevention, historical cutoff.

---

## 5. Negative and fail-closed criteria for a later engineering package

If a stage is later authorized, independent acceptance would require executable witnesses, not this document:

1. Positive oracles match independently specified numbers.
2. Negative oracles reject atomically with unchanged durable identity.
3. Same-identity native collection/delivery rejects remain intact.
4. Missing, foreign-workspace, or conflicting obligation identity fail-closes.
5. Market quote cannot become conversion authority.
6. Fractional Toman rejects; residual after exact integer conversion stays on the original Toman AR.
7. Over-settlement and silent write-off reject.
8. Agreement without control transfer posts nothing.
9. Mixed receipt, if later approved, is atomic.
10. Immediate reverse restores original identities and original agreed carrying only while the pool remains intact.
11. Reverse after WAC disposition fail-closes or holds; negative carrying is forbidden.
12. Duplicate reverse rejects.
13. Accepted E2-A…H and E2-TX-14/15 regressions remain green; C4 lab isolation preserved; E2-H rails unchanged.
14. Dart/SQLite and PocketBase counterparts agree, or unsupported server paths fail closed.

---

## 6. Five-path product criteria

A later authorized package must consume the canonical writer, not a second engine, on:

- Quick Add
- Home
- Cashbox
- Person
- Reports

Simple and Professional must read the same financial source. Restricted readers must not receive unauthorized conversion or sensitive financial overlay. Feature flag remains off outside isolated tests and non-release lab unless separately authorized. GATE-06 remains OPEN. Professional UI is not redesigned by this package.

Iranian market labels for any later UI remain subject to `docs/product/TITAN-GOLD-IRAN-MARKET-UX-RESEARCH.md`. This package does not approve UI copy.

---

## 7. Recovery / replay / lost-ack / concurrency

A later authorized package must prove:

- Same-key exact replay has zero additional effect.
- Lost server ACK recovers without duplicate receipt or lost obligation reduction.
- Interrupted persist / outbox / ACK boundaries recover without half-applied cash, FX, or AR.
- Concurrent collection or FX sale cannot rewrite a sealed conversion identity.
- Workspace isolation: W2 cannot settle W1 AR.
- Historical cutoff retains the then-open AR and then-owned FX.
- Corruption of stored conversion lineage fail-closes; production `loadCompleteSnapshot()` must not import a contradictory conversion as valid.
- H2 accounting checkpoints apply if the later poster is an `accounting_event` command; otherwise the actual durable recovery boundary must be stated honestly.

---

## 8. Requirement coverage matrix

| ID | Register InitialStatus | Current coverage note | This package |
| --- | --- | --- | --- |
| TX-16 | PLANNED | Original `4a17180…` NOT ACCEPTED by `6550810224`; R1–R5 correction `1582f10…` NOT ACCEPTED by `6558510101`; residual correction `b106ae8…` NOT ACCEPTED by `6559850263`; R3a-final / R5a-final correction `1798a5c…` NOT ACCEPTED by `6561535923`; R3a-final-c1 / R3a-final-c2 / R5a-final-c correction `b0a1254…` NOT ACCEPTED by `6564141689`; complete AR lineage / accepted E2-H interop correction `638c149…` NOT ACCEPTED by review `6566914322`; implicit ordinary collection lineage correction `d2adb2a…` NOT ACCEPTED by review `6574395156`; historical implicit target causality correction `3044125…` independently accepted by `6575372436` as bounded DEV only | Still PLANNED at product level |
| TX-15 | PLANNED | Capture-only bounded DEV independently accepted by `6542358749`; shortage unimplemented | Unchanged PLANNED |
| TX-14 | PLANNED | Bounded DEV independently accepted by `6530202273` | Unchanged PLANNED |
| FX-01 / FX-02 / FX-03 | PARTIAL | E2-D same-identity FX accepted bounded DEV | Unchanged PARTIAL |
| FX-04 | DECISION | Official FX / translation open | Unchanged DECISION |
| ACC-20 / ACC-21 | DECISION | Cost/recognition and FX classification open | Unchanged DECISION |
| TX-13 | PARTIAL | Original-cost returns exist; conversion reverse absent | Unchanged |
| TX-17 / TX-18 | PLANNED | E2-H bounded DEV accepted | Unchanged PLANNED; rails not redesigned |
| GATE-06 | OPEN | Open | Unchanged |

No product-status upgrade is made from this documentation package.

---

## 9. Remaining limitations and open decisions

- Owner selections TX16-D1…D14 are recorded.
- Original bounded DEV implementation remains NOT ACCEPTED by review `6550810224`. R1–R5 correction remains NOT ACCEPTED by review `6558510101`. Residual correction remains NOT ACCEPTED by review `6559850263`. R3a-final / R5a-final correction remains NOT ACCEPTED by review `6561535923`. R3a-final-c1 / R3a-final-c2 / R5a-final-c correction remains NOT ACCEPTED by review `6564141689`. Complete AR lineage / accepted E2-H interop correction remains NOT ACCEPTED by review `6566914322`. Implicit ordinary collection lineage correction remains NOT ACCEPTED by review `6574395156`. Historical implicit target causality correction `3044125…` is independently accepted by review `6575372436` as bounded DEV only.
- AP payment with FX/gold/other assets remains deferred and not approvable here.
- FX-to-FX, native advances, native recognized FX AR/AP, FX bank, coin/silver/jewelry conversion remain deferred.
- FX-04 and ACC-20/21 remain DECISION.
- C4-D6 / C4-D7 / C4-D8 remain unresolved and are unrelated to TX16 identifiers.
- E3 umbrella design/scope is **ACCEPTED — BOUNDED INFRASTRUCTURE / SECURITY / DATA DURABILITY DESIGN/SCOPE ONLY** by independent review `6576447458`. Review `6575994578` remains NOT ACCEPTED YET for the prior corrected E3 snapshot. Historical review `6575732042` remains NOT ACCEPTED YET for the original E3 scope snapshot. Proposal A is **OWNER SELECTED**. E3-F0 design/scope is prepared only and pending independent F0 scope review. E3-F0 and E3-A–E ENGINEERING remain **NOT STARTED / NOT AUTHORIZED**.
- GATE-06 remains **OPEN**.
- ECC remains FALLBACK.
- Device QA and production are not claimed.
- Implementation tests are recorded in `E2TX16-FX-AR-MIXED-SETTLEMENT-IMPLEMENTATION-EVIDENCE-2026-12-29.md`. This documentation update itself is not independent acceptance.

---

## 10. STOP

**STOP: E2-TX-14 IMPLEMENTATION — ACCEPTED — BOUNDED MANUFACTURED GOLD WAGE / DISCOUNT DEV SCOPE ONLY.**  
**STOP: E2-TX-15 IMPLEMENTATION — ACCEPTED — BOUNDED OBSERVATIONAL STOCKTAKE CAPTURE-ONLY DEV SCOPE ONLY.**  
**STOP: E2-TX-16 IMPLEMENTATION — ACCEPTED — BOUNDED FX RECEIPT AGAINST TOMAN AR / ATOMIC MIXED RECEIPT DEV SCOPE ONLY.**  
**STOP: E3 DESIGN/SCOPE — ACCEPTED — BOUNDED INFRASTRUCTURE / SECURITY / DATA DURABILITY DESIGN/SCOPE ONLY.** Independent acceptance `6576447458`. Review `6575994578` remains NOT ACCEPTED YET for the prior corrected E3 snapshot. Historical review `6575732042` remains NOT ACCEPTED YET for the original E3 scope snapshot.  
**STOP: PROPOSAL A — OWNER SELECTED.**  
**STOP: E3-F0 — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.**  
**STOP: E3 ENGINEERING — NOT STARTED / NOT AUTHORIZED.**  
**STOP: C4-D6 / C4-D7 / C4-D8 — UNRESOLVED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next permitted action: independent review of the exact proposed E3-F0 design/scope. Do not start F0 or E3 engineering without independent F0 scope review, explicit applicable owner policy decisions, and explicit engineering authorization. Historical TX-16 NOT ACCEPTED reviews remain recorded for their original snapshots. Do not merge. Do not claim production readiness. Do not self-accept.
