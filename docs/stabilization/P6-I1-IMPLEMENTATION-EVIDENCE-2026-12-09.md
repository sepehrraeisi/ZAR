# P6-I1 Implementation Evidence — stabilization gate

**Status:** P6-I1 remains **OPEN / NOT ACCEPTED**.  
**Branch:** `feature/p6-ui-implementation` · Draft PR **#189**  
**No production · no merge · no force-push · no accounting rewrite · no P6-I2/P7.**

## SHA / build

| Item | Value |
| --- | --- |
| Correction redesign | `cbe360a0029c9fddca4ee2296c62121e883a68d4` |
| Industry walk + auth copy test | `f9241a3201909792c39c615d4d4051d7f16d6e99` |
| HEAD (README index) | `b980d60847026689014d60c10d0f6875386eaab0` |
| Evidence finalize | `3bb2e1bc68c170e21dee5885aad5f0007c0bafaf` |
| Engineering-First docs cherry-pick | `fbaf48e3f484760c5848d516711176cf32272baf` |
| CI stacked-base fix + E0 docs follow | see PR #189 latest HEAD / `E0-CI-CORRECTION-EVIDENCE-2026-12-10.md` |
| Lab package | `com.zarplus.app.p6lab` |
| Lab define | `--dart-define=ZAR_ACCOUNTING_FOUNDATION_LAB=true` |
| Device APK | debug arm64 `--build-number=20146` → versionCode **20146** |
| Windows | `flutter build windows --debug` **Pass** (this gate) |

## Implemented vs tested vs incomplete

| Area | Implemented | Device tested | Incomplete / blocked |
| --- | --- | --- | --- |
| Industry predicate + distinct defaults | yes | yes (7 profiles) | product readiness of undeveloped trades unchanged |
| Atelier login / Home / nav / Simple·Pro | yes | yes | final visual acceptance |
| Widget editor + restart persistence | yes | yes | — |
| Themes ×3 + light/dark | yes | yes | — |
| Biometric lease/host/online fallback | yes (unit/widget) | **no** | cloud workspace resolve + disposable PB lab auth chain |
| Accounting engine | unchanged | fixtures green in suite | — |

## Visual evidence (synthetic empty shop — no customer PII)

`docs/stabilization/p6-i1-device-shots/`

| File | Meaning |
| --- | --- |
| `lab-compare-home-old-vs-new.png` | Old vs new Home side-by-side |
| `lab-03-login.png` | New login |
| `lab-05`…`lab-10`, `lab-17` | Home, editor, add/hide/move, save, Pro, restart |
| `lab-12`…`lab-16` | Themes + light Home |
| `lab-industry-manufactured.png` | مصنوعات |
| `lab-industry-melted.png` | آب‌شده |
| `lab-industry-fx.png` | ارز |
| `lab-industry-coin.png` | سکه |
| `lab-industry-silver.png` | نقره |
| `lab-industry-jewelry.png` | جواهر |
| `lab-industry-mixed.png` | ترکیبی |

Legacy `01`…`05` (non-lab) = **non-acceptance**.

## Six-industry device walk (moto e13 `ZY22HS8MV4`)

Path: Settings → **پروفایل صنف (آزمایشی)** → select → Home defaults reset.

| Profile | Distinct primary widget seen | Shot |
| --- | --- | --- |
| manufacturedGold | موجودی مصنوعات | OK |
| meltedGold | موجودی آب‌شده | OK |
| currencyFx | موجودی ارز | OK |
| coinsBars | موجودی سکه | OK |
| silver | موجودی نقره | OK |
| jewelry | کاتالوگ جواهر | OK |
| mixed | multiple inventory widgets | OK |

Lab picker does **not** claim undeveloped industries are production-ready.

## Biometric / cloud workspace

| Check | Result |
| --- | --- |
| `https://app.titangold.ir/api/health` | HTTP **200** (read-only probe) |
| Prior cloud lab session | Fail UI: `The requested resource wasn't found` on workspace resolve |
| Hardware | `android.hardware.biometrics.face` present — **≠ successful biometric auth** |
| Disposable PocketBase lab user/workspace + opt-in + cold unlock + cancel/fallback/lease/offline/sensitive re-auth | **Not completed** — no authenticated disposable PB lab exercised end-to-end this gate |
| Remaining work | Stand up isolated PB 0.40.4 lab, create user+workspace, install `.p6lab` with that `ZAR_SERVER_URL`, run unlock matrix without auth bypass |

## Hydration failure (non-suffix `com.zarplus.app`)

| Item | Detail |
| --- | --- |
| Error | `FormatException: hydrate: journal without lines: jrn-…` |
| Source | `zar_accounting_sqlite_io.dart` fail-closed integrity |
| Cause context | Foundation lab APK briefly installed on non-suffix package against existing local SQLite → orphan journal header without lines |
| Actions taken | **None destructive** (no wipe/reset/migration/silent skip) |
| Upgrade impact | Complete journals hydrate; incomplete journals fail loud (correct). Prefer `.p6lab` for lab QA |

## Regression

| Suite | Result |
| --- | --- |
| Full `flutter test` (after auth copy fix) | **679 PASS / 2 SKIP / 0 FAIL** |
| Skips explained | Both gated by unset `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE` (PB sync acceptance needs real snapshot JSON — by design, not a product failure) |
| `flutter analyze --no-fatal-infos` (I1 paths) | infos only (no errors) |
| Android lab APK 20146 | Pass |
| Windows debug build | Pass |
| GitHub CI | After `fe5e61b` stacked-base trigger fix: **five checks PASS** on that HEAD (flutter-checks, pocketbase-authorization, secrets-scan, dependency-sbom, GitGuardian) — see `E0-CI-CORRECTION-EVIDENCE-2026-12-10.md` |

## Requirement Coverage Matrix

| ID | Implemented | Device | Incomplete | Result |
| --- | --- | --- | --- | --- |
| GATE-06 / UX-01 | limited I1 | lab visuals | final acceptance | **OPEN / REJECTED** |
| UX-05/06/08/09 | themes | lab-12…16 | — | PARTIAL |
| PRD-05 | Simple/Pro | lab-05/10 | — | PARTIAL |
| UX-10 / PRD-07/08 | editor | lab-06…09,17 | — | PARTIAL |
| Six industries | lab picker + registry | 7 shots | product readiness | PARTIAL |
| UX-16 / SYS-13/14/16 | lease/host/login | login only | **biometric E2E** | BLOCKED / PARTIAL |
| UX-22 / ACC / GATE-05 | no rewrite | — | — | preserved |
| SYS-01/07/11/12 | untouched | — | — | preserved |

**No ID ACCEPTED. P6-I1 NOT ACCEPTED.**
