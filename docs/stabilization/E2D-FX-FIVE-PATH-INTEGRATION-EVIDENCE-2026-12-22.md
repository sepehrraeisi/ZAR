# E2-D — FX Five-Path Integration (DEV)

**Package status:** **E2-D — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW**  
**Date:** 2026-12-22  
**This document:** implementation evidence for the authorized bounded DEV package. It is **not** independent acceptance, **not** product acceptance, and **not** a merge/production authorization.  
**Independent scope acceptance:** Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) review [`6464588781`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6464588781) on approved scope SHA `f54b76c6f9948b685a5bf803d4c995e101148a51`.  
**Explicit owner authorization:** Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) review [`6464606632`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6464606632). Owner statement relayed: «بله، مجوز پیاده‌سازی E2-D در دامنه محدود DEV تأییدشده را صادر می‌کنم.»  
**Prior independent scope review (NOT ACCEPTED; docs correction required):** review [`6464473487`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6464473487). D-S1 / D-S2 / D-S3 were corrected on `f54b76c…`.  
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
| Engineering SHA | `701ad325ee00c2dfe48245566b5c3061f39be008` |
| Documentation SHA | `118b430325358cc9272d6ec5695c2950b102e694` — docs-only vs engineering `701ad32…`; not claimed as five-check green |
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
- Directional market buy/sell quotes are display-only and persist via existing `source_label` encoding; no invented freshness TTL.
- Rounded display rate never rewrites posted amounts.

`ZarFeatureRegistry.currencyFx = ready` is **not** E2-D or product completion. `fxPerformance` / `personFxBalances` remain undeveloped.

---

## 3. Five-path workflow evidence

Focused suite `test/accounting/zar_e2d_fx_five_path_integration_test.dart` **28 PASS** exercises real canonical commands, not widget presence:

| Path | Evidence |
| --- | --- |
| Dashboard | T05 USD-only figures; USD-only form hides gold fields; permission hide of managerial/capital figures; honest unavailable quote state |
| Cashbox / inventory | Exact USD/EUR pools; T06 transfer; cashbox filter does not invent location carrying; disable EUR preserves remaining 1000 |
| Purchase | Actual `postQuickAdd` USD buy; partial purchase delivery; supplier advance via existing Toman prepayment after linked trade |
| Sale | T05 sale after purchase; EUR checkpoints A/B; original-cost sale return; depletion replay idempotent; insufficient stock and cross-currency reject |
| Reports | Existing `ZarReportingEngine` figures; managerial margin labeled managerial; mixed T08 GL recon; Simple/Professional identical canonical figures |

HTTP suite `test/accounting/zar_e2d_fx_http_recovery_test.dart` **4 PASS** against disposable PocketBase reuses C5 people `sup-f9` / `cust-f9` without weakening recovery.

---

## 4. Numerical oracles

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
| Independent USD/EUR pools | PASS |
| Partial purchase delivery and partial Toman collection | PASS |
| Nonterminating agreed rate `100000/3` | PASS |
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

## 5. Native settlement and exact-rate evidence

- Executory native receipt/delivery uses existing `postDelivery`.
- Exact native identity, opening event, economic kind, historical cost provenance, and partial fulfilment are preserved.
- Toman consideration settlement remains independent; Toman is not substituted for native FX fulfilment.
- Executory native obligations are not collected as Toman and are not netted across assets.
- Standalone recognized native FX AR/AP opening or settlement remains blocked.
- Agreed ratio, directional market quote, and rounded display rate remain distinct.

---

## 6. Negative, permission and recovery witnesses

HTTP recovery on disposable PocketBase:

| Witness | Result |
| --- | --- |
| T05 drain remaps native USD identity; remaining USD **600**; fingerprints match server; server USD movement sum **600**; command replay adds **0** events | PASS |
| H2 pre-snapshot / post-snapshot / post-committed checkpoints | PASS |
| Interrupted acknowledgement recovers T05 without duplicate effects | PASS |
| Malformed FX movement / foreign workspace snapshot rejected; T05 durable state preserved | PASS |
| Unrelated Toman cash contribution continues; USD **600** preserved | PASS |
| Permission denial hides sensitive/managerial figures | PASS |
| Actor / workspace / eligibility / period lock / idempotency conflict covered in focused + HTTP suites | PASS |

Accepted C5 F9 HTTP recovery remained **6 PASS** after drain-order and remint-correlation changes. Pending native FX cost layers are kept only for kept pending `currency:` assets; B5 period-lock manufactured restore remains server-authoritative.

Live backup drain SKIP (`ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`) is **not PASS**.

---

## 7. Dart / PocketBase semantic parity

- E1-C5 Dart: `dartScenarios=34 dartSteps=108 dartMatched=34 rejectionChecks=19`; `hydratedSnapshots=34`.
- E1-C5 PocketBase: `pbMatched=34 sync=PASS`; corruption negatives **13/13**.
- B5 dart shared PASS; B5 semantic negatives PASS; B5 PB parity `matched=13`.
- B5 sync lab PASS on exact engineering SHA, including period-lock HTTP.
- E2-D T05 HTTP: Dart event fingerprints match server; native USD identity preserved; USD movement sum **600**.
- CI `pocketbase-authorization` reports E1-C5 `pbMatched=34 sync=NOT EXECUTED` as historically accepted for that job; flutter-checks reports `sync=PASS`.

