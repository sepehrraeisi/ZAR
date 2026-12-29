# E2-TX-15 — Owner Decision Package (capture-only stocktake)

**Date:** 2026-12-28  
**Package status:** **E2-TX-15 IMPLEMENTATION — ACCEPTED — BOUNDED OBSERVATIONAL STOCKTAKE CAPTURE-ONLY DEV SCOPE ONLY.**  
**This document:** owner decision record for TX15-D1 through TX15-D7 plus the later explicit owner implementation authorization. It reuses the independently accepted corrected E2-TX-core scope. Historical presented selections are preserved. Independent review `6542358749` later accepted the bounded capture-only DEV implementation. This remains **not** product acceptance and **not** a merge/production authorization.  
**Accepted E2-TX-core scope:** `docs/stabilization/E2TX-CORE-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-27.md`. Independent scope acceptance [`6521987453`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521987453) on pointer `c2655aefa2b104d7040b5c95cb98d93bca949011` / blob `5385554b63d7e69329784cf993f23c83733765f8`.  
**E2-TX-14 bounded DEV closure:** independent acceptance [`6530202273`](https://github.com/sepehrraeisi/ZAR/pull/244#pullrequestreview-6530202273). TX-14/GLD-03 remain product **PLANNED**.  
**Registry:** 153 IDs; blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` unchanged. TX-15 remains **PLANNED**. MLT-03 remains unchanged. GATE-06 remains **OPEN**.  
**ECC:** FALLBACK.

No new accounting policy is proposed. The owner later recorded TX15-D1=A, TX15-D2=A, TX15-D3/D4/D5 no selection / DEFERRED, TX15-D6=A, TX15-D7=A and explicitly authorized integrated engineering of E2-TX-15 ONLY within the independently accepted bounded capture-only DEV scope. That authorization does **not** include shortage posting, surplus posting, process-loss accounting, commercial C4 activation, TX-16 or E3. Independent review [`6533506445`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6533506445) found original engineering `383057cd70b49f9581003b76a2f54632d2827653` **NOT ACCEPTED**. Independent review [`6534948795`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6534948795) found R1–R5 correction engineering `cc9fd1fbdec62e194d1a9545384a3d8998bbc9d2` **NOT ACCEPTED**. Independent review [`6536338308`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6536338308) found residual engineering `550320b9f560f91b929da51f5016aeabbd9d9753` **NOT ACCEPTED**. Independent review [`6537204502`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6537204502) found final-narrow engineering `d92dcdefc4efaf1ffb1beb3bce98d9cec4d3c772` **NOT ACCEPTED**. Independent review [`6542358749`](https://github.com/sepehrraeisi/ZAR/pull/250#pullrequestreview-6542358749) accepted sealed-replay engineering `963185aae8c25cf6ebdce624d88d1d7ce515adcd` as **BOUNDED OBSERVATIONAL STOCKTAKE CAPTURE-ONLY DEV SCOPE ONLY**.

C4-D6 / C4-D7 / C4-D8 remain unresolved and are **not** TX15-D6 / TX15-D7.

---

## 1. Presented TX15-D1 through TX15-D7

| ID | Topic | Presented selection | Meaning | Still blocked without later decision |
| --- | --- | --- | --- | --- |
| TX15-D1 | Direct inventory-balance edit | **A** | Reject direct editing of accounting balances. On-hand remains movement-derived. | Direct overwrite stays forbidden |
| TX15-D2 | Stocktake posting | **A** | Capture-only observational stocktaking. Count recording is included; adjustment posting is not. | Shortage/surplus posting remains blocked |
| TX15-D3 | Shortage accounting | **No selection — deferred** | Shortage classification is not selected. Unresolved **C4-D7** is distinct from TX15-D7. | Shortage poster stays fail-closed |
| TX15-D4 | Inventory surplus accounting | **No selection — deferred** | Surplus classification is not selected. | Surplus poster stays fail-closed |
| TX15-D5 | Process-loss accounting | **No selection — deferred** | Process-loss classification is not selected. Unresolved **C4-D6** is distinct from TX15-D6. | Melt-loss journal stays fail-closed |
| TX15-D6 | Commercial C4 activation | **A** | Preserve C4 laboratory-only conversion. No commercial activation. Distinct from **C4-D6**. | Do not lift `lab-c4-*` isolation |
| TX15-D7 | Display vs physical | **A** | Display-only equivalent. No financial posting. Distinct from **C4-D7**. ACC-14 preserved. | Display grams must not become dest identity |

Accepted-scope recommendations match these presented selections. The owner later confirmed these selections and issued a separate explicit E2-TX-15 implementation authorization for the bounded capture-only DEV slice only.

---

## 2. Capture-only first-slice contract from the accepted scope

If later authorized, the first E2-TX-15 slice is observational count only. Required identity and semantics:

- workspace
- cashbox / location
- asset identity
- unit
- ownership / custody
- cutoff time
- book quantity
- observed / counted quantity
- difference
- reason
- actor / permission
- recording lineage / event id
- idempotent replay

Observational count creates **no** financial movement, physical movement, GL change, cost change, or book rewrite.

A later valid movement after cutoff uses the then-current book quantity. The count record remains a historical observation.

Direct balance edit remains forbidden. Shortage / surplus / process-loss posting remains fail-closed until unresolved **C4-D6 / C4-D7 / C4-D8**. Those C4 identifiers are not TX15-D6 / TX15-D7.

C4 laboratory no-loss transform is preserved as accepted reference only. Display equivalent remains non-posting.

---

## 3. Independent numerical oracles from the accepted scope

These oracles are copied from the independently accepted E2-TX-core scope. They are **not** derived from implementation outputs. E2-TX-15 has not been implemented.

### TX15-A — capture-only stocktake

Opening workspace W1, location `vitrine-1`, owned `gold:750`: book `75.000` g; carrying `1,500,000,000`; cash `100,000,000`; cutoff T_c.

Count session records:

- workspace W1
- location `vitrine-1`
- asset identity `gold:750`
- unit gram
- ownership owned, not custody
- cutoff T_c
- book quantity `75.000`
- counted quantity `74.500`
- difference `−0.500`
- reason `شمارش ویترین`
- actor/permission owner
- recording lineage / event id
- idempotency key

Result: session stores those fields. On-hand remains `75.000`. Carrying remains `1,500,000,000`. No journal. No physical movement. No GL change. No P&L. Book inventory is not rewritten.

Cutoff during or after the count: reports still show book quantity `75.000` until a later valid movement.

Same-key replay: zero additional count effect; still one observation.

### TX15-A2 — count at cutoff, then later valid movement

After TX15-A at T_c, a later valid `gold:750` sale of `1.000` g at T_c+1:

- Book becomes `74.000` g
- Carrying decreases only by the accepted sale/COGS rule of that later movement
- Count record remains historical: cutoff T_c, book `75.000`, counted `74.500`, difference `−0.500`
- Count does not rewrite the later book or substitute for the later sale

### TX15-B — preserve accepted C4 W2; do not reopen

Lab-only reference. Opening:

- `gold:740` `150` g / `1,500,000,000`
- existing `gold:750` `26` g / `260,000,000`
- total `1,760,000,000`

Accepted lab transform `75@740 → 74@750` transfers carrying `750,000,000`.

Ending:

- `gold:740` `75` g / `750,000,000`
- `gold:750` `100` g / `1,010,000,000`
- total `1,760,000,000`
- inventory gold GL unchanged

Commercial workspace transform reject. Display dest reject. This oracle is a preservation witness, not new TX-15 engineering.

### TX15-C — display equivalent posts nothing

`100` g @ `740` → pure `74` g; 750-equivalent `98.666666666667` g. Journals: none. Native `gold:740` quantity unchanged.

---

## 4. Explicit non-authorization

- E2-TX-15 engineering is **OWNER AUTHORIZED** for the bounded capture-only DEV slice. Independent review `6542358749` accepted sealed-replay engineering `963185a…` as bounded capture-only DEV only. Original engineering `383057c…` remains **NOT ACCEPTED** by review `6533506445`. R1–R5 correction engineering `cc9fd1f…` remains **NOT ACCEPTED** by review `6534948795`. Residual engineering `550320b…` remains **NOT ACCEPTED** by review `6536338308`. Final-narrow engineering `d92dcde…` remains **NOT ACCEPTED** by review `6537204502`.
- Shortage, surplus and process-loss posting remain deferred.
- C4-D6 / C4-D7 / C4-D8 remain unresolved.
- Commercial C4 remains unactivated.
- E2-TX-16 and E3 remain **NOT STARTED / NOT AUTHORIZED**.
- GATE-06 remains **OPEN**.
- Feature flag / production / merge / workflow changes are not authorized by this package.

---

## 5. STOP

**STOP: E2-TX-14 IMPLEMENTATION — ACCEPTED — BOUNDED MANUFACTURED GOLD WAGE / DISCOUNT DEV SCOPE ONLY.**  
**STOP: E2-TX-15 IMPLEMENTATION — ACCEPTED — BOUNDED OBSERVATIONAL STOCKTAKE CAPTURE-ONLY DEV SCOPE ONLY.**  
**STOP: E2-TX-16 OWNER DECISION PACKAGE PREPARED ONLY — PENDING EXPLICIT OWNER AUTHORIZATION.**  
**STOP: E2-TX-16 ENGINEERING / E3 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next authorized action: owner review of the prepared E2-TX-16 decision package. Independent review `6542358749` accepted E2-TX-15 bounded capture-only DEV. Original review `6533506445` remains **NOT ACCEPTED** for `383057c…`. R1–R5 review `6534948795` remains **NOT ACCEPTED** for `cc9fd1f…`. Residual review `6536338308` remains **NOT ACCEPTED** for `550320b…`. Final-narrow review `6537204502` remains **NOT ACCEPTED** for `d92dcde…`. Do not start TX-16 engineering or E3. Do not merge.
