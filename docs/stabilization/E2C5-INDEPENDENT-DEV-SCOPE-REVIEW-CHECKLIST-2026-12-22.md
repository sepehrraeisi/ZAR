# E2-C5 — Independent DEV Scope Review Checklist

**Audience:** Independent reviewer (not the implementing agent).  
**Package under review:** E2-C5 melted five-path integration (bounded DEV).  
**Disposition labels:** **ACCEPT — BOUNDED DEV SCOPE ONLY** · **NOT ACCEPTED** (with concrete defect list).  
**Recorded independent disposition:** review [`6464261629`](https://github.com/sepehrraeisi/ZAR/pull/221#pullrequestreview-6464261629) — **E2-C5 — ACCEPTED — BOUNDED DEV SCOPE ONLY**. This checklist remains a review aid and does **not** authorize merge, production, product UI, or GATE-06 closure.

**Authorization boundary:** Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212) review [`6446932308`](https://github.com/sepehrraeisi/ZAR/pull/212#pullrequestreview-6446932308).  
**Scope preparation (immutable boundary text):** `docs/stabilization/E2C5-MELTED-FIVE-PATH-SCOPE-PREPARATION-2026-12-21.md`.  
**Implementation evidence (candidate):** `docs/stabilization/E2C5-MELTED-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-21.md`.

---

## 1. Exact artifacts to review

| Artifact | SHA / ref |
| --- | --- |
| Accepted C4 closure / C5 base | `050035d27d48dd4ddf20bb62b2963de953277085` |
| **Engineering SHA (five-check green)** | **`90d969819c337b46c73c089e4b69aecdf557d84b`** |
| Prior engineering SHA (residual R3b false-hold review `6462673512`) | `1a4fce7635f95a29c445859c1e95b7437606ccf0` |
| Prior engineering SHA (narrow R3 review `6460977102`) | `4aa050276f5be9288ec3c27dea3f3fe79fe12a05` |
| Prior engineering SHA (residual review `6458831795`) | `e11e89d9999fdefbded77cd0c9ed40d99932d96d` |
| Prior engineering SHA (review `6457379080`) | `90c1232656ddb68cbdc3ffaf594be93852eced7f` |
| Documentation SHA (SoT + evidence) | `bce3da6f3ffb5b37876ac82cc201e38ab651087c` — docs-only; not a recursive CI pin |
| Draft implementation PR | [#221](https://github.com/sepehrraeisi/ZAR/pull/221) — stacked on `feature/e2c4-noloss-transformation-lab-impl` |
| CI pin — **do not merge** | [#223](https://github.com/sepehrraeisi/ZAR/pull/223) @ engineering SHA, base `feature/e2c2-exact-weight-quotation` |
| Preserved C4 record | Draft [#212](https://github.com/sepehrraeisi/ZAR/pull/212) @ `050035d…` |

Verify **five required checks** on **engineering SHA only** via Draft #223 (stacked #221 base may not trigger Phase A2 / Supply). Do not treat docs-only tips as recursive CI pins. Historical pin #222 is superseded.

**Superseded (ignore for acceptance):** Draft [#219](https://github.com/sepehrraeisi/ZAR/pull/219) / [#220](https://github.com/sepehrraeisi/ZAR/pull/220) / branch `86c2152…` (historical GitGuardian failure on ancestor literals).

---

## 2. Scope questions (must answer Yes/No with evidence)

1. Five paths integrate on the **existing** canonical writer / ledger / `ZarReportingEngine` — no second ledger, cost engine, or competing writer?
2. Dashboard / cashbox / purchase / sale / reports use **harness** readers (`ZarMeltedFivePathQueries` + wiring) without claiming GATE-06 product UI?
3. **Display conversion** (F7/F8) posts **zero** events, journals, movements, and outbox rows?
4. **C3** same-device binding persistence/remap and obligation identity recovery proven without claiming **F16** cross-device lot overlay?
5. **C4** lab containment and held dependent traffic **remain** held (C5 does not release C4 commercially or logically)?
6. Numerical witnesses match **accepted contract literals** — implementation did not rewrite expected values?
7. **MLT-01/02/04** remain honestly **PARTIAL**; MLT-03/TX-15 product-incomplete; 153 IDs / InitialStatus unchanged?
8. Evidence distinguishes **PASS** vs **SKIP** (live backup drain) vs policy-blocked rows?

Any **No** without a documented bounded defect → **NOT ACCEPTED**.

---

## 3. Independent reproduction (reviewer machine)

Checkout engineering SHA:

```bash
git fetch origin feature/e2c5-fivepath-integration
git checkout 90d969819c337b46c73c089e4b69aecdf557d84b
```

### 3.1 Focused C5 + F9 (Dart)

```bash
flutter test test/accounting/zar_e2c5_melted_five_path_integration_test.dart test/accounting/zar_e2c5_f9_http_recovery_test.dart test/accounting/zar_e2c5_review_correction_test.dart
```

F9 requires PocketBase **0.40.4** binary. CI uses `./pocketbase`; Windows lab example:

```powershell
$env:ZAR_POCKETBASE = 'C:\path\to\pocketbase.exe'
$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT = '1'
$env:ZAR_B5_REQUIRE_SYNC = '1'
flutter test test/accounting/zar_e2c5_f9_http_recovery_test.dart
```

### 3.2 C1–C4 regression slice (representative)

```bash
flutter test test/accounting/zar_e2c1_melted_lot_assay_foundation_test.dart test/accounting/zar_e2c2_exact_weight_quotation_test.dart test/accounting/zar_e2c3_melted_purchase_sale_lot_binding_test.dart test/accounting/zar_e2c4_noloss_transformation_lab_test.dart
```

### 3.3 Full Flutter + gates (CI-parity)

```powershell
$env:ZAR_C5_REQUIRE_SERVER_SNAPSHOT = '1'
$env:ZAR_B5_REQUIRE_SYNC = '1'
flutter analyze --no-fatal-infos
flutter test
```

Expected on engineering SHA: **1071 PASS / 1 SKIP / 0 FAIL**. SKIP = live backup drain (`zar_backup_v11_live_drain_test`) — **not PASS**. Record any earlier failed local Flutter run separately with its SHA; do not count SKIP as PASS.

### 3.4 Server suites (optional desktop lab)

```powershell
$env:ZAR_POCKETBASE = 'C:\path\to\pocketbase.exe'
python server/tests/pocketbase_accounting_e1_c5_parity_test.py --pocketbase $env:ZAR_POCKETBASE
python server/tests/pocketbase_accounting_e1_c5_corruption_test.py --pocketbase $env:ZAR_POCKETBASE
python server/tests/pocketbase_manufactured_b5_semantic_negative_test.py
python server/tests/pocketbase_manufactured_b5_parity_test.py --pocketbase $env:ZAR_POCKETBASE
```

If `pocketbase_manufactured_b5_sync_lab.py` fails on Windows with `sqlite3mc.dll` delete lock, rerun isolated after other Flutter processes exit; CI on #223 remains authoritative for sync lab.

---

## 4. Numerical witness map (do not change expected literals)

| Witness | Primary test file | Literal highlights |
| --- | --- | --- |
| T02 | `zar_e2c5_melted_five_path_integration_test.dart` | Agreement vs delivery vs payment |
| T04 / F1 | same | COGS `300000000`, remaining `70`, carrying `700000000`, GP `90000000` |
| F1 negative | same | Lot COGS `270000000` must fail |
| F2 / F7 / F8 | same | Pools; `98.666666666667` g 750-eq; `74` g pure; zero posts |
| F3–F6, F10, Q7, ACC-22/23/24, C4 W2 | same | Per scope prep § witnesses |
| F9 | `zar_e2c5_f9_http_recovery_test.dart` | 4 events; remaining gold obligation `10`; replay +0 |
| Residual Q7 | `zar_e2c5_review_correction_test.dart` | Preview `296000000`; posted `295000000` with explanation; missing note zero durable delta |
| Residual sale replay | same | Full-depletion sale; exact replay +0 effects; changed payload conflicts; insufficient stock rejected |
| Residual restricted inventory | same | Active restricted member vs actual 100g carrying `1000000000`; sensitive GL/carrying gated |
| Residual remap identity | same | Altered `effectiveAt` with original fingerprint rejected and frozen; mutated non-reference payload during obligation-ID remap rejected; C4 held descendants unchanged |
| R3a unknown obligation reference | same | Reminted bound-delivery snapshot; change **only** delivery payload `obligationId` to a nonexistent id; recompute fingerprint; keep valid movement/obligation/fulfilment rows; reject and full durable freeze. Legitimate remint and F9 still succeed |
| R3b C4 cash descendant hold | same | W2 → held sale delivery → associated Toman collection; unrelated successful remap leaves held collection/delivery unchanged; attempted held-settlement echo does not rewrite identities, payloads, fingerprints, fulfilments, bindings, outbox or balances |
| R3b clean non-C4 settlement remap | same | Normal purchase, delivery and payablePayment; normal sale, delivery and collection; settlements remain eligible; canonical server remap; acknowledged status; fulfilment identities; exact AP, AR and cash; empty pending outbox on HTTP recover; reopen and repeated snapshot remain consistent; transport and SQLite classifications agree |
| R3b independent C4-lab settlement | same | Valid isolated C4 lab: independent unaffected linked-trade settlement remains eligible and remaps; W2 → held delivery → held collection remains frozen; attempted server echo cannot rewrite held descendants; transport and SQLite classifications agree |
| Residual actual consumers | same | Real Quick Add `onSave` submission; Home / cashbox / reports consumers |

Reviewer should spot-check **source assertions**, not only evidence tables.

---

## 5. Code areas (bounded diff review)

| Area | Paths |
| --- | --- |
| Five-path read model | `lib/application/accounting/zar_melted_five_path_queries.dart` |
| Quick Add submission | `lib/application/accounting/zar_melted_quick_add_submission.dart`, `lib/features/editors/confirmed_quick_add_sheet.dart` |
| Harness wiring | `lib/repository_phase_a2_app_v2.dart`, `cashbox_screen.dart`, `financial_reports_hub_screen.dart` |
| C3 remap / drain | `lib/data/pocketbase/zar_cloud_offline_repository.dart` |
| SQLite remap / survive | `lib/data/local/zar_accounting_sqlite_io.dart` |
| C5 tests | `test/accounting/zar_e2c5_*.dart` |
| C3 regression updates | `test/accounting/zar_e2c3_melted_purchase_sale_lot_binding_test.dart` (R4b/R4c hold lift) |

Confirm no workflow edits, no REQUIREMENTS.csv InitialStatus edits, no C4 lab policy activation.

---

## 6. Reviewer disposition template

```text
E2-C5 — ACCEPTED — BOUNDED DEV SCOPE ONLY
Engineering SHA reviewed: 90d969819c337b46c73c089e4b69aecdf557d84b
Documentation SHA reviewed: bce3da6f3ffb5b37876ac82cc201e38ab651087c
Pointer tip reviewed: 15a6cbf77641e700711b97d5e6598153c09d4080
Independent review: 6464261629
Draft PR: #221
CI pin observed: #223 (five checks on engineering SHA)

Scope: MLT-01, ACC-22, ACC-23, ACC-24 (+ coordination preserved)
Product: MLT-01/02/04 remain PARTIAL; GATE-06 / RPT-14 / E3 open
R1/R2/R3/R3a/R3b/R4 closed. Live backup drain SKIP is not PASS.

NOT product acceptance. NOT merge authorization.
```

---

## 7. STOP lines

**STOP: E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY.**  
**STOP: E2-C5 — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-D — SCOPE CORRECTION COMPLETE — PENDING INDEPENDENT REVIEW — IMPLEMENTATION NOT AUTHORIZED.**