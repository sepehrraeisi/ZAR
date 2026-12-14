# TITAN GOLD — Current Project State

**Authority:** Canonical current-state and resume entry point for agents and reviewers.  
**Does not replace:** Master Handoff, Requirements CSV, or owner-approved ADRs.  
**Documentation gate status:** **ACCEPTED — GOVERNANCE SCOPE ONLY** (independent review 2026-12-14; reviewed HEAD `628df8c9ca78d9f638781d7fc09c72ee6891db1b`). Not product acceptance; not exhaustive verification of every product requirement.  
**Last independent engineering decision recorded here:** E1-C5 **ACCEPTED — DEV SCOPE ONLY** (2026-12-14).  
**Current authorized engineering package:** E2-A (industry profiles / capabilities / enabled assets) — **NOT ACCEPTED** until independent review.

---

## Official product identity

- **Product:** Titan Gold (تایتان گلد) — Iranian gold & currency shop operational app.
- **Internal / technical:** ZAR+ / ZAR.
- **Stack:** Flutter (Android primary, Persian/RTL, Material 3) + self-hosted PocketBase.
- **Six core industries:** manufactured gold, melted gold, FX, coin, silver, jewelry (+ mixed workspaces).
- **Owner:** sepehrraeisi (GitHub). Repo is public.

---

## Current development phase

Engineering-first sequence (`TITAN-GOLD-ENGINEERING-FIRST-ADR.md`):

