# E0 ECC Cursor pilot report

**Status:** PILOT EVIDENCE — **NOT INSTALLED** as persistent repo integration; **NOT** quality certification  
**Date:** 2026-12-10  
**Upstream:** https://github.com/affaan-m/ECC  
**Pinned commit:** `4adeee6732a12d1540f49a4d50a38ce8c97f9a53`  
**Related:** `docs/product/TITAN-GOLD-ECC-CURSOR-WORKFLOW.md`

## Environment

| Item | Observed |
| --- | --- |
| OS | Windows 10 (build 26300) |
| Cursor product.json | **3.31.15** (`3eb8c13390837371c7c2f2013dc57fdbc802c750`) |
| Node | **v26.7.0** (≥18 required by ECC `install.ps1`) |
| Active WIP worktree | `ZAR-p6-ui-implementation` on `feature/p6-ui-implementation` |
| Disposable pilot worktree | `C:\Users\simin\Desktop\zar gen\ZAR-ecc-pilot` branch `ecc/e0-pilot-sandbox` |
| Main `.cursor/agents` | **Absent** (Titan rules only: `titan-gold-product-sot.mdc`) |
| `AGENTS.md` | Untouched |

## What was done (safe subset)

1. Full `git clone` of ECC repeatedly failed / hung on this network; **zip via github.com also truncated (curl exit 18)**.
2. **Manual reviewed fetch** of raw files at the pinned SHA only:
   - `agents/{planner,architect,tdd-guide,code-reviewer,security-reviewer,database-reviewer,e2e-runner,doc-updater}.md`
   - `install.ps1`, `README.md` for review
3. Copied into **pilot worktree only** as:
   - `.cursor/agents/ecc-*.md`
   - `.cursor/ECC-PILOT-PROVENANCE.txt`
4. **Did not** run `install.ps1` / `npm install` / Node installer.
5. **Did not** enable hooks, MCP, GitHub App, global install, Cursor Cloud, or overwrite Titan rules/`AGENTS.md`.

## Installer review (not executed)

`install.ps1` at pinned SHA:

- Requires Node ≥18; resolves symlink; runs `npm install --ignore-scripts` if `node_modules` missing; delegates to `scripts/install-apply.js`.
- Risk: even a “preview” path may pull npm deps — **blocked for this pilot** per workflow.
- Conclusion: project-local **manual agent markdown allowlist** is the correct first step on Windows for Titan.

## Native discovery vs fallback

| ECC role | Upstream file | Native Cursor `Task` subagent_type? | Pilot invocation |
| --- | --- | --- | --- |
| Planner | `agents/planner.md` | **No** (not in enum) | FALLBACK prompt + `ecc-planner.md` |
| Architect | `agents/architect.md` | **No** | FALLBACK (definition staged; same method) |
| TDD Guide | `agents/tdd-guide.md` | **No** | FALLBACK (staged) |
| Code Reviewer | `agents/code-reviewer.md` | **No** (`bugbot` ≠ ECC) | FALLBACK (staged) |
| Security Reviewer | `agents/security-reviewer.md` | **Partial** — native `security-review` exists but is **not** the ECC file | FALLBACK prompt + `ecc-security-reviewer.md` |
| Database Reviewer | `agents/database-reviewer.md` | **No** | FALLBACK (staged) |
| E2E Runner | `agents/e2e-runner.md` | **No** | FALLBACK (staged) |
| Documentation Updater | `agents/doc-updater.md` | **No** | FALLBACK (staged) |

Native `Task` enum observed in this session: `generalPurpose`, `explore`, `cursor-guide`, `ci-investigator`, `bugbot`, `security-review`, `best-of-n-runner` only.

**Explicit finding:** ECC project agents are **not** first-class native subagent types in this Cursor build. Correct adoption path = reviewed `ecc-*.md` role prompts / future Cursor project-agent UI discovery after owner approval — **label FALLBACK; do not pretend native multi-agent parity.**

## Pilot invocations (evidence)

| Role | Mode | Notes |
| --- | --- | --- |
| Planner | FALLBACK | [Planner fallback](627bd393-b16a-4a20-95f6-fe1bc74095ae) — E0→E1 checklist (stabilize I1, 153 audit, contracts, settlement, reports); no acceptance |
| Security Reviewer | FALLBACK | [Security fallback](5d2fbc6e-40bc-40ec-971f-a31ed965f7a7) — CI branch expand does **not** weaken jobs; residual stacked-PR delta/base-protection risks |
| Architect / TDD / Code / DB / E2E / Doc | Definitions staged in pilot worktree | Same FALLBACK method; not all re-invoked to avoid WIP contention |

### Fallback outcomes (retained)

- Planner: gate E0 before scoped E1; independent Expected for money/reports; no fabricated P&L.
- Security: more trigger coverage ≠ softer checks; still watch bidi-vs-base-only, push-without-PR, and required-check gaps on intermediate bases.

## Rollback

Remove only pilot artifacts:

- Worktree `ZAR-ecc-pilot` / branch `ecc/e0-pilot-sandbox`
- Directory `Desktop\zar gen\_ecc-upstream-4adeee6` (fetched subset)
- Optional zip leftovers `_ecc-4adeee6.zip`, `_ecc-extract`

Titan product worktree `.cursor/rules` and `AGENTS.md` unchanged by pilot copies.

## Limitations

- Upstream Cursor adapter remains **beta** (per ECC README / Titan workflow doc).
- No UI confirmation that `.cursor/agents/ecc-*.md` appears in Cursor’s agent picker without reload/owner UI check.
- No hooks/skills/MCP evaluated beyond reading installer surface.
- ECC does **not** authorize accounting acceptance or replace Product SoT.

## Recommendation

**PARTIAL / FALLBACK-READY:** keep disposable pilot; after owner review, optionally promote a **minimal** `ecc-*.md` allowlist into an approved development branch **without** running full installer. Persist engineering loop manually using Titan ECC workflow table when native roles unavailable.

**Do not claim “ECC integrated.”**
