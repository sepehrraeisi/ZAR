# TITAN GOLD — Product Source of Truth

**Status:** Registered official product reference (owner-proposed, 2026-12-09).  
**Not:** commercial readiness claim, approved P6.2 visual design, or license to start all phases at once.

## Canonical files

| File | Role |
| --- | --- |
| [TITAN-GOLD-PROJECT-STATE.md](./TITAN-GOLD-PROJECT-STATE.md) | **Canonical current-state / resume entry** (does not replace Master Handoff or CSV) |
| [TITAN-GOLD-MASTER-HANDOFF.md](./TITAN-GOLD-MASTER-HANDOFF.md) | Master product, accounting, design, and delivery handoff |
| [TITAN-GOLD-REQUIREMENTS.csv](./TITAN-GOLD-REQUIREMENTS.csv) | Stable Requirement ID register (153 IDs) with acceptance criteria and evidence columns |
| Current coverage matrix | `docs/stabilization/TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.md` (+ CSV); E0 matrix preserved as historical audit |

## Agent / PR contract (GATE-04)

1. Do not forget, delete, or change a registered requirement without owner-approved decision (ADR / Change Request).
2. Every Task and Pull Request must name the Requirement ID(s) it touches.
3. For each ID, keep real status, source path, tests, runtime evidence, Commit SHA, and blockers current.
4. Deferred items stay in the register; never mark incomplete work as done.
5. Final product scope ≠ single-phase delivery scope.
6. All six industries (manufactured gold, melted gold, FX, coin, silver, jewelry) are core requirements.
7. Green CI, a button, a mockup, or a widget test ≠ real capability completion.
8. Future reports must include a **Requirement Coverage Matrix**.
9. Changing this SoT, acceptance criteria, or product scope requires owner confirmation.

## Current design gate

- P6.2 visual package: **REJECTED** (`UX-01`).
- Emerald / Champagne color **direction** only is approved.
- Historical design work: **P6-D1** (`UX-02` …) — three concepts × five hero screens; no Flutter UI until owner approval (`GATE-06`).
## Iran market & UX research (required before P6 design approval)

- [TITAN-GOLD-IRAN-MARKET-UX-RESEARCH.md](TITAN-GOLD-IRAN-MARKET-UX-RESEARCH.md): six-industry needs, Iranian market vocabulary, public-source evidence and limitations, interview/workflow validation, and modern glass-inspired design rules. Owner rejected «طلای ملکی» in Simple UI. Read this alongside the master and register. Research hypotheses do not change accepted scope or authorize implementation.

## P6-D1 Figma design review (2026-12-09)

- [P6-D1 — editable 15 hero screens, three concepts](../design/p6/P6-D1-FIGMA-REVIEW-2026-12-09.md): direct frame links, verified render, sample financial fixture, requirement coverage and explicit outstanding six-industry/desktop/usability gates. Design review only; not approval or Flutter implementation.

## P6-D2 — owner-approved appearance direction and industry design

- [Six-industry and appearance review](../design/p6/P6-D2-INDUSTRY-AND-THEMES-2026-12-09.md): 30 specialized mobile screen designs, mixed and profile settings, six appearance previews and appearance settings. Owner approved the three-theme direction with C as default; final design, implementation and six-industry field validation remain open. No Flutter permission.

## P6-D3 — shared operations, Windows and authentication

- [Daily operations and Windows design status](../design/p6/P6-D3-DAILY-OPERATIONS-AND-WINDOWS-2026-12-09.md): 19 mobile views, exact synthetic scenarios, Windows file and blocked design status.
- [Authentication and experience modes](TITAN-GOLD-AUTH-AND-EXPERIENCE-MODES.md): owner-required phone-first unified login/signup, email/password alternative, secure offline unlock distinction and in-page Simple/Professional. [HTML design-only preview](../design/p6/auth-preview/index.html). Required for UX-16, SYS-16, PRD-05 and related work; no implementation approval.

## P6 implementation entry — owner decision (2026-12-09)

- [Biometric unlock, customizable dashboard and limited I1 implementation gate](TITAN-GOLD-P6-IMPLEMENTATION-GATE-AND-PERSONALIZATION.md): owner requests start after Figma quota, biometric quick unlock and in-app widget customization. Only limited dev vertical slice I1 may start under the recorded gate; no final design acceptance, merge, production or P7 authorization. Registry IDs remain unchanged; read this before implementation.

