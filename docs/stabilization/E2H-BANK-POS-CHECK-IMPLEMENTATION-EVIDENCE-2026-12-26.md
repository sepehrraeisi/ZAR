# E2-H — Bank / POS / Check Integration Evidence (DEV)

**Package status:** **E2-H IMPLEMENTATION — OWNER-AUTHORIZED IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**  
**Date:** 2026-12-26  
**This document:** consolidated implementation evidence for the authorized bounded Toman bank / POS / whole-check DEV package. It is **not** independent implementation acceptance, **not** product acceptance, and **not** a merge/production authorization.  
**Independent corrected-scope acceptance:** [`6516408994`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6516408994) on pointer `803334e7baab1d2a1c5e9799e151c0859f7e6346` / blob `8401207a501068aa5f226231872387b71ec9773a`.  
**Historical uncorrected-scope review:** [`6516359487`](https://github.com/sepehrraeisi/ZAR/pull/233#pullrequestreview-6516359487) — **NOT ACCEPTED YET.** Preserved; not rewritten.  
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
| Implementation engineering SHA | `059bd2cdd8456612069c96205de8c59def44f17f` |
| Implementation engineering tree | `98f42e448144d172563c43bb7fa6533394a3e081` |
| Implementation branch | `feature/e2h-bank-pos-check-integration` — stacked from accepted scope pointer `803334e…` |
| Draft implementation PR | [#238](https://github.com/sepehrraeisi/ZAR/pull/238) — stacked on `feature/e2g-jewelry-fivepath-integration`; **Draft/unmerged** |
| Exact-engineering CI pin (do not merge) | Draft [#239](https://github.com/sepehrraeisi/ZAR/pull/239) @ `059bd2c…`, base `feature/e2c2-exact-weight-quotation` |
| Preserved E2-G Draft | [#233](https://github.com/sepehrraeisi/ZAR/pull/233) remains Draft/unmerged |
| Preserved historical CI pins | [#234](https://github.com/sepehrraeisi/ZAR/pull/234) @ `e9632da…`; [#235](https://github.com/sepehrraeisi/ZAR/pull/235) @ `4df3f69…`; [#236](https://github.com/sepehrraeisi/ZAR/pull/236) @ `cf16962…`; [#237](https://github.com/sepehrraeisi/ZAR/pull/237) @ `5b40c13…` |

Workflows were not modified. Stacked Draft #238 does not by itself substitute for the exact-SHA pin. Exact-SHA check evidence is Draft #239. Documentation-only tips are not claimed as recursive five-check pins. No merge, force-push, or production.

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

---

## 3. Architecture reuse and additions

One canonical ledger, one writer (`ZarPostAccountingEvent` / `ZarCanonicalLiveWriter.postE2h`), one obligation engine, one `ZarReportingEngine`. SQLite remains local financial authority. PocketBase remains the authoritative server counterpart (`zar_accounting_e2h.js`). Existing outbox/idempotency and workspace boundaries remain authoritative. Integer Toman is preserved.

Instrument catalog is a lifecycle projection reconstructed from events. It is not a second financial source of truth. Default predecessor CoA is unchanged. Bank-ready bootstrap runs only when `bankPosCheckFinancialPostingEnabled` is on.

---

## 4. Changed engineering files

- `lib/domain/accounting/zar_e2h_bank_instruments.dart`
- `lib/domain/accounting/zar_e2h_coa.dart`
- `lib/domain/accounting/zar_e2h_posting.dart`
- `lib/domain/accounting/zar_e2h_reconstruct.dart`
- `lib/application/accounting/zar_e2h_bank_pos_check_queries.dart`
- `lib/features/accounting/zar_e2h_bank_check_screen.dart`
- `server/pb_hooks/zar_accounting_e2h.js`
- Shared boundary: types, flags, role map, ledger store, posting, writer, commands, SQLite hydrate/restore, outbox remap, opening canonical enqueue, reporting cash-flow classification, home/cashbox/person/reports overlays, lab flag
- Tests: `test/accounting/zar_e2h_bank_pos_check_integration_test.dart`, `zar_e2h_bank_pos_check_http_test.dart`, `zar_e2h_bank_pos_check_http_recovery_test.dart`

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
| Exact match 50,000,000 / 50,000,000 | Difference 0 | Local PASS |
| Discrepancy 50,000,000 vs 49,800,000 | Difference 200,000; no journal | Local PASS |
| Aggregate-equal 30+20 vs 25+25 | Item mismatch visible | Local PASS |
| Missing statement | Incomplete, not zero | Local PASS |
| Later statement after cutoff | Does not rewrite earlier book | Local PASS |
| Restricted reader | Amounts hidden, not fabricated | Local PASS |

---

## 6. Test commands and results

1. `flutter analyze --no-fatal-infos` — exit 0; 29 pre-existing infos; no errors/warnings.
2. Focused local E2-H: `flutter test test/accounting/zar_e2h_bank_pos_check_integration_test.dart` — **14 PASS**.
3. HTTP E2-H with disposable PocketBase: **12 PASS**.
4. Recovery E2-H: **4 PASS**.
5. E2-G local **52 PASS**; E2-F local+review **76 PASS** in the combined predecessor local run after restore-path correction (`zar_e2g_jewelry_five_path_integration_test.dart` + `zar_e2f_silver_five_path_integration_test.dart` + `zar_e2f_silver_review_correction_test.dart`). Earlier isolated E2-G local was **52 PASS** and E2-F local **24 PASS**.
6. E2-H HTTP + recovery + E2-G HTTP recovery + E2-F HTTP recovery combined: **52 PASS**.
7. Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` `ZAR_C5_RUN_DART_SYNC=1` `ZAR_B5_REQUIRE_SYNC=1` and `ZAR_POCKETBASE` set: **1302 PASS / 2 SKIP**. Neither SKIP is PASS.
   - SKIP live snapshot: `Set ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE to actual PB snapshot JSON`
   - SKIP live backup drain: `Set ZAR_LAB_EMAIL and ZAR_LAB_PASSWORD for live lab drain`

### Intermediate failures recorded honestly

- First full Flutter suite: **FAIL** on `zar_backup_v11_ui_path_sync_once_test.dart` because E2-H restore validation hydrated a predecessor backup whose obligation payload was `{}`. Assertions were not weakened. Restore/hydrate now skip E2-H instrument validation when the workspace has no bank-control chart and no E2-H events. The backup test and E2-H local suite were rerun **PASS**. Full suite later **1302 PASS / 2 SKIP**.
- Earlier HTTP isolation failures from global person/cashbox primary keys were corrected with distinct W2 identities (`main-ws2`, `C1-w2`/`S1-w2`) and rerun **PASS**.
- Earlier recovery failures from opening AR fingerprint/outbox/remap were corrected by posting opening receivables through the canonical writer and reminting opening obligations after snapshot. Recovery suite rerun **PASS**.

Device QA: **NOT EXECUTED**.  
Product-path evidence covers canonical submission methods, rendered report/home/person/cashbox overlays, and the bounded Bank/Check screen posting a cash-to-bank transfer. It is **not** claimed as complete production shell navigation.

---

## 7. Exact-SHA CI

Five required checks SUCCESS on engineering SHA `059bd2cdd8456612069c96205de8c59def44f17f` via Draft [#239](https://github.com/sepehrraeisi/ZAR/pull/239):

| Check | Check-run ID | Workflow run | Head SHA | Conclusion |
| --- | --- | --- | --- | --- |
| GitGuardian Security Checks | `160791175708` | — | `059bd2cdd8456612069c96205de8c59def44f17f` | SUCCESS |
| flutter-checks | `160791181408` | `52004172508` | `059bd2cdd8456612069c96205de8c59def44f17f` | SUCCESS |
| pocketbase-authorization | `160791181750` | `52004172508` | `059bd2cdd8456612069c96205de8c59def44f17f` | SUCCESS |
| secrets-scan | `160791181374` | `52004172498` | `059bd2cdd8456612069c96205de8c59def44f17f` | SUCCESS |
| dependency-sbom | `160791181611` | `52004172498` | `059bd2cdd8456612069c96205de8c59def44f17f` | SUCCESS |

A documentation pointer is not a substitute for the engineering CI pin. Evidence documentation SHA `b48a0a4898864680cd6bd318d5cecdb340dc4ca5` is recorded by the following docs-only pointer and is not a recursive CI pin.

---

## 8. Limitations

- TX-17/TX-18 remain PLANNED; this is bounded DEV evidence only.
- Existing incompatible `1200`/`2400`/`6110` stay HOLD; no historical migration.
- POS hardware, bank APIs, endorsement, partial checks, chargeback and overdraft remain deferred/fail-closed.
- PB catalog reconstruct sorts events by created then id; SQLite reconstruct uses posting sequence.
- Feature flag remains off outside isolated tests and non-release lab.
- Independent implementation review has not occurred.

---

## 9. STOP

**STOP: E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**STOP: E2-G — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**STOP: E2-H DESIGN/SCOPE — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.**  
**STOP: E2-H IMPLEMENTATION — OWNER-AUTHORIZED IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**  
**STOP: E2-TX-core — NOT STARTED / NOT AUTHORIZED.**  
**STOP: E3 — NOT STARTED / NOT AUTHORIZED.**  
**STOP: GATE-06 — OPEN.**  
**STOP: ECC — FALLBACK.**

Next authorized action: independent E2-H DEV implementation review. Do not self-accept. Do not merge.
