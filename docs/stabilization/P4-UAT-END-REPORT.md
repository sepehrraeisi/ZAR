# Titan Gold — P4 Operational Acceptance (UAT) Report

**Date:** 2026-12-06  
**Base SHA:** `adb6329311db71989e6bba04e2cf8cbd5f3a3571`  
**Worktree:** `ZAR-accounting-foundation`  
**Prior package preserved:** `TitanGold-P4-Final-Review.zip`  
**SHA-256 (unchanged):** `1A6E15C43FB967B58341F5A2EFD94674D0D2A3FABF5AA0F2FADCB9DC73DACD68`  
**No commit / no push / no merge / no production.**

## M. Verdict

**P4 acceptance = NOT CLOSED.**

Mandatory operational paths that actually passed: disposable PocketBase HTTP A–F; local SQLite ops+accounting+outbox atomicity for deals **and** settlements (with failure injection); Flutter regression; partial HTTP authorization from P2.1 suite.

Mandatory operational paths still blocked or not executed: interactive Quick Add working-day on unlocked device, cashbox/customer UI equivalence screenshots, offline app sync, two-client app convergence, app backup/restore, full role matrix (read-only / revoked), industry profile UI acceptance.

P5 must not start. Commercial readiness is not claimed.

---

## A. Environment diagnostics (executed)

Artifact: `docs/stabilization/P4-UAT-ENV.txt`

| Item | Result |
|------|--------|
| Flutter | 3.47.2 stable |
| Dart | 3.13.2 |
| Android SDK / ADB | SDK `platform-tools\adb.exe` (not on PATH by default) |
| Physical device | **moto e13** `ZY22HS8MV4` Android 13 — USB connected |
| Device lock | **PIN/keyguard active** — interactive UI blocked without owner unlock |
| Emulators | none |
| Windows desktop | toolchain present; prior run failed on `install_code_assets` file-lock (MSB8066); retry attempted after clean |
| PocketBase | `.tools/pocketbase.exe` **0.40.4** |
| Disposable DB | tempfile PB data dirs in harness |
| Prior ZIP hash | verified match |

---

## B. PocketBase HTTP outputs

Command:
```text
python server/tests/pocketbase_accounting_p4_final_test.py --pocketbase .tools/pocketbase.exe
```

Artifacts:
- `docs/stabilization/P4-UAT-PB-HTTP-RESULTS.json`
- `docs/stabilization/P4-UAT-PB-HTTP-RERUN.txt` (fresh re-run, **failCount: 0**)

Actual authenticated HTTP against disposable PB 0.40.4 with migrations + hooks. Node selftest was not used as substitute.

---

## C. Expected vs Actual numerical matrix

| Scenario | Metric | Expected | Actual | Status |
|----------|--------|----------|--------|--------|
| A | Physical gold | 40 | 40 | PASS |
| A | Inventory | 400M | 400M | PASS |
| A | Recognized AP | 400M | 400M | PASS |
| A | Unrecognized | 600M | 600M | PASS |
| A | Remaining payment | 1B | 1B | PASS |
| B | Inventory / AP / advance / unrecognized / remaining | 400M / 100M / 0 / 600M / 700M | match | PASS |
| B | Complete lifecycle → 0 open | 0 | 0 | PASS |
| C | Qty / carrying / COGS / rev / GP | 120 / 1.28B / 320M / 390M / 70M | match | PASS |
| C | After PB restart | same | same | PASS |
| D | Concurrent 80+80 | 1 ok, rem 20 | ok=1 reject=1 rem=20 | PASS |
| E | USD rem / carry / COGS / rev / margin | 600 / 60M / 40M / 44M / 4M | match | PASS |
| F | Partial+full pay AP/advance/delivery | 0 / 600M / 60 → 0 | match | PASS |

Dart parity: `zar_accounting_p4_persist_cost_test.dart` (incl. prior-AP settle + WAC reopen).

---

## D. Atomicity evidence

**Prior contradiction:** report claimed ops+acct+outbox PASS while shell saved ops after accounting commit.

**Fix applied in this UAT:**
1. Deal trades: `runAtomic(..., opsWriter:)` + `insertOpsDealRaw` + `adoptUiDeal`.
2. Settlements: `insertOpsSettlementRaw` + co-commit in Quick Add opsWriter + `adoptUiSettlement` (no second persist).

**Injection coverage (actual shell persistence path):**
- `before_ops` → rollback events + deals
- `after_ops` → rollback settlement + events
- co-commit success for deal and settlement

Artifact/tests: `test/accounting/zar_accounting_p4_uat_atomicity_test.dart`  
Rerun log: `docs/stabilization/P4-UAT-ATOMICITY-RERUN.txt` — **All tests passed**

Soft gap: reminder-rule rows for settlements are memory-adopted after co-commit (not raw-inserted in the same txn yet).

---

## E. Real application screenshots