## Current priority — Engineering-first decision (2026-12-10)

- [Engineering-first ADR](TITAN-GOLD-ENGINEERING-FIRST-ADR.md): **current owner-approved delivery sequence**; stabilize P6-I1, audit E0, then approved engineering packages, before owner-reviewed page-by-page visual redesign. Supersedes older phase order only; all requirements and acceptance gates remain. No automatic authorization for P7, release, or merge.
- [ECC / Cursor Local workflow](TITAN-GOLD-ECC-CURSOR-WORKFLOW.md): mandatory engineering process and reviewed project-local pilot; no installed/active ECC claim, no Cursor Cloud or paid/external service authorization. Read both before every new task.
- E0 corrected planning baseline: `docs/stabilization/E0-CORRECTED-*` (NOT capability completion).
- E1-A application contracts: **ACCEPTED — DEV SCOPE ONLY** at SHA `d70521ffd8595e15a9889ae0c00908a96cb4b994` (`docs/stabilization/E1A-APPLICATION-CONTRACTS-EVIDENCE-2026-12-11.md`, Draft PR #190). Not product/accounting/production acceptance; requirement IDs stay PARTIAL. No production foundation enable; GATE-06 open.
- E1-B layer boundaries: **ACCEPTED — DEV SCOPE ONLY** at `7b33d05fb1dcebbc8b8ed472f0ddbcc9922353e1` (`docs/stabilization/E1B-LAYER-BOUNDARIES-EVIDENCE-2026-12-12.md`, Draft PR #191).
- E1-C1 integrity: **ACCEPTED — DEV SCOPE ONLY** at `7f7fd1b357cf59a44180708d5226fa5daba23ce0` (`docs/stabilization/E1-CORE-C1-INTEGRITY-EVIDENCE-2026-12-12.md`, Draft PR #192; 712 PASS / 2 SKIP).
- E1-C2 exact arithmetic & cost: **ACCEPTED — DEV SCOPE ONLY** @ `34acf6c2f28c2dd6d20b3d36fe6037abd67bd015` (724 PASS / 2 SKIP, five CI SUCCESS). Not product acceptance. PR [#193](https://github.com/sepehrraeisi/ZAR/pull/193). Catalog lifecycle, historical WAC reconstruction, cost repair, Dart/PB parity, and ACC-20/21 stay open. Evidence `docs/stabilization/E1-CORE-C2-COST-INTEGRITY-EVIDENCE-2026-12-12.md`.
- E1-C3 reversals, returns, corrections, period integrity: **ACCEPTED — DEV SCOPE ONLY** @ `edc2847749ea2166c29b5dd35675b7def3196d25` (751 PASS / 2 SKIP, five CI SUCCESS). Not product acceptance. Evidence `docs/stabilization/E1-CORE-C3-CORRECTIONS-INTEGRITY-EVIDENCE-2026-12-13.md`.
- E1-C4 financial reporting and capital integrity: **ACCEPTED — DEV SCOPE ONLY** @ `ecca8618ebbda74f801200e620cd4edb5476e4e6` (independent review: five CI SUCCESS and Actions logs 781 PASS / 2 SKIP on that HEAD). Temporal implementation `c390256b96a657c7f50251b466c0d3f3440cfa8f`. Not product acceptance. Prior HEAD `754155ee8dc7876d2409ce1469aab9b524d80649` was not accepted. Draft PR [#195](https://github.com/sepehrraeisi/ZAR/pull/195). RPT-14 stays DESIGN. Evidence `docs/stabilization/E1-CORE-C4-REPORTING-INTEGRITY-EVIDENCE-2026-12-14.md`.
- E1-C5 Dart ↔ PocketBase parity: **ACCEPTED — DEV SCOPE ONLY** (independent review 2026-12-14). Reviewed HEAD `7e68311653c24545f5bea643696b6a63f45f71e7`; implementation `08281918b17bcd344ccaf3ea487cee3a73ca1fd7`; Draft PR [#196](https://github.com/sepehrraeisi/ZAR/pull/196). Flutter 802 PASS / 1 SKIP; Dart/PB 34/108; aggregate/semantic 34; hydration 34; rejection 19; corruption 13/13; flutter-checks `sync=PASS`; pocketbase-authorization `sync=NOT EXECUTED`; five CI SUCCESS (Phase A2 `49324160996`, Supply `49324160879`). **Not** product/commercial/production acceptance. GATE-05 product acceptance remains open. ACC-20/21 open. RPT-14 DESIGN. Evidence under `docs/stabilization/E1-CORE-C5-*` (parity, residual, referential, strict-decimal). Resume: `TITAN-GOLD-PROJECT-STATE.md`.

## Owner roadmap and progress overview (2026-12-21)

- [TITAN-GOLD-OWNER-ROADMAP.md](TITAN-GOLD-OWNER-ROADMAP.md): Persian end-to-end roadmap, completed DEV packages, current checkpoint, remaining six-industry and E3–R work, coverage snapshot and explicit blockers. Companion to Project State, ADR, register and evidence; no new implementation or acceptance authority.
- E2-C5 melted five-path integration: **ACCEPTED — BOUNDED DEV SCOPE ONLY** on engineering `90d969819c337b46c73c089e4b69aecdf557d84b`. Reviewed evidence `bce3da6f3ffb5b37876ac82cc201e38ab651087c`. Pointer `15a6cbf77641e700711b97d5e6598153c09d4080`. Independent acceptance review `6464261629`. Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) Draft/unmerged; CI pin Draft [#223](https://github.com/sepehrraeisi/ZAR/pull/223) do-not-merge and unchanged. Evidence `docs/stabilization/E2C5-MELTED-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-21.md`. Independent review checklist `docs/stabilization/E2C5-INDEPENDENT-DEV-SCOPE-REVIEW-CHECKLIST-2026-12-22.md`. MLT-01/02/04 remain PARTIAL. F16 deferred. GATE-06 / RPT-14 / E3 open. Closure recording `973dcfb37cdbbeddd230c01f3fff24634bb46541`. Do not reopen C5 without a concrete regression.
- E2-D FX: **ACCEPTED — BOUNDED DEV SCOPE ONLY** on engineering `ae37d91f5bcee749f3a7c71a1f3ae2b321e23896`. Reviewed evidence `b7c849c30a9e4b43959546b8ec36a9a88474fc93`. Pointer `4ec0037687ed3f6452f5ee11927d46eb3ad83ad2`. Independent acceptance review `6478409523`. Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) Draft/unmerged; CI pin Draft [#225](https://github.com/sepehrraeisi/ZAR/pull/225) do-not-merge and unchanged. Evidence `docs/stabilization/E2D-FX-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-22.md`. R1–R4 closed. FX-01/02/03 remain PARTIAL; FX-04 remains POLICY. Do not reopen without a concrete regression.
- E2-E coin-only five-path integration: **ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY** on engineering `4b2bcef3108148a343bb6df824fc38e30b49b675`. Reviewed tree `1ca79bc5e7116959e1a168952a6ef681570a79ff`. Reviewed pointer `ecc1b2c4faec5311c17ca5dd6767d84084a5226e`. Independent acceptance review `6494046172`. Draft [#226](https://github.com/sepehrraeisi/ZAR/pull/226) Draft/unmerged; CI pin Draft [#227](https://github.com/sepehrraeisi/ZAR/pull/227) do-not-merge @ `4b2bcef…`. Evidence `docs/stabilization/E2E-COIN-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-23.md`. Five required checks SUCCESS on the exact engineering SHA. Local Flutter **1160 PASS / 2 SKIP**. Neither SKIP is PASS. Coin-only bounded DEV; bullion deferred; COIN-01 remains DESIGN. Do not reopen without a concrete regression.
- E2-F silver: **E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.** Independent acceptance `6514459116`. Accepted engineering `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260` / tree `81e83dc0160eb7bd14bcef11d139ae94a6dce24f`. Reviewed evidence `6a7614438f99613ab3bb1b437b3f3aa1c60b1231`. Reviewed pointer `d0eab4dcba332e8fa8440732d666ed95e2053c22`. Five required checks SUCCESS on the exact engineering SHA via Draft [#232](https://github.com/sepehrraeisi/ZAR/pull/232). Local Flutter **1195 PASS / 2 SKIP**. Neither SKIP is PASS. Bounded DEV acceptance is not product completion. Do not reopen without a material regression.
- E2-G jewelry: **E2-G DESIGN/SCOPE — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.** Independent scope acceptance `6514581153` on pointer `241229529eede09a17bb8e3693ee225d2ca5495a` / blob `4f467fe21cf6812d28ef207e465dda18d433ee63`. Historical review `6514524062` remains **NOT ACCEPTED YET**. **E2-G IMPLEMENTATION — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.** Independent implementation acceptance `6516278225` on pointer `4cc86df6c577d90f3f044ddc94986ea14e2642ca`. G-R3b/G-R5b CLOSED. Historical engineering `e9632da36f595e8d955f14c5e5bb932bff3ac14e` / tree `c1eb3b2c9e4f0583dabad53132aa6eccb83a9921` review `6515172019` NOT ACCEPTED. Corrected engineering `4df3f697cf6174b08d86358d71664233e9aa7e3e` / tree `b4c080686aa906f95339e1b55ccb4549e558e038` review `6515646826` NOT ACCEPTED. Residual engineering `cf16962df99108f77968aadbe2e4462f455a4769` / tree `a4c3b9caa144f92f4cea1884cc3a4fa6575aa08c` review `6515976495` NOT ACCEPTED. Final-narrow engineering `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb` / tree `1479814da3224ef7e1bd498dc958dfa08191093b`. Draft [#233](https://github.com/sepehrraeisi/ZAR/pull/233); historical CI pin [#234](https://github.com/sepehrraeisi/ZAR/pull/234); correction CI pin [#235](https://github.com/sepehrraeisi/ZAR/pull/235); residual CI pin [#236](https://github.com/sepehrraeisi/ZAR/pull/236); final-narrow CI pin [#237](https://github.com/sepehrraeisi/ZAR/pull/237). Five required checks SUCCESS on the exact final-narrow engineering SHA. Local Flutter **1272 PASS / 2 SKIP**. Neither SKIP is PASS. Evidence `docs/stabilization/E2G-JEWELRY-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-26.md`. Corrected evidence documentation SHA `9fbc2eada479987d01365fac2437d21dd8cd60bf` is preserved. Residual evidence documentation SHA `a0ba9200a2786715ee85bcebf8d43063c408db14` and residual pointer `b6634625c1c91908e3309f4bf17a52d9d690b30a` are docs-only. Final-narrow evidence documentation SHA `029fc76d8eee03a687fcac0080146c9780b2f31f` is docs-only. JWL-01 remains DESIGN; JWL-02/03/04 remain PLANNED. E2-F scope `docs/stabilization/E2F-SILVER-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-24.md`. Independent corrected-scope acceptance `6494417062`. Accepted E2-F scope pointer `79e8bb6bcad3a2286e95a89fa8f3ae1d851bfaa4`. Historical E2-F reviews `6513481498`, `6513746650` and `6514230939` remain NOT ACCEPTED for their original snapshots. Draft [#228](https://github.com/sepehrraeisi/ZAR/pull/228); CI pins [#229](https://github.com/sepehrraeisi/ZAR/pull/229) / [#230](https://github.com/sepehrraeisi/ZAR/pull/230) / [#231](https://github.com/sepehrraeisi/ZAR/pull/231) / [#232](https://github.com/sepehrraeisi/ZAR/pull/232) preserved. E2-F evidence `docs/stabilization/E2F-SILVER-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-24.md`. SLV-01 remains DESIGN; SLV-02 remains PARTIAL; SLV-03 remains PLANNED. Resume: `TITAN-GOLD-PROJECT-STATE.md`.
- E2-H bank/POS/check: **E2-H — CORRECTED DESIGN/SCOPE PREPARED ONLY — PENDING INDEPENDENT SCOPE REVIEW.** Historical review `6516359487` remains **NOT ACCEPTED YET** on pointer `17434a40e3e17b48679347daad554a13ce8a2762` / blob `cffe696e620a398854abe2955c77b2e32ad3e7cf`. Corrected scope `docs/stabilization/E2H-BANK-POS-CHECK-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-26.md` blob `8401207a501068aa5f226231872387b71ec9773a`. Corrected-scope documentation SHA `5f03887c2a9d1c829f4c46ec3839b536c31d0f8c`. Closure documentation SHA `349c7001ed38b08028f6d5b62d01b4e719402a2a`. TX-17/TX-18 remain PLANNED. Engineering not started / not authorized. Accepted E2-G engineering remains `5b40c134…`. No new engineering CI pin.
