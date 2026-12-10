# E0 CI correction evidence — stacked PR bases

**Req IDs:** `SYS-15`, `GATE-02`, `GATE-03`  
**Draft PR:** [#189](https://github.com/sepehrraeisi/ZAR/pull/189)  
**Base branch:** `feature/p6-ux-redesign`  
**Head (CI fix commit):** `fe5e61b319d2a8bb24b56edcd4d828de0fbebc07`  
**Docs sync commit on same branch:** `fbaf48e3f484760c5848d516711176cf32272baf`

## Defect

Independent inspection: latest PR head previously showed **GitGuardian PASS** only — no GitHub Actions workflow runs.

Cause: both workflows filtered `pull_request.branches` to:

- `master`
- `feature/unified-accounting-foundation`

GitHub matches the PR **base** branch. PR #189 bases on `feature/p6-ux-redesign` → Actions skipped.

## Fix (no weakening)

Files:

- `.github/workflows/phase_a2_ci.yml`
- `.github/workflows/supply_chain.yml`

Added bases:

- `feature/p5-financial-reporting`
- `feature/p6-ux-redesign`
- `feature/p6-ui-implementation`

Unchanged: job permissions, pinned Action SHAs, PocketBase download checksum, Flutter analyze/test, gitleaks, bidi scan, SBOM.

## Safe resolution notes

1. For `pull_request`, GitHub evaluates the workflow from the PR merge ref; updating the **head** with the expanded `branches` filter is the primary fix for #189.
2. If Actions still do not schedule (platform edge case), backport the same three-line branch list onto base `feature/p6-ux-redesign` via a **non-destructive** stacked PR — do not force-push.
3. Do not claim green until the five named checks are observed on the exact HEAD (or documented merge-test SHA).

## Expected five checks

| Check | Workflow / source |
| --- | --- |
| `flutter-checks` | phase_a2_ci.yml |
| `pocketbase-authorization` | phase_a2_ci.yml |
| `secrets-scan` | supply_chain.yml |
| `dependency-sbom` | supply_chain.yml |
| GitGuardian | GitHub app (external) |

## Verification log

| Time (UTC) | Action | Result |
| --- | --- | --- |
| 2026-12-10 | Push `fe5e61b` to `origin/feature/p6-ui-implementation` | Push OK (`3bb2e1b..fe5e61b`) |
| 2026-12-10 | First `gh pr checks 189` | TLS handshake timeout (transient) |
| 2026-12-10 | Re-query `gh pr view 189` / `gh pr checks 189` on HEAD `fe5e61b` | **All five PASS** |

### Actual results on `fe5e61b319d2a8bb24b56edcd4d828de0fbebc07`

| Check | Conclusion | Details |
| --- | --- | --- |
| pocketbase-authorization | SUCCESS | https://github.com/sepehrraeisi/ZAR/actions/runs/48586873243/job/149295717634 |
| flutter-checks | SUCCESS | https://github.com/sepehrraeisi/ZAR/actions/runs/48586873243/job/149295717668 |
| secrets-scan | SUCCESS | https://github.com/sepehrraeisi/ZAR/actions/runs/48586873436/job/149295738815 |
| dependency-sbom | SUCCESS | https://github.com/sepehrraeisi/ZAR/actions/runs/48586873436/job/149295718050 |
| GitGuardian Security Checks | SUCCESS | dashboard.gitguardian.com |

**Verdict:** Stacked-base CI trigger defect corrected; checks exercised on exact HEAD without weakening jobs.

### Re-verification on docs publish HEAD `63286c4f9e825b36435cdb19ca51521c6b2e7682`

| Check | Conclusion | Details |
| --- | --- | --- |
| pocketbase-authorization | SUCCESS | https://github.com/sepehrraeisi/ZAR/actions/runs/48589192021/job/149304031903 |
| flutter-checks | SUCCESS | https://github.com/sepehrraeisi/ZAR/actions/runs/48589192021/job/149304031439 |
| secrets-scan | SUCCESS | https://github.com/sepehrraeisi/ZAR/actions/runs/48589191950/job/149304031952 |
| dependency-sbom | SUCCESS | https://github.com/sepehrraeisi/ZAR/actions/runs/48589191950/job/149304031327 |
| GitGuardian Security Checks | SUCCESS | dashboard.gitguardian.com |

**Current Draft PR #189 HEAD:** `63286c4f9e825b36435cdb19ca51521c6b2e7682` — five checks PASS.
