# E2-D — FX Five-Path Integration (DEV)

**Package status:** **E2-D — ACCEPTED — BOUNDED DEV SCOPE ONLY**  
**Date:** 2026-12-23  
**This document:** implementation evidence for the authorized bounded DEV package, including the independent-review correction for findings R1–R4, the residual correction for R4-A, R4-B and R3, the final narrow R4-B server posting hold, the R4-B atomic server cost-authority closure, and the independent acceptance recording for review `6478409523`. Bounded DEV acceptance is **not** product acceptance and **not** a merge/production authorization.  
**Independent bounded DEV acceptance:** Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) review [`6478409523`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6478409523).  
**Independent scope acceptance:** Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) review [`6464588781`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6464588781) on approved scope SHA `f54b76c6f9948b685a5bf803d4c995e101148a51`.  
**Explicit owner authorization:** Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) review [`6464606632`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6464606632). Owner statement relayed: «بله، مجوز پیاده‌سازی E2-D در دامنه محدود DEV تأییدشده را صادر می‌کنم.»  
**Prior independent scope review (NOT ACCEPTED; docs correction required):** review [`6464473487`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6464473487). D-S1 / D-S2 / D-S3 were corrected on `f54b76c…`.  
**Independent implementation review (NOT ACCEPTED; R1–R4 correction required):** Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) review [`6466971008`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6466971008) on engineering `701ad325ee00c2dfe48245566b5c3061f39be008` / documentation pointer `642b61259d32d1a461d4677fc90837ed4a9e874e`.  
**Independent residual review (NOT ACCEPTED; residual R4-A / R4-B / R3 required):** Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) review [`6468602896`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6468602896) on engineering `ad237af78d6b93e0dc23d629d52bc83ab5e568ce` / documentation pointer `284945879d2e54c6abdb17e234dec711d70234aa`.  
**Independent final narrow review (NOT ACCEPTED; remaining R4-B server posting authority):** Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) review [`6469826226`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6469826226) on engineering `d256d2e4178c513ab7d5d05adf27ce567e51e714` / documentation pointer `039e9a5a6a8b4f7a6cfd7c5594212d9832f5f082`.  
**Independent atomic R4-B review (historical NOT ACCEPTED; remaining atomic server cost authority):** Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) review [`6477051157`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6477051157) on engineering `28056f0948613e69399a43b45704befe5e6e9cf1` / documentation pointer `1b4f88928639386b008b12ec7e8888ec5b21c789`. Review `6478409523` later closed R4-B.  
**Authoritative implementation contract:** `docs/stabilization/E2D-FX-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-22.md`  
**Accepted E2-A fixture inspected, not modified:** `test/industry/zar_e2a_industry_capabilities_test.dart`  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **FX-01**, **FX-02**, **FX-03**.  
**Policy / decision (not closed):** **FX-04**, **ACC-20**, **ACC-21**.  
**Coordination / preservation:** **ACC-03/12/13/15/16/17**, **ACC-22/23/24**, **TX-01…09**, **RPT-09**, **CAP-05**, **PRD-04/07/09**, **MIX-01**.  
**Remain product-incomplete / open:** **FX-01/02/03** remain **PARTIAL**; **FX-04** remains DECISION / BLOCKED_POLICY; **TX-16** remains **PLANNED**; **RPT-14**, **GATE-05** product, **GATE-06**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

---

