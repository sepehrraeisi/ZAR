# Titan Gold — P4 UAT Completed Attempt Report

**Date:** 2026-12-06  
**Base:** `adb6329311db71989e6bba04e2cf8cbd5f3a3571`  
**Prior package unchanged:** `TitanGold-P4-UAT-Review.zip`  
**SHA-256:** `63A9D5BD900F35D1A8D342CEF919CB3248E7E3A73D694F224B527B9A68731637`  
**No commit / no push / no production / no P5.**

## M. Verdict

**P4 acceptance = NOT CLOSED.**

Unlocked-device interactive session was achieved. Real UI navigation, person creation, Quick Add surfaces, and Windows desktop shell were exercised with screenshots.  
Durable financial postings through Quick Add (gold/USD/settlements with Expected vs Actual balances in Home/Cashbox/People) were **not** completed: Flutter TextField entry via ADB keyevents is unstable (keyboard layout shift + Persian amount formatting), and submit did not produce durable home/cashbox balance changes in this session.

Server HTTP A–F + local atomicity evidence from prior UAT pack remain valid and are carried forward.

---

## A. Environment

| Item | Result |
|------|--------|
| moto e13 | Unlocked (`isKeyguardShowing=false`); USB connected |
| Extra device | M8L_PLUS also attached (not used as primary) |
| Android app | `com.zarplus.app` debug with prior lab APK |
| Windows | `flutter_app.exe` running with lab define |
| PocketBase disposable | Ready via harness; cloud sync through app **NOT EXECUTED** this session |
| Screenshots dir | `docs/stabilization/p4-uat-completed-screenshots/` |

---

## Executed on real UI (PASS / PARTIAL)

| Step | Status | Evidence |
|------|--------|----------|
| Unlock + Home empty state | PASS | `01-home-unlocked.png`, `09-relaunch.png`, `42-home.png` |
| People: create `UATSupplier1`, `UATCustomer1` | PASS | `12-person-saved.png`, `13-two-people.png` |
| Open Quick Add → Buy → Gold | PASS | `03`–`05`, `14` |
| Modes کامل / جزئی / بدون | PASS (UI) | multiple shots |
| Fill weight=100, price=10,000,000 visible in form | PARTIAL | `34-after-submit.png` UI dump texts `۱۰۰` + `۱۰٬۰۰۰٬۰۰۰` |
| Submit → durable Home/Cashbox change | FAIL / NOT ACHIEVED | Home remained `طلا ۰ گرم` / `۰ تومان` |
| Windows desktop home | PASS (launch+shot) | `W-windows-app.png` |
| Cashbox / person balance reconciliation after trade | NOT EXECUTED | blocked on missing durable trade |
| Offline / restart / PB sync / idempotency | NOT EXECUTED | |
| Two-client convergence | NOT EXECUTED | Windows+Android both up but no shared disposable cloud session completed |
| Backup/restore | NOT EXECUTED | |
| Industry profiles + Simple/Professional | NOT EXECUTED | |
| Auth role matrix beyond prior P2.1 | NOT EXECUTED this session (prior P2.1 partial remains) | |

---

## C. Expected vs Actual (interactive day)

Independent expected values prepared for Scenario A style buy:

| Metric | Expected | Actual (UI/Home after attempts) | Status |
|--------|----------|----------------------------------|--------|
| Physical gold after partial 40/100 @10M | 40 g | 0 g | FAIL (posting not durable) |
| Inventory carrying | 400M | 0 | FAIL |
| Recognized AP | 400M | 0 | FAIL |
| Remaining payment | 1B | n/a | NOT EXECUTED |

Form-only actuals (before successful durable save):

| Field | Expected entry | Actual on form (shot 34) |
|-------|----------------|---------------------------|
| Weight | 100 | ۱۰۰ |
| Price/g | 10000000 | ۱۰٬۰۰۰٬۰۰۰ |
| Party | UATSupplier1 | UATSupplier1 |

Later attempts showed price field pollution (`۱,۰۰۰,۰۰۰,۰۱۰,۰۰۰,۰۰۰,۱۰۰` in `47-home-final.png`) when keyevents repeated — automation defect surface; treat as UAT blocker for unattended ADB entry, not as closed financial PASS.

---

## D. Atomicity / server carry-forward

From `TitanGold-P4-UAT-Review.zip` (unchanged):

- PB HTTP A–F failCount 0  
- Deal+settlement opsWriter co-commit tests PASS  
- Flutter 610 passed  

Not re-litigated here except regression rerun below.

---

## J. Defects observed in real UI session

1. **ADB/Flutter IME entry unreliable** for Quick Add amount fields (keyboard covers/shifts EditText bounds; DEL clear incomplete with Persian digit formatting). Blocks unattended UAT of money paths.  
2. **Submit tap from accessibility tree** easy to mis-hit when keyboard open (button y changes).  
3. **کامل buy with empty cashbox** likely rejects full settle of 1B (not confirmed via snackbar capture) — prefer جزئی/بدون or seed cash first for UI day.

No new architecture added. No production changes.

---

## K. Fresh regression

`flutter test`: **610 passed / 0 failed** — `P4-UAT-COMPLETED-FLUTTER-FULL.txt`

---

## L. Remaining for CLOSED

1. Owner-assisted or instrumented durable Quick Add save (one gold buy with Home≠0).  
2. Then cashbox/people matrix, offline, PB disposable sync, two-client, backup, profiles/modes.  
3. Keep lab define; disposable PB URL on LAN IP `192.168.8.216` for device.

### Owner 60-second assist

On unlocked moto e13, in already-open app:

1. ثبت سریع → خرید → طلا → UATSupplier1  
2. جزئی → وزن ۱۰۰ → قیمت ۱۰۰۰۰۰۰۰ → تحویل ۴۰ → پرداخت خالی  
3. ثبت خرید طلا  
4. Confirm Home shows طلا ۴۰ گرم  

Then notify agent to continue sync/offline/two-client.

---

## Packages

| File | Role |
|------|------|
| `TitanGold-P4-UAT-Review.zip` | Prior UAT — **do not modify** |
| `TitanGold-P4-UAT-Completed-Review.zip` | This attempt’s screenshots + report + sources |

## Continuation after owner save (same evening)

Owner confirmed manual Quick Add save. Verified on device:

| Check | Actual | Status |
|-------|--------|--------|
| Home physical gold | 40g | PASS |
| Cashbox gold 999.9 | 40g | PASS |
| Supplier remaining delivery | 60g ��� | PASS |
| Supplier toman debt | 533,280,000 ���� | RECORDED |
| Home ops ���������� card | 0 ���� | GAP vs person debt |
| Force-stop + relaunch retains 40g + activity | yes (a11y dump) | PASS |
| Purity | 999.9 (not 750) | DIVERGED from intended lab fixture |

Screens: `50`�`61`, matrix `MATRIX-after-owner-save.md`.

Still NOT CLOSED for full day / offline / PB sync / two-client / backup.
