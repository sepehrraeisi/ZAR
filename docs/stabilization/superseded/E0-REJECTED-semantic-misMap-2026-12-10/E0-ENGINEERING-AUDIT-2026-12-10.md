# E0 Comprehensive Engineering Audit — Titan Gold

**Date:** 2026-12-10  
**Sequence authority:** `docs/product/TITAN-GOLD-ENGINEERING-FIRST-ADR.md`  
**Register:** 153 IDs in `TITAN-GOLD-REQUIREMENTS.csv` (unchanged; none ACCEPTED by this audit)  
**Implementation HEAD (CI fix):** `fe5e61b319d2a8bb24b56edcd4d828de0fbebc07`  
**Docs sync (Engineering-First + ECC):** `fbaf48e3f484760c5848d516711176cf32272baf` ← cherry-pick of `916d3f6e16a0eb8e8012fd775eba37aa2a7b373b` (#188)  
**Prior I1 evidence HEAD:** `3bb2e1bc68c170e21dee5885aad5f0007c0bafaf`  
**Draft PR:** [#189](https://github.com/sepehrraeisi/ZAR/pull/189) → base `feature/p6-ux-redesign`  
**P6-I1:** OPEN / NOT ACCEPTED · **GATE-06:** OPEN · **UX-01:** REJECTED visuals  

Companion artifacts:

- `E0-ENGINEERING-COVERAGE-MATRIX-2026-12-10.md` + `.csv` (all 153 rows)
- `E0-COVERAGE-REFINEMENT-NOTE-2026-12-10.md` (second-pass path map)
- `E0-ARCHITECTURE-DEEP-DIVE-2026-12-10.md` (path:line layering evidence)
- `E0-UNRESOLVED-BLOCKERS-2026-12-10.md`
- `E0-PRIORITIZED-BACKLOG-2026-12-10.md`
- `E0-E1-PROPOSED-SCOPE-2026-12-10.md`
- `E0-ECC-PILOT-REPORT-2026-12-10.md`
- `E0-CI-CORRECTION-EVIDENCE-2026-12-10.md`

---

## 1. Verdict

مهندسی foundation حسابداری، مسیر canonical writer، گزارش‌های P5، sync/CAS سرور و پوستهٔ آزمایشی P6-I1 **وجود دارند** اما عمدتاً پشت `ZAR_ACCOUNTING_FOUNDATION_LAB`، ناقص نسبت به پذیرش مالی، و بدون اثبات E2E بیومتریک/workspace هستند. جداسازی لایه‌ها در دامنهٔ accounting نسبتاً خوب است؛ ریسک اصلی **دوگانگی مسیر legacy operational UI در برابر canonical bridge** و **محاسبات مبلغ در ویجت‌های ویرایشگر** است. هیچ IDای ACCEPTED نیست. E1 بدون تأیید مالک شروع نشود.

---

## 2. Layer separation assessment

| Layer | Location | Assessment |
| --- | --- | --- |
| Presentation | `lib/features/**`, themes, home widgets, login | Lab Atelier UI; reads projectors/reports; must not own ledger truth |
| Application / use-case | `lib/application/**` (projectors, export, write coordinator, backup) | Present but uneven; many flows still orchestrated inside `repository_phase_a2_app_v2.dart` god-shell |
| Domain / accounting | `lib/domain/accounting/**` (`ZarCanonicalLiveWriter`, journals, COGS, reporting engine) | Strongest separation; lab-gated |
| Persistence | `lib/data/local/zar_accounting_sqlite*`, PocketBase client, `server/pb_hooks` | SQLite + PB CAS; hydrate fail-closed on incomplete journals |

### Good patterns (evidence)

- Reports hub constructs `ZarAccountingReports(store)` — display/export only (`financial_reports_hub_screen.dart`).
- Quick-add bridge: `zar_quick_add_canonical_bridge.dart` → `ZarCanonicalLiveWriter`.
- Server invariants: authz, hard-delete deny, transactional restore, write CAS (python suites).

### Violations / risks

1. **God-shell wiring:** `repository_phase_a2_app_v2.dart` mixes feature flags, live writer construction, UI routing, and profit projection (`periodProfit = reports.profitAndLoss().netProfit`) — application contract not isolated.
2. **Editor arithmetic in UI:** `confirmed_quick_add_sheet.dart`, `payment_allocation_sheet.dart`, `cashbox_screen.dart` parse/sum `wholeTomans` / `ZarExactDecimal` in widget state — risk of parallel pricing vs engine.
3. **Dual-path operations:** Legacy deal/settlement/cash domain codecs coexist with canonical accounting events; parity not proven for all TX-* IDs. Defaults keep `foundationEnabled=false` / legacy writers active.
4. **Readiness registry optimism:** `zar_feature_registry.dart` marks some report kinds `ready` while GATE-05 / industry engines remain open — checklist theater risk.
5. **Lab contamination:** Non-suffix package hydrate failure proves isolation discipline is mandatory.
6. **Domain→application inversion + UI netting/account-code folds:** see `E0-ARCHITECTURE-DEEP-DIVE-2026-12-10.md`.
7. **Client↔PB posting duplication** without continuous shared-fixture lockstep.
8. **Float margin %** in `zar_reporting_engine.dart` (`toDouble()` on money-derived ratio).

### Dependency concerns

- Flutter + PocketBase 0.40.4 pinned; CI SHA-pinned actions — preserve.
- `local_auth` / secure storage for biometric — E2E unproven.
- No ECC global install; Titan `AGENTS.md` + `.cursor/rules/titan-gold-product-sot.mdc` must stay authoritative.
- Unsafe to introduce second ledger or TypeScript ECC patterns into Dart domain.

---

## 3. Coverage summary (153)

From generated matrix histogram:

| Audit status | Count |
| --- | ---: |
| PARTIAL | 79 |
| PARTIAL_LAB | 58 |
| BLOCKED | 4 |
| GATE_OPEN | 4 |
| STUB | 3 |
| MISSING | 3 |
| DESIGN_OPEN | 1 |
| IMPLEMENTED_UNVERIFIED | 1 |

Package skew: **E1≈52**, E2≈34, E3≈25, D≈17, E4≈15 — confirms engineering-first sequencing.

---

## 4. Financial correctness priorities

| Risk | IDs (examples) | Why |
| --- | --- | --- |
| Period lock dual / incomplete replay | ACC-19 (refined) | Ops vs accounting periods; not a full binding gate |
| COGS/WAC lab-only | ACC-15/16 | Engine tests ≠ live prod writer |
| Valuation / FX / recognition policy | ACC-20/21, FX-04 | Accountant DECISION / package R |
| Confirmed vs provisional | ACC-14, MLT/GLD conditional | P&L contamination |
| Bank/POS/check | TX-17/18 (refined MISSING/DESIGN) | Must not recognize as cash early |
| Report/ledger parity | RPT-*, GATE-05 | Official reports safeguards |
| Incomplete journal hydrate | ACC-02 + sqlite hydrate | Fail-closed OK; upgrade story incomplete |
| Dart↔PB engine drift | ACC-01 + `zar_accounting.js` | Need shared fixtures (E1-E) |

---

## 5. Security / integrity priorities

| Risk | IDs | Why |
| --- | --- | --- |
| Biometric + session lease unproven E2E | UX-16, SYS-13/16 | Widget tests ≠ device auth |
| Workspace resolve 404 | SYS-01/13 | Blocks real unlock chain |
| Secrets/CI coverage gap (stacked PR) | SYS-15 | Fixed in `fe5e61b` — verify Actions |
| Encryption / restore reauth | SYS-05/06 | Evidence exists historically; re-verify in E3 |
| No destructive cleanup of corrupt local DB | — | Retained intentionally |

---

## 6. Supplementary specs cross-reference

| Document | Audit use |
| --- | --- |
| MASTER-HANDOFF | Scope, six industries, gates |
| REQUIREMENTS.csv | 153 IDs |
| IRAN-MARKET-UX-RESEARCH | Terminology — D/E4; not design acceptance |
| AUTH-AND-EXPERIENCE-MODES | Simple/Pro + auth — E3/E4 |
| P6-IMPLEMENTATION-GATE-AND-PERSONALIZATION | I1 lab limits; I1 NOT ACCEPTED |
| ENGINEERING-FIRST-ADR | Sequence E0→E5→D→R |
| ECC-CURSOR-WORKFLOW | Pilot rules |
| AGENTS.md + titan-gold-product-sot.mdc | Hard rules preserved |

---

## 7. What E0 does **not** claim

- No P6-I1 acceptance.
- No E1 start.
- No visual redesign expansion / P6-I2/I3.
- No merge, production, force-push, accounting-engine rewrite.
- No fabricated CI success — see CI evidence doc for actual check states.
