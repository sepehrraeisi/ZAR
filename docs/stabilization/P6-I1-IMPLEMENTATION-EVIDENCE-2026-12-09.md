# P6-I1 Implementation Evidence — stabilization gate

**Status:** P6-I1 remains **OPEN / NOT ACCEPTED**.  
**Branch:** `feature/p6-ui-implementation` · Draft PR **#189**  
**No production · no merge · no force-push · no accounting rewrite · no P6-I2/P7.**

## SHA / build

| Item | Value |
| --- | --- |
| Parent HEAD before this commit | `3eeaa1069ca94b2020f3f934941254c836dffa46` |
| This commit SHA | *(filled after commit)* |
| Lab package | `com.zarplus.app.p6lab` (debug `applicationIdSuffix`) |
| Lab define | `--dart-define=ZAR_ACCOUNTING_FOUNDATION_LAB=true` |
| Lab build (local-first Home) | `flutter build apk --debug --target-platform android-arm64 --dart-define=ZAR_ACCOUNTING_FOUNDATION_LAB=true --build-number=20145+` |
| Cloud lab define (auth path) | also `--dart-define=ZAR_SERVER_URL=…` when testing unlock — **not** production |

## Implemented (code)

| Area | State |
| --- | --- |
| Industry predicate (`mixed` on def ≠ allow-all) | implemented + unit tests |
| Industry-specific Home defaults / inventory widgets | implemented |
| Lab industry profile picker (six + mixed) | implemented (foundation lab only) |
| Atelier login / Home / nav glass / Simple·Pro | implemented |
| Biometric lease v2 + host inside MaterialApp + online→signOut | implemented + widget/unit tests |
| Device visual redesign (p6lab) | tested on moto e13 — see shots |

## Visual evidence (synthetic / empty shop — no customer PII)

Directory: `docs/stabilization/p6-i1-device-shots/`

| File | Meaning |
| --- | --- |
| `lab-compare-home-old-vs-new.png` | **Old vs new Home side-by-side** |
| `lab-03-login.png` | New login |
| `lab-05-isolated-home.png` | New Home + Simple/Pro + nav |
| `lab-06-edit-mode.png` | Dashboard editor |
| `lab-07` / `lab-08` / `lab-09` | Hide-move / add / after save |
| `lab-17-home-after-restart.png` | Saved layout after restart |
| `lab-12`…`lab-15` | Three themes + light |
| `lab-10-professional.png` | Professional on same screen |
| `lab-industry-*.png` | Six + mixed device walk *(added this gate)* |

Legacy `01-*.png`…`05-*.png` are **non-acceptance** (lab flag off).

## Six-industry device walk

Lab path: Settings → **پروفایل صنف (آزمایشی)** → each of six + mixed → Home defaults reset.

| Profile | Expected distinct primary widget | Device shot |
| --- | --- | --- |
| manufacturedGold | موجودی مصنوعات | `lab-industry-manufactured.png` |
| meltedGold | موجودی آب‌شده | `lab-industry-melted.png` |
| currencyFx | موجودی ارز | `lab-industry-fx.png` |
| coinsBars | موجودی سکه | `lab-industry-coin.png` |
| silver | موجودی نقره | `lab-industry-silver.png` |
| jewelry | کاتالوگ جواهر | `lab-industry-jewelry.png` |
| mixed | multiple industry inventories | `lab-industry-mixed.png` |

**Claim rule:** completion requires device shots above, not unit tests alone. Unit tests only support registry expectations.

## Biometric / cloud workspace blocker

| Check | Result |
| --- | --- |
| Hardware | moto e13 reports `android.hardware.biometrics.face` — **not** proof of successful auth |
| Cloud mount on prior lab APK | Fail: `The requested resource wasn't found` after session restore |
| Isolated PocketBase lab auth + unlock chain | **Incomplete this gate** — no authenticated PB lab session exercised end-to-end on device |
| Lease expiry / logout / offline / sensitive re-auth on device | **Not exercised** — unit/widget coverage only |

Root cause hypothesis for workspace 404: stale pin / missing workspace record for restored user against `app.titangold.ir` (or wrong server), not a biometric OS failure. **Do not bypass auth.** Remaining work: spin disposable PB lab, create user+workspace, sign in on `.p6lab` with that URL, then opt-in → cold start → unlock / cancel / online fallback / lease expiry.

## Hydration failure (`com.zarplus.app` non-suffix)

| Item | Detail |
| --- | --- |
| Error | `FormatException: hydrate: journal without lines: jrn-…` |
| Code | `lib/data/local/zar_accounting_sqlite_io.dart` — fail-closed when a journal row has zero lines |
| Trigger context | Non-suffix package temporarily installed with foundation lab APK against existing local SQLite |
| Data handling | **No** destructive reset / delete / fabricated migration / silent skip performed |
| Upgrade impact | Intact journals hydrate normally; **orphan journal header without lines fails loud** (intentional integrity). Lab writes interrupted or mixed schemas can create this; production upgrades remain safe if journals are complete |
| QA isolation | Further device QA **only** on `com.zarplus.app.p6lab` |

## Regression

| Suite | Result |
| --- | --- |
| `flutter analyze --no-fatal-infos` (I1 paths) | report after run |
| `p6_i1_*` tests | report after run |
| Full `flutter test` | report PASS/FAIL/SKIP |
| Android lab APK | report |
| Windows build | report |
| GitHub CI five checks | report |

Accounting fixtures / financial engine: **not rewritten**; Home values still from canonical projectors when foundation ready.

## Requirement Coverage Matrix

| ID | Implemented | Device tested | Skipped / incomplete | Result |
| --- | --- | --- | --- | --- |
| GATE-06 / UX-01 | limited I1 only | visuals lab | final acceptance | **OPEN / REJECTED visuals** |
| UX-05/06/08/09 | themes + light/dark | lab-12…16 | — | PARTIAL |
| PRD-05 | Simple/Pro Home | lab-05/10 | — | PARTIAL |
| UX-10 / PRD-07/08 | editor + persistence | lab-06…09,17 | — | PARTIAL |
| Six industries UX | registry + lab picker | walk shots TBD/filled | product readiness of undeveloped trades | PARTIAL |
| UX-16 / SYS-13/14/16 | lease/host/login code | login shot | **biometric device chain** | PARTIAL / BLOCKED |
| UX-22 / ACC-23 / GATE-05 | no rewrite | — | — | preserved |
| SYS-01/07/11/12 | untouched | — | — | preserved |

**No ID marked ACCEPTED. P6-I1 NOT ACCEPTED.**
