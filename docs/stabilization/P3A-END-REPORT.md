# Titan Gold — گزارش پایانی P3-A (اصلاحات هدفمند پیش از Integration)

**تاریخ:** 2026-12-06  
**Worktree:** `ZAR-accounting-foundation` @ پایه `adb6329` + لایه P2.2/P3-A  
**بسته ورودی ممیز:** `TitanGold-P1-P2-P2.2-Review.zip` SHA `ccd08ebd…` (مطابقت تأیید شد)  
**محدودیت‌ها:** بدون commit / push / merge / prod / بدون شروع P3-B

---

## 1. یافته‌ها و اصلاحات دقیق

| موضوع | Expected | Actual |
|-------|----------|--------|
| اختلاف 571 vs 570 | full suite تازه با خروجی واقعی در ZIP | پس از اصلاح timeout/schema؛ شواهد `zar-p3a-flutter-full.txt` |
| حساب رشته‌ای | String فراتر از MAX_SAFE مجاز؛ Number ناامن رد | `zar_accounting_math.js` حد ۱۵ رقم برداشته شد؛ سقف محصول ۳۸ رقم؛ Dart هم‌راستا |
| hydrate | journals/lines/receipts/audits + بدون member از actorId | `hydrateInto` کامل؛ `memberUserIds` فقط از bootstrap actor |
| دوره | missing/uncovered/locked/overlap رد؛ replay پس از قفل OK | PB + Dart fail-closed؛ idempotency قبل از period |
| effectiveAt | fulfilment/openedAt = تاریخ اقتصادی | PB `ApplyObligationDelta(..., effectiveAt)` |
| Outbox برنامه | ZarAccountingOutbox واقعی | `drainOne` + تست Dart؛ harness پایتون به‌عنوان server-replay حفظ و توضیح داده شد |
| FK/integrity | روابط declarative + validate بکاپ | DDL schema 3 + validate orphan/ExactDecimal |
| Parity runner | همه caseها اجرا | `zar_accounting_parity_runner_test.dart` |
| سرور | trade validation، policy lookup، reversal، debug header | در `zar_accounting.js` / `zar_period.js` |

**Process-kill / device-level E2E:** NOT EXECUTED (فقط close/reopen DB و retry همان کلید).

---

## 2. ماتریس تست Expected vs Actual

نگاه کنید به خروجی‌های `zar-p3a-*.txt` و بخش I زیر.

---

## 3. رگرسیون Flutter نهایی

**فایل:** `docs/stabilization/zar-p3a-flutter-full.txt`  
**Actual:** `+578: All tests passed!` — exit_code 0 (~9m16s)  
**Expected:** 0 fail پس از اصلاحات P3-A — **PASS**

## 4. PocketBase integration نهایی

**فایل:** `zar-p3a-pb.txt` / `P2.1-PB-TEST-RESULTS.json`  
همه سناریوها از جمله seed دوره باز، locked period، Scenario E inject با هدر تست — **PASS**  
Node selftest — **PASS** (`zar-p3a-selftest.txt`)

## 5. Outbox

- Python server-replay harness: **PASS** (`zar-p3a-outbox-py.txt`) — صریحاً شبیه‌ساز SQLite جدا؛ نه ZarAccountingOutbox.
- Dart `ZarAccountingOutbox` enqueue/drainOne ack/reject/timeout-retry: **PASS** در `zar_accounting_p3a_corrections_test.dart`
- Process-kill سطح دستگاه: **NOT EXECUTED**

---

## 6. ماتریس parity مالی

Dart runner همه caseهای پشتیبانی‌شده را اجرا می‌کند.  
`adjustment-generic` = PARTIAL.  
Reversal در Dart PASS؛ در PB با `economicType=reversal|adjustment` + `kind=journal_reversal` پیاده شد.

---

## 7. محدودیت‌های باقی‌مانده

- Device-level kill E2E اجرا نشد.
- بکاپ ops فقط وقتی `local` Drift متصل است کامل است.
- Generic adjustment غیر از journal_reversal هنوز محدود است.
- Cutover فرم‌های واقعی به P3-B موکول است.

---

## 8. فایل‌های اصلی تغییر یافته

`zar_accounting_math.js`, `zar_accounting.js`, `zar_period.js`, `zar_accounting_ddl.dart`, `zar_accounting_sqlite.dart`, `zar_persistent_accounting_repository.dart`, `zar_post_accounting_event.dart`, `zar_accounting_ledger_store.dart`, `zar_canonical_command.dart`, `zar_accounting_outbox.dart`, تست‌ها و fixtures، گزارش‌ها.

---

## 9. Review ZIP

`docs/stabilization/TitanGold-P3A-Review.zip` + sidecar `.sha256`

---

## 10. پیشنهاد پیاده‌سازی P3-B (فقط طرح)

هدف: ثبت خرید/فروش/دریافت/پرداخت از فرم عادی → یک EconomicCommand → Accounting Core؛ بدون دوباره‌نویسی legacy.

| مسیر | UI موجود | Economic command | Journal | Physical | Person | Obligation | Outbox | Report | بازنشستگی legacy |
|------|----------|------------------|---------|----------|--------|------------|--------|--------|------------------|
| خرید طلا | Quick Add deal buy | `tradeAgreement` سپس delivery/collection | REV/COGS later | movement on delivery | AR/AP via obligations | gold receive + toman deliver | enqueue accounting_event | home/person refresh از ledger | پس از soak: خاموش کردن مسیر cash-only موازی |
| فروش | Quick Add sell | همان الگو معکوس | مشابه | مشابه | مشابه | مشابه | مشابه | مشابه | مشابه |
| دریافت وجه | Quick Add settlement receive | `collection` | Dr cash / Cr AR | cash movement | receivable↓ | fulfilment | outbox | balances | replace projector-only updates |
| پرداخت وجه | settlement deliver | `deposit` یا AP settlement | Dr liability / Cr cash | cash out | payable↓ | fulfilment | outbox | balances | مشابه |
| هزینه | cash expense entry | `expense` | Dr expense / Cr cash | cash out | — | — | outbox | P&L | — |
| انتقال صندوق | multi-cashbox transfer UI | `transfer` | cashbox↔cashbox | dual movement | — | — | outbox | cashboxes | — |

**صنف / Industry:** `ZarTradeFormConfiguration` + `ZarEnabledTradingAssets` از prefs فضای کاری؛ Quick Add فقط دارایی‌ها/فیلدهای فعال را نشان می‌دهد؛ posting همچنان به همان Accounting Core می‌رود (دو حالت تجربه، یک هسته).

**ترتیب پیشنهادی P3-B:** (1) collection از settlement receive، (2) expense، (3) tradeAgreement از deal create بدون GL درآمد تا delivery، (4) خاموش‌کردن writerهای تکراری با feature flag.

**توقف:** P3-B بدون بررسی این نتیجه آغاز نشود.