| Surface | Status | Evidence |
|---------|--------|----------|
| Android debug launch with `ZAR_ACCOUNTING_FOUNDATION_LAB=true` | **PARTIAL** | `P4-UAT-FLUTTER-RUN-ANDROID.txt` — uninstall of versionCode 20126 then install; Flutter run attached; VM Service up |
| Interactive Home / Cashbox / People / Quick Add (Android) | **BLOCKED** | Device keyguard PIN; screenshot `p4-uat-screenshots/E-lockscreen-blocked.png` / `06-tmp.png` |
| Windows desktop launch with lab define | **PARTIAL** | `P4-UAT-FLUTTER-RUN-WINDOWS.txt` — built `flutter_app.exe`, Impeller GL, Flutter run key commands, process `flutter_app` PID live |
| Windows UI screenshot / Quick Add day | **NOT EXECUTED** | `flutter screenshot` unsupported on Windows; OpenGL/Impeller window not captured by desktop grab while other windows foreground |

Foundation flag wiring: `main.dart` calls `enableLiveIntegrationLab()` when lab define is set and `!kReleaseMode`. Confirmed in source; interactive UI confirmation still needs unlocked Android or visible desktop session.

**Owner action required:**
1. Unlock moto e13 (enter PIN) while USB connected; keep screen awake.
2. Bring `flutter_app` window to foreground on primary monitor for Windows UI walk-through.
3. Continue Quick Add working-day + screencap.

---

## F. Offline sync (actual app)

**NOT EXECUTED** — blocked by lockscreen; no interactive offline/outbox drain through app process.

Server idempotency/replay pieces exist in P2.1 harness (timeout retry replay PASS) but are **not** a substitute for app outbox drain.

---

## G. Two-client convergence

**NOT EXECUTED** at app-instance level.  
Scenario D concurrent sale PASS is **HTTP-only** (two authenticated clients) — reported separately, not as device PASS.

---

## H. Backup/restore

**NOT EXECUTED** through actual app flow.

---

## I. Authorization

| Role / case | Status | Evidence |
|-------------|--------|----------|
| Unauthenticated post | PASS (401) | P2.1 HTTP |
| Unauthorized non-member | PASS (403) | P2.1 HTTP |
| Direct journal create | PASS (403) | P2.1 HTTP |
| Client-supplied journals | PASS (400) | P2.1 HTTP |
| Owner posting | PASS (200 opening) | P2.1 HTTP |
| Read-only user | **NOT EXECUTED** (role not implemented in lab) | — |
| Revoked user | **NOT EXECUTED** as dedicated case | — |
| Cross-workspace | covered as unauthorized non-member | PARTIAL |

Lab policy remains owner-only for financial posting — temporary, not commercial permission architecture.

Artifact: `docs/stabilization/P4-UAT-PB-AUTH-RESULTS.json` (+ `P4-UAT-PB-AUTH-P2_1.txt`)

---

## J. Defects found and fixed

1. **PB settle cap ignored prior open AP** on subsequent delivery → fixed in `zar_accounting.js` + Dart engine (enabled Scenario B complete).
2. **P4-Final harness seeding** missing idempotencyKey/period → fixed; suite runnable.
3. **Atomicity contradiction (deals)** → opsWriter co-commit.
4. **Atomicity gap (settlements)** → `insertOpsSettlementRaw` + Quick Add co-commit + atomicity tests.
5. **Android debug cleartext manifest merge** → `tools:replace` on debug manifest.
6. **INSTALL_FAILED_VERSION_DOWNGRADE** (debug code 1 vs installed 20126) → flutter uninstall+reinstall succeeded.

---

## K. Fresh full regression

- PB HTTP A–F re-run: **failCount 0**
- Atomicity + persist suite: **All tests passed** (13)
- Full `flutter test`: **610 passed / 0 failed** (`P4-UAT-FLUTTER-FULL.txt`)

---

## L. Remaining blockers for CLOSED

1. Owner unlocks moto e13 PIN for interactive Quick Add working-day + screenshots.
2. Actual offline outbox drain through app process + lost-response retry.
3. Two isolated app instances convergence (not HTTP-only).
4. App backup/restore including pending outbox.
5. Reminder-rule durable co-commit with settlements (soft).
6. Read-only / revoked role HTTP cases once roles exist.
7. Industry profile + Simple/Professional mode UI acceptance.
8. Encrypted Android reopen QA.
9. Windows desktop run if Android remains locked (clear file locks / close prior runners).

---

## Working-day matrix (section 6)

**NOT EXECUTED** — no interactive unlocked app session. Expected values were prepared independently for server A–F only (section C).

---

## Industry acceptance (section 12)

**NOT EXECUTED** on device.

---

## Status legend used

- PASS — required test executed successfully  
- FAIL — executed and failed  
- PARTIAL — subset verified  
- NOT EXECUTED — not run  
- BLOCKED — dependency/environment prevents progress  

---

## Owner requirements (exact)

```text
1) Unlock moto e13 (PIN) while USB attached; leave screen on.
2) Confirm: adb -s ZY22HS8MV4 shell dumpsys window | findstr isKeyguardShowing
   → isKeyguardShowing=false
3) App already running via:
   flutter run -d ZY22HS8MV4 --dart-define=ZAR_ACCOUNTING_FOUNDATION_LAB=true
   (or restart that command)
4) Create synthetic test workspace only; do not use production.
5) Optional disposable PB:
   .tools\pocketbase.exe serve --http=127.0.0.1:<port> --dir=<temp>
   flutter run ... --dart-define=ZAR_SERVER_URL=http://127.0.0.1:<port>
6) For Windows path: close any locking Debug runner, then
   flutter clean (windows only if needed) && flutter run -d windows --dart-define=ZAR_ACCOUNTING_FOUNDATION_LAB=true
```