1. Preserve P6-I1 checkpoint — **OPEN / NOT ACCEPTED** (not product UI acceptance).
2. E0 corrected audit — **accepted as planning baseline only** (not product coverage complete).
3. E1-A → E1-B → E1-C1 → E1-C2 → E1-C3 → E1-C4 → **E1-C5** — each **ACCEPTED — DEV SCOPE ONLY**.
4. Documentation & Project Memory Synchronization Gate — **ACCEPTED — GOVERNANCE SCOPE ONLY** (Draft PR #197 @ `628df8c…`).
5. **E2-A** (industry profiles / capabilities / enabled asset integrity) — Draft on `feature/e2a-industry-capabilities`; **NOT ACCEPTED** pending independent review. E2-B…H remain proposal-only.

Visual I2/I3 and GATE-06 remain open. No automatic P7 / release / production activation.

---

## Prior accepted development baselines (immutable)

| Layer | Scope | Notes |
| --- | --- | --- |
| P1–P4 foundation | ACCEPTED — DEV SCOPE ONLY (historical) | Engineering-first ADR cites `de83806cfa562537fcf538e68ea476c6258cfbf4` — not product/release |
| P5 reporting/corrections baseline | ACCEPTED — DEV SCOPE ONLY (historical) | ADR cites `232c2612032b87f8ff94447dd5a7acf70a16ee14`; GATE-05 product still open |
| E0 corrected audit | **Planning baseline only** | `docs/stabilization/E0-CORRECTED-*` — **not** completed product coverage |
| P6-I1 | **OPEN / NOT ACCEPTED** | Lab vertical slice; not design/product UI acceptance; Android lab evidence ≠ full device matrix; Windows acceptance incomplete |

## Accepted E1 packages and immutable reviewed SHAs

| Package | Scope label | Reviewed / accepted SHA | Implementation note | Draft PR | Evidence |
| --- | --- | --- | --- | --- | --- |
| E1-A | ACCEPTED — DEV SCOPE ONLY | `d70521ffd8595e15a9889ae0c00908a96cb4b994` | — | #190 | `docs/stabilization/E1A-APPLICATION-CONTRACTS-EVIDENCE-2026-12-11.md` |
| E1-B | ACCEPTED — DEV SCOPE ONLY | `7b33d05fb1dcebbc8b8ed472f0ddbcc9922353e1` | — | #191 | `docs/stabilization/E1B-LAYER-BOUNDARIES-EVIDENCE-2026-12-12.md` |
| E1-C1 | ACCEPTED — DEV SCOPE ONLY | `7f7fd1b357cf59a44180708d5226fa5daba23ce0` | — | #192 | `docs/stabilization/E1-CORE-C1-INTEGRITY-EVIDENCE-2026-12-12.md` |
| E1-C2 | ACCEPTED — DEV SCOPE ONLY | `34acf6c2f28c2dd6d20b3d36fe6037abd67bd015` | — | #193 | `docs/stabilization/E1-CORE-C2-COST-INTEGRITY-EVIDENCE-2026-12-12.md` |
| E1-C3 | ACCEPTED — DEV SCOPE ONLY | `edc2847749ea2166c29b5dd35675b7def3196d25` | cutoff impl `e966418e…` | #194 | `docs/stabilization/E1-CORE-C3-CORRECTIONS-INTEGRITY-EVIDENCE-2026-12-13.md` |
| E1-C4 | ACCEPTED — DEV SCOPE ONLY | `ecca8618ebbda74f801200e620cd4edb5476e4e6` | temporal `c390256b…` | #195 | `docs/stabilization/E1-CORE-C4-REPORTING-INTEGRITY-EVIDENCE-2026-12-14.md` |
| **E1-C5** | **ACCEPTED — DEV SCOPE ONLY** | **Reviewed HEAD `7e68311653c24545f5bea643696b6a63f45f71e7`** | **Implementation `08281918b17bcd344ccaf3ea487cee3a73ca1fd7`** | **#196** | C5 parity + residual + referential + strict-decimal evidence under `docs/stabilization/E1-CORE-C5-*` |

**SHA discipline:** Do not treat a self-referential tip of a later docs-only commit as the accepted engineering checkpoint. Record immutable reviewed SHAs above; treat later documentation commits as separate.

---

## Active branch / Draft PR stack

| Layer | Ref |
| --- | --- |
| Accepted C5 engineering branch | `feature/e1-core-c5-cross-engine-parity` @ reviewed HEAD `7e68311…` |
| Documentation stacked branch | `docs/project-memory-sync` (based on accepted C5 HEAD) |
| Immutable reviewed documentation HEAD | `628df8c9ca78d9f638781d7fc09c72ee6891db1b` — **ACCEPTED — GOVERNANCE SCOPE ONLY** (not C5 engineering acceptance; not product) |
| Documentation tip after governance closure | May advance with docs-only closure commits; record tip separately from immutable reviewed HEAD above |
| Engineering Draft PR | [#196](https://github.com/sepehrraeisi/ZAR/pull/196) — **Draft, unmerged**; **ACCEPTED — DEV SCOPE ONLY** at SHAs above |
| Documentation Draft PR | [#197](https://github.com/sepehrraeisi/ZAR/pull/197) — **Draft, unmerged**; **ACCEPTED — GOVERNANCE SCOPE ONLY** |
| Base for docs PR | `feature/e1-core-c5-cross-engine-parity` |
| E2-A stacked branch | `feature/e2a-industry-capabilities` — base `docs/project-memory-sync` @ `26d98b4…` — **NOT ACCEPTED** |
| E2-A early tip (NOT ACCEPTED) | `28bf6ed…` / impl `5e9db91…` |
| E2-A mid residual impl (NOT ACCEPTED) | `4e13998e555c207f8659a17f8bb0baa38836f4a3` |
| E2-A prior reviewed tip (NOT ACCEPTED) | `12da84cb97870f5600ce6f404695ebd189835d03` |
| E2-A residual tip (NOT ACCEPTED) | `3cee295f521a7e1a15e82aaba51e618457ef286a` (impl `f20d7c9…`) |
| E2-A targeted closure tip (NOT ACCEPTED) | `d8e16207df4a7cefa0db448a1e0042964f8637e6` (impl `516ed48…`) |
| E2-A compound key-presence tip (NOT ACCEPTED) | `a187c6b13fe898ac9bd1f69398194372b3f7f0d3` (impl `fe2474a…`) — subset false-positive found by independent review |
| E2-A exact compound identity tip | CI tip `932c8d3484b6e697179c4a04b01a86a583cdc0e0` / impl `b5b5ed73e92ae232903c6b7b0348ba88cd94b0df` / docs pin `975553d3…` — Draft [#198](https://github.com/sepehrraeisi/ZAR/pull/198) — **NOT ACCEPTED** |
| E2-A evidence | `docs/stabilization/E2A-INDUSTRY-CAPABILITIES-EVIDENCE-2026-12-14.md` |

### CI trigger limitation and disposition

- Pre-existing: Phase A2 + Supply Chain `pull_request.branches` allowlists stopped at E1-C4, so PR #197 initially ran **GitGuardian only**.
- **Disposition (this gate):** separately identifiable **CI-trigger-only** commit adds `feature/e1-core-c5-cross-engine-parity` and `docs/project-memory-sync` to both allowlists — no job/step/permission/pin changes.
- Checks on C5 HEAD `7e68311…` remain the engineering evidence; documentation HEAD must obtain its own five required checks after the trigger correction.

### Android / Windows acceptance limitations

- Android lab/device shots and historical multi-device soak are **not** full SYS-10 product acceptance.
- Windows second-device / desktop acceptance remains incomplete.
- Live backup drain SKIP (SYS-12) is **not** PASS.

---

## Verified C5 evidence (independent review)

On exact reviewed HEAD `7e68311653c24545f5bea643696b6a63f45f71e7`:

| Measure | Result |
| --- | ---: |
| Flutter | 802 PASS / 1 SKIP |
| Analyze | exit 0, 25 pre-existing infos |
| Dart scenarios / steps | 34 / 108 |
| PocketBase scenarios / steps | 34 / 108 |
| Aggregate / semantic (Dart, PB, cross) | 34 / 34 each |
| Exact hydration semantic | 34 |
| Durable rejection checks | 19 |
| Server corruption-injection | 13 / 13 |
| Live outbox sync (flutter-checks) | PASS |
| pocketbase-authorization sync | NOT EXECUTED (job does not run Dart round trip) |
| Policy-blocked cases | 9 — **not** PASS |
| Five CI checks | SUCCESS |
| Phase A2 CI run | `49324160996` (flutter-checks job `151775296899`; pocketbase-authorization job `151775296403`) |
| Supply Chain run | `49324160879` |

Remaining SKIP: `zar_backup_v11_live_drain_test.dart` without lab credentials.

---

## Acceptance decisions and scope

- **Development acceptance** of E1-A…E1-C5 ≠ **product acceptance** of any Requirement ID.
- **GATE-05** has bounded C5 parity evidence; **full product GATE-05 acceptance remains open**.
- **ACC-20 / ACC-21** remain open (policy).
- **RPT-14** remains DESIGN.
- **GATE-06** remains open.
- **InitialStatus** values in `TITAN-GOLD-REQUIREMENTS.csv` are unchanged (153 IDs preserved).
- **P6-I1** remains OPEN / NOT ACCEPTED.
- **ECC** remains **FALLBACK** unless independently evidenced otherwise.
- This is **not** commercial approval, deployment authorization, or production activation.

---

## Open requirements, blockers, deferred policies

See:

- Current matrix: `docs/stabilization/TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.md` (+ `.csv`)
- Current blockers: `docs/stabilization/TITAN-GOLD-CURRENT-BLOCKERS-AND-DECISIONS-2026-12-14.md`
- Historical E0 blockers (preserved): `docs/stabilization/E0-CORRECTED-BLOCKERS-2026-12-10.md`

Minimum open themes: historical WAC; backdated correction; mixed-cost purchase return; zero-COGS return; formal FX; inflation/NRV; ACC-20/21; RPT-14; live backup SKIP; biometric/workspace auth; device/Windows acceptance; security/cutover/rollback; six-industry specialization; design acceptance; ECC FALLBACK; **C5 follow-up integrity item** (fulfilment `at` vs authoritative event `effectiveAt` equality under corruption — track for E3/E5; **not authorized** by this docs gate).

---

## Documentation Gate remaining limitations (governance acceptance)

- Historical evidence remains in some matrix rows and still requires package-specific verification.
- Thirteen pre-existing short CSV rows remain documented (schema-quality only; meanings not rewritten).
- Governance-baseline acceptance ≠ independent exhaustive verification of every product requirement.
- Immutable reviewed documentation HEAD remains `628df8c…` even if later docs-only tip advances.

## Current authorized task

**E2-A final residual — Industry Profiles, Capabilities and Enabled Asset Integrity** on stacked branch `feature/e2a-industry-capabilities` (Draft [#198](https://github.com/sepehrraeisi/ZAR/pull/198); base accepted docs branch). Primary IDs: PRD-04, PRD-08, PRD-09, PRD-10, PRD-11, MIX-01 — bounded DEV evidence only; **NOT ACCEPTED** pending independent review.

Exact compound identity — final evidence tip `932c8d3484b6e697179c4a04b01a86a583cdc0e0` (still **NOT ACCEPTED**):

| Measure | Result |
| --- | ---: |
| Focused exact-identity cases | 2 PASS (BUY + SELL matrices) |
| `test/industry/` directory | 29 PASS (includes adaptive) |
| Flutter full (local + CI `flutter-checks`) | 816 PASS / 1 SKIP |
| CI web build | `✓ Built build/web` (`flutter build web --debug`) |
| Analyze | exit 0, 25 pre-existing infos |
| Dart C5 scenarios / aggregate / semantic / hydration match | 34 / 34 / 34 / 34 (`rejectionChecks=19`) |
| Durable rejection (`denied writes leave durable`) | 1 PASS |
| Five required CI checks @ tip | **SUCCESS** (Phase A2 `49369720706`; Supply Chain `49369720467`; GitGuardian check-run `151939173863`) |
| Shared PB industry config | **incomplete** (E3; device-local SQLite only) |
| Device/OS process restart | **not claimed** (SQLite close/reopen only) |
| InitialStatus (153) | **unchanged** vs `docs/project-memory-sync` |

Exact compound identity (still NOT ACCEPTED): shared Quick Add planner; identical replay requires key-set equality vs persisted ops-root keys (`qa:<opsDocumentId>:` namespace) **and** canonical fingerprint equality; subset/superset/substituted/changed-child rejected under restriction.

**Authority distinction:** historical E0 matrices/evidence are **snapshots**; this Project State + current matrix/blockers are **current status authority** for engineering memory — still **not** product/production acceptance.

**Not authorized here:** E2-B…H implementation, accounting-engine rewrite, final UI redesign, C5 `at`/`effectiveAt` follow-up implementation, production activation, merge, force-push, deployment, branch-protection changes, claiming server-side industry enforcement.

---

## Next proposed task (≠ authorization)

**E2 — six-industry specialization** (manufactured gold, melted gold, FX, coins/bars, silver, jewelry, mixed workspaces), with bounded subpackages.  
Proposal: `docs/stabilization/E2-INDUSTRY-SPECIALIZATION-PROPOSAL-2026-12-14.md`.  
Requires **separate** review and owner/engineering authorization before any implementation.

---

## Explicitly prohibited actions

- Reopening accepted E1 packages for unrelated work.
- Claiming product / commercial / production acceptance from green CI or package DEV acceptance.
- Counting policy-blocked or SKIP tests as PASS.
- Enabling accounting foundation in production without explicit owner decision.
- Merge to `master`, force-push, production deploy, destructive worktree cleanup, secret introduction.
- Rewriting historical ADR decisions or silently rewriting E0 audit conclusions.
- Starting E2 (or E3 integrity follow-up) without a separate authorized task.

---

## Required reading for a new agent (order)

1. **This file** — `docs/product/TITAN-GOLD-PROJECT-STATE.md`
2. `docs/product/TITAN-GOLD-MASTER-HANDOFF.md`
3. `docs/product/TITAN-GOLD-REQUIREMENTS.csv`
4. `docs/stabilization/TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.md` (+ CSV)
5. `docs/stabilization/E1-CORE-ROADMAP-2026-12-12.md` + `docs/stabilization/TITAN-GOLD-CURRENT-BLOCKERS-AND-DECISIONS-2026-12-14.md`
6. Applicable ADRs: `TITAN-GOLD-ENGINEERING-FIRST-ADR.md`, `TITAN-GOLD-ECC-CURSOR-WORKFLOW.md`, P6 gate / auth supplements as needed
7. Applicable package evidence (for E1-C5: `docs/stabilization/E1-CORE-C5-*`)
8. `AGENTS.md` Hard rules + `.cursor/rules/titan-gold-product-sot.mdc`
9. ECC workflow — state FALLBACK unless proven otherwise

Historical handoffs (`PROGRAMMER-HANDOFF.md`, `HANDOFF.md`, `NEXT-CHAT-*`, `CODEX_HANDOFF_*`) are **dated snapshots** — not current development authority.

---

## Resume instructions (new conversation / agent)

1. Check out / confirm branch tip; **do not confuse** docs tip with accepted C5 implementation SHA `0828191…` or reviewed HEAD `7e68311…`.
2. Read this Project State end-to-end.
3. Confirm Requirement IDs in scope; cite them on every task/PR.
4. Update Project State, coverage matrix, and blockers **before** declaring any task complete.
5. Task reports must list: changed IDs, preserved IDs, implementation SHA, evidence SHA, tests, runtime verification, blockers, next **authorized** action.
6. Reproduce handoffs from repository documents — never from chat memory alone.

---

## Production status

Production status is **dated, source-grounded, and separate**. This documentation gate did **not** access production. Do not substitute development-branch results for production status. See ops evidence under `docs/stabilization/*DEPLOY*`, `*PROD*`, runbooks — with their own dates.

---

## Authoritative supporting links

| Doc | Role |
| --- | --- |
| `docs/product/README.md` | Product SoT index |
| `docs/stabilization/TITAN-GOLD-DOCUMENTATION-INVENTORY-2026-12-14.md` | Full docs inventory |
| `docs/stabilization/E0-CORRECTED-*` | E0 planning baseline (historical audit preserved) |
| `docs/stabilization/E1-CORE-ROADMAP-2026-12-12.md` | E1 package roadmap |
| `docs/stabilization/E2-INDUSTRY-SPECIALIZATION-PROPOSAL-2026-12-14.md` | Next package proposal only |
| `AGENTS.md` | Agent hard rules |
