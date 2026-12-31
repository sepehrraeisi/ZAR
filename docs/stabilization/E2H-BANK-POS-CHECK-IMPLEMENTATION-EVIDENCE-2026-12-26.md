# E2-H — Bank / POS / Check Integration Evidence (DEV)

**Package status:** **E2-H IMPLEMENTATION — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.** Independent acceptance [`6521852428`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521852428).  
**Date:** 2026-12-26 / correction recorded 2026-12-27 / residual correction recorded 2026-12-27 / narrow residual correction recorded 2026-12-27 / narrow closure correction recorded 2026-12-27  
**This document:** consolidated implementation, material-correction, residual-correction, narrow residual-correction and narrow closure-correction evidence for the authorized bounded Toman bank / POS / whole-check DEV package. Independent review `6521852428` accepted this bounded DEV package. It is **not** product acceptance and **not** a merge/production authorization.  
**Independent corrected-scope acceptance:** [`6516408994`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6516408994) on pointer `803334e7baab1d2a1c5e9799e151c0859f7e6346` / blob `8401207a501068aa5f226231872387b71ec9773a`.  
**Historical uncorrected-scope review:** [`6516359487`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6516359487) — **NOT ACCEPTED YET.** Preserved; not rewritten.  
**Independent implementation review of historical engineering `059bd2c…`:** [`6516989977`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6516989977) — **E2-H IMPLEMENTATION — NOT ACCEPTED — MATERIAL CORRECTIONS REQUIRED.** Preserved; not rewritten.  
**Independent residual review of corrected engineering `9115f29…`:** [`6517399071`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6517399071) — **E2-H IMPLEMENTATION — NOT ACCEPTED — MATERIAL RESIDUAL CORRECTIONS REQUIRED.** Preserved; not rewritten.  
**Independent review of residual engineering `3700d93…`:** [`6521054069`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521054069) — **E2-H IMPLEMENTATION — NOT ACCEPTED — PENDING NARROW CHRONOLOGY AND FINANCIAL LINEAGE CORRECTION.** Preserved; not rewritten.  
**Independent implementation acceptance:** [`6521852428`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521852428) — **E2-H IMPLEMENTATION — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.** Reviewed pointer `dd10514668f3c41dca7059515c610838b15ab3ba`; engineering `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c`; tree `443f860880f4885016d2540be582b28bfce041e7`; evidence `5d643c055fe2c7d4674580a6d3960cf857610856`. H-R2b and H-R5c CLOSED.  
**Independent review of narrow residual engineering `3a0cb25…`:** [`6521463845`](https://github.com/sepehrraeisi/ZAR/pull/238#pullrequestreview-6521463845) — **E2-H IMPLEMENTATION — NOT ACCEPTED — PENDING REPEATED-PRESENTATION CHRONOLOGY AND ACTUAL SYNC FREEZE WITNESS.** Preserved; not rewritten.  
**Owner authorization:** H-D1 through H-D22 approved; H-D7-R selected; compatible proposed mappings; dedicated `6110`; endorsement/assignment, partial check settlement, post-settlement chargeback and overdraft deferred; integrated bounded DEV implementation authorized.  
**Authoritative implementation contract:** `docs/stabilization/E2H-BANK-POS-CHECK-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-26.md`  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **TX-17**, **TX-18**.  
**Coordination / preservation:** **ACC-01/02/03/04/06/07/08/09/10/12**, **ACC-22/23/24**, **TX-01/02/03/04/05/06/07/09/10/11/12/13/19**, **RPT-01/13**, **CAP-01/02**, **PRD-02/03/05**, **MIX-01**, **SYS-03/04/05/07/08/11/12/13/14/15/17**, **GATE-07**.  
**Remain product-incomplete / open:** **TX-17** and **TX-18** stay PLANNED. This package does **not** change those statuses. **JWL-01** DESIGN; **JWL-02/03/04** PLANNED. **SLV-01** DESIGN; **SLV-02** PARTIAL; **SLV-03** PLANNED. **TX-14/15/16** PLANNED. **GATE-06** OPEN.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

**Bounded implementation label:** **Toman bank / POS / whole-check**. Endorsement, partial check settlement, advance-against-check, multi-obligation split, chargeback, overdraft, H-D7-A, installments, FX/gold banks, hardware POS, bank API, discounting, professional UI redesign, E2-TX-core, E3 and Rial migration are **not** included.

---

## 1. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Accepted E2-G engineering (preserved) | `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` — tree `1479814da3224ef7e1bd498dc958dfa08191093b`; review `6516278225` |
| Formal E2-G closure documentation SHA | `349c7001ed38b08028f6d5b62d01b4e719402a2a` |
| Corrected-scope documentation SHA | `5f03887c2a9d1c829f4c46ec3839b536c31d0f8c` |
| Independently accepted scope pointer / implementation base | `803334e7baab1d2a1c5e9799e151c0859f7e6346` — blob `8401207a501068aa5f226231872387b71ec9773a` |
| Independent corrected-scope acceptance | [`6516408994`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6516408994) |
| Requirements registry blob | `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` — 153 unique IDs |
| Historical implementation engineering SHA | `059bd2cdd8456612069c96205de8c59def44f17f` — **NOT ACCEPTED** by review `6516989977` |
| Historical implementation engineering tree | `98f42e448144d172563c43bb7fa6533394a3e081` |
| Historical evidence documentation SHA | `b48a0a4898864680cd6bd318d5cecdb340dc4ca5` |
| Historical documentation pointer | `9ca33a09e2d3770d42707a5ce40cd165174190f6` |
| Corrected engineering SHA | `9115f2905ab9dca5329181fdf9479273621ac315` — **NOT ACCEPTED** by review `6517399071` |
| Corrected engineering tree | `d827104b7aa70acd53397768f13a492cc23caf8a` |
| Correction evidence documentation SHA | `e604a4090a49e8670a7e8881498798aaa224ff38` |
| Correction documentation pointer | `dcebacc4a04b6fc757bb5dea7d6b2dfb25e1fa0a` |
| Residual engineering SHA | `3700d93a851102274b88f0f9e3b8a12ded4b67a9` — **NOT ACCEPTED** by review `6521054069` |
| Residual engineering tree | `590ab76bfbd2cb6d20e013caa4a8a28fba498fe8` |
| Narrow residual engineering SHA | `3a0cb254e0bef958ba70e1cd045273475529fb98` — **NOT ACCEPTED** by review `6521463845` |
| Narrow residual engineering tree | `445949fed1ffaed8dda3cee66cf2e2fb4ea3b2d3` |
| Closure engineering SHA | `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c` |
| Closure engineering tree | `443f860880f4885016d2540be582b28bfce041e7` |
| Implementation branch | `feature/e2h-bank-pos-check-integration` — stacked from accepted scope pointer `803334e…` |
| Draft implementation PR | [#238](https://github.com/sepehrraeisi/ZAR/pull/238) — stacked on `feature/e2g-jewelry-fivepath-integration`; **Draft/unmerged** |
| Historical exact-engineering CI pin (immutable, do not merge) | Draft [#239](https://github.com/sepehrraeisi/ZAR/pull/239) @ `059bd2c…`, base `feature/e2c2-exact-weight-quotation` |
| Corrected exact-engineering CI pin (immutable, do not merge) | Draft [#240](https://github.com/sepehrraeisi/ZAR/pull/240) @ `9115f29…`, base `feature/e2c2-exact-weight-quotation` |
| Residual exact-engineering CI pin (immutable, do not merge) | Draft [#241](https://github.com/sepehrraeisi/ZAR/pull/241) @ `3700d93…`, base `feature/e2c2-exact-weight-quotation` |
| Narrow residual exact-engineering CI pin (immutable, do not merge) | Draft [#242](https://github.com/sepehrraeisi/ZAR/pull/242) @ `3a0cb25…`, base `feature/e2c2-exact-weight-quotation` |
| Closure exact-engineering CI pin (do not merge) | Draft [#243](https://github.com/sepehrraeisi/ZAR/pull/243) @ `9d43c2d…`, base `feature/e2c2-exact-weight-quotation` |
| Preserved E2-G Draft | [#233](https://github.com/sepehrraeisi/ZAR/pull/233) remains Draft/unmerged |
| Preserved historical CI pins | [#234](https://github.com/sepehrraeisi/ZAR/pull/234) @ `e9632da…`; [#235](https://github.com/sepehrraeisi/ZAR/pull/235) @ `4df3f69…`; [#236](https://github.com/sepehrraeisi/ZAR/pull/236) @ `cf16962…`; [#237](https://github.com/sepehrraeisi/ZAR/pull/237) @ `5b40c13…`; [#239](https://github.com/sepehrraeisi/ZAR/pull/239) @ `059bd2c…`; [#240](https://github.com/sepehrraeisi/ZAR/pull/240) @ `9115f29…`; [#241](https://github.com/sepehrraeisi/ZAR/pull/241) @ `3700d93…`; [#242](https://github.com/sepehrraeisi/ZAR/pull/242) @ `3a0cb25…` |

Workflows were not modified. Stacked Draft #238 does not by itself substitute for the exact-SHA pin. Exact-SHA check evidence for the closure engineering SHA is Draft #243. Historical pins #239, #240, #241 and #242 remain immutable. Documentation-only tips are not claimed as recursive five-check pins. No merge, force-push, or production.

**Not:** product acceptance, commercial compliance, specialist accountant approval, merge, production, full TX-17/TX-18 coverage, E2-TX-core, E3, or GATE-06 design acceptance.

---

## 2. Owner-approved bounded DEV policy

| Policy | Approved decision | Implementation |
| --- | --- | --- |
| H-D7-R | Accepted POS capture reclassifies allocated recognized AR into POS clearing | Delivery recognizes revenue/COGS once; capture Dr POS clearing / Cr AR; settlement does not reduce AR again |
| Mapping | Compatible proposed 1200/1250/1260/1510/2400/6110 | Fresh authorized DEV workspaces initialize bank-ready chart; existing posting 1200 HOLD |
| Fee | Dedicated `6110` | Gross = net + fee; fee not netted into sales or AR |
| Endorsement | Deferred | Fail closed at command boundary |
| Partial check | Deferred | Whole-check allocation only |
| Chargeback | Deferred | Post-settlement chargeback rejected |
| Overdraft | Deferred | Insufficient confirmed source funds rejected |

H-D1 through H-D22 remain unchanged by this correction. Historical accounts are not silently rewritten.

---

## 3. Architecture reuse and additions

One canonical ledger, one writer (`ZarPostAccountingEvent` / `ZarCanonicalLiveWriter.postE2h`), one obligation engine, one `ZarReportingEngine`. SQLite remains local financial authority. PocketBase remains the authoritative server counterpart (`zar_accounting_e2h.js`). Existing outbox/idempotency and workspace boundaries remain authoritative. Integer Toman is preserved.

Instrument catalog is a lifecycle projection reconstructed from events. It is not a second financial source of truth. Default predecessor CoA is unchanged. Bank-ready bootstrap runs only when `bankPosCheckFinancialPostingEnabled` is on.

---

## 4. Changed engineering files

Historical implementation `059bd2c…` files are preserved in git history.

Correction engineering `9115f29…` changed:

- `lib/domain/accounting/zar_e2h_bank_instruments.dart`
- `lib/domain/accounting/zar_e2h_coa.dart`
- `lib/domain/accounting/zar_e2h_posting.dart`
- `lib/domain/accounting/zar_e2h_reconstruct.dart`
- `lib/application/accounting/zar_e2h_bank_pos_check_queries.dart`
- `lib/features/accounting/zar_e2h_bank_check_screen.dart`
- `lib/data/local/zar_accounting_sqlite_io.dart`
- `lib/repository_phase_a2_app_v2.dart`
- `server/pb_hooks/zar_accounting.js`
- `server/pb_hooks/zar_accounting_e2h.js`
- Tests: `zar_e2h_bank_pos_check_integration_test.dart`, `zar_e2h_bank_pos_check_http_test.dart`, `zar_e2h_bank_pos_check_http_recovery_test.dart`, `zar_e2h_material_correction_test.dart`, `zar_e2h_material_correction_http_test.dart`

Residual engineering `3700d93…` changed:

- `lib/domain/accounting/zar_e2h_posting.dart`
- `lib/domain/accounting/zar_e2h_reconstruct.dart`
- `lib/application/accounting/zar_e2h_bank_pos_check_queries.dart`
- `lib/data/local/zar_accounting_sqlite_io.dart`
- `lib/data/pocketbase/zar_cloud_offline_repository.dart`
- `server/pb_hooks/zar_accounting_e2h.js`
- Tests: `zar_e2h_residual_correction_test.dart`, `zar_e2h_residual_correction_http_test.dart`, `zar_e2h_bank_pos_check_http_recovery_test.dart`

Narrow residual engineering `3a0cb25…` changed:

- `lib/domain/accounting/zar_e2h_bank_instruments.dart`
- `lib/domain/accounting/zar_e2h_posting.dart`
- `lib/domain/accounting/zar_e2h_reconstruct.dart`
- `lib/data/local/zar_accounting_sqlite_io.dart`
- `lib/data/local/zar_accounting_sqlite_stub.dart`
- `lib/data/pocketbase/zar_cloud_offline_repository.dart`
- `server/pb_hooks/zar_accounting_e2h.js`
- Tests: `zar_e2h_narrow_residual_test.dart`, `zar_e2h_narrow_residual_http_test.dart`, `zar_e2h_bank_pos_check_http_recovery_test.dart`

Closure engineering `9d43c2d…` changed:

- `lib/domain/accounting/zar_e2h_posting.dart`
- `lib/domain/accounting/zar_e2h_reconstruct.dart`
- `server/pb_hooks/zar_accounting_e2h.js`
- Tests: `zar_e2h_narrow_residual_test.dart`, `zar_e2h_narrow_residual_http_test.dart`, `zar_e2h_bank_pos_check_http_recovery_test.dart`

---

## 5. Numerical oracles

Independent expected results are those in the accepted corrected scope / owner mission. Observed results below are from executable tests, not from rewriting expected numbers.

### Transfer opening (each fixture restarts)

Cash main `100,000,000`; Bank A `50,000,000`; Bank B `20,000,000`; Transit `0`.

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| T-A initiate 10,000,000 cash→A | Cash 90,000,000; A 50,000,000; Transit 10,000,000 | Observed match | Observed match |
| T-A confirm | Cash 90,000,000; A 60,000,000; Transit 0 | Observed match | Observed match |
| T-A2 initiate 8,000,000 A→cash | Cash 100,000,000; A 42,000,000; Transit 8,000,000 | Observed match | Observed match |
| T-A2 confirm | Cash 108,000,000; A 42,000,000; Transit 0 | Observed match | Observed match |
| T-A3 initiate 5,000,000 A→B | A 45,000,000; B 20,000,000; Transit 5,000,000 | Observed match | Observed match |
| T-A3 confirm | A 45,000,000; B 25,000,000; Transit 0 | Observed match | Observed match |

### POS

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| T-B after delivery | Revenue 5,000,000; COGS 3,200,000; AR 5,000,000; POS 0; Bank unchanged | Observed match | Observed match |
| T-B after capture | AR 0; POS 5,000,000; Bank unchanged; revenue/COGS unchanged | Observed match | Observed match |
| T-B after settlement | Bank +4,950,000; fee 50,000; POS 0; AR 0; revenue/COGS still once | Observed match | Observed match |
| T-B2 after capture | AR 15,000,000; POS 5,000,000; Bank unchanged | Observed match | Observed match |
| T-B2 after settlement | AR 15,000,000; POS 0; Bank +4,950,000; fee 50,000; no extra revenue/COGS | Observed match | Observed match |

### Checks

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| T-C receive 20,000,000 | AR 0; notes receivable 20,000,000; exposure 20,000,000; Bank A 50,000,000 | Observed match | Observed match |
| T-C present | No financial change | Observed match | Observed match |
| T-C collect | Notes 0; exposure 0; Bank A 70,000,000; AR not reduced again | Observed match | Observed match |
| T-C return before collection | AR 20,000,000; notes 0; Bank A 50,000,000 | Observed match | HTTP return-before-clearance covered in negatives |
| T-D issue 15,000,000 | AP 0; notes payable 15,000,000; Bank A 50,000,000 | Observed match | Observed match |
| T-D pay | Notes 0; Bank A 35,000,000; AP not reduced again | Observed match | Observed match |
| Return after clearance without bank evidence | Reject atomically | Observed match | Observed match |

### Reconciliation

| Witness | Independent expected | Observed |
| --- | --- | --- |
| R1 Exact match 50,000,000 / 50,000,000 with signed complete items | MATCHED; difference 0 | Local PASS |
| R2 Discrepancy 50,000,000 vs 49,800,000 | Difference 200,000; no journal | Local PASS |
| R3 Aggregate-equal 30+20 vs 25+25 | Item-level mismatch | Local PASS |
| R4 Statement Bank B vs selected Bank A | Not MATCHED | Local PASS |
| R5 Equal nominal, missing item evidence | INCOMPLETE, not MATCHED | Local PASS |
| R6 Same absolute amounts, opposite debit/credit | Mismatch | Local PASS |
| R7 Cutoff-incompatible / incomplete evidence | Incomplete; not successful recon | Local PASS |
| Restricted reader | Amounts hidden; no fabricated zero | Local PASS |

### Residual numerical oracles

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| H-R2a confirmed Bank A opening 50,000,000 then first pending outgoing 40,000,000 | Confirmed remains 50,000,000 until ACK; spendable/operational 10,000,000 | Observed match | HTTP remaining bank net 10,000,000 after first confirmed debit |
| H-R2a second distinct outgoing 40,000,000 | Reject; remaining headroom 10,000,000; durable identity unchanged | Observed before drain, after reopen, and after ACK | HTTP reject; bank net stays 10,000,000 |
| H-R2a backdated D0 50,000,000 / D2 debit 40,000,000 / D1 debit 30,000,000 | D1 reject; later bank must not become negative; durable identity unchanged | Observed; D2 left confirmed 10,000,000 | HTTP reject; bank net stays 10,000,000 |
| H-R2a confirm before initiation / comparable POS-check chronology | Reject atomically | Local chronology PASS | HTTP confirm-before-initiation reject; transit stays 10,000,000 |
| H-R4a D1 confirmed bank 50,000,000; D2 additional confirmed credit 10,000,000 | Correct D1 statement 50,000,000 matches without D2 item; false D1 statement 60,000,000 with both items is not matched; incompatible report/statement cutoffs are not matched | Local PASS | Not an HTTP recon surface |
| H-R5a destination bank child parent `acct-1000` | Confirm/settle reject; no journal; unaffected operations continue | Local PASS | HTTP confirm reject |
| H-R5b collected checks A 20,000,000 / B 15,000,000 then collection journals corrupted to 19,000,000 / 16,000,000 with total 35,000,000 | Freeze hydrate/snapshot or reject restore; complete durable identity unchanged after rejection | Local rehydrate and restore reject | HTTP snapshot reject; durable counts unchanged; Bank A remains 85,000,000 |
| H-R6a after acknowledged 40,000,000 bank A→cash initiate | Independent literals: cash 100,000,000; confirmed/operational bank total 30,000,000; person AR 20,000,000; restricted reader `مخفی` | Home/Cashbox/Person/Simple/Professional pumps PASS | Not an HTTP consumer surface |

---

## 6. H-R1 through H-R6 correction matrix

| Finding | Expected | Observed after correction |
| --- | --- | --- |
| H-R1 initiation | Failed/unwitnessed initiation leaves Cash 100,000,000 / Bank A 50,000,000 / Transit 0 and no durable mutation | Local + HTTP PASS; books unchanged |
| H-R1 valid initiation | Cash 90,000,000 / A 50,000,000 / Transit 10,000,000 after witnessed 10,000,000 debit | Local + HTTP PASS |
| H-R1 contradictory confirm | cash→A 10,000,000 then confirm originalEventId=wrong, destination=B, amount=1 rejects atomically; Bank A stays 50,000,000; Transit stays 10,000,000 | Local + HTTP PASS |
| H-R1 failure branches | Failure before debit: no mutation. In-transit remains until verified return. Verified source return restores source. Verified linked reverse after confirm restores source and bank | Local PASS |
| H-R1 failed POS | Rejected/failed capture leaves AR 20,000,000, POS 0, bank 50,000,000, revenue/fee/COGS 0 | Local + HTTP PASS |
| H-R2 duplicate return | After return, cancel, or cleared-return, second return with new key including bank evidence rejects atomically; AR/AP and bank unchanged | Local + HTTP PASS; receivable and payable |
| H-R2 concurrent / replay | Concurrent return applies once; same key same payload adds zero; same key modified payload rejects | HTTP PASS |
| H-R2 no overdraft / as-of | Future credit cannot fund earlier debit; confirmed spendable excludes provisional inbound | HTTP PASS |
| H-R3 ACC-23/24 | Acknowledged opening AR 20,000,000 + provisional check 20,000,000: confirmed AR 20,000,000 / notes 0 / exposure 0; operational AR 0 / notes 20,000,000 / exposure 20,000,000; after ack converge; historical cutoff before/after receipt/clearance; later events do not rewrite earlier scope | Local PASS |
| H-R4 recon R1–R7 | Bank identity, signed items, completeness; restricted reader hidden | Local PASS |
| H-R5 historical 1200 | Compatible current 1200 metadata plus historical 1200 journal lines → HOLD; no rewrite | Local PASS |
| H-R5 mapping | 1200/1250/1260/1510/2400/6110 and bank children validated; posting+control rejected | Local + HTTP HOLD witnesses PASS |
| H-R5 per-instrument corruption | Two outstanding received checks 20,000,000 / 15,000,000 swapped to 19,000,000 / 16,000,000 with total 35,000,000 and unchanged banks freeze | Local PASS; existing bank-swap witness retained |
| H-R6 product path | Real Bank/Check screen T-A; Quick Add buy/sell; screen POS capture/settle; screen T-C/T-D with informational due date; Home/Cashbox/Person/Reports; Simple/Professional same events; disabled surface shows ناموجود not zero | Local widget/consumer PASS |
| H-R6 H2 | Distinct persisted pre/post-snapshot/post-committed states; POS event ≠ opening event; reopen same DB; recover; second drain adds zero durable counts | HTTP recovery PASS |

H2 observed intermediate identities:

- pre: POS obligation `tob-…`; outbox obligation same `tob-…`; local obligations 1; minted 0; pending 1; POS event ≠ opening event
- postsnap: POS obligation 15-char minted; outbox obligation still `tob-…`; local obligations 0; minted 1; remap not committed
- postcmt: POS obligation minted; outbox obligation minted; `localObligationIdPrior` is the prior `tob-…`; pending remains until drain completes
- POS remap does not persist jewelry-style `remapCorrelation`; observed remap state is the outbox obligation identity and `localObligationIdPrior`

### H-R2a / H-R4a / H-R5a / H-R5b / H-R6a residual correction matrix

Review `6517399071` remains **NOT ACCEPTED** for corrected engineering `9115f29…`. Residual engineering `3700d93…` is the correction of those findings and is **not** self-accepted.

| Finding | Expected | Observed after residual correction |
| --- | --- | --- |
| H-R2a pending outgoing reservations | Provisional inbound is not spendable; pending outgoing debits/reservations reduce headroom; second 40,000,000 against remaining 10,000,000 rejects; headroom stays 10,000,000 before drain, after reopen and after sync | Local + HTTP PASS; durable identity unchanged on reject |
| H-R2a backdated debit | Existing no-overdraft/effective-date policy rejects D1 30,000,000 after D2 40,000,000 so a later negative bank balance cannot appear | Local + HTTP PASS; no new backdating or overdraft policy |
| H-R2a chronology | Confirm before initiation, and comparable POS/check settlement/cancel/return chronology, reject atomically | Local PASS; HTTP confirm-before-initiation PASS |
| H-R4a statement cutoff | `statement.asOf` determines book and item cutoff; D1 50,000,000 statement matches without D2 +10,000,000; false D1 60,000,000 does not match; incompatible explicit cutoffs do not match; no automatic correcting journal | Local PASS; restricted reader remains masked |
| H-R5a canonical bank mapping | Bank-bound transitions validate workspace, logical ID, role, code, parent, posting, control, active, uniqueness and emitted journal identity; contradictory ID/role cannot contribute spendable headroom; historical 1200 HOLD preserved; no rewrite/reparent | Local wrong-parent confirm/settle reject; HTTP wrong-parent confirm reject |
| H-R5b per-instrument lineage | Same-aggregate collection 19,000,000 / 16,000,000 with total 35,000,000, notes 0 and balanced journals must freeze sync or reject restore; analogous POS and transfer closing corruption freeze | Local hydrate/restore and POS/transfer freeze PASS; HTTP snapshot reject with unchanged durable identity |
| H-R6a consumer surfaces | Actual Home, Cashbox, Person, Reports and Simple/Professional rendering use independent expected numbers; permitted and restricted-reader paths; existing Quick Add / bank screen / H2 / lost-ACK / replay preserved | Local widget/consumer PASS; device QA **NOT EXECUTED** |

---

### Narrow residual numerical oracles

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| H-R2b D0 receive 20,000,000 / D2 present / D1 collect | Reject atomically; Bank A 50,000,000; notes 20,000,000; canonical identity unchanged | Observed match | HTTP reject; snapshot identity unchanged |
| H-R2b D1 pay/cancel/return after D2 presentation | Reject atomically; durable identity unchanged | Observed match | HTTP reject; snapshot identity unchanged |
| H-R2b legal D2 collection after presentation | Bank A 70,000,000; notes 0 | Observed match | HTTP observed match |
| H-R2b legal D2 payment after presentation | Bank A 30,000,000; notes payable 0 | Local D1 pay reject | HTTP observed match |
| H-R2b legal closure without presentation | Remains supported; collected notes 0 | Local bank 85,000,000 after 20,000,000 + 15,000,000 collections | HTTP Bank A 70,000,000 after 20,000,000 collection |
| H-R2b reopen / cutoff / reconstruct | Posted closure does not become outstanding; SQLite, snapshot and cutoff agree | Observed match | Authoritative snapshot reject leaves identity unchanged |
| H-R5c pending transfer returns A 20,000,000 / B 15,000,000 | Bank A 50,000,000; transit 0 | Observed match | HTTP observed match |
| H-R5c same-aggregate return 19,000,000 / 16,000,000 with total 35,000,000 | Freeze hydrate/snapshot or reject restore; complete durable identity unchanged after rejection | Local rehydrate and restore reject | HTTP snapshot freeze; complete event/journal/line/movement/obligation/fulfilment identity unchanged; Bank A remains 50,000,000 |
| H-R5c confirmed reverse, cancel, return before/after clearance | Exact journal legs, accounts, directions, amounts and person identity; cash movements when applicable | Observed match | Covered by local lineage plus recovery identity freeze |
| H-R5c missing/duplicate/contradictory/unrelated obligation evidence | Freeze | Observed match | Covered by local freeze witnesses |
| H-R5c opening remap | Same-person matching or differing amount cannot substitute; opening-event/idempotency lineage required; missing original remains held | Observed match | HTTP remint without substitution: remaining 0 / 20,000,000 / 15,000,000 |

### H-R2b / H-R5c narrow residual correction matrix

Review `6521054069` remains **NOT ACCEPTED** for residual engineering `3700d93…`. Narrow residual engineering `3a0cb25…` is the correction of those findings and was later reviewed **NOT ACCEPTED** by `6521463845`. Previously validated H-R2a / H-R4a / H-R5a / H-R5b / H-R6a corrections were not reopened.

| Finding | Expected | Observed after narrow residual correction |
| --- | --- | --- |
| H-R2b complete check lifecycle chronology | Collection/payment/cancellation/return dated before an existing presentation reject atomically; legal presentation-or-later closure succeeds; closure without presentation remains supported; equal-time events keep deterministic origin-then-present-then-closure order; reconstruct does not reopen a posted closure | Local + HTTP PASS for the single-presentation case |
| H-R5c complete return/cancellation lineage | Exact event-specific journal legs, accounts, directions, amounts and person identity; corresponding cash movements when applicable; same-aggregate corruption with unchanged totals is rejected | Local + HTTP PASS for lineage/remap; direct snapshot-apply freeze preserved |
| H-R5c opening obligation remap | Same-person open obligation or matching amount is insufficient; opening-event/idempotency lineage proves identity before rewriting outbox/event/fulfilment references; missing or ambiguous original remains held | Local + HTTP PASS |

### Narrow closure numerical oracles after review 6521463845

Review `6521463845` found two remaining inconsistencies. Existing contract already allowed repeated presentation, so the close boundary now uses the latest accepted presentation. Direct `applyServerAccountingSnapshot` freeze evidence was preserved and is not treated as sufficient production cloud-pull evidence.

| Witness | Independent expected | Local Dart | PocketBase |
| --- | --- | --- | --- |
| H-R2b D0 receive 20,000,000 / D1 present / D3 distinct second presentation / D2 collect | Reject atomically; Bank A 50,000,000; notes 20,000,000; canonical identity unchanged | Observed match | HTTP reject; snapshot identity unchanged |
| H-R2b D2 cancel/return after D1 then D3 presentation | Reject atomically; durable identity unchanged | Observed match | HTTP reject; snapshot identity unchanged |
| H-R2b D2 pay after D1 then D3 presentation on issued check | Reject atomically; Bank A remains 50,000,000 until legal D3 payment | Observed match | HTTP reject; D3 payment Bank A 30,000,000 |
| H-R2b exact idempotent replay of second presentation | No duplicate event or financial effect | Observed match | HTTP snapshot unchanged |
| H-R2b legal D3 collection after last accepted presentation | Bank A 70,000,000; notes 0 | Observed match | HTTP observed match |
| H-R2b equal-time repeated presentation and collection | Remains legal; equal times are not earlier | Observed match | Covered by equal-time policy already proven |
| H-R2b cutoff / reopen after repeated presentation | Cutoff before D3 keeps first presentation; reopen keeps collected identity and latest presentedAt | Observed match | Authoritative snapshot reject leaves identity unchanged |
| H-R2b legal closure without presentation | Remains supported | Preserved existing witness | Preserved existing HTTP witness |
| H-R5c production cloud pull of 19,000,000 / 16,000,000 return journals | Real HTTP snapshot and `ZarCloudOfflineRepository.loadCompleteSnapshot` reject corruption; freeze/degraded or valid error; complete SQLite identity unchanged; Bank A 50,000,000; transit 0 | Direct apply witness preserved | Production pull PASS; SQLite identity unchanged |

### H-R2b / H-R5c narrow closure correction matrix

| Finding | Cause recorded by review `6521463845` | Expected oracle | Observed after closure correction |
| --- | --- | --- | --- |
| H-R2b repeated-presentation chronology | Catalog/posting stored only the first `presentedAt` while independently repeated presentation remained allowed; reconstruction already froze close before any presentation, so accepted D1/D3/D2 history contradicted reconstruct | If repeated presentation remains allowed, every accepted presentation must determine the time boundary; exact replay remains no-op; no historical rewrite; no new accounting policy | Latest accepted presentation is the close boundary on JS, Dart posting and reconstruct. D2 collect/pay/cancel/return reject atomically. Legal D3 closure succeeds. |
| H-R5c actual cloud-pull freeze | Previous freeze witness fetched a real snapshot but called `applyServerAccountingSnapshot` directly | Corrupted 19,000,000 / 16,000,000 return journals must be received through actual HTTP and production cloud pull; persisted SQLite identity before/after identical; Bank A 50,000,000; no half-applied effect | Production `loadCompleteSnapshot` path PASS. Existing direct-apply witness preserved. |

---

## 7. Test commands and results

Narrow-closure classifications on engineering `9d43c2d…`:

1. `flutter analyze --no-fatal-infos` — **PASS** exit 0; 29 pre-existing infos; no errors/warnings.
2. Focused H-R2b/H-R5c local: `flutter test test/accounting/zar_e2h_narrow_residual_test.dart` — **12 PASS**.
3. Complete local E2-H integration + material + residual + narrow: **42 PASS**.
4. Disposable PocketBase HTTP narrow + recovery with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_B5_REQUIRE_SYNC=1`: **14 PASS**. Includes repeated-presentation chronology, legal no-presentation closure, pending transfer-return oracle, H2, lost ACK, backup, H-R5b freeze, preserved direct snapshot-apply freeze, production cloud-pull freeze and two same-person remint.
5. Remaining disposable PocketBase HTTP integration + material + residual: **19 PASS**.
6. E2-F/E2-G local + remap: **81 PASS**. E2-G HTTP recovery + E2-F HTTP recovery: **36 PASS**.
7. Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_POCKETBASE` set: **1347 PASS / 2 SKIP**. Neither SKIP is PASS.
   - SKIP live snapshot: `Set ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE to actual PB snapshot JSON`
   - SKIP live backup drain: `Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain`
8. Intermediate FAIL recorded and not rewritten as PASS: first production cloud-pull witness compared unstable event JSON order; rerun after canonical event comparison **PASS**. Parallel Flutter test compile collision was **FAIL/NOT EXECUTED** for that interrupted run and was rerun sequentially to **14 PASS**. Device QA: **NOT EXECUTED**. No live production tests were executed.

Narrow-residual classifications on engineering `3a0cb25…` remain historical:

1. `flutter analyze --no-fatal-infos` — **PASS** exit 0; 29 pre-existing infos; no errors/warnings. First narrow analyze **FAIL** (freeze used before declaration) is recorded below; assertions were not weakened.
2. Focused H-R2b/H-R5c local: `flutter test test/accounting/zar_e2h_narrow_residual_test.dart` — **8 PASS**. First run **FAIL 2**; rerun **8 PASS**.
3. Complete local E2-H integration + material + residual: **30 PASS**.
4. Disposable PocketBase HTTP narrow + recovery with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_B5_REQUIRE_SYNC=1`: **11 PASS**. Includes H-R2b chronology, legal no-presentation closure, pending transfer-return oracle, H2, lost ACK, backup, H-R5b freeze, H-R5c same-aggregate freeze and two same-person remint.
5. Remaining disposable PocketBase HTTP integration + material + residual: **19 PASS**.
6. E2-F/E2-G local + remap: **81 PASS**. E2-G HTTP recovery + E2-F HTTP recovery: **36 PASS**.
7. Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_POCKETBASE` set: **1340 PASS / 2 SKIP**. Neither SKIP is PASS.
   - SKIP live snapshot: `Set ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE to actual PB snapshot JSON`
   - SKIP live backup drain: `Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain`
8. Device QA: **NOT EXECUTED**. No live production tests were executed.

Historical residual-mission results on `3700d93…` remain recorded and are not rewritten: analyze 29 infos; focused 8 PASS; HTTP 24 PASS; full Flutter **1326 PASS / 2 SKIP**. Those results do not accept residual engineering `3700d93…`.

Historical residual-mission classifications on engineering `3700d93…`:

1. `flutter analyze --no-fatal-infos` — **PASS** exit 0; 29 pre-existing infos; no errors/warnings. First residual analyze **FAIL** (unused import) is recorded below; assertions were not weakened.
2. Focused residual local: `flutter test test/accounting/zar_e2h_residual_correction_test.dart` — **8 PASS**. First run **FAIL 2**; rerun **8 PASS**.
3. Complete local E2-H material + integration: `flutter test test/accounting/zar_e2h_material_correction_test.dart test/accounting/zar_e2h_bank_pos_check_integration_test.dart` — **22 PASS**.
4. Combined local residual + E2-H + E2-F + E2-G: **106 PASS**.
5. Disposable PocketBase HTTP residual + material + integration + recovery with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1`: **24 PASS**. Includes 4 residual HTTP tests plus H2 / lost ACK / replay / backup / H-R5b snapshot freeze.
6. E2-G HTTP recovery + E2-F HTTP recovery: **36 PASS**.
7. Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_POCKETBASE` set: **1326 PASS / 2 SKIP**. Neither SKIP is PASS.
   - SKIP live snapshot: `Set ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE to actual PB snapshot JSON`
   - SKIP live backup drain: `Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain`
8. Device QA: **NOT EXECUTED**. No new device-QA acceptance requirement was introduced.

Historical correction-mission results on `9115f29…` remain recorded and are not rewritten: analyze 29 infos; focused 22 PASS; HTTP 19 PASS; full Flutter **1313 PASS / 2 SKIP**. Those results do not accept residual engineering `3700d93…`.

### Intermediate failures recorded honestly

Historical implementation `059bd2c…` failures remain recorded in the prior evidence snapshot and are not erased:

- First full Flutter suite on historical engineering: **FAIL** on `zar_backup_v11_ui_path_sync_once_test.dart` because E2-H restore validation hydrated a predecessor backup whose obligation payload was `{}`. Assertions were not weakened. Restore/hydrate now skip E2-H instrument validation when the workspace has no bank-control chart and no E2-H events.
- Earlier HTTP isolation failures from global person/cashbox primary keys were corrected with distinct W2 identities (`main-ws2`, `C1-w2`/`S1-w2`).
- Earlier recovery failures from opening AR fingerprint/outbox/remap were corrected by posting opening receivables through the canonical writer and reminting opening obligations after snapshot.

Correction-mission intermediate failures, later corrected without weakening assertions:

- First focused local correction run: **18 PASS / 4 FAIL**. Causes: workspace-sum bank vs selected Bank A; leftover recon fixture missing signed items; historical 1200 journal insert missing parent event; H-R6 widget used label `مبلغ` instead of `مبلغ تومان`. Rerun **22 PASS**.
- First HTTP suite after correction: **17 FAIL**. Cause: `zarE2hAssertBankChild` called `row.get('workspace')` and PocketBase wrapped the TypeError as `accounting post failed`. Lookup now uses `row.workspace` / `data.workspaceId`. Probe then passed through initiate.
- Second HTTP suite: prior HTTP/correction tests passed; H2 failed because POS capture reduces the existing AR obligation, so remaining obligation ID equals the remapped opening receivable ID. Assertions were changed to require POS event ≠ opening event and remaining `15000000`.
- Later H2 rerun **FAIL**: distinct-state assertion over `{posEventId, posSync}` was insufficient and dump of backup `syncOutbox` returned 0 rows. Observation now reads actual sqlite outbox payload, obligation identity, `localObligationIdPrior`, pending status and remap completion. H2 rerun **PASS**.
- H-R6 widget rerun **FAIL**: `scrollUntilVisible` matched multiple TextFields. Replaced with `ensureVisible`. Rerun **PASS**.

Narrow-residual intermediate failures, later corrected without weakening assertions:

- First focused local run: **FAIL 2**. Causes: reopen witness closed the database then constructed a repository without bootstrap; unrelated fulfilment UPDATE failed SQLite FK 787. Reopen now reboots the file store; contradictory evidence uses missing fulfilment delete plus duplicate insert and contradictory cancel payload obligation identity. Rerun **8 PASS**.
- First `flutter analyze --no-fatal-infos`: **FAIL** because `freeze` was referenced before declaration and HTTP/local canonical helpers returned `Object?` as `Object`. Freeze declared before helpers; helper return types corrected. Later warning cleanup restored the residual 29-info baseline. Rerun **PASS**.
- First HTTP/recovery run: **FAIL 4**. Canonical snapshot comparison did not recursively sort map keys. HTTP pending transfer return failed with `integer subtraction would go negative` when initiate timestamps were equal to opening. Recovery transfer-return drain left Bank A at 15,000,000 because local `originalEventId` remained a client `aev-…` identity while PocketBase catalog identity is the server event id. Canonical recursive sort, staggered initiate timestamps, and origin-idempotency remap of E2-H `originalEventId` before POST were applied. A later recovery drain held because remapped server ids already existed locally after snapshot rewrite; remap now accepts an already authoritative acknowledged origin identity and holds only remaining client-generated origin ids. Assertions were not weakened. Final narrow HTTP/recovery **11 PASS**.

Residual-mission intermediate failures, later corrected without weakening assertions:

- First focused residual local run: **FAIL 2**. Causes: backdated witness expected confirmed bank 50,000,000 after an immediately acknowledged D2 debit; professional hub did not find `حالت نمایش: حرفه‌ای` because `professionalUiSurfacesEnabled` was false and the Simple hub MaterialApp key was reused. Test assertions were corrected to independent expected values and unique hub keys. Rerun **8 PASS**.
- First residual `flutter analyze --no-fatal-infos`: **FAIL** unused import `zar_financial_commands.dart`. Import removed. Rerun **PASS**.
- First residual HTTP/recovery suite: **FAIL 2**. Backup restore cash headroom had excluded provisional inbound cash contribution; operational cash spendable was restored without making bank inbound provisional spendable. H-R5b collected-check snapshot drain remaining 2 was caused by drain rank, two same-person opening receivables, remint after remaining 0, opening-AR correlation with empty `linkedTradeId`, and snapshot event order not being causal. Rank 5 lifecycle completion, sequential collect, unique original-quantity remap, empty-linked opening correlation, and causal reconstruct order were corrected. Assertions were not weakened. Final HTTP suite **24 PASS**.

Device QA: **NOT EXECUTED**.  
Product-path evidence covers canonical Quick Add buy/sell, the bounded Bank/Check screen for T-A / POS / T-C / T-D, and production Home/Cashbox/Person/Reports plus Simple/Professional rendering. It is **not** claimed as complete professional UI or device navigation.

---

## 8. Exact-SHA CI

Five required checks SUCCESS on historical engineering SHA `059bd2cdd8456612069c96205de8c59def44f17f` via Draft [#239](https://github.com/sepehrraeisi/ZAR/pull/239). Those IDs remain historical and that engineering remains **NOT ACCEPTED**:

| Check | Check-run ID | Workflow run | Head SHA | Conclusion |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | `160791175708` | — | `059bd2cdd8456612069c96205de8c59def44f17f` | SUCCESS |
| flutter-checks | `160791181408` | `52004172508` | `059bd2cdd8456612069c96205de8c59def44f17f` | SUCCESS |
| pocketbase-authorization | `160791181750` | `52004172508` | `059bd2cdd8456612069c96205de8c59def44f17f` | SUCCESS |
| secrets-scan | `160791181374` | `52004172498` | `059bd2cdd8456612069c96205de8c59def44f17f` | SUCCESS |
| dependency-sbom | `160791181611` | `52004172498` | `059bd2cdd8456612069c96205de8c59def44f17f` | SUCCESS |

Five required checks SUCCESS on corrected engineering SHA `9115f2905ab9dca5329181fdf9479273621ac315` via Draft [#240](https://github.com/sepehrraeisi/ZAR/pull/240):

| Check | Check-run ID | Workflow run | Head SHA | Conclusion |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | `160825196840` | — | `9115f2905ab9dca5329181fdf9479273621ac315` | SUCCESS |
| flutter-checks | `160825203688` | `52014776991` | `9115f2905ab9dca5329181fdf9479273621ac315` | SUCCESS |
| pocketbase-authorization | `160825203244` | `52014776991` | `9115f2905ab9dca5329181fdf9479273621ac315` | SUCCESS |
| secrets-scan | `160825203120` | `52014776980` | `9115f2905ab9dca5329181fdf9479273621ac315` | SUCCESS |
| dependency-sbom | `160825202748` | `52014776980` | `9115f2905ab9dca5329181fdf9479273621ac315` | SUCCESS |

Five required checks SUCCESS on residual engineering SHA `3700d93a851102274b88f0f9e3b8a12ded4b67a9` via Draft [#241](https://github.com/sepehrraeisi/ZAR/pull/241). Those IDs remain historical and that engineering remains **NOT ACCEPTED**:

| Check | Check-run ID | Workflow run | Head SHA | Conclusion |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | `161063820291` | — | `3700d93a851102274b88f0f9e3b8a12ded4b67a9` | SUCCESS |
| flutter-checks | `161063824648` | `52089236711` | `3700d93a851102274b88f0f9e3b8a12ded4b67a9` | SUCCESS |
| pocketbase-authorization | `161063824906` | `52089236711` | `3700d93a851102274b88f0f9e3b8a12ded4b67a9` | SUCCESS |
| secrets-scan | `161063825141` | `52089236757` | `3700d93a851102274b88f0f9e3b8a12ded4b67a9` | SUCCESS |
| dependency-sbom | `161063825392` | `52089236757` | `3700d93a851102274b88f0f9e3b8a12ded4b67a9` | SUCCESS |

Five required checks SUCCESS on narrow residual engineering SHA `3a0cb254e0bef958ba70e1cd045273475529fb98` via Draft [#242](https://github.com/sepehrraeisi/ZAR/pull/242). Those IDs remain historical and that engineering remains **NOT ACCEPTED**:

| Check | Check-run ID | Workflow run | Head SHA | Conclusion |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | `161130388436` | — | `3a0cb254e0bef958ba70e1cd045273475529fb98` | SUCCESS |
| flutter-checks | `161130228483` | `52109897239` | `3a0cb254e0bef958ba70e1cd045273475529fb98` | SUCCESS |
| pocketbase-authorization | `161130228251` | `52109897239` | `3a0cb254e0bef958ba70e1cd045273475529fb98` | SUCCESS |
| secrets-scan | `161130228423` | `52109897214` | `3a0cb254e0bef958ba70e1cd045273475529fb98` | SUCCESS |
| dependency-sbom | `161130227958` | `52109897214` | `3a0cb254e0bef958ba70e1cd045273475529fb98` | SUCCESS |

Five required checks SUCCESS on closure engineering SHA `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c` via Draft [#243](https://github.com/sepehrraeisi/ZAR/pull/243):

| Check | Check-run ID | Workflow run | Head SHA | Conclusion |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | `161160933954` | — | `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c` | SUCCESS |
| flutter-checks | `161160940469` | `52119538554` | `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c` | SUCCESS |
| pocketbase-authorization | `161160940096` | `52119538554` | `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c` | SUCCESS |
| secrets-scan | `161160939820` | `52119538473` | `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c` | SUCCESS |
| dependency-sbom | `161160939572` | `52119538473` | `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c` | SUCCESS |

A documentation pointer is not a substitute for the engineering CI pin. Historical evidence documentation SHA `b48a0a4898864680cd6bd318d5cecdb340dc4ca5` and pointer `9ca33a09e2d3770d42707a5ce40cd165174190f6` remain recorded. Correction evidence documentation SHA `e604a4090a49e8670a7e8881498798aaa224ff38` and correction pointer `dcebacc4a04b6fc757bb5dea7d6b2dfb25e1fa0a` remain recorded and are not recursive CI pins. Residual evidence documentation SHA `a1e4f4193bb710ee3ac94b2c86ce42c2bd513ce1` and residual pointer `c3267a514fad3ec5d474c6369cf7485fa2cfb1dd` remain recorded. Narrow residual evidence documentation SHA `cbbe1581e0768c345e3e8603e9eab41395db963d` and pointer `ca3ab6180e72d34e7b93f4bfa022d28ea4e6ae47` remain recorded. Closure evidence documentation SHA `5d643c055fe2c7d4674580a6d3960cf857610856` is recorded by the following docs-only pointer and is not a recursive CI pin. Formal E2-H closure documentation SHA `c887c85569836e877eae818047171d51dbd84df8` records independent acceptance `6521852428` and is docs-only. That closure SHA is not a recursive CI pin.

---

## 9. Limitations

- TX-17/TX-18 remain PLANNED; this is bounded DEV evidence only.
- Existing incompatible `1200`/`2400`/`6110` stay HOLD; no historical migration.
- POS hardware, bank APIs, endorsement, partial checks, chargeback and overdraft remain deferred/fail-closed.
- PocketBase catalog reconstruct still sorts events by created then id. Dart/SQLite reconstruct now orders by effective time, then lifecycle rank, then encounter order. Posting guards and hydrate freeze reject contradictory check chronology independently of PocketBase catalog order.
- Feature flag remains off outside isolated tests and non-release lab.
- Independent implementation review `6521852428` accepted closure engineering `9d43c2d…` as bounded DEV only.
- Device QA was not executed.
- Production was not executed.
- Two live Flutter SKIPs are not PASS.
- TX-17/TX-18 remain PLANNED; no product-status upgrade.
- Historical review `6521463845` remains **NOT ACCEPTED** for narrow residual engineering `3a0cb25…`.
- Historical review `6521054069` remains **NOT ACCEPTED** for residual engineering `3700d93…`.
- Historical review `6517399071` remains **NOT ACCEPTED** for corrected engineering `9115f29…`.

---

## 10. STOP

**STOP: E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**STOP: E2-G — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**STOP: E2-H DESIGN/SCOPE — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.**  
**STOP: E2-H IMPLEMENTATION — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.**  
**STOP: E2-TX-core — DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW AND EXPLICIT OWNER IMPLEMENTATION AUTHORIZATION.**  
**STOP: E2-TX-core ENGINEERING — NOT STARTED.**  
**STOP: E3 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next authorized action: independent E2-TX-core design/scope review. Do not self-accept. Do not start engineering. Do not merge.
