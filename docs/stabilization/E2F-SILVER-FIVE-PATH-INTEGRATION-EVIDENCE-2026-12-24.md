# E2-F — Weight-Metal Silver Five-Path Integration (DEV)

**Package status:** **E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**Date:** 2026-12-24; consolidated correction recorded 2026-12-26; residual correction recorded 2026-12-26; R3b/R4b regression correction recorded 2026-12-26  
**This document:** consolidated implementation evidence for the authorized bounded weight-metal silver DEV package, including the correction of independent review [`6513481498`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6513481498), the residual correction of independent review [`6513746650`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6513746650), and the R3b/R4b correction of independent review [`6514230939`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514230939). Independent bounded DEV acceptance is recorded in section 15. This document is **not** product acceptance and **not** a merge/production authorization.  
**Independent implementation review of engineering `63ee521…`:** [`6513481498`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6513481498) — **E2-F — NOT ACCEPTED — PENDING CONSOLIDATED CORRECTION AND INDEPENDENT DEV SCOPE REVIEW.** Historical findings R1–R4 remain recorded; they are not erased.  
**Independent residual review of engineering `3b307d8…`:** [`6513746650`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6513746650) — **E2-F — RESIDUAL INDEPENDENT DEV REVIEW — NOT ACCEPTED.** Historical residual findings R1a–R4a remain recorded; they are not erased.  
**Independent final review of residual engineering `f283552…`:** [`6514230939`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514230939) — **E2-F — NOT ACCEPTED — TWO NARROW MATERIAL RESIDUAL REGRESSIONS.** R1a–R4a were credited. Remaining findings R3b and R4b are recorded below; they are not erased.  
**Independent E2-F corrected-scope acceptance:** Draft [#226](https://github.com/sepehrraeisi/ZAR/pull/226) review [`6494417062`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6494417062) — **E2-F — CORRECTED SCOPE ACCEPTED — IMPLEMENTATION NOT AUTHORIZED UNTIL EXPLICIT OWNER POLICY AND IMPLEMENTATION APPROVAL.**  
**Previous scope correction review:** [`6494155394`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6494155394) — **SCOPE CORRECTION REQUIRED — IMPLEMENTATION NOT AUTHORIZED.**  
**Explicit owner policy approval and implementation authorization:** relayed in the 2026-12-24 owner mission. Owner statement: «سیاست پیشنهادی حسابداری نقره را تأیید می‌کنم و مجوز پیاده‌سازی یکپارچه E2-F در دامنه محدود DEV را صادر می‌کنم.» This supersedes the previous implementation-not-authorized hold exclusively for the approved bounded DEV scope.  
**Authoritative implementation contract:** `docs/stabilization/E2F-SILVER-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-24.md`  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **SLV-01**, **SLV-02**, **SLV-03**.  
**Coordination / preservation:** **ACC-03/12/13/14/15/16/17**, **ACC-22/23/24**, **TX-01…09**, **RPT-09**, **CAP-05**, **PRD-03/04/07/09**, **MIX-01**.  
**Remain product-incomplete / open:** **SLV-01** stays DESIGN; this package does **not** claim SLV-01 completion. **SLV-02** remains PARTIAL. **SLV-03** remains PLANNED. **TX-14** remains PLANNED. **COIN-01** stays DESIGN; **COIN-02** PARTIAL; **COIN-03** PLANNED; **COIN-04** BASELINE. **FX-01/02/03** remain PARTIAL. **FX-04 / ACC-20/21** remain open. **RPT-14**, **GATE-05** product, **GATE-06**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

**Bounded implementation label:** **weight-metal silver**. Silver bullion posting and manufactured-silver piece identity remain **deferred**. Product industry name remains silver; deferral is not deletion of SLV requirements.

---

## 1. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Accepted E2-E engineering (preserved) | `4b2bcef3108148a343bb6df824fc38e30b49b675` — tree `1ca79bc5e7116959e1a168952a6ef681570a79ff`; review `6494046172` |
| Uncorrected E2-F reviewed documentation HEAD | `3a025f815f8dcb4e9f2e641fcb9b04a07d08db4f` — review `6494155394`; **not** the accepted scope |
| Corrected-scope recording SHA | `6bad93bed3d847acae73afe1671325633c7ba258` |
| Accepted corrected-scope pointer / implementation base | `79e8bb6bcad3a2286e95a89fa8f3ae1d851bfaa4` |
| Independent corrected-scope acceptance | [`6494417062`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6494417062) |
| Requirements registry blob | `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` |
| Original implementation engineering SHA (reviewed, NOT ACCEPTED) | `63ee52125886b389ddfd4fdf4927251de28ca027` |
| Original implementation engineering tree | `f529c556438cabc9e734bb5a72727efb972e256b` |
| Original implementation evidence documentation SHA | `8c5427a0f35bf0657918fe87d56c78237172c9ea` — docs-only vs engineering `63ee521…`; not a recursive CI pin |
| Original reviewed documentation pointer | `fc077d60b7cc7fbf27f91deba27ed713089a5792` |
| Independent implementation review | [`6513481498`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6513481498) — **NOT ACCEPTED** |
| Corrected engineering SHA | `3b307d8542b2b0a88ad481c35b6cc738dce992b3` |
| Corrected engineering tree | `c423d31adc998ff373c40beea24166391950108f` |
| Implementation branch | `feature/e2f-silver-fivepath-integration` — stacked on `feature/e2e-coin-fivepath-integration` @ `79e8bb6…` |
| Draft implementation PR | [#228](https://github.com/sepehrraeisi/ZAR/pull/228) — **Draft/unmerged** |
| Original CI pin (do not merge; preserved) | Draft [#229](https://github.com/sepehrraeisi/ZAR/pull/229) @ original engineering SHA `63ee521…`, base `feature/e2c2-exact-weight-quotation` |
| Corrected CI pin (do not merge; preserved) | Draft [#230](https://github.com/sepehrraeisi/ZAR/pull/230) @ exact corrected engineering SHA `3b307d8…`, base `feature/e2c2-exact-weight-quotation` |
| Correction evidence documentation SHA | `e7f2d15903d8445e4a288fd01560408721ac787c` — docs-only vs corrected engineering `3b307d8…`; not a recursive CI pin |
| Residual-reviewed documentation pointer | `293d194e06ca0a41ec293751f9237e7dad566456` — independently reviewed `6513746650`; docs-only; not a recursive CI pin |
| Residual independent review | [`6513746650`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6513746650) — **NOT ACCEPTED** |
| Residual-corrected engineering SHA | `f2835521e5d21671ff1384d9e6c11172f7de2738` |
| Residual-corrected engineering tree | `7f4a2ae52d0fc806a72d6441e0749fdae0a23621` |
| Residual CI pin (do not merge; preserved) | Draft [#231](https://github.com/sepehrraeisi/ZAR/pull/231) @ exact residual engineering SHA `f283552…`, base `feature/e2c2-exact-weight-quotation` |
| Residual evidence documentation SHA | `8d7daaacf453865b5592eebdc692539424c7a3ff` — docs-only vs residual engineering `f283552…`; not a recursive CI pin |
| Final-reviewed documentation pointer | `2269f73751c69c7cbae07e1cd02db637b189cee8` — independently reviewed `6514230939`; docs-only; not a recursive CI pin |
| Final independent review of residual engineering | [`6514230939`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514230939) — **NOT ACCEPTED** |
| R3b/R4b-corrected engineering SHA | `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260` |
| R3b/R4b-corrected engineering tree | `81e83dc0160eb7bd14bcef11d139ae94a6dce24f` |
| R3b/R4b CI pin (do not merge) | Draft [#232](https://github.com/sepehrraeisi/ZAR/pull/232) @ exact R3b/R4b engineering SHA `fd3ca02…`, base `feature/e2c2-exact-weight-quotation` |
| R3b/R4b evidence documentation SHA | `6a7614438f99613ab3bb1b437b3f3aa1c60b1231` — docs-only vs R3b/R4b engineering `fd3ca02…`; not a recursive CI pin |
| Preserved E2-E Draft | [#226](https://github.com/sepehrraeisi/ZAR/pull/226) remains Draft at `79e8bb6…` |
| Preserved E2-E CI pin | [#227](https://github.com/sepehrraeisi/ZAR/pull/227) remains at `4b2bcef…` |
| Preserved E2-D Draft / pin | [#224](https://github.com/sepehrraeisi/ZAR/pull/224) at `ab19e22…`; [#225](https://github.com/sepehrraeisi/ZAR/pull/225) at `ae37d91…` |
| Preserved C5 Draft / pin | [#221](https://github.com/sepehrraeisi/ZAR/pull/221) at `f54b76c…`; [#223](https://github.com/sepehrraeisi/ZAR/pull/223) at `90d9698…` |
| Preserved C4 Draft | [#212](https://github.com/sepehrraeisi/ZAR/pull/212) at `050035d…` |

Workflows were not modified. Stacked Draft #228 does not trigger Phase A2 / Supply Chain; original exact-SHA check evidence is Draft #229; corrected exact-SHA check evidence is Draft #230; residual exact-SHA check evidence is Draft #231; R3b/R4b exact-SHA check evidence is Draft #232. Documentation-only tips are not claimed as recursive five-check pins. No merge, force-push, or production.

**Not:** product acceptance, commercial compliance, specialist accountant approval, merge, production, silver bullion, manufactured silver, wage, official valuation, statutory P&L, historical `1400` repair, RPT-14 pages, or GATE-06 design acceptance.

---

## 2. Owner-approved bounded DEV policy

| Policy | Approved decision | Implementation |
| --- | --- | --- |
| Supported silver type | Weight-metal silver | `silver:<fineness>` only |
| Canonical identity | `silver:<fineness>` | `silver:925` ≠ `silver:999` ≠ gold/coin/FX |
| Cost method | Moving weighted average | Existing exact WAC machinery, per fineness pool |
| Cost-pool isolation | Independent pool per exact silver identity and fineness | No cross-fineness contamination |
| Primary quantity unit | Gram | ExactDecimal grams |
| Mithqal | `1 mithqal = 4.6083 g` | `2 mithqal = 9.2166 g`; converted once |
| Fineness prefill | Visible `925` prefill permitted | Confirmed Quick Add shows `925` |
| Fineness confirmation | Explicit user confirmation required before posting | `silverFinenessConfirmed`; unconfirmed default rejected |
| Inventory account | Dedicated silver inventory role, account `1410` | `inventorySilver` → `acct-1410` |
| Sales account | Silver sales account `4200` | Existing `acct-4200` mapping preserved |
| Sale returns | Restore original allocated carrying cost | Original-cost correction writer; not current WAC |
| Market valuation | Display only | Book carrying unchanged by quote |
| Realized margin | Managerial, not statutory | Official valuation remains unavailable |
| Monetary unit | Integer TOMAN | ACC-12 preserved |
| Historical silver on `1400` | Preserve; unresolved carrying remains held | Hold; no silent `1410` credit |

Unauthorized: silver bullion, manufactured silver, wage accounting, official valuation, NRV, statutory margin, historical carrying migration, removal of the zero-cost return hold.

---

## 3. Implementation boundary and reused canonical components

One ledger, one writer, one `ZarReportingEngine`, one WAC engine. SQLite remains the local financial authority. PocketBase remains the authenticated server counterpart.

Reused:

- E2-A industry eligibility and mixed-workspace isolation.
- E2-C5 lifecycle, native obligations, and recovery.
- E2-D identity isolation, exact quotation, and expected-cost protection.
- E2-E dedicated inventory mapping, historical carrying containment, five-path read models, and HTTP recovery.
- E1 ledger, journal, inventory, costing, settlement, and correction contracts.

Changed source files on engineering `63ee521…`:

- `lib/domain/accounting/zar_accounting_types.dart`
- `lib/domain/accounting/zar_account_role_map.dart`
- `lib/domain/accounting/zar_default_coa.dart`
- `lib/domain/accounting/zar_inventory_accounting.dart`
- `lib/domain/accounting/zar_accounting_ledger_store.dart`
- `lib/domain/accounting/zar_post_accounting_event.dart`
- `lib/domain/accounting/zar_correction_posting.dart`
- `lib/domain/accounting/reporting/zar_reporting_engine.dart`
- `lib/domain/accounting/reporting/zar_manufactured_reports.dart`
- `lib/domain/accounting/zar_asset_posting_validation.dart`
- `lib/domain/accounting/zar_quick_add_canonical_bridge.dart`
- `lib/domain/industry/zar_feature_registry.dart`
- `lib/data/local/zar_persistent_accounting_repository_impl.dart`
- `lib/data/local/zar_accounting_sqlite_io.dart`
- `lib/data/pocketbase/zar_cloud_offline_repository.dart`
- `lib/application/accounting/zar_financial_commands.dart`
- `lib/application/accounting/zar_application_accounting.dart`
- `lib/application/accounting/zar_silver_five_path_queries.dart` (new)
- `lib/application/accounting/zar_silver_production_consumers.dart` (new)
- `lib/application/accounting/zar_silver_quick_add_submission.dart` (new)
- `lib/app_core.dart`
- `lib/features/editors/confirmed_quick_add_sheet.dart`
- `lib/features/inventory/cashbox_screen.dart`
- `lib/features/reports/financial_reports_hub_screen.dart`
- `lib/repository_phase_a2_app_v2.dart`
- `server/pb_hooks/zar_accounting.js`
- `server/pb_hooks/zar_accounting_corrections.js`
- `test/accounting/zar_e1_core_c4_reporting_integrity_test.dart`
- `test/accounting/zar_e2f_silver_five_path_integration_test.dart` (new)
- `test/accounting/zar_e2f_silver_http_recovery_test.dart` (new)

`ZarFeatureRegistry.silver` is marked `ready` for bounded DEV eligibility. `silverTradePerformance` remains undeveloped. Product SLV statuses are not promoted.

Factory `ZarAssetIdentity.silver()` still defaults omitted fineness to `925` for visible UI prefill. Posting identity requires structural valid fineness. Command/UI posting requires `silverFinenessConfirmed == true`. Missing or unknown fineness is rejected. Server rejects missing silver `assetIdentityKey` rather than falling back to gold.

---

## 4. Dedicated silver inventory and historical containment

New silver inventory posts use `inventorySilver` / `1410`. Gold remains on `1400`. Coin remains on `1420`. New silver sales credit `4200`.

Existing `1410` rows without a role are hydrated with `inventorySilver` without rewriting journals.

Historical silver journals already posted to `1400` stay immutable. `historicalSilverCarryingOnGoldUnproven()` detects that mixed carrying. Affected receipt, opening, sale, return, restore, and sync paths fail closed or mark carrying unavailable. Historical reports map remaining silver GL to `1400` so the accepted C4 combined control remains `30,000,000`. Current valuation still discloses identity carrying from cost layers. As-of historical silver carrying is unavailable. Manufactured-gold `1400` reconciliation fail-closes when historical silver is mixed on `1400`.

The C4 historical fixture is reconstructed by remapping live `1410` lines onto `1400` after posting; assertion numbers are unchanged: gold carrying `10,000,000`, silver carrying `20,000,000`, combined GL `30,000,000`.

A fresh mixed workspace after dedicated mapping proves gold GL `1400` `10,000,000` and silver GL `1410` `20,000,000` separately.

A historical hold does not block an unrelated gold purchase agreement.

---

## 5. Numerical oracles — independent expected versus observed Dart

Opening cash is **1,000,000,000** TOMAN unless a row states otherwise. Expected values are the independently accepted scope literals, not implementation outputs.

| Oracle | Independent expected | Observed Dart | Result |
| --- | --- | --- | --- |
| E2F-T01 identity | `silver:925` **10g**; `silver:999` **5g**; `gold:750` **10g**; `currency:USD` **100**; silver GL `1410` **16,000,000**; gold GL `1400` **10,000,000** | Same | PASS |
| E2F mithqal | **2** mithqal `silver:925` → **9.2166 g** | Same | PASS |
| E2F-T02 agreement | Buy **100g** `silver:925` for **5,000,000**; owned **0**; cash **1,000,000,000**; carrying **0**; AP **0**; executory **5,000,000**; remaining receive **100g** | Same | PASS |
| E2F-T02 unpaid partial | Receive **40g** unpaid; owned **40g**; cash **1,000,000,000**; carrying **2,000,000**; AP **2,000,000**; executory **3,000,000**; remaining receive **60g**; AP + executory **5,000,000** | Same | PASS |
| E2F-T02 funded partial | Pay **2,000,000**; AP **0**; executory **3,000,000**; remaining receive **60g**; carrying **2,000,000**; cash **998,000,000** | Same | PASS |
| E2F-T02 partial receipt | Receive **40g** and pay **2,000,000**; owned **40g**; cash **998,000,000**; carrying **2,000,000**; AP **0**; executory **3,000,000**; remaining receive **60g** | Same | PASS |
| E2F-T02 full | Owned **100g**; cash **995,000,000**; carrying **5,000,000**; AP **0**; executory **0** | Same | PASS |
| E2F-T03 sale | Remaining **60g**; carrying **3,000,000**; revenue **2,400,000**; COGS **2,000,000**; managerial margin **400,000**; AR **2,400,000** | Same | PASS |
| E2F partial collection | Collect **1,000,000**; AR **1,400,000**; revenue/COGS unchanged; silver still **60g** | Same | PASS |
| E2F-T04 WAC | Pool **200g** / **12,000,000**; sell **40g** for **3,000,000**; COGS **2,400,000**; remaining **160g** / **9,600,000**; margin **600,000**; first-lot COGS **2,000,000** is not the result | Same; first-lot comparison fails as required | PASS |
| E2F-T05 | Cash opening **100,000,000**; owned **60g**; cash **97,400,000**; carrying **3,000,000**; allocated cost **2,000,000**; margin **400,000**; `silver:999` **10g** / **900,000** unchanged | Same | PASS |
| Book vs market | Remaining **60g** / carrying **3,000,000**; quote **60,000**/g → market **3,600,000**; book remains **3,000,000**; journal count unchanged | Same | PASS |
| SQLite reopen after T05 | Silver **60g**; cash **97,400,000**; carrying **3,000,000** | Same | PASS |
| E2F-T06 original-cost partial return | After T04 plus **40g** for **3,200,000**: pool **200g** / **12,800,000**. Return **20g** restores **1,200,000** not **1,280,000**; reverse **1,500,000**; owned **220g**; carrying **14,000,000**; net revenue **1,500,000**; net COGS **1,200,000**; margin **300,000** | Same | PASS |
| E2F-T07 original-cost full return | Restore **2,400,000** not **2,560,000**; owned **240g**; carrying **15,200,000**; net revenue/COGS/margin **0** | Same | PASS |
| E2F-T08 full depletion | Remaining **0 / 0**; COGS **5,000,000**; margin **1,000,000** | Same | PASS |
| E2F-T09 WAC residual depletion | Remaining **0 / 0**; COGS **9,600,000**; revenue **12,000,000**; margin **2,400,000** | Same | PASS |
| E2F-T10 purchase return | Owned **60g**; carrying **3,000,000**; reverse carrying/consideration **2,000,000**; sales revenue/COGS/margin **0** | Same | PASS |
| E2F-T11 documented zero | COGS **0**; margin **2,400,000**; `cogs:validZero`; zero-cost original-cost return held | Same | PASS |
| E2F-T11 missing cost | Managerial figures unavailable; margin `null`; not GP 0 | Same | PASS |
| Fresh `1400`/`1410` split | Gold GL **10,000,000**; silver GL **20,000,000** | Same | PASS |
| Historical C4 witness | Gold carrying **10,000,000**; silver carrying **20,000,000**; historical combined GL **30,000,000**; reports incomplete | Same | PASS |
| Historical hold | Agreement may remain executory; receipt and opening blocked; unrelated gold continues | Same | PASS |
| Native receipt | Remaining **60g**, then **0**; Toman payment against native silver obligation rejected | Same | PASS |
| Transfer | Entity total and carrying unchanged; **70g** / **30g** locations | Same | PASS |
| Disable | New silver purchase denied; existing open receive of **2g** remains completable | Same | PASS |

PocketBase HTTP T05 observed: owned **60g**; carrying **3,000,000**; `acct-1410` net **3,000,000**; `acct-1400` debit/credit **0**; allocated COGS **2,000,000**; managerial margin **400,000**; server `silver:925` movement sum **60**; payload fingerprints match.

---

## 6. Five actual product paths, Person, permissions, Simple/Professional

`test/accounting/zar_e2f_silver_five_path_integration_test.dart`: **12 PASS** (11 tests + 1 widget).

Production submission uses `ZarSilverQuickAddSubmission` wrapping `postQuickAdd` with explicit confirmed fineness, gram quantities, and exact agreed integer Toman. Home, Cashbox, Person, and Reports consume `ZarSilverProductionConsumers` over one ledger.

Observed five-path Quick Add T05-equivalent:

- Home owned **60g**
- Cashbox location owned **60g**
- Reports carrying **3,000,000**
- Person overlay available
- Confirmed reports hide pending figures until acknowledgement
- Simple and Professional modes keep the same owned quantity, carrying, and rendered report text
- Restricted reader: `capitalVisible` false; managerial margin and silver carrying `null`; rendered report does not contain `3000000`
- Foreign workspace read: unavailable
- Unconfirmed `925` posting rejected
- Missing fineness rejected
- `sbullion:1` rejected
- Backup restore preserves remaining `silver:999` **10g**

Standalone silver workspaces and mixed gold+silver+FX workspaces are both exercised. Presentation differences do not change financial truth. Professional UI redesign is not claimed.

---

## 7. Real HTTP recovery, concurrency, and Dart/PocketBase parity

Disposable PocketBase HTTP suite `test/accounting/zar_e2f_silver_http_recovery_test.dart`: **6 PASS**. Actual HTTP against disposable PocketBase, not mocked transport. Binary: local `ZAR_POCKETBASE`.

| Witness | Observed |
| --- | --- |
| T05 HTTP drain / remap / replay | Native silver obligation ids remapped; fingerprints match; movement sum **60**; carrying **3,000,000**; `1410` **3,000,000**; `1400` **0**; second drain and identical lifecycle replay add **0** server events |
| H2 checkpoints | Distinct pre-snapshot / post-snapshot / post-committed fingerprints; reopen restores lifecycle; final replay **0** |
| Interrupted acknowledgement | Lost ack recovers without duplicate silver effects |
| Lost acknowledgement after depleted sale | Depleted inventory **0 / 0**; replay adds **0**; one `dep-sd` event |
| Concurrent same-pool receipt vs expected COGS | Client precheck succeeds; authorized concurrent `silver:925` receipt commits remaining **200**; stale sale POST is rejected; `atom-sd` is absent from server events; local sale event and carrying preserved; independent `silver:999` sale continues |
| Cost-only snapshot corruption | Quantity unchanged, carrying altered to **1**; snapshot apply rejected; durable financial identity unchanged; lifecycle figures preserved |

Pending silver cost layers are reconciled onto restored server layers before durable silver inventory/GL validation, analogous to the accepted coin reconcile. Validators were not weakened. Replay of an already-paid silver lifecycle reuses the recognized payable even if that payable is already closed.

Dart/PocketBase: new silver posts map to `inventory_silver` / `acct-1410`; missing silver identity no longer falls back to gold; expected-COGS covers cost-consuming silver sales; mithqal conversion is applied once.

---

## 8. Negative and security witnesses

PASS:

- Cross-fineness / independent `999` pool
- Silver/gold identity isolation
- Unconfirmed `925` default
- Missing fineness
- Disabled silver new trade
- Foreign-workspace financial read
- Unauthorized structured/rendered carrying and margin
- New silver posting uses `1410`, not `1400`
- Historical `1400` return/receipt hold; no silent `1410` credit
- Silver bullion identity `sbullion:1` rejected
- Missing cost not treated as legitimate zero margin
- Incorrect first-lot WAC comparison
- Current-WAC restore comparison on original-cost returns
- Simple/Professional numerical parity
- Stale expected-cost HTTP posting
- Duplicate financial effects after replay
- Atomic rejection of cost-only corrupted recovery
- Zero or negative grams rejected
- Toman settlement against a native silver obligation rejected

Security gates were not weakened. No credentials were committed. Disposable test environments only.

---

## 9. Regression and exact-SHA verification

### Local, on engineering `63ee52125886b389ddfd4fdf4927251de28ca027`

| Suite | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | exit 0; infos only |
| Focused E2-F five-path + existing silver tests + C4 + E2-E coin five-path + E2-D FX five-path | **101 PASS** |
| E2-F HTTP recovery | **6 PASS** |
| C2 / E2-A / E2-E HTTP / E2-D HTTP / E2-C5 F9 HTTP regression batch | **55 PASS** |
| Full Flutter | **1178 PASS / 2 SKIP** |

Accepted E2-E baseline was **1160 PASS / 2 SKIP**. The additional **18 PASS** results are E2-F five-path **12** plus HTTP **6**.

### Failed / skip — reported separately

| Run | Classification |
| --- | --- |
| First E2-F HTTP recovery run | **FAIL** — agreement-ack snapshot remap left pending local silver movements with empty server cost layers. Fixed by `_reconcilePendingSilverCostLayers`. Later HTTP suite **6 PASS**. |
| T05 HTTP replay after that fix | **FAIL** — helper required an open recognized payable after an already-paid lifecycle. Fixed by matching the accepted coin closed-AP fallback. |
| C4 as-of historical silver carrying | **FAIL** — incomplete flag skipped as-of unavailability. Fixed so as-of historical silver carrying is unavailable while current identity carrying remains disclosed. |
| T06/T07 original sale consideration | **FAIL** — revenue scan omitted `acct-4200`. Fixed in Dart and PocketBase correction writers. |
| Historical hold confirmed recon | **FAIL** — pending openings left confirmed GL at 0. Fixed by acknowledging before confirmed recon. |
| Reports overlay widget | **FAIL** — overlay off-screen in ListView. Fixed with `scrollUntilVisible`. |
| Live disposable PB snapshot import | **SKIP** (`ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE`) — **not PASS** |
| Live v11 backup drain | **SKIP** (`ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`) — **not PASS** |
| Policy-blocked | none claimed as PASS |
| Live-lab unavailable tests | not claimed executed |

Neither existing SKIP is PASS.

### Exact-SHA CI on Draft #229 @ `63ee52125886b389ddfd4fdf4927251de28ca027`

| Check | Result | Check-run ID | Link |
| --- | --- | --- | --- |
| GitGuardian Security Checks | SUCCESS | `159389833187` | https://github.com/sepehrraeisi/ZAR/runs/159389833187 |
| flutter-checks | SUCCESS | `159389786215` | https://github.com/sepehrraeisi/ZAR/actions/runs/51571111689/job/159389786215 |
| pocketbase-authorization | SUCCESS | `159389785669` | https://github.com/sepehrraeisi/ZAR/actions/runs/51571111689/job/159389785669 |
| secrets-scan | SUCCESS | `159389786285` | https://github.com/sepehrraeisi/ZAR/actions/runs/51571111630/job/159389786285 |
| dependency-sbom | SUCCESS | `159389785676` | https://github.com/sepehrraeisi/ZAR/actions/runs/51571111630/job/159389785676 |

Phase A2 workflow: https://github.com/sepehrraeisi/ZAR/actions/runs/51571111689  
Supply Chain workflow: https://github.com/sepehrraeisi/ZAR/actions/runs/51571111630  

GitGuardian NEUTRAL, skipped, pending, or failed is not SUCCESS. Documentation-only tips are not claimed as recursive five-check pins.

---

## 10. Requirement Coverage Matrix (product statuses unchanged)

| ID | Product / InitialStatus preserved | Bounded DEV evidence this package | Not claimed |
| --- | --- | --- | --- |
| SLV-01 | DESIGN | Weight-metal five-path harness on the canonical ledger | Product five-path shops; bullion; manufactured silver; SLV-01 completion |
| SLV-02 | PARTIAL | `silver:<fineness>` isolation; gram and approved mithqal conversion; native obligations; dedicated `1410` | Wage; bullion unit; manufactured-silver identity |
| SLV-03 | PLANNED | Quantity, historical carrying, market display, managerial margin | Official valuation / statutory P&L |
| TX-14 | PLANNED | unchanged | Wage implementation |
| ACC-03/12/13/14/15/16/17 | preserved | Integer Toman; identity isolation; original-cost returns; residual; approved silver mithqal application | Historical WAC recomputation; policy rewrite |
| ACC-22/23/24 | preserved | Five-path consumers; confirmed vs operational; cutoff | Product report pages / RPT-14 |
| COIN-01/02/03/04 | preserved | E2-E regressions preserved | Coin product completion |
| FX-01/02/03 | PARTIAL | E2-D regressions preserved | FX product completion |
| FX-04 / ACC-20/21 | open / POLICY | unchanged | Policy closure |
| GATE-06 / E3 | open | unchanged | Design approval / shared PB industry config |

---

## 11. Preserved baselines, remaining limitations, next authorized action

- E2-E remains **ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY** at `4b2bcef…`. Do not reopen without a concrete regression.
- E2-D / E2-C5 / isolated C4 / B5 / C5 recovery remain preserved.
- Optional transport COGS precondition remains a guarded DEV offline path, now extended to cost-consuming silver sales; not universal production server enforcement.
- Bullion, manufactured silver, wage, official valuation, NRV, statutory margin, historical `1400` repair, TX-14, TX-16, FX-04, ACC-20/21, F16, C4 commercial activation, E2-G, E2-H, E3, GATE-06, RPT-14, professional UI redesign, and Rial migration remain out of scope.
- Historical silver carrying on `1400` is not silently migrated.
- Zero-cost original-cost silver sale returns remain held.
- Live backup drain SKIP is not PASS. Live disposable PB snapshot import SKIP is not PASS.
- Draft [#228](https://github.com/sepehrraeisi/ZAR/pull/228), original CI pin Draft [#229](https://github.com/sepehrraeisi/ZAR/pull/229), corrected CI pin Draft [#230](https://github.com/sepehrraeisi/ZAR/pull/230), residual CI pin Draft [#231](https://github.com/sepehrraeisi/ZAR/pull/231), and R3b/R4b CI pin Draft [#232](https://github.com/sepehrraeisi/ZAR/pull/232) remain Draft/unmerged.
- Continuity: E2-G corrected scope was later independently accepted (`6514581153`). Owner-authorized E2-G implementation is recorded separately and is not accepted by this E2-F evidence.

**STOP: E2-E — ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY.**  
**STOP: E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**STOP: E2-G DESIGN/SCOPE — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**STOP: E2-G IMPLEMENTATION — OWNER-AUTHORIZED IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**

---

## 12. Consolidated correction of independent review 6513481498

This section records the owner-authorized correction of review `6513481498`. Accepted silver policy is unchanged. Original engineering `63ee521…` remains historically **NOT ACCEPTED**. Corrected engineering SHA `3b307d8542b2b0a88ad481c35b6cc738dce992b3` / tree `c423d31adc998ff373c40beea24166391950108f` is **NOT ACCEPTED** pending independent DEV scope review.

### R1 — Authoritative historical 1400 hold

PocketBase now enforces the historical silver-on-1400 hold inside the write transaction before durable inventory effects. `zarAccountingAssertNewSilverInventoryAllowed` is called from opening inventory, owned delivery, and correction return writers. Full silver identity `silver:<fineness>` and gram/mithqal units are required. Historical journals remain immutable. No migration, reclassification, or repair. The accepted C4 combined-control witness is preserved. Fresh gold `1400` / silver `1410` separation is preserved. Unrelated gold and FX posts continue. The hold is not an integrity-validation bypass.

Disposable-lab inject kind `historicalSilverCarryingOnGold` remaps committed silver `1410` journal lines onto `1400` without becoming a production repair path. HTTP witnesses compare complete server financial identity before and after each denied opening, malformed identity, unsupported unit, purchase receipt, sale delivery, purchase return, and sale return. Agreement remains executory.

### R2 — Independent fineness carrying integrity

SQLite snapshot/restore validation reconstructs carrying for each silver identity from immutable journal allocation provenance. Aggregate `1410` reconciliation remains necessary and is not sufficient. Offsetting `silver:925` / `silver:999` carrying edits that conserve quantity and aggregate `1410` fail closed. Historical `1400` plus fresh `1410` still proves per identity. Missing, duplicated, or negative carrying evidence fails closed. Documented zero remains distinct from missing cost. Sale-return zero-cost hold is unchanged. Canonical WAC is retained. Rejected snapshots leave durable financial identity unchanged. Offset corruption is also exercised through real HTTP sync freeze.

### R3 — Real production submission and input integrity

The production shell now posts silver buy/sell and native settlement through `ZarSilverQuickAddSubmission`, the same contract used by tests. Explicit confirmation is bound to the exact fineness being posted and is cleared when the selected or custom fineness changes. Fractional silver Toman fail-closes. Agreed integer Toman remains authoritative versus rounded preview. Mithqal conversion `1 mithqal = 4.6083 g` is preserved.

### R4 — Product and recovery witnesses

Correction tests execute the canonical submission contract against Home, Cashbox, Person, and Reports consumers, including rendered widgets and restricted readers. E2F-T05 oracle remains opening cash **100,000,000**; remaining **60g**; cash **97,400,000**; carrying **3,000,000**; COGS **2,000,000**; managerial margin **400,000**. Operational and confirmed scopes are asserted separately. Simple/Professional financial figures are compared across quantity, carrying, COGS, margin, revenue, AR/AP, executory, and silver GL. Cross-fineness and silver/gold incorrect fulfillment are attempted and leave financial state unchanged. HTTP concurrency compares complete financial identities. H2 checkpoints assert inject occurrence and stage-specific durable state rather than generated-id inequality alone. Lost-ack depleted sale replay remains **0g / 0**. Malformed and cost-only corruption freeze through snapshot apply and real sync.

### Local verification on corrected engineering `3b307d8542b2b0a88ad481c35b6cc738dce992b3`

| Suite | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | exit 0; 29 infos |
| Focused E2-F correction + five-path + existing silver tests + C4 | **59 PASS** |
| E2-E coin five-path + E2-D FX five-path | **52 PASS** |
| E2-F HTTP recovery | **8 PASS** |
| C2 / E2-A / E2-E HTTP / E2-D HTTP / E2-C5 F9 HTTP regression batch | **55 PASS** |
| Full Flutter | **1189 PASS / 2 SKIP** |

The two SKIPs remain live disposable PB snapshot import (`ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE`) and live v11 backup drain (`ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`). Neither SKIP is PASS.

Failed intermediate runs during this correction, later closed:

| Run | Classification |
| --- | --- |
| First full E2-F HTTP suite after R1–R4 source edits | **FAIL** 6 PASS / 2 FAIL — H2 event-count inequality and historical snapshot JSON key-order comparison. Later suite **8 PASS**. |
| Widget tap warning on fractional-Toman confirmation | warning only; suite later **PASS** |

### Exact-SHA CI on Draft #230 @ `3b307d8542b2b0a88ad481c35b6cc738dce992b3`

| Check | Result | Check-run ID | Link |
| --- | --- | --- | --- |
| GitGuardian Security Checks | SUCCESS | `160556087851` | https://github.com/sepehrraeisi/ZAR/runs/160556087851 |
| flutter-checks | SUCCESS | `160556088733` | https://github.com/sepehrraeisi/ZAR/actions/runs/51929830885/job/160556088733 |
| pocketbase-authorization | SUCCESS | `160556088989` | https://github.com/sepehrraeisi/ZAR/actions/runs/51929830885/job/160556088989 |
| secrets-scan | SUCCESS | `160556088714` | https://github.com/sepehrraeisi/ZAR/actions/runs/51929830869/job/160556088714 |
| dependency-sbom | SUCCESS | `160556088451` | https://github.com/sepehrraeisi/ZAR/actions/runs/51929830869/job/160556088451 |

Phase A2 workflow: https://github.com/sepehrraeisi/ZAR/actions/runs/51929830885  
Supply Chain workflow: https://github.com/sepehrraeisi/ZAR/actions/runs/51929830869  

Workflows were not modified. Documentation-only tips are not claimed as recursive five-check pins. SLV-01 remains DESIGN; SLV-02 remains PARTIAL; SLV-03 remains PLANNED.

---

## 13. Residual correction of independent review 6513746650

This section records the narrow residual correction of review [`6513746650`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6513746650). Accepted silver policy is unchanged. Original engineering `63ee521…` remains historically **NOT ACCEPTED**. Corrected engineering `3b307d8542b2b0a88ad481c35b6cc738dce992b3` remains historically **NOT ACCEPTED**. Residual-corrected engineering SHA `f2835521e5d21671ff1384d9e6c11172f7de2738` / tree `7f4a2ae52d0fc806a72d6441e0749fdae0a23621` was then independently reviewed as **NOT ACCEPTED** by [`6514230939`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514230939). The residual correction itself remains recorded here.

Credited prior corrections remain preserved: transactional historical hold, per-fineness reconstruction, offsetting 925/999 rejection, shell adapter wiring, fineness reconfirmation, H2 stage assertions, lost-ack/depleted replay.

### R1a — Incomplete historical scan fail-closed

`zarAccountingHistoricalSilverOnGoldUnproven` now consumes a complete movements/journals scan. If `zarAccountingListCollection` returns `truncated: true`, or the disposable-lab truncation marker is set, new silver inventory posts fail closed. Unrelated gold and FX posts continue. Historical `1400` journals are not migrated or rewritten. The real 20,000-record cap remains the production incomplete-history boundary. The lab marker is disposable-only and is not a production repair path.

HTTP witness: marker-forced incomplete history rejects silver opening with the truncated-history denial and unchanged server financial identity; subsequent gold and FX openings succeed.

### R2a — Missing provenance is not documented zero

Present-but-null or empty `carryingCostToman` with remaining silver quantity fail-closes. Missing reconstructed inventory-journal provenance is not treated as proven zero through `BigInt.zero`. Positive owned quantity with a zero layer requires journal provenance. Legitimate documented-zero allocated COGS remains valid (T11: opening **1,000,000g** carrying **1**, sale **40g** for **2,400,000**, COGS **0**, margin **2,400,000**). Zero-cost original-cost return remains held. Canonical opening/acquisition still requires positive Toman; this package does not invent a zero-acquisition policy. The tiny-acquisition probe remains conditional and is not claimed as successful pending zero-cost replay.

### R3a — Exact confirmation amount and production callback

Silver confirmation displays exact fineness and the agreed amount being posted. Witness: preview **500,000**; explicit agreed **499,999**; confirmation **499,999**; persisted carrying **499,999**; cash **999,500,001** after buying **10g**. Invalid fractional agreed consideration fail-closes and does not fall back to preview. The widget test executes `ConfirmedQuickAddSheet` through `ZarSilverQuickAddSubmission.submitPostedTrade` and durable persistence. Unsupported silver unit is rejected on a fresh eligible workspace with `native unit must be gram or mithqal` and unchanged durable identity.

### R4a — Concurrency, sync freeze, restricted rendering

Concurrency witness captures canonical server financial identity immediately after the concurrent same-pool receipt and before the stale sale POST. Observed:

1. Original client precheck saw remaining **100g**.
2. Concurrent receipt committed remaining **200g**.
3. Stale sale HTTP POST was sent.
4. `expectedCogsToman` on that POST was **2000000**.
5. Authoritative response contained `sale COGS precondition failed`.
6. Server financial identity immediately before and after the rejected POST was equal; `atom-sd` remained absent.
7. Local sale allocation/event identity was preserved.
8. Subsequent independent `silver:999` sale succeeded; `atom-sd` remained absent.

Real sync corruption tests fetch the corrupted snapshot first, assert the altered carrying, then assert degraded/error after pull and unchanged local durable identity. Restricted-reader rendered reports do not contain carrying **3000000** or margin **400000**.

### Local verification on residual engineering `f2835521e5d21671ff1384d9e6c11172f7de2738`

| Suite | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | exit 0; 29 infos |
| Focused E2-F correction + five-path | **22 PASS** |
| E2-F HTTP recovery | **10 PASS** |
| C4 reporting integrity + E2-E coin five-path + E2-D FX five-path | **82 PASS** |
| C2 / E2-A / E2-E HTTP / E2-D HTTP / E2-C5 F9 HTTP regression batch | **55 PASS** |
| Full Flutter | **1192 PASS / 2 SKIP** |

The two SKIPs remain live disposable PB snapshot import (`ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE`) and live v11 backup drain (`ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`). Neither SKIP is PASS.

Failed intermediate runs during this residual correction, later closed:

| Run | Classification |
| --- | --- |
| First full Flutter on residual working tree | **FAIL** 1191 PASS / 2 SKIP / 1 FAIL — Windows `PathAccessException` deleting `e2c2-q7-*` temp dir after C2 Q7 assertions. Isolated C2 Q7 rerun **PASS**. |
| Second full Flutter | **FAIL** 1191 PASS / 2 SKIP / 1 FAIL — C4 containment test timed out at 30s under suite load. Isolated C4 file **27 PASS**. |
| Third full Flutter | **1192 PASS / 2 SKIP** |

### Exact-SHA CI on Draft #231 @ `f2835521e5d21671ff1384d9e6c11172f7de2738`

| Check | Result | Check-run ID | Link |
| --- | --- | --- | --- |
| GitGuardian Security Checks | SUCCESS | `160589229093` | https://github.com/sepehrraeisi/ZAR/runs/160589229093 |
| flutter-checks | SUCCESS | `160589212293` | https://github.com/sepehrraeisi/ZAR/actions/runs/51940338015/job/160589212293 |
| pocketbase-authorization | SUCCESS | `160589212538` | https://github.com/sepehrraeisi/ZAR/actions/runs/51940338015/job/160589212538 |
| secrets-scan | SUCCESS | `160589212359` | https://github.com/sepehrraeisi/ZAR/actions/runs/51940338049/job/160589212359 |
| dependency-sbom | SUCCESS | `160589212423` | https://github.com/sepehrraeisi/ZAR/actions/runs/51940338049/job/160589212423 |

Phase A2 workflow: https://github.com/sepehrraeisi/ZAR/actions/runs/51940338015  
Supply Chain workflow: https://github.com/sepehrraeisi/ZAR/actions/runs/51940338049  

Original Draft #229 and corrected Draft #230 remain unchanged and unmerged. Residual evidence documentation SHA `8d7daaacf453865b5592eebdc692539424c7a3ff` is recorded by the subsequent documentation pointer commit. Do not self-accept E2-F. Do not start E2-G.

---

## 14. R3b/R4b correction of independent review 6514230939

This section records the narrow regression correction of review [`6514230939`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514230939). Accepted silver policy is unchanged. Original engineering `63ee521…` remains historically **NOT ACCEPTED**. Corrected engineering `3b307d8542b2b0a88ad481c35b6cc738dce992b3` remains historically **NOT ACCEPTED**. Residual-corrected engineering `f2835521e5d21671ff1384d9e6c11172f7de2738` / tree `7f4a2ae52d0fc806a72d6441e0749fdae0a23621` is historically **NOT ACCEPTED**. R3b/R4b-corrected engineering SHA `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260` / tree `81e83dc0160eb7bd14bcef11d139ae94a6dce24f` is **NOT ACCEPTED** pending independent review of R3b/R4b.

Review `6514230939` credited R1a complete scan, R2a null/empty carrying and missing GL provenance, R3a exact agreed whole-Toman confirmation, R4a concurrency identity/COGS/rejection/allocation/independent-999, exact CI, requirement continuity, and handoff evidence. Historical findings are preserved.

### R3b — Native silver settlement confirmation

Silver confirmation no longer calls `normalizeDecimal` on an empty posted consideration for native receipt/delivery. Trade confirmation still displays and posts the exact agreed whole-Toman amount. Native receipt/delivery without optional valuation displays person, quantity, unit, and confirmed fineness, and does not fabricate a zero Toman amount or substitute Toman for native silver obligations. Optional valuation remains optional and is not expanded.

Widget-to-canonical witnesses execute `ConfirmedQuickAddSheet` through `ZarSilverQuickAddSubmission.submitNativeSettlement` / `submitPostedTrade`:

1. Native silver receipt without valuation: identity `silver:925`; owned `0` → `40`; remaining receive `100` → `60`; confirmation contains no `تومان`.
2. Native silver delivery without valuation: owned `100` → `60`; remaining deliver `40` → `0`; confirmation contains no `تومان`.
3. Unconfirmed native receipt is rejected with `عیار نقره پیش‌پر شده باید پیش از ثبت صریحاً تأیید شود.` and leaves obligation/inventory unchanged.
4. Agreed `499999` overrides preview `500000`; persisted carrying `499999`; cash `999500001`.
5. Fractional `499999.5` is rejected without durable financial effects.

### R4b — Isolate HTTP evidence capture

`debugCaptureAccountingPosts` is false by default. Ordinary runtime retains no financial POST payload or error. Capture, when explicitly enabled, stores a paired request body and actual outcome. POST behavior, error handling, and accounting semantics are unchanged.

HTTP witnesses:

1. Ordinary drain after cash contribution retains empty captures and cash remains `1000000000`.
2. Opted-in concurrency evidence still proves stale silver sale POST `expectedCogsToman = 2000000`.
3. Authoritative response contains `sale COGS precondition failed`.
4. Complete server financial identity remains unchanged across rejection; `atom-sd` remains absent.
5. Local sale allocation/event identity is preserved.
6. Independent `silver:999` sale continues successfully.

H2, lost-ack, corruption-freeze, truncation hold, and recovery evidence remain preserved.

### Local verification on R3b/R4b engineering `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260`

| Suite | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` | exit 0; 29 infos |
| Focused E2-F correction | **12 PASS** |
| E2-F five-path + C4 + E2-E coin five-path + E2-D FX five-path | **94 PASS** |
| E2-F HTTP recovery | **11 PASS** |
| C2 / E2-A / E2-E HTTP / E2-D HTTP / E2-C5 F9 HTTP regression batch | **55 PASS** |
| Full Flutter | **1195 PASS / 2 SKIP** |

The two SKIPs remain live disposable PB snapshot import (`ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE`) and live v11 backup drain (`ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`). Neither SKIP is PASS.

Failed intermediate runs during this correction, later closed:

| Run | Classification |
| --- | --- |
| First R3b widget suite | **FAIL** 2 FAIL — native settlement sheet lacked a Material ancestor for `SwitchListTile`, and delivery used default `cashbox-main` while fixtures posted inventory to `main`. Later focused correction **12 PASS**. |

### Exact-SHA CI on Draft #232 @ `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260`

| Check | Result | Check-run ID | Link |
| --- | --- | --- | --- |
| GitGuardian Security Checks | SUCCESS | `160611741198` | https://github.com/sepehrraeisi/ZAR/runs/160611741198 |
| flutter-checks | SUCCESS | `160611746761` | https://github.com/sepehrraeisi/ZAR/actions/runs/51947527092/job/160611746761 |
| pocketbase-authorization | SUCCESS | `160611747080` | https://github.com/sepehrraeisi/ZAR/actions/runs/51947527092/job/160611747080 |
| secrets-scan | SUCCESS | `160611747515` | https://github.com/sepehrraeisi/ZAR/actions/runs/51947527151/job/160611747515 |
| dependency-sbom | SUCCESS | `160611746993` | https://github.com/sepehrraeisi/ZAR/actions/runs/51947527151/job/160611746993 |

Phase A2 workflow: https://github.com/sepehrraeisi/ZAR/actions/runs/51947527092  
Supply Chain workflow: https://github.com/sepehrraeisi/ZAR/actions/runs/51947527151  

Original Draft #229, corrected Draft #230, and residual Draft #231 remain unchanged and unmerged. R3b/R4b evidence documentation SHA `6a7614438f99613ab3bb1b437b3f3aa1c60b1231` is recorded by the subsequent documentation pointer commit. Independent acceptance is recorded in section 15.

**STOP: E2-E — ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY.**  
**STOP: E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**STOP: E2-G DESIGN/SCOPE — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**STOP: E2-G IMPLEMENTATION — OWNER-AUTHORIZED IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**

---

## 15. Independent bounded DEV acceptance 6514459116

Independent review [`6514459116`](https://github.com/sepehrraeisi/ZAR/pull/228#pullrequestreview-6514459116) accepted E2-F as **ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY**.

- Accepted engineering SHA: `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260`
- Engineering tree: `81e83dc0160eb7bd14bcef11d139ae94a6dce24f`
- Reviewed evidence SHA: `6a7614438f99613ab3bb1b437b3f3aa1c60b1231`
- Reviewed pointer: `d0eab4dcba332e8fa8440732d666ed95e2053c22`
- R3b CLOSED. R4b CLOSED.
- Historical reviews `6513481498`, `6513746650` and `6514230939` remain **NOT ACCEPTED** for their original engineering snapshots.
- CI pins Draft #229 / #230 / #231 / #232 remain unchanged and unmerged.
- Five exact-SHA checks SUCCESS on Draft #232: GitGuardian `160611741198`; flutter-checks `160611746761`; pocketbase-authorization `160611747080`; secrets-scan `160611747515`; dependency-sbom `160611746993`.
- SLV-01 remains DESIGN; SLV-02 remains PARTIAL; SLV-03 remains PLANNED.
- This is bounded DEV acceptance, not product completion, merge approval, production readiness, or accounting-policy expansion.
- Formal documentation-only closure recording SHA `42f1ab26979c2c22509f0487a56d6202e47293c2` is recorded by the subsequent documentation pointer commit.
- E2-G corrected-scope recording SHA `2ed2d050913ddded367de0c930230541d4a95d47` is a later docs-only correction after independent review `6514524062`. E2-F engineering remains frozen.

**STOP: E2-E — ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY.**  
**STOP: E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.**  
**STOP: E2-G DESIGN/SCOPE — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.**  
**STOP: E2-G IMPLEMENTATION — OWNER-AUTHORIZED IMPLEMENTATION — NOT ACCEPTED — PENDING INDEPENDENT DEV SCOPE REVIEW.**
