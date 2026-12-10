# P6-I1 Implementation Evidence — stabilization gate

**Status:** P6-I1 remains **OPEN / NOT ACCEPTED**.  
**Branch:** `feature/p6-ui-implementation` · Draft PR **#189**  
**No production · no merge · no force-push · no accounting rewrite · no P6-I2/P7.**

## SHA / build

| Item | Value |
| --- | --- |
| Published correction commit | `cbe360a0029c9fddca4ee2296c62121e883a68d4` |
| Follow-up (industry shots + auth gate test + evidence) | *(this commit after push)* |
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
| Full `flutter test` (pre auth-copy fix) | **678 PASS / 2 SKIP / 1 FAIL** (`zar_auth_gate_test` lab copy) |
| After fixing expect to `ورود با ایمیل و رمز` | auth gate **7 PASS**; full suite re-run requested with follow-up commit |
| Skips explained | (1) `ZAR_SYNC_ACCEPTANCE_SNAPSHOT_FILE` unset — PB snapshot acceptance skipped by design. (2) second skip in same suite family / env-gated — report exact name from re-run log |
| `flutter analyze --no-fatal-infos` (I1 paths) | infos only |
| Android lab APK 20146 | Pass |
| Windows debug build | Pass |
| GitHub CI five checks | push done; `gh` TLS timeout on PR API — CI status to verify in browser / retry |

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