## 1. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Approved scope / implementation base | `f54b76c6f9948b685a5bf803d4c995e101148a51` |
| Accepted C5 engineering (preserved) | `90d969819c337b46c73c089e4b69aecdf557d84b` — review `6464261629` |
| Accepted C5 CI pin (preserved; do not merge) | Draft [#223](https://github.com/sepehrraeisi/ZAR/pull/223) @ `90d9698…` |
| C5 evidence / pointer (preserved) | evidence `bce3da6f3ffb5b37876ac82cc201e38ab651087c`; pointer `15a6cbf77641e700711b97d5e6598153c09d4080` |
| Scope acceptance | review `6464588781` |
| Owner implementation authorization | review `6464606632` |
| Prior engineering SHA (review `6466971008` NOT ACCEPTED) | `701ad325ee00c2dfe48245566b5c3061f39be008` |
| Prior documentation SHA / pointer | `118b430325358cc9272d6ec5695c2950b102e694` / `642b61259d32d1a461d4677fc90837ed4a9e874e` — docs-only; not a recursive CI pin |
| Independent implementation review | [`6466971008`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6466971008) — **NOT ACCEPTED**; findings R1–R4 |
| Engineering SHA (R1–R4 correction; residual review `6468602896` NOT ACCEPTED) | `ad237af78d6b93e0dc23d629d52bc83ab5e568ce` |
| Prior documentation SHA / pointer | `95441b0ca2435af3d43eee63c8b9cd140b597113` / `284945879d2e54c6abdb17e234dec711d70234aa` — docs-only vs engineering `ad237af…`; not a recursive CI pin |
| Independent residual review | [`6468602896`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6468602896) — **NOT ACCEPTED**; residual R4-A / R4-B / R3 |
| Engineering SHA (residual correction; final narrow review `6469826226` NOT ACCEPTED) | `d256d2e4178c513ab7d5d05adf27ce567e51e714` |
| Prior documentation SHA / pointer | `354bbc30f2eb27de668f6e8c5c9ab5a3c15f2b61` / `039e9a5a6a8b4f7a6cfd7c5594212d9832f5f082` — docs-only vs engineering `d256d2e…`; not a recursive CI pin |
| Independent final narrow review | [`6469826226`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6469826226) — **NOT ACCEPTED**; remaining R4-B server posting authority |
| Engineering SHA (final narrow R4-B server posting hold; atomic review `6477051157` NOT ACCEPTED) | `28056f0948613e69399a43b45704befe5e6e9cf1` |
| Prior documentation SHA / pointer | `23b89561eb91e0b05dc8562cc54754190a6f4751` / `1b4f88928639386b008b12ec7e8888ec5b21c789` — docs-only vs engineering `28056f0…`; not a recursive CI pin |
| Independent atomic R4-B review | [`6477051157`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6477051157) — **NOT ACCEPTED**; remaining atomic server cost authority |
| Engineering SHA (R4-B atomic server cost-authority closure) | `ae37d91f5bcee749f3a7c71a1f3ae2b321e23896` |
| Reviewed evidence documentation SHA | `b7c849c30a9e4b43959546b8ec36a9a88474fc93` — docs-only vs engineering `ae37d91…`; not claimed as five-check green |
| Reviewed documentation pointer | `4ec0037687ed3f6452f5ee11927d46eb3ad83ad2` — docs-only; not a recursive CI pin |
| Independent bounded DEV acceptance | [`6478409523`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6478409523) — **ACCEPTED — BOUNDED DEV SCOPE ONLY** |
| Closure recording SHA | `8d4506322390551e5e6f0483030e09c0b0160a32` — docs-only vs reviewed pointer `4ec0037…`; not a recursive CI pin |
| Implementation branch | `feature/e2d-fx-fivepath-integration` — stacked on `feature/e2c5-fivepath-integration` |
| Draft implementation PR | [#224](https://github.com/sepehrraeisi/ZAR/pull/224) — **Draft/unmerged** |
| CI pin (do not merge) | Draft [#225](https://github.com/sepehrraeisi/ZAR/pull/225) @ exact engineering SHA, base `feature/e2c2-exact-weight-quotation` |
| Preserved C5 Draft | [#221](https://github.com/sepehrraeisi/ZAR/pull/221) remains Draft at `f54b76c…` |
| Preserved C4 Draft | [#212](https://github.com/sepehrraeisi/ZAR/pull/212) unchanged at `050035d…` |

Workflows were not modified. The accepted C5 CI pin was not moved. Stacked Draft #224 does not trigger Phase A2 / Supply Chain; exact-SHA five-check evidence is Draft #225.

**Not:** product acceptance, commercial compliance, specialist accountant approval, merge, production, fee posting, FX-to-FX conversion, official FX translation, RPT-14 pages, or GATE-06 design acceptance.

---

## 2. Implementation summary

E2-D integrates the five FX market paths on the existing canonical accounting engine:

1. Dashboard  
2. Cashbox / inventory  
3. Purchase  
4. Sale  
5. Reports  

`ZarFxFivePathQueries` is a read model over the one ledger, native FX cost pools, obligations, directional quotes, and `ZarReportingEngine`. It is not a second ledger, reporting engine, cost calculator, or competing writer. Existing home, cashbox, Quick Add, and reports hub remain a functional harness. Display conversion, market quotes, and rounded display rates post zero accounting events.

Reuse:

- Canonical commands and writer (`ZarFinancialCommands`, `ZarCanonicalLiveWriter`)
- General ledger and chart of accounts
- Exact-decimal machinery
- Moving weighted average cost engine
- Obligation lifecycle (`postDelivery` for native FX receipt/delivery)
- Reporting engine
- SQLite transaction authority
- PocketBase synchronization and C5 recovery infrastructure

Native FX trade obligations settle on the same `currency:<ISO>` identity through `postDelivery`. Toman collection and payable payment remain Toman-only. Opening native FX receivable/payable without carrying provenance is rejected. Executory native obligations are not relabeled as recognized native AR/AP.

Rate contract:

- Agreed trade ratio keeps numerator and denominator (`100000/3` for 3 USD / 100,000 Toman).
- Directional market buy/sell quotes are display-only. Explicit direction, source and timestamp persist independently; a `source_label` beginning with `fxdir` does not override explicit quote direction. No invented freshness TTL.
- Rounded display rate never rewrites posted amounts.

`ZarFeatureRegistry.currencyFx = ready` is **not** E2-D or product completion. `fxPerformance` / `personFxBalances` remain undeveloped.

---

## 3. Independent review correction (R1–R4)

Review [`6466971008`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6466971008) found four defects. The correction keeps one canonical writer/ledger/reporting engine and does not change accepted posting policy.

### R1 — Native identity, permissions and report scope

- Native quantities are never summed across different currency identities. USD **1000** plus EUR **500** remain two balances.
- Native obligations are grouped by currency, direction and economic kind. Opposite receive/deliver rows stay separate.
- Sensitive agreed rates, consideration, Toman obligations and financial outputs are gated at the structured read-model boundary and in rendered strings.
- Agreed-rate records honor confirmed/operational scope, historical cutoff and person filters. Future and excluded pending trades do not leak into historical/confirmed projections.
- Missing carrying evidence stays unavailable; it is not reported as available zero.
- GL mismatch and incomplete reconciliation mark the report incomplete.
- Location quantity is labeled separately from workspace carrying and market value.
- Mixed-workspace Toman obligations and cash are labeled as workspace-wide.

### R2 — Managerial margin after returns and reversals

Net FX managerial margin uses existing journal roles and validated `returnOf=` lineage:

- FX sale revenue credits `acct-4400`; sale returns debit the sales-returns role.
- Allocated sale COGS reads FX sale inventory credits and subtracts sale-return inventory debits.
- Purchase-return inventory credits are not counted as sale COGS.
- Missing cost or ambiguous lineage is unavailable/incomplete, not a definitive zero.
- Journal-only reversal of an inventory-affecting FX sale remains rejected; supported linked correction remains sale return.
- Gold returns in mixed workspaces do not change FX margin.

### R3 — Exact agreed rates and actual five-path harness

- The real Quick Add / shell callback preserves exact agreed integer Toman and native quantity. A rounded display rate cannot overwrite agreed consideration.
- Trusted currency-specific minor-unit scale is used; unknown custom scale fails closed.
- Directional quote basis is validated per native currency unit.
- SQLite persistence stores direction and source independently.
- Managerial spread is the exact identified agreed sell ratio minus buy ratio. No official FX valuation policy is invented.
- Source and timestamp are shown where directional quotes are displayed.
- Bounded executable witnesses use actual USD-only Quick Add submission plus Home, Cashbox, Person and Reports consumers with matching explicit scope, and the actual Simple/Professional harness.

### R4 — Authoritative FX cost preservation and recovery

- Keep/restore no longer exports the entire local FX cost layer over newer server authority.
- Authoritative server layers are reconciled with preserved pending effects through existing canonical cost authority. Unproven reconciliation fails closed before commit.
- Final merged quantity, scale, carrying and GL consistency are validated. Same-quantity carrying-only corruption is rejected atomically.
- Native fulfilment lineage is preserved during obligation remint. Sibling recognized AR/AP fulfilment is not treated as proof of missing native fulfilment.
- Drain hold is per asset identity: a dependent USD sale waits when required; independent EUR traffic is not globally stalled.
- Accepted C4 and B5 behavior is preserved.

#### Final narrow R4-B — Hold incompatible pending FX sale before server POST

Review [`6469826226`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6469826226) closed R1, R2, R3, R4-A and the local R4-B stale-layer/WAC findings. The remaining defect was server posting authority: SQLite replay used effective-date order, while PocketBase `zar_accounting.js` still allocates COGS from the current acknowledged server layer at POST.

The existing server posting path was not changed. Proof that POST would preserve local immutable COGS `100` after a competing acknowledged receipt `100 / 3000` is not available: the server pool before sale POST is `200 / 4000` and would allocate COGS `200`.

Conservative correction: drain holds the incompatible native-FX outbound sale before POST when simulated current-layer COGS would differ from the immutable local inventory credit. Local journals are not rewritten. Independent EUR traffic continues. Compatible T05 sale POST remains allowed when server-layer allocation matches the local COGS.

HTTP Case A after competing receipt: local remains quantity **190** / carrying **3900** / COGS **100**; server remains **200 / 4000**; sale `r4ba-sd` is not posted; hold lastError records incompatible cost basis; EUR sale `r4ba-eur-sd` posts; repeated snapshot, SQLite reopen and replay drain add zero sale effects. HTTP Case B still rejects the incompatible merge and preserves full durable financial identity, event id, COGS **100**, quantity **90** and carrying **900**.

#### R4-B atomic closure — transaction-bound expected COGS on native FX sale POST

Review [`6477051157`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6477051157) closed R1, R2, R3, R4-A and the previous R4-B improvements, including competing-receipt Case A/B, independent EUR traffic, local financial preservation and repeated snapshot/reopen. The remaining defect was TOCTOU: client preflight and sale POST are separate HTTP operations. A concurrent same-pool receipt can commit after a successful preflight and before POST, so the server would allocate COGS from a newer layer.

The existing client preflight remains an optimization. Canonical native FX sale POST now carries transport metadata `expectedCogsToman`, which is stripped from the canonical payload so command identity and fingerprint stay unchanged. Inside the existing `app.runInTransaction`, after existing WAC allocation via `zarAccountingBuildEffects` and before any durable save, the actual server COGS must equal the immutable local allocation. Mismatch throws inside the transaction: no durable server financial effects. Drain maps that reject to an explicit recoverable pending hold. Local journals are not rewritten. Independent EUR traffic continues.

Exact idempotent replay of an already committed sale is resolved before the fresh-sale cost precondition. Lost acknowledgement therefore recovers the original acknowledgement without a cost hold against the sale's own depleted layer and without duplicate effects.

HTTP atomic interleaving: preflight sees USD **100 / 1000**; a concurrent same-pool receipt **100 / 3000** commits; sale POST of `r4bi-sd` is rejected; `r4bi-sd` is absent from server events; server remains **200 / 4000**; local COGS **100** and event id are preserved; pending hold lastError records cost; EUR sale `r4bi-eur-sd` posts. Compatible T05 HTTP keeps local/server COGS **40000000**, carrying **60000000**, remaining USD **600**, fingerprints and acknowledgement parity. Interrupted acknowledgement after committed `r4back-sd`, followed by competing receipt **100 / 3000**, recovers by exact replay: one sale event, pending empty, no cost hold, server COGS **40000000**, replay adds zero events.

### Residual correction after review `6468602896`

Review [`6468602896`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6468602896) credited R1 grouping/permission gating, R2 net return projection, R3 functional widget harness, and R4 removal of stale whole-layer overwrite. It required three residual closures only.

#### Residual R4-A — Preserve authoritative obligation cancellation

- Snapshot merge no longer reconstructs every obligation as opened quantity minus fulfilments.
- Server remaining and cancellation/closure stay authoritative. Only proven pending fulfilment and pending cancellation effects are applied.
- Acknowledged cancelled executory agreements stay closed with remaining **0** after snapshot, repeated snapshot, and SQLite reopen.
- Pending cancellation recovery and a non-FX cancelled agreement use the same shared engine.
- Contradictory pending fulfilment on a cancelled obligation without fulfilment lineage is rejected.
- Accepted C5 mixed return plus pending collection/payment recovery is preserved.

#### Residual R4-B — Prove pending WAC allocation against server authority

- Pending FX cost layers are replayed in canonical order (`effective_at`, `created_at`, `posting_seq`, `event_id`) with existing `ZarMovingWeightedAverage`.
- Posted pending sale COGS must match the simulated allocation. Journals are not rewritten and immutable events are not silently repriced.
- Competing same-pool receipt with a different unit cost: if the sale is ordered first, quantity **190**, carrying **3900**, COGS **100**. If the receipt is ordered first, posted COGS **100** is incompatible with canonical **200** and the merge is rejected atomically with durable state unchanged.

#### Residual R3 — Production submission and consumer wiring

- `ZarFxQuickAddSubmission` is the shared production FX Quick Add path used by the real shell and the widget witness. Tests do not reconstruct production command posting independently.
- Actual buy and sell preserve exact agreed consideration **100000** for quantity **3**. Rounded display rate `33333` does not rewrite consideration.
- Home, Cashbox and Person use operational canonical projection; Reports use confirmed scope. Simple and Professional keep identical canonical figures.

---

## 4. Five-path workflow evidence

Focused suite `test/accounting/zar_e2d_fx_five_path_integration_test.dart` **28 PASS** exercises real canonical commands, not widget presence:

| Path | Evidence |
| --- | --- |
| Dashboard | T05 USD-only figures; USD-only form hides gold fields; permission hide of managerial/capital figures; honest unavailable quote state |
| Cashbox / inventory | Exact USD/EUR pools; T06 transfer; cashbox filter does not invent location carrying; disable EUR preserves remaining 1000 |
| Purchase | Actual `postQuickAdd` USD buy; partial purchase delivery; supplier advance via existing Toman prepayment after linked trade |
| Sale | T05 sale after purchase; EUR checkpoints A/B; original-cost sale return; depletion replay idempotent; insufficient stock and cross-currency reject |
| Reports | Existing `ZarReportingEngine` figures; managerial margin labeled managerial; mixed T08 GL recon; Simple/Professional identical canonical figures |

Correction suite `test/accounting/zar_e2d_fx_review_correction_test.dart` **16 PASS** adds R1–R3 witnesses, including production `ZarFxQuickAddSubmission` buy/sell with exact `100000/3` and same-scope Home/Cashbox/Person/Reports consumers.

HTTP suite `test/accounting/zar_e2d_fx_http_recovery_test.dart` **14 PASS** against disposable PocketBase reuses C5 people `sup-f9` / `cust-f9` without weakening recovery. The residual witnesses cover cancelled USD/non-FX agreements, pending cancellation, competing same-pool WAC prove-or-reject, client preflight hold, atomic same-pool interleaving after successful preflight, and interrupted acknowledgement replay.

---

## 5. Numerical oracles

Independent literals were not rewritten to make tests pass.

### T05 — USD lifecycle

Opening cash **100,000,000**. Buy **1,000 USD** for **100,000,000**. Sell **400 USD** for **44,000,000**. Complete delivery and Toman settlement.

| Figure | Expected / observed |
| --- | --- |
| USD remaining | **600** |
| Cash | **44,000,000** |
| Historical carrying | **60,000,000** |
| Allocated COGS | **40,000,000** |
| Managerial margin | **4,000,000** |

### T05 after sale return — R2

| Stage | Net revenue | Net allocated COGS | Managerial margin |
| --- | --- | --- | --- |
| Before return | **44,000,000** | **40,000,000** | **4,000,000** |
| Return half of the sale | **22,000,000** | **20,000,000** | **2,000,000** |
| Full return | **0** | **0** | **0**; original carrying restored |

Purchase return without sales creates no fictitious sales revenue, sale COGS, or managerial loss.

### T01 — native FX receipt / delivery / Toman preservation

- Native USD receive obligation **1,000** → receive **400** → remaining **600** → receive remaining **600** → remaining **0**.
- Same-identity native USD deliver obligation settlement proven.
- Original Toman T01: opening AR **100**, collect **40**, remaining **60**, collect **60**, remaining **0**.

### EUR checkpoints A/B — E2-A literals preserved

Opening EUR **500**, carrying **30,000,000**. Sale **50 EUR** for **3,500,000**.

Checkpoint A — deliver **20**, unpaid:

- Owned EUR **480**; remaining obligation **30**; carrying **28,800,000**; COGS **1,200,000**; revenue and AR **1,400,000**; managerial margin **200,000**.
- Disable EUR. New EUR trade rejected with zero durable delta. Existing obligation settlement permitted.

Checkpoint B — deliver remaining **30**:

- Owned EUR **450**; remaining obligation **0**; carrying **27,000,000**; COGS **3,000,000**; revenue and AR **3,500,000**; managerial margin **500,000**.

### Additional mandatory witnesses

| Witness | Result |
| --- | --- |
| USD **100.25** accepted exactly; **100.251** rejected | PASS |
| Independent USD/EUR pools; USD **1000** + EUR **500** stay separate | PASS |
| Partial purchase delivery and partial Toman collection | PASS |
| Nonterminating agreed rate `100000/3` through actual Quick Add | PASS |
| Disabled currency lifecycle | PASS |
| T06 USD cashbox transfer preserves entity qty/carrying/margin | PASS |
| T08 mixed gold+USD | cash **57,774,000**; gold **33**; USD **100**; USD carrying **30,033,334**; FX COGS **15,016,666**; managerial margin **483,334**; gold AP remaining **527,280,000**. Posted gold identity is `gold:999` because canonical fineness requires 3–4 integer digits; `gold:999.9` is independently rejected. |
| Book vs market | T05 book **60,000,000**; market display **66,000,000** at sell quote **110,000**; journals unchanged |
| ACC-22 / 23 / 24 | same native figures; pending does not change confirmed AR; historical cutoff keeps AR open |
| Simple / Professional | identical canonical figures |
| Missing currency / insufficient inventory / cross-currency fulfilment | rejected with zero durable delta |
| Opening native FX AR without carrying provenance | blocked |
| Period lock and changed-payload conflict | rejected with zero extra events |
| Quick Add rollback | durable state unchanged |
| SQLite reopen T05 | figures preserved |

---

## 6. Native settlement and exact-rate evidence

- Executory native receipt/delivery uses existing `postDelivery`.
- Exact native identity, opening event, economic kind, historical cost provenance, and partial fulfilment are preserved.
- Toman consideration settlement remains independent; Toman is not substituted for native FX fulfilment.
- Executory native obligations are not collected as Toman and are not netted across assets.
- Standalone recognized native FX AR/AP opening or settlement remains blocked.
- Agreed ratio, directional market quote, and rounded display rate remain distinct.
- Managerial spread between identified agreed buy and sell ratios is labeled managerial.

---

## 7. Negative, permission and recovery witnesses

HTTP recovery on disposable PocketBase:

| Witness | Result |
| --- | --- |
| T05 drain remaps native USD identity; remaining USD **600**; fingerprints match server; server USD movement sum **600**; command replay adds **0** events | PASS |
| H2 pre-snapshot / post-snapshot / post-committed checkpoints; distinct intermediate identities, event status, outbox, native/Toman fulfilment, carrying and AP/AR; final replay zero; repeated snapshot; SQLite reopen | PASS |
| Interrupted acknowledgement recovers T05 without duplicate effects | PASS |
| Malformed FX movement / foreign workspace snapshot rejected; T05 durable state preserved | PASS |
| Unrelated Toman cash contribution continues; USD **600** preserved | PASS |
| R4 A: pending local USD delivery plus independent server receipt into the same USD pool reconciles authoritative-plus-pending carrying, or fails closed with no durable change | PASS |
| R4 B: pending USD receipt holds dependent USD sale; independent EUR delivery proceeds | PASS |
| R4 C: same-quantity carrying-only snapshot corruption rejected atomically | PASS |
| Residual R4-A: cancelled USD 1000 agreement stays closed after snapshot, repeated snapshot and SQLite reopen; remaining 0; one cancellation event; no extra outbox | PASS |
| Residual R4-A: pending cancellation survives snapshot before drain | PASS |
| Residual R4-A: cancelled non-FX gold agreement stays closed after snapshot | PASS |
| Residual R4-B: competing receipt after pending sale keeps qty 190 / carrying 3900 / COGS 100 | PASS |
| Final narrow R4-B Case A: drain holds incompatible pending USD sale; zero POST of `r4ba-sd`; local COGS 100 / qty 190 / carrying 3900 preserved; server 200 / 4000 unchanged; explicit pending hold; independent EUR sale posts; repeated snapshot, SQLite reopen and replay add zero sale effects | PASS |
| Residual R4-B: competing receipt before pending sale rejects incompatible WAC merge; durable qty 90 / carrying 900 / COGS 100 and full durable financial identity unchanged; drain does not POST `r4bb-sd` | PASS |
| T05 HTTP success: remaining USD **600**, server carrying **60000000**, local/server COGS **40000000**, fingerprints match, pending empty, replay adds **0** | PASS |
| R4-B atomic interleaving: successful preflight, concurrent same-pool receipt 100/3000, sale POST rejected; `r4bi-sd` absent; server 200/4000; local COGS 100 and event id preserved; pending cost hold; EUR sale posts | PASS |
| R4-B interrupted acknowledgement after committed FX sale: exact replay recovers acknowledgement; one sale event; pending empty; no cost hold; server COGS 40000000; replay adds zero | PASS |
| Restricted member cannot read structured financial outputs | PASS |
| Permission denial hides sensitive/managerial figures | PASS |
| Actor / workspace / eligibility / period lock / idempotency conflict covered in focused + HTTP suites | PASS |

Accepted C5 F9 HTTP recovery remained **6 PASS**. Pending native FX cost layers are reconciled onto restored server layers; B5 period-lock manufactured restore remains server-authoritative.

Live backup drain SKIP (`ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`) is **not PASS**.

---

## 8. Dart / PocketBase semantic parity

- E1-C5 Dart: `dartScenarios=34 dartSteps=108 dartMatched=34 rejectionChecks=19`; `hydratedSnapshots=34`.
- E1-C5 PocketBase: `pbMatched=34 sync=PASS`; corruption negatives **13/13**.
- B5 dart shared PASS; B5 semantic negatives PASS; B5 PB parity `matched=13`.
- B5 sync lab PASS on exact engineering SHA, including period-lock HTTP.
- E2-D T05 HTTP: Dart event fingerprints match server; native USD identity preserved; USD movement sum **600**.
- CI `pocketbase-authorization` reports E1-C5 `pbMatched=34 sync=NOT EXECUTED` as historically accepted for that job; flutter-checks reports `sync=PASS`.

---

## 9. Regression and exact-SHA CI

### Local, after R4-B atomic server cost-authority closure

| Suite | Result |
| --- | --- |
| Focused E2-D five-path | **28 PASS** |
| E2-D review-correction witnesses | **16 PASS** |
| E2-D HTTP recovery | **14 PASS** |
| E2-A industry + adaptive + C4 reporting | **60 PASS** |
| E2-B focused manufactured files with require markers | **108 PASS** |
| E2-C combined including F9 | **146 PASS** |
| C5 HTTP recovery | **6 PASS** |
| E1-C5 Dart / hydration | PASS, 34/34 |
| E1-C5 PB parity / corruption | PASS, 13/13; `sync=PASS` |
| B5 dart / semantic negatives / PB parity | PASS; `matched=13` |
| B5 sync lab with require markers | PASS, including period-lock HTTP |
| `flutter analyze --no-fatal-infos` | exit 0; **29 infos** |
| Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` and `ZAR_B5_REQUIRE_SYNC=1` | **1129 PASS / 1 SKIP** |
| Web release | SUCCESS (`Built build/web`) |

### Failed / timeout / skip — atomic R4-B closure, reported separately

| Run | Classification |
| --- | --- |
| First full gated Flutter | **1126 PASS / 1 SKIP / 3 TIMEOUT** — `TimeoutException after 0:00:30` on B1 F1/F2 catalog authorization, C4 W16 containment, and C4-R3 backwards-clock hold. Isolated reruns of those three tests **PASS**. Not PASS until the full-suite rerun. |
| Full gated Flutter rerun | **1129 PASS / 1 SKIP** |
| Live v11 backup drain | **SKIP** — not PASS |
| Failures on atomic-closure focused local runs | none after capitalization mapping of the server precondition message |

### Exact-SHA CI on Draft #225 @ `ae37d91f5bcee749f3a7c71a1f3ae2b321e23896`

| Check | Result | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS (6m13s) | Phase A2 `51317131645` / job `158530737723` |
| pocketbase-authorization | SUCCESS (58s) | Phase A2 `51317131645` / job `158530737271` |
| secrets-scan | SUCCESS | Supply `51317131682` / job `158530737492` |
| dependency-sbom | SUCCESS | Supply `51317131682` / job `158530737995` |
| GitGuardian Security Checks | SUCCESS | `https://github.com/sepehrraeisi/ZAR/runs/158530742074` |

CI `flutter-checks` steps including Analyze, Run tests, B5 sync lab and web preview all SUCCESS. Public job logs were not claimed without authenticated log download; local gated Flutter remains **1129 PASS / 1 SKIP**. Skipped test: live v11 backup drain. Analyze locally: 29 infos. Documentation-only tips are not claimed as recursive five-check pins. Timeouts: none on the exact-SHA CI jobs.

### Historical local, after final narrow R4-B server posting hold

| Suite | Result |
| --- | --- |
| Focused E2-D five-path | **28 PASS** |
| E2-D review-correction witnesses | **16 PASS** |
| E2-D HTTP recovery | **12 PASS** |
| E2-A industry + adaptive + C4 reporting | **60 PASS** |
| E2-B focused manufactured files with require markers | **108 PASS** |
| E2-C combined | **140 PASS** |
| C5 HTTP recovery | **6 PASS** |
| E1-C5 Dart / hydration | PASS, 34/34 |
| E1-C5 PB parity / corruption | PASS, 13/13; `sync=PASS` |
| B5 dart / semantic negatives / PB parity | PASS; `matched=13` |
| B5 sync lab with require markers | PASS, including period-lock HTTP |
| `flutter analyze --no-fatal-infos` | exit 0; **29 infos** |
| Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` and `ZAR_B5_REQUIRE_SYNC=1` | **1127 PASS / 1 SKIP** |
| Web release | SUCCESS (`Built build/web`) |

### Historical failed / timeout / skip — final narrow correction, reported separately

| Run | Classification |
| --- | --- |
| Live v11 backup drain | **SKIP** — not PASS |
| Timeouts on final-narrow focused/full local runs | none |
| Failures on final-narrow focused/full local runs | none |

### Historical exact-SHA CI on Draft #225 @ `28056f0948613e69399a43b45704befe5e6e9cf1`

| Check | Result | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS (4m52s) | Phase A2 `51299641578` / job `158471121147` |
| pocketbase-authorization | SUCCESS (1m04s) | Phase A2 `51299641578` / job `158471121172` |
| secrets-scan | SUCCESS | Supply `51299641609` / job `158471136662` |
| dependency-sbom | SUCCESS | Supply `51299641609` / job `158471136196` |
| GitGuardian Security Checks | SUCCESS | `https://github.com/sepehrraeisi/ZAR/runs/158471129900` |

CI `flutter-checks` steps including Analyze, Run tests, B5 sync lab and web preview all SUCCESS. Public job logs were not claimed without authenticated log download; local gated Flutter remains **1127 PASS / 1 SKIP**. Skipped test: live v11 backup drain. Analyze locally: 29 infos. Documentation-only tips are not claimed as recursive five-check pins. Timeouts: none on the exact-SHA CI jobs.

### Historical local, after residual R4-A / R4-B / R3 correction

| Suite | Result |
| --- | --- |
| Focused E2-D five-path | **28 PASS** |
| E2-D review-correction witnesses | **16 PASS** |
| E2-D HTTP recovery | **12 PASS** |
| Isolated C3-R4c drain remap | **1 PASS** after remaining-effect diagnosis |
| E2-A industry + adaptive + C4 reporting | **60 PASS** |
| E2-B focused manufactured files | **102 PASS** |
| E2-C combined | **140 PASS** |
| C5 HTTP recovery | **6 PASS** |
| E1-C5 Dart / hydration | PASS, 34/34 |
| E1-C5 PB parity / corruption | PASS, 13/13; `sync=PASS` |
| B5 dart / semantic negatives / PB parity | PASS; `matched=13` |
| B5 sync lab with require markers | PASS, including period-lock HTTP |
| `flutter analyze --no-fatal-infos` | exit 0; **29 infos** |
| Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` and `ZAR_B5_REQUIRE_SYNC=1` | **1127 PASS / 1 SKIP** |
| Web release | SUCCESS (`Built build/web`) |

### Historical failed / timeout / skip — residual correction

| Run | Classification |
| --- | --- |
| First residual remaining-apply against C3-R4c | **FAIL** — drain remap threw `اثر معلق ایفا با مانده معتبر تعهد سازگار نیست`. Snapshot remaining already reflected local pending/acked payments while fake C3 snapshots omit fulfilment rows. Corrected to apply pending effects only when remaining still matches the acknowledgement reconstruction. Isolated rerun **PASS**. Not PASS until the rerun. |
| Live v11 backup drain | **SKIP** — not PASS |
| Timeouts on residual focused/full local runs | none |

### Historical exact-SHA CI on Draft #225 @ `d256d2e4178c513ab7d5d05adf27ce567e51e714`

| Check | Result | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS (6m39s) | Phase A2 `51185676020` / job `158091417161` |
| pocketbase-authorization | SUCCESS (1m00s) | Phase A2 `51185676020` / job `158091417618` |
| secrets-scan | SUCCESS | Supply `51185675927` / job `158091417922` |
| dependency-sbom | SUCCESS | Supply `51185675927` / job `158091417613` |
| GitGuardian Security Checks | SUCCESS | `https://github.com/sepehrraeisi/ZAR/runs/158091503772` |

### Historical local, after R1–R4 correction

| Suite | Result |
| --- | --- |
| Focused E2-D five-path | **28 PASS** |
| E2-D review-correction witnesses | **16 PASS** |
| E2-D HTTP recovery | **7 PASS** |
| E2-A industry + adaptive | **30 PASS** |
| E2-B focused without lab/require markers | **101 PASS / 7 SKIP** |
| E2-C combined | **140 PASS** |
| C5 HTTP recovery | **6 PASS** |
| C4 reporting integrity | **30 PASS** |
| E1-C5 Dart / hydration | PASS, 34/34 |
| E1-C5 PB parity / corruption | PASS, 13/13 |
| B5 dart / semantic negatives / PB parity | PASS |
| B5 sync lab with require markers | PASS |
| `flutter analyze --no-fatal-infos` | exit 0; **29 infos** |
| Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` and `ZAR_B5_REQUIRE_SYNC=1` | **1122 PASS / 1 SKIP** |
| Web release | SUCCESS (`Built build/web`) |

### Failed / timeout / skip — reported separately

| Run | Classification |
| --- | --- |
| First parallel E2-B focused run | **100 PASS / 1 SKIP / 1 FAIL** — B1 catalog `TimeoutException after 0:00:30` under parallel E2-C load. Isolated rerun of that file list **101 PASS / 1 SKIP**. Not PASS. |
| E2-B focused original file list without `ZAR_B5_SYNC_LAB` / `ZAR_B5_REQUIRE_SYNC` | **101 PASS / 7 SKIP**. SKIP is not PASS. B5 HTTP/sync is covered by the gated full Flutter / CI run. |
| First C5 HTTP after remaining-recompute | **5 PASS / 1 FAIL** — `C5 real HTTP bound sale, return and settlement persist and recover`; remaining recompute treated mixed sale-return plus pending collection as over-fulfilment. Corrected to keep a valid current remaining when return and settlement fulfilments coexist. Rerun **6 PASS**. Not PASS until the rerun. |
| Live v11 backup drain | **SKIP** — not PASS |
| Windows `sqlite3mc.dll` lock if B5 lab and E2-D HTTP run in parallel | sequential rerun; parallel collision is not a test PASS |

### Exact-SHA CI on Draft #225 @ `ad237af78d6b93e0dc23d629d52bc83ab5e568ce`

| Check | Result | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS (4m46s) | Phase A2 `51168204197` / job `158030947698` |
| pocketbase-authorization | SUCCESS (45s) | Phase A2 `51168204197` / job `158030948412` |
| secrets-scan | SUCCESS | Supply `51168203892` / job `158030948161` |
| dependency-sbom | SUCCESS | Supply `51168203892` / job `158030947316` |
| GitGuardian Security Checks | SUCCESS | dashboard.gitguardian.com |

CI Flutter: **1122 PASS / 1 SKIP**. Skipped test: live v11 backup drain. Analyze on CI: 29 infos. B5 sync lab PASS. E2-D five-path **28**, correction **16**, HTTP recovery **7**, and C5 HTTP **6** executed and passed. Web preview built. Documentation-only tips are not claimed as recursive five-check pins. Timeouts: none on the exact-SHA CI jobs.

---

## 10. Requirement coverage snapshot

FX-01 / FX-02 / FX-03 remain **PARTIAL**. This package contributes bounded DEV evidence only. FX-04 remains DECISION / BLOCKED_POLICY. Fee posting, FX-to-FX conversion, and official translation stay deferred/open. ACC-22/23/24 receive bounded DEV contribution only. TX-16 remains PLANNED. Integer Toman preserved. All 153 IDs and InitialStatus values unchanged.

---

## 11. Remaining limitations and blockers

- Bounded DEV acceptance is not product acceptance. FX-01/02/03 remain product-PARTIAL; `fxPerformance` / `personFxBalances` remain undeveloped.
- Optional transport `expectedCogsToman` is accepted for the guarded DEV offline path, not universal production server enforcement or production concurrency/security certification.
- Fee/commission posting, direct FX-to-FX conversion, gold-to-FX TX-16, official FX translation/revaluation, and unsupported recognized native FX AR/AP stay unimplemented.
- Shared PB industry config remains E3.
- F16 deferred; C4 remains isolated DEV/LAB; D6/D7/D8 blocked.
- RPT-14, GATE-06, E3 open.
- Live backup drain SKIP is not PASS.
- UI remains a functional harness; final professional UI is out of scope.
- T08 gold `gold:999` versus `gold:999.9` remains a disclosed existing identity limitation; the gold parser was not changed.
- No merge, force-push, workflow change, or production. E2-E is **ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY**; this E2-D acceptance record is unchanged. E2-F implementation is not authorized.

---

## 12. Disposition

**E2-D — ACCEPTED — BOUNDED DEV SCOPE ONLY**

Independent acceptance review [`6478409523`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6478409523). Accepted engineering SHA **`ae37d91f5bcee749f3a7c71a1f3ae2b321e23896`**. Reviewed evidence documentation SHA **`b7c849c30a9e4b43959546b8ec36a9a88474fc93`**. Reviewed pointer tip **`4ec0037687ed3f6452f5ee11927d46eb3ad83ad2`**. Approved scope SHA **`f54b76c6f9948b685a5bf803d4c995e101148a51`**. Scope acceptance `6464588781`. Owner authorization `6464606632`. Prior reviews `6466971008`, `6468602896`, `6469826226` and `6477051157` remain historical NOT ACCEPTED. R1, R2, R3, R4-A and R4-B closed within the approved DEV scope. Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) Draft/unmerged. CI pin Draft [#225](https://github.com/sepehrraeisi/ZAR/pull/225) remains do-not-merge at `ae37d91…`. Draft #212 / #221 / #223 unchanged. Five required checks SUCCESS on the exact engineering SHA. Local Flutter **1129 PASS / 1 SKIP**. Live backup drain SKIP is not PASS. FX-01/02/03 remain **PARTIAL**. FX-04 and ACC-20/21 remain open. Fees, direct FX-to-FX conversion and TX-16 remain deferred. Optional transport COGS precondition is accepted for the guarded DEV offline path, not universal production server enforcement. Do not reopen E2-D without a concrete regression.

**STOP: E2-C5 — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-D — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-E — ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY.**  
**STOP: E2-F — DESIGN/SCOPE PREPARATION — IMPLEMENTATION NOT AUTHORIZED.**