---

## 8. Regression and exact-SHA CI

### Local, after FX-only cost-layer keep correction

| Suite | Result |
| --- | --- |
| Focused E2-D five-path | **28 PASS** |
| E2-D HTTP recovery | **4 PASS** |
| E2-A industry + adaptive | **30 PASS** |
| E2-B focused | **108 PASS** |
| E2-C combined | **140 PASS** |
| C5 HTTP recovery | **6 PASS** |
| E1-C5 Dart / hydration | PASS, 34/34 |
| E1-C5 PB parity / corruption | PASS, 13/13 |
| B5 dart / semantic negatives / PB parity | PASS |
| `flutter analyze --no-fatal-infos` | exit 0; **29 infos** |
| Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` and `ZAR_B5_REQUIRE_SYNC=1` | **1103 PASS / 1 SKIP** |
| Web release | SUCCESS (`Built build/web`) |

### Failed / timeout / skip — reported separately

| Run | Classification |
| --- | --- |
| First local B5 sync lab | **FAIL** — period-lock HTTP reintroduced manufactured carrying via pending cost-layer keep. Corrected to pending native FX only. Not PASS. |
| First full Flutter with B5/C5 gates after that correction | **1102 PASS / 1 SKIP / 1 FAIL** — C4 `W16/W16-U/W16-I/W17/GOV-R2-N4` `TimeoutException after 0:00:30` under load. Not PASS. |
| Isolated C4 file after that timeout | **27 PASS** |
| Rerun full Flutter with the same gates | **1103 PASS / 1 SKIP / 0 FAIL** |
| Live v11 backup drain | **SKIP** — not PASS |
| Windows `sqlite3mc.dll` lock when B5 lab and E2-D HTTP ran in parallel | sequential rerun passed; parallel collision is not a test PASS |

### Exact-SHA CI on Draft #225 @ `701ad325ee00c2dfe48245566b5c3061f39be008`

| Check | Result | Run / job |
| --- | --- | --- |
| flutter-checks | SUCCESS (6m21s) | Phase A2 `51144217671` / job `157947573472` |
| pocketbase-authorization | SUCCESS (58s) | Phase A2 `51144217671` / job `157947574262` |
| secrets-scan | SUCCESS | Supply `51144217641` / job `157947574279` |
| dependency-sbom | SUCCESS | Supply `51144217641` / job `157947573410` |
| GitGuardian Security Checks | SUCCESS | dashboard.gitguardian.com |

CI Flutter: **1103 PASS / 1 SKIP**. Skipped test: live v11 backup drain. Analyze on CI: 29 infos. B5 sync lab PASS. E2-D HTTP recovery tests executed and passed. Web preview built. Documentation-only tips are not claimed as recursive five-check pins.

---

## 9. Requirement coverage snapshot

FX-01 / FX-02 / FX-03 remain **PARTIAL**. This package contributes bounded DEV evidence only. FX-04 remains DECISION / BLOCKED_POLICY. Fee posting, FX-to-FX conversion, and official translation stay deferred/open. ACC-22/23/24 receive bounded DEV contribution only. TX-16 remains PLANNED. Integer Toman preserved. All 153 IDs and InitialStatus values unchanged.

---

## 10. Remaining limitations and blockers

- Independent DEV scope review has not accepted this implementation.
- FX-01/02/03 remain product-PARTIAL; `fxPerformance` / `personFxBalances` remain undeveloped.
- Fee/commission posting, direct FX-to-FX conversion, gold-to-FX TX-16, official FX translation/revaluation, and unsupported recognized native FX AR/AP stay unimplemented.
- Shared PB industry config remains E3.
- F16 deferred; C4 remains isolated DEV/LAB; D6/D7/D8 blocked.
- RPT-14, GATE-06, E3 open.
- Live backup drain SKIP is not PASS.
- UI remains a functional harness; final professional UI is out of scope.
- No merge, force-push, workflow change, production, or E2-E start.

---

## 11. Disposition

**E2-D — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW**

Engineering SHA **`701ad325ee00c2dfe48245566b5c3061f39be008`**. Approved scope SHA **`f54b76c6f9948b685a5bf803d4c995e101148a51`**. Scope acceptance `6464588781`. Owner authorization `6464606632`. Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) Draft/unmerged. CI pin Draft [#225](https://github.com/sepehrraeisi/ZAR/pull/225) do-not-merge. Draft #221 / #223 unchanged. Five required checks SUCCESS on the exact engineering SHA. Flutter **1103 PASS / 1 SKIP**. FX-01/02/03 remain **PARTIAL**. Do not self-accept. Do not begin E2-E.

**STOP: E2-C5 — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-D — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**
