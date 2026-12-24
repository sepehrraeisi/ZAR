# E2-E — Coin-Only Five-Path Integration (DEV)

**Package status:** **E2-E — ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY.**  
**Date:** 2026-12-23 implementation; 2026-12-24 independent-review, residual correction, security-gate recording, and independent bounded DEV acceptance.  
**This document:** consolidated implementation, correction, and acceptance evidence for the authorized bounded coin-only DEV package. Bounded DEV acceptance is **not** product acceptance and **not** a merge/production authorization.  
**Independent E2-E bounded DEV acceptance:** Draft [#226](https://github.com/sepehrraeisi/ZAR/pull/226) review [`6494046172`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6494046172) on engineering `4b2bcef3108148a343bb6df824fc38e30b49b675`, tree `1ca79bc5e7116959e1a168952a6ef681570a79ff`, and documentation pointer `ecc1b2c4faec5311c17ca5dd6767d84084a5226e` — **E2-E — ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY.** No technical findings were reopened.  
**Independent E2-E scope acceptance:** Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) review [`6478883934`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6478883934) — **E2-E SCOPE ACCEPTED — PENDING OWNER POLICY AND IMPLEMENTATION AUTHORIZATION**.  
**Explicit owner policy approval and implementation authorization:** Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) review [`6478921154`](https://github.com/sepehrraeisi/ZAR/pull/224#pullrequestreview-6478921154). Owner statement relayed: «سیاست تأیید می‌شود و مجوز پیاده‌سازی صادر است.» Assistant-relayed; not a direct owner-authored GitHub statement.  
**Independent DEV implementation review:** Draft [#226](https://github.com/sepehrraeisi/ZAR/pull/226) review [`6481012845`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6481012845) on engineering `f90b05e014111b50fb3b4894e99aa71eb8f4779f` and documentation pointer `d3e6d01674c04bffd3a2881430054725a8e0446d` — **NOT ACCEPTED**. Corrections R1–R3 are recorded here.  
**Independent residual DEV review:** Draft [#226](https://github.com/sepehrraeisi/ZAR/pull/226) review [`6487052532`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6487052532) on engineering `566b307bca8c996540d4150425e2c56778d316ca` and documentation pointer `60d752405ca7b0193f0f392c031d8b7f5902de77` — **NOT ACCEPTED**. Residual catalog, margin and security-gate corrections are recorded here. Independent security-gate hold review [`6487896532`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6487896532) left technical findings closed and required exact-SHA GitGuardian SUCCESS before acceptance.
**Authoritative implementation contract:** `docs/stabilization/E2E-COIN-BULLION-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-23.md`  
**ECC:** FALLBACK.

**Primary Requirement IDs:** **COIN-01**, **COIN-02**, **COIN-03**, **COIN-04**.  
**Coordination / preservation:** **ACC-03/12/13/15/16/17**, **ACC-22/23/24**, **TX-01…09**, **RPT-09**, **CAP-05**, **PRD-03/04/07/09**, **MIX-01**.  
**Remain product-incomplete / open:** **COIN-01** stays DESIGN; this package does **not** claim COIN-01 completion. **COIN-02** remains PARTIAL, including the still-open valid bullion unit. **COIN-03** remains PLANNED. **COIN-04** remains BASELINE for backup child-line roundtrip; live-path QA is recorded as bounded DEV evidence only. **FX-01/02/03** remain PARTIAL. **FX-04 / ACC-20/21** remain open. **RPT-14**, **GATE-05** product, **GATE-06**, **E3**.  
**153 Requirement IDs / InitialStatus:** unchanged (`REQUIREMENTS.csv` blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`).

**Bounded implementation label:** **coin-only**. Bullion posting is **deferred**. Product industry name remains coins and bars; deferral is not deletion of COIN requirements.

---

## 1. Exact baselines and ancestry

| Role | Exact SHA / ref |
| --- | --- |
| Approved scope recording | `9e046d029fd574ad933ab758e86ad41fcfe73350` |
| Approved documentation HEAD / implementation base | `ab19e22f791bdc6f29976b50dd79b1adda916c2f` |
| Accepted E2-D engineering (preserved) | `ae37d91f5bcee749f3a7c71a1f3ae2b321e23896` — review `6478409523` |
| Accepted E2-C5 engineering (preserved) | `90d969819c337b46c73c089e4b69aecdf557d84b` |
| Requirements registry blob | `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f` |
| Reviewed engineering SHA (review `6481012845`) | `f90b05e014111b50fb3b4894e99aa71eb8f4779f` — **NOT ACCEPTED** |
| Reviewed documentation pointer | `d3e6d01674c04bffd3a2881430054725a8e0446d` |
| Prior evidence documentation SHA | `a128cc86af933c4232ff17620f94b2cd3eb49fef` |
| Residual-reviewed engineering SHA (review `6487052532`) | `566b307bca8c996540d4150425e2c56778d316ca` — **NOT ACCEPTED** |
| Residual-reviewed documentation pointer | `60d752405ca7b0193f0f392c031d8b7f5902de77` |
| Prior correction evidence documentation SHA | `fe4d35003c56a07f75d0118cfb5ef6ea4ebf4d16` — docs-only vs engineering `566b307…`; not a recursive CI pin |
| Residual correction / accepted engineering SHA | `4b2bcef3108148a343bb6df824fc38e30b49b675` — **ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY** |
| Reviewed engineering tree | `1ca79bc5e7116959e1a168952a6ef681570a79ff` |
| Residual correction evidence documentation SHA | `47255645a0a7e60a4cb48ceffe56935b4202e8d3` — docs-only; not a recursive CI pin |
| Reviewed documentation pointer at acceptance | `ecc1b2c4faec5311c17ca5dd6767d84084a5226e` — docs-only vs residual engineering; not a recursive CI pin |
| Independent acceptance review | [`6494046172`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6494046172) |
| E2-E closure / E2-F scope recording SHA | `82f7b9918a5e163ca55979f2438a56c9f75ebab8` — docs-only vs reviewed pointer `ecc1b2c…`; not a recursive CI pin |
| Intermediate correction SHA | `12056a9768f40c0a772b3f56dd240b8c7434067f` — GitGuardian incident `44083566`; superseded; not the current engineering pin |
| Implementation branch | `feature/e2e-coin-fivepath-integration` — stacked on `feature/e2d-fx-fivepath-integration` @ `ab19e22…` |
| Draft implementation PR | [#226](https://github.com/sepehrraeisi/ZAR/pull/226) — **Draft/unmerged** |
| CI pin (do not merge) | Draft [#227](https://github.com/sepehrraeisi/ZAR/pull/227) @ exact residual correction engineering SHA `4b2bcef…`, base `feature/e2c2-exact-weight-quotation` |
| Preserved E2-D Draft | [#224](https://github.com/sepehrraeisi/ZAR/pull/224) remains Draft at `ab19e22…` |
| Preserved E2-D CI pin | [#225](https://github.com/sepehrraeisi/ZAR/pull/225) remains at `ae37d91…` |
| Preserved C5 Draft / pin | [#221](https://github.com/sepehrraeisi/ZAR/pull/221) at `f54b76c…`; [#223](https://github.com/sepehrraeisi/ZAR/pull/223) at `90d9698…` |
| Preserved C4 Draft | [#212](https://github.com/sepehrraeisi/ZAR/pull/212) at `050035d…` |

Workflows were not modified. Stacked Draft #226 does not trigger Phase A2 / Supply Chain; exact-SHA check evidence is Draft #227. Documentation-only tips are not claimed as recursive five-check pins. No merge, force-push, or production. E2-F implementation is not authorized.

**Not:** product acceptance, commercial compliance, specialist accountant approval, merge, production, bullion, formal valuation, statutory P&L, coin-to-gold, RPT-14 pages, or GATE-06 design acceptance.

---

## 2. Implementation summary

E2-E integrates the five catalogued-coin paths on the existing canonical accounting engine:

1. Dashboard  
2. Cashbox / inventory  
3. Purchase  
4. Sale  
5. Reports  

`ZarCoinFivePathQueries` is a read model over the one ledger, native coin cost pools, obligations, directional quotes, and `ZarReportingEngine`. It is not a second ledger, reporting engine, cost calculator, or competing writer. Existing home, cashbox, Quick Add, person, and reports hub remain a functional harness. Display conversion, market quotes, bubble, and rounded display unit prices post zero accounting events.

Approved owner DEV policy used without reinterpretation:

- Moving weighted average per economically distinct fungible catalogued coin identity.
- Positive integer piece counts only.
- Half, quarter, Emami, Bahar-old and other denominations are separate identities.
- Weight and fineness are catalog metadata, not posted gold quantities.
- Dedicated `inventoryCoin` mapped to account `1420`. New coin inventory postings do not use `1400`.
- Coin revenue account `4300`.
- Realized managerial margin only.
- Official valuation and statutory FX/coin accounting policies remain open.
- Integer Toman remains the monetary authority.

Reuse:

- Canonical commands and writer (`ZarFinancialCommands`, `ZarCanonicalLiveWriter`)
- General ledger and chart of accounts
- Exact-decimal / integer-Toman machinery
- Moving weighted average cost engine
- Obligation lifecycle (`postDelivery` for native coin receipt/delivery)
- Reporting engine
- SQLite transaction authority
- PocketBase synchronization and C5 F9 / E2-D recovery and atomic expected-COGS machinery

Native coin trade obligations settle on the same `coin:<catalogId>` identity through `postDelivery`. Toman collection and payable payment remain Toman-only. Agreement creates executory obligations, not premature inventory or recognized AP/AR. Partial delivery recognizes only the allocated portion.

When accounting foundation is on, the production shell uses `_saveCanonicalCoinQuickAdd`. Legacy `_saveCoinQuickAdd` remains only when foundation is off. Operational child lines remain catalog/backup evidence and do not create competing canonical financial effects.

`ZarFeatureRegistry.coinsBars` is **ready** for this bounded DEV trading path. `coinInventoryCost` remains undeveloped. This is not COIN-01 completion and not product UI acceptance. Professional UI was not redesigned.

Historical coin journals on `1400` stay immutable. Unproven historical coin carrying on gold blocks new coin inventory posting and marks carrying unavailable. Existing 1420 rows without role are hydrated via `ensureInventoryCoinRole()` without rewriting journals.

Preserved from the reviewed package: T15/T21/T22 discriminatory original-cost oracles, dedicated `inventoryCoin` role, accepted HTTP recovery improvements, and atomic expected-COGS protection.

---

## 3. Independent review corrections R1–R3

Review [`6481012845`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6481012845) required only R1–R3. No new policy, second reporting engine, or other-industry reopen.

### R1 — Authoritative coin catalog and replay

`zarAccountingAssertCoinCatalog` no longer swallows lookup errors or scans a global first-500 page. PocketBase lists `zar_coin_types` by `workspace = {:ws}` and fail-closes on missing, unavailable, unknown, or ambiguous catalog authority. Exact identity is resolved inside the authoritative workspace. New trades reject archive/disable, gram-based Parsian, and incomplete fixed-piece Parsian metadata. Existing-obligation fulfilment after archive/disable remains allowed. Exact already-committed replay is resolved before fresh-trade eligibility rejection; changed-payload replay conflicts.

Dart production commands use `ZarLiveCoinCatalogAuthority` over current workspace types, not an optional or stale caller snapshot. Null catalog is fail-closed. Only `ZarIsolatedHistoricalC2CoinCatalogCompatibility` may skip catalog lookup for explicitly isolated historical C2 fixtures. Shell catalog authority is live relative to asynchronous `_coinLinesBoundToWorkspace`. Isolated C2 fixture compatibility is preserved without a general missing-catalog bypass.

Executable Dart witnesses: unknown and foreign-workspace identities; empty and unavailable catalog; identical catalog IDs in separate workspaces; live catalog mutation; incomplete and gram-based Parsian; archive then exact replay, changed payload, and existing-obligation completion. Rejected operations leave durable financial state unchanged.

Actual HTTP witnesses: empty catalog, unknown identity, foreign-workspace identity via a second public-signup workspace, incomplete/gram Parsian, archive then new-trade reject, exact replay after archive, and changed-payload conflict. PocketBase CAS record IDs are globally unique, so identical catalog IDs in two workspaces are witnessed on Dart memory authority; HTTP witnesses workspace isolation and foreign identity instead of duplicate CAS ids.

### R2 — Managerial coin margin and reporting

`_coinManagerialMargin` now follows canonical event lineage and existing journal roles. Only coin sale deliveries and coin sale returns affect coin revenue/COGS/margin. Unrelated gold and FX sale returns are ignored. Purchase-return inventory credits are not classified as sales COGS. Proven zero allocated cost is marked `cogs:validZero` and distinguished from missing cost evidence. Missing or ambiguous lineage is unavailable/incomplete, not a definitive financial result. Historical cutoff and confirmed/operational scope remain in force.

Toman AP/AR and executory obligations are labelled workspace/person-wide mixed-industry. Rendered person balances keep direction and economic kind. An undirected market quote is not presented as both a directional buy and sell quote. Sensitive financial permission gates remain. No bubble benchmark or official valuation policy was invented. E2-D reporting approach is reused; there is no second reporting engine.

### R3 — Actual production integration and settlement replay

T12/T13 now pumps the actual `ZarExperienceModeToggle` and `FinancialReportsHubScreen` and switches Simple/Professional modes with identical canonical figures. Production Quick Add uses shared `ZarCoinQuickAddSubmission` and `ZarCoinProductionOpsPersistence` for actual buy, sale, and native coin receipt, exact agreed consideration, and atomic operational child-line persistence. Home, Cashbox, Person and Reports consumers compare explicit scope. Coin-only UI does not expose irrelevant gold fields.

Native settlement resolves already-committed `$root:delivery` before requiring an open obligation. Exact replay after complete fulfilment adds zero durable effects. Changed-payload replay conflicts. Fresh overdelivery remains rejected. Wrong coin identity cannot fulfil an existing obligation. Existing obligation completion remains valid after archive/disable.

---

## 3b. Residual catalog, margin and security-gate corrections

Review [`6487052532`](https://github.com/sepehrraeisi/ZAR/pull/226#pullrequestreview-6487052532) required residual catalog metadata validation, a C2-only unattached-catalog exception, managerial-margin reversal/zero-cost/missing-lineage holds, and GitGuardian incident `44083566` classification. R1–R3 accepted-in-tree behavior was not reopened. No new architecture, return policy, or other-industry change.

### Residual catalog validation

Dart `requireCatalogForNewTrade` fail-closes a null catalog. Only `ZarIsolatedHistoricalC2CoinCatalogCompatibility` may skip catalog lookup, and the historical C2 harness attaches that authority explicitly. Production commands continue to attach `ZarLiveCoinCatalogAuthority`.

Parsian weight must parse as an exact positive decimal. Parsian fineness must satisfy the existing `normalizeGoldFineness` rule. PocketBase `zarAccountingAssertCoinCatalog` applies the same trade-time rejection for malformed, negative, zero or unsupported metadata. Weight and fineness remain catalog metadata and are not posted as gold quantities.

Focused Dart and actual HTTP witnesses reject those invalid rows with zero durable financial events. A valid Parsian `1.000` / `750` still posts. Workspace isolation, archive lifecycle and exact replay from R1 remain in force.

### Residual managerial margin

Canonical `_journalOnlyReversalAllowed` permits journal-only reversal only for independent manual journals. Reversal of a coin sale return is therefore not a supported correction. The residual witness proves that rejection: the reversal is denied, durable events stay unchanged, and managerial margin remains the supported original-cost return figure **10,000,000**. The reader also fail-closes if such a reverse of a sale return appears, rather than applying sale-return effects with the default `saleReturn=false` sign.

Proven zero allocated sale cost remains `cogs:validZero` and distinguishable from missing cost evidence. Existing Dart and PocketBase correction writers still reject `originalCost <= 0`. Zero-cost original-cost returns remain a documented bounded hold; no new return policy was invented.

A known coin sale with missing movements or missing journals no longer disappears from managerial reporting. Margin becomes unavailable rather than silently omitting the sale. T05, T15, T21, T22, mixed-industry isolation, historical cutoff and confirmed/operational semantics remain preserved.

### Security gate

GitGuardian incident `44083566` was later classified by the owner as **Ignored — Test credential**. Latest exact-SHA GitGuardian check `159315928631` is SUCCESS. Historical FAIL checks remain historical. History rewrite, scanner disable and blanket ignore of unrelated incidents were not used. Independent acceptance review `6494046172` verified all five exact-SHA checks SUCCESS.

---

## 4. Five actual functional paths

Production consumers and shell wiring:

| Path | Consumer / writer | Observed bounded DEV evidence |
| --- | --- | --- |
| Dashboard | `ZarCoinProductionConsumers.home` on `repository_phase_a2_app_v2.dart` | Per-identity owned counts; coin-only profile hides melted-gold fineness/wage copy |
| Cashbox / inventory | `ZarCoinProductionConsumers.cashbox` plus `cashbox_screen.dart` overlay | Location quantity distinguished from workspace carrying |
| Purchase | `ZarCoinQuickAddSubmission` → `ZarFinancialCommands` / canonical writer | Single catalog identity per financial post; integer quantity |
| Sale | Same canonical sale/delivery path; cost-consuming sales carry expected COGS | Identity-specific WAC; oversell/insufficient cashbox inventory rejected |
| Reports | `ZarCoinProductionConsumers.reports` on reports hub | Confirmed scope; missing provisional/historical evidence is unavailable, not a definitive zero |
| Person (ACC-22) | `ZarCoinProductionConsumers.person` | Canonical person coin obligations; direction and economic kind preserved; mixed-industry Toman labelled |

Simple and Professional modes read the same canonical figures. Widget presence is not the capability proof; executable harness tests use production submission and consumer paths.

---

## 5. T01–T22 expected versus observed

Independent literals from the approved scope. Observed values are from `test/accounting/zar_e2e_coin_five_path_integration_test.dart` (**24 PASS**), including T14 backup restore, the historical-1400 witness, R1 catalog/replay, R2 managerial-margin lineage, and residual catalog/margin holds.

| Oracle | Expected | Observed | Result |
| --- | --- | --- | --- |
| T01 identity | Emami **10**; Bahar-old **4**; gold **10 g**; USD **100**; half distinct **0** | Same four independent quantities; 1420 carrying **680,000,000**; gold GL **400,000,000** | PASS |
| T02 purchase agreement | Owned **0**; receive **10**; executory Toman **500,000,000**; recognized AP **0**; cash unchanged | Same | PASS |
| T03 funded purchase | Opening cash **2,000,000,000**; owned **10**; carrying **500,000,000**; ending cash **1,500,000,000** | Same; cashbox TOMAN quantity | PASS |
| T04 partial receipt | Owned **4**; remaining receive **6**; carrying **200,000,000**; recognized AP **200,000,000**; remaining executory **300,000,000** | Same; executory + AP = agreed **500,000,000** | PASS |
| T05 sale | Owned **6**; carrying **300,000,000**; COGS **200,000,000**; revenue **220,000,000**; AR **220,000,000**; margin **20,000,000** | Same | PASS |
| T06 partial collection | AR **120,000,000**; revenue/COGS unchanged; coin still **6** | Same | PASS |
| T07 native settlement | Remaining **6**, then **0**; Toman cannot fulfil coin | Same | PASS |
| T08 transfer | Entity count, carrying, person balances, profit unchanged | Same | PASS |
| T09 mixed isolation | FX pool unchanged by coin trades; coin pool unchanged by FX trades | Same | PASS |
| T10 book vs market | Book **300,000,000**; market display **330,000,000**; missing quote → market unavailable | Same; journals/COGS/profit unchanged; undirected quote is not treated as both buy and sell | PASS |
| T11 disable | Records/inventory/obligations preserved; new coin trading denied; existing obligation completable | Same | PASS |
| T12 ACC-22 | Home/Cashbox/Person/Report identical coin counts and Toman figures | Same after confirmation; mixed-industry Toman labelled | PASS |
| T13 modes | Simple and Professional identical canonical numbers | Actual `ZarExperienceModeToggle` switch; same consumers/figures | PASS |
| T14 COIN-04 | Backup restore of deal/settlement coin lines exact; live-path QA | Existing backup roundtrip **PASS**; live Quick Add child lines **emami / 2**; restore keeps `emami` / **2** / **50,000,000** | PASS |
| T15 discriminatory WAC | Pool **20 / 1,100,000,000**; COGS **220,000,000**; remaining **16 / 880,000,000**; margin **20,000,000**; FIFO **200,000,000** fails | Same | PASS |
| T16 original-cost partial return | Restore original allocated cost **100,000,000**; owned **8**; carrying **400,000,000**; net revenue/COGS/margin **110/100/10 million** | Same | PASS |
| T17 original-cost full return | Owned **10**; carrying **500,000,000**; net revenue/COGS/margin **0** | Same | PASS |
| T18 full depletion | Remaining **0 / 0**; COGS **500,000,000**; margin **50,000,000** | Same | PASS |
| T19 WAC residual depletion | Remaining **16** sold for explicit **960,000,000**; remaining **0 / 0**; cumulative allocated COGS **1,100,000,000** | Same | PASS |
| T20 funded partial payment | Recognized AP **0**; remaining executory **300,000,000**; remaining receive **6**; carrying **200,000,000**; ending cash **1,800,000,000** | Same | PASS |
| T21 discriminatory partial return | After intervening purchase: **20 / 1,280,000,000**; restore **110,000,000** not **128,000,000**; remaining **22 / 1,390,000,000** | Same | PASS |
| T22 discriminatory full return | Restore **220,000,000** not **256,000,000**; remaining **24 / 1,500,000,000**; original sale net revenue/COGS/margin **0** | Same | PASS |
| ACC-17 residual | Non-divisible integer carrying; first receive carrying **33,333,333**; final carrying **100,000,000** | Same | PASS |

Negatives PASS: fractional `1.5`, empty identity, unknown catalog id, gram-based Parsian, archived-as-new, oversell. Historical 1400 witness: after simulating immutable gold-inventory coin carrying, new coin delivery is blocked, 1400 balance stays **500,000,000**, 1420 stays **0**, reports/home carrying unavailable.

R2 witness: T05 figures remain revenue **220,000,000**, COGS **200,000,000**, margin **20,000,000** after unrelated gold and FX sale returns. Coin purchase return without a sale does not create fictitious sales COGS or managerial loss. Partial coin sale return restores original-cost allocation **110 / 100 / 10 million**. Proven zero allocated cost yields COGS **0** and margin **50,000,000**. Missing cost evidence is unavailable. Cutoff before the sale leaves margin **0**. Sensitive figures remain gated.

Residual catalog and margin witnesses: unattached Dart catalog is fail-closed except the explicitly isolated historical C2 compatibility authority. Parsian weight must be an exact positive decimal; fineness must satisfy the existing coin catalog `normalizeGoldFineness` rule in `[1, 1000]`. Malformed, negative, zero and unsupported metadata are rejected with zero durable events. Valid Parsian `1.000` / `750` still posts. Journal-only reversal of a coin sale return is canonically rejected; managerial figures stay at the supported original-cost return **10,000,000**. Zero-cost original-cost returns remain a bounded hold: the existing correction writer rejects `originalCost <= 0`, while the proven zero sale remains distinguishable from missing cost evidence. Missing sale movements or journals make managerial margin unavailable rather than omitting the known coin sale. Weight and fineness remain metadata only.

---

## 6. Real HTTP recovery, atomicity, and Dart/PocketBase parity

Disposable PocketBase HTTP suite `test/accounting/zar_e2e_coin_http_recovery_test.dart`: **8 PASS**. Actual HTTP, not mocked transport.

| Witness | Observed |
| --- | --- |
| Fresh coin purchase/sale drain | Owned Emami **6**; carrying **300,000,000**; 1420 net **300,000,000**; 1400 debit/credit **0**; managerial margin **20,000,000**; allocated COGS **200,000,000** |
| Native coin obligation remap | Local obligation ids remapped onto server ids; fingerprints match |
| Integer quantity parity | Server `coin:emami` movement deltas have no fractional component; summed quantity **6** |
| Exact replay | Second drain and identical lifecycle replay add **0** server events |
| Pre-snapshot / post-snapshot / post-committed checkpoints | Recoverable holds; reopen restores lifecycle |
| Interrupted POST / lost acknowledgement | Recovery without duplicate effects |
| Lost acknowledgement after depleted sale | Depleted inventory **0 / 0**; replay adds **0**; one `dep-sd` event |
| Concurrent same-pool receipt vs expected COGS | Server rejects mismatched allocation; local immutable event/carrying preserved; recoverable hold; independent Bahar-old pool continues |
| Corrupted carrying, unchanged quantity | Snapshot apply rejected; durable financial identity unchanged |
| Fractional persisted coin quantity | Snapshot apply and HTTP post rejected |
| Historical 1400 integrity | Fresh drain journals stay off 1400; no duplicate carrying |
| Legacy operational writer | Local operational deal/child-line insert plus drain does not add canonical server events |
| R1 catalog authority | Empty catalog, unknown identity, foreign-workspace identity, incomplete/gram Parsian rejected; archive then new-trade reject; exact replay after archive; changed-payload conflict |
| Residual Parsian metadata | Raw HTTP catalog rows with malformed/negative/zero weight or unsupported fineness rejected; valid Parsian agreement accepted; durable server events unchanged on rejection |

Dart/PocketBase integer quantity: Dart rejects `1.5` on `coin:*`; PocketBase rejects fractional persisted coin quantity. E1-C5 PocketBase: `pbMatched=34 sync=PASS`; corruption **13/13**. Hydration: `hydratedSnapshots=34 exactHydrationSemanticMatches=34`.

Pending coin cost layers are reconciled onto restored server layers before durable coin inventory/GL validation. Validators were not weakened.

---

## 7. Regression and exact-SHA CI

### Local, after E2-E residual correction engineering `4b2bcef3108148a343bb6df824fc38e30b49b675`

Reconfirmed on the residual engineering tree before this evidence record.

| Suite | Result |
| --- | --- |
| Focused E2-E five-path | **24 PASS** |
| E2-E HTTP recovery | **8 PASS** |
| COIN-04 backup roundtrip | **PASS** |
| E1-C2 / E1-C3 / E1-C5 Dart + COIN-04 backup | **60 PASS** |
| E1-C5 Dart / hydration | PASS, 34/34 hydrated |
| E1-C5 PB parity / corruption | PASS, 13/13; `pbMatched=34 sync=PASS` |
| E2-A industry + adaptive + C4 reporting | **60 PASS** |
| E2-B focused manufactured files | **102 PASS** |
| E2-C + E2-D Dart five-path / review, including C4 containment | **184 PASS** |
| E2-B/C/D HTTP including C5 F9 and E2-D atomic cost | **26 PASS** |
| B5 dart / semantic negatives / PB parity | PASS; `matched=13` |
| B5 sync lab with require markers | PASS, including period-lock HTTP |
| `flutter analyze --no-fatal-infos` | exit 0; **29 infos** |
| Full Flutter with `ZAR_C5_REQUIRE_SERVER_SNAPSHOT=1` and `ZAR_B5_REQUIRE_SYNC=1` | **1160 PASS / 2 SKIP** |
| Web release | SUCCESS (`Built build/web`) |

Accepted E2-D baseline was **1129 PASS / 1 SKIP**. Prior E2-E correction evidence was **1159 PASS / 1 SKIP**. Residual witnesses account for the additional PASS results on this SHA. The second SKIP is recorded separately below.

### Failed / timeout / skip — reported separately

| Run | Classification |
| --- | --- |
| Correction five-path first focused runs | **FAIL** then fixed: non-constant `BigInt.zero`; doubled COGS from adding both inventory credit and cogs debit; unknown-catalog assertion after cash seed; Parsian trading-asset boot. Later focused suite **23 PASS**. |
| First HTTP R1 foreign-workspace witness | **FAIL** — second bootstrap by the same user returned the same workspace. Fixed with a second public-signup user. Later HTTP suite **7 PASS**. |
| Intermediate engineering `12056a9…` GitGuardian | **FAIL** — Generic High Entropy Secret incident `44083566` on a disposable HTTP lab-secret source literal. HEAD `566b307…` assembles that lab secret at runtime. secrets-scan remains SUCCESS. |
| Exact-SHA GitGuardian on Draft #227 @ `566b307…` | **FAIL** — historical incident `44083566` on commit `12056a9…`. History rewrite / force-push is forbidden. This is **not PASS**. |
| First residual HTTP metadata run | **FAIL** — PocketBase fineness compare called an unbound math helper. Fixed by using `zarAcctMath.zarAcctCmpIntString`. Later HTTP suite **8 PASS**. |
| Exact-SHA GitGuardian on Draft #227 @ `4b2bcef…` before owner classification | **FAIL** — incident `44083566` was **Triggered**. History rewrite / force-push is forbidden. This historical FAIL is **not PASS**. |
| Owner GitGuardian classification of incident `44083566` | **Ignored — Test credential** on the owner dashboard screenshot. Independent review `6494046172` did not claim GitGuardian dashboard access. |
| Fresh exact-SHA GitGuardian after Draft #227 close/reopen | **SUCCESS** — check `159315928631`. Fallback A/B were not used. |
| Full gated Flutter | **1160 PASS / 2 SKIP**; no TIMEOUT on the residual reconfirmation |
| Live disposable PB snapshot import | **SKIP** (`ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE`) — **not PASS** |
| Live v11 backup drain | **SKIP** (`ZAR_LAB_EMAIL` / `ZAR_LAB_PASSWORD`) — **not PASS** |
| TIMEOUT | none recorded on the final local reconfirmation |

### Exact-SHA CI on Draft #227 @ `4b2bcef3108148a343bb6df824fc38e30b49b675`

Latest independently verified checks at acceptance review `6494046172`:

| Check | Result | Check-run ID |
| --- | --- | --- |
| GitGuardian Security Checks | SUCCESS | `159315928631` |
| flutter-checks | SUCCESS | `159315922540` |
| pocketbase-authorization | SUCCESS | `159315922832` |
| secrets-scan | SUCCESS | `159315922411` |
| dependency-sbom | SUCCESS | `159315923110` |

Historical checks remain historical and are not rewritten: GitGuardian FAIL `158983053770` / `158982987951`; later NEUTRAL “old checks cannot be re-run” is **not SUCCESS**. Four Actions checks on the residual SHA were already SUCCESS before the security-gate closure.

Public job logs were not claimed without authenticated log download; local gated Flutter remains **1160 PASS / 2 SKIP**. Independent review did not rerun those local tests. Skipped tests: live disposable PB snapshot import and live v11 backup drain. Neither SKIP is PASS. Analyze locally: 29 infos. Documentation-only tips are not claimed as recursive five-check pins. Timeouts: none on the exact-SHA CI jobs that completed.

All five exact-SHA checks were independently verified SUCCESS at acceptance. This is bounded DEV acceptance, not product acceptance.

### GitGuardian incident `44083566` — classification without credential values

| Item | Finding |
| --- | --- |
| Incident | `44083566` — workspace dashboard `https://dashboard.gitguardian.com/workspace/675065/incidents/44083566` |
| Detector | Generic High Entropy Secret |
| Status at independent acceptance | Owner screenshot: **Ignored — Test credential**. Independent review `6494046172` recorded that classification without claiming GitGuardian dashboard access. Latest exact-SHA GitGuardian check `159315928631` is SUCCESS. |
| Historical commit | `12056a9768f40c0a772b3f56dd240b8c7434067f` |
| File | `test/accounting/zar_e2e_coin_http_recovery_test.dart` |
| Classification | Disposable HTTP lab signup secret for a second isolated PocketBase user. Not a production, VPS, or reusable owner credential. |
| Scope | Loopback disposable PocketBase lab created for the HTTP recovery suite. Production `app.titangold.ir` was not used. |
| Remediation already in tree | Engineering `566b307…` assembles the lab secret at runtime. Residual HEAD no longer stores that lab secret as a source literal. |
| Environment | Each lab process and temp data directory is destroyed in test teardown. The isolated environment that could have accepted the historical lab secret is not a live reusable system. |
| Remaining exposure | The historical literal remains in public git history / PR scan. Force-push and history rewrite are forbidden. |
| Active reusable access | No production or reusable access was identified from this classification. |
| Authorized resolution | Owner classified the incident **Ignored — Test credential**. Blanket ignore of unrelated incidents, scanner disable, workflow weakening and history rewrite were not used. |
| Remaining history | The historical literal remains in public git history. Force-push is not authorized. |

---

## 8. Requirement Coverage Matrix (product statuses unchanged)

| ID | Product / InitialStatus preserved | Bounded DEV evidence this package | Not claimed |
| --- | --- | --- | --- |
| COIN-01 | DESIGN | Coin-only five-path harness on canonical ledger | Product five-path shops; bullion; COIN-01 completion |
| COIN-02 | PARTIAL | Integer catalogued coin identities; never mapped to gold/silver/currency; fail-closed workspace catalog | Valid bullion unit |
| COIN-03 | PLANNED | Per-identity WAC, realized managerial margin, informational market/bubble | Formal valuation / statutory P&L |
| COIN-04 | BASELINE | Backup child-line roundtrip preserved; live-path child-line QA | Product live-path completion |
| ACC-03/12/13/15/16/17 | preserved | Integer Toman; identity isolation; original-cost returns; residual | Open historical WAC policies |
| ACC-22/23/24 | preserved | Five-path consumers; confirmed vs operational; cutoff | Product report pages / RPT-14 |
| FX-01/02/03 | PARTIAL | E2-D regressions preserved | FX product completion |
| FX-04 / ACC-20/21 | open / POLICY | unchanged | Policy closure |
| GATE-06 / E3 | open | unchanged | Design approval / shared PB industry config |

---

## 9. Preserved baselines and remaining limitations

- E2-D remains **ACCEPTED — BOUNDED DEV SCOPE ONLY** at `ae37d91…`. Do not reopen without a concrete regression.
- E2-C5 / isolated C4 / B5 / C5 recovery remain preserved.
- Optional transport COGS precondition remains a guarded DEV offline path, now extended to cost-consuming coin sales; not universal production server enforcement.
- Bullion, gram-based Parsian, coin-to-gold, TX-16, FX fees, FX-to-FX, F16, C4 commercial activation, D6/D7/D8, E2-F implementation, E3, RPT-14, GATE-06, professional UI redesign, and Rial migration are out of scope.
- Historical 1400 coin carrying is not silently migrated.
- Live backup drain SKIP is not PASS. Live disposable PB snapshot import SKIP is not PASS.
- Independent acceptance review `6494046172` accepted the bounded coin-only DEV package. Prior reviews `6481012845`, `6487052532` and `6487896532` remain historical.
- Zero-cost original-cost coin sale returns remain unsupported under the existing correction-writer hold.
- Journal-only reversal of a coin sale return remains canonically rejected.
- COIN-01 remains DESIGN. COIN-02 remains PARTIAL. COIN-03 remains PLANNED. COIN-04 remains BASELINE. Integer Toman is preserved.
- Draft [#226](https://github.com/sepehrraeisi/ZAR/pull/226) and CI pin Draft [#227](https://github.com/sepehrraeisi/ZAR/pull/227) remain Draft/unmerged.
- E2-F corrected scope is pending independent review and owner authorization. Implementation is not authorized. Corrected-scope recording SHA `6bad93bed3d847acae73afe1671325633c7ba258`.

**STOP: E2-D — ACCEPTED — BOUNDED DEV SCOPE ONLY.**  
**STOP: E2-E — ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY.**  
**STOP: E2-F — CORRECTED SCOPE PENDING INDEPENDENT REVIEW AND OWNER AUTHORIZATION.**
