# Titan Gold — گزارش پایانی P3-C

**تاریخ:** 2026-12-06  
**ورودی ممیز:** `TitanGold-P3B-Review.zip` SHA `87b4583755a2cb1a0471c4a0395dc352ed83bfff572851231bcb67aece0185be`  
**Worktree:** `ZAR-accounting-foundation`  
**محدودیت‌ها:** بدون commit / push / merge / production

---

## A. Exact files changed (اصلی)

### Wiring واقعی UI / shell
- `lib/repository_phase_a2_app_v2.dart` — `_saveQuickAddDraftOrThrow` → `ZarQuickAddCanonicalBridge` → `ZarCanonicalLiveWriter`
- `lib/features/editors/confirmed_quick_add_sheet.dart` — حالت کامل/جزئی/بدون + فیلدهای تحویل/تسویه
- `lib/app_core.dart` — فیلدهای `fulfillmentMode` / `deliveredQuantity` / `settledToman` روی `QuickAddDraft`
- `lib/domain/accounting/zar_quick_add_canonical_bridge.dart` — پل جدید

### موتور حسابداری
- `lib/domain/accounting/zar_cost_basis.dart` — MWA دقیق
- `lib/domain/accounting/zar_post_accounting_event.dart` — trade چنددارایی، delivery buy/sell+COGS، advances، prepayment، depositRefund، openingInventory
- `lib/domain/accounting/zar_canonical_live_writer.dart` — API چنددارایی
- `lib/domain/accounting/zar_trade_obligation.dart` — `economicKind` / linkedTrade
- `lib/domain/accounting/zar_accounting_types.dart` / `zar_default_coa.dart` / `zar_accounting_reports.dart` / ledger store

### Persistence / server
- `lib/data/local/zar_accounting_sqlite.dart` — پیش‌فرض `syncStatus=provisional`
- `lib/data/local/zar_persistent_accounting_repository.dart`
- `server/pb_hooks/zar_accounting.js` — openingPayable، payablePayment، advances، multi-asset trade، delivery PARTIAL

### Tests
- `test/accounting/zar_accounting_p3c_scenarios_test.dart` — A–G + WAC + USD + bridge
- `test/accounting/zar_accounting_p3c_ui_bridge_test.dart` — widget onSave → SQLite

## B. Actual UI call graph

```
ConfirmedQuickAddSheet._save (line ~620)
  → widget.onSave(draft)
       ↑ wired in repository_phase_a2_app_v2.dart (~1230)
  → _saveQuickAddDraftOrThrow
       → _store.saveRecord (ops presentation only)
       → if foundationEnabled:
            _ensureAccountingCoreReady()
            ZarQuickAddCanonicalBridge.postFromQuickAddDraft
              → ZarCanonicalLiveWriter.postTradeAgreement / postDelivery / …
                → ZarPersistentAccountingRepository.post
                  → ZarPostAccountingEvent + SQLite commitReceipt(provisional)
```

**Dual financial write ممنوع** وقتی foundation روشن است.

## C. Implemented economic types

| Type | Dart | PB | Notes |
|------|------|-----|-------|
| opening / OAR / OAP | PASS | PASS | |
| collection (recognized AR only) | PASS | PASS | |
| deposit / depositRefund | PASS | PASS / depositRefund | |
| payablePayment (recognized AP only) | PASS | PASS | no client `recognizedLiability` |
| supplierPrepayment / customerAdvance | PASS | PASS | |
| tradeAgreement multi-asset | PASS | PASS | gold+USD |
| delivery buy recognition + cost | PASS | PARTIAL | PB movement/obligation; full inv/COGS on Dart |
| delivery sell + COGS | PASS | PARTIAL | blocked without cost basis |
| openingInventory | PASS | NOT EXECUTED | lab/fixture |
| expense / transfer | PASS | PASS | |
| adjustment/reversal | PASS | PASS | |

## D. Recognized vs operational obligations

`ZarObligationEconomicKind`: executoryTrade, recognizedReceivable, recognizedPayable, customerAdvance, supplierPrepayment, customerDeposit, custody.

Collection فقط روی `recognizedReceivable`.  
payablePayment فقط روی `recognizedPayable`.  
پیش‌پرداخت/پیش‌دریافت حساب جدا (supplier_advances / customer_advances).

## E. Cost basis

Moving weighted average در `ZarMovingWeightedAverage` برای طلای آب‌شده و USD (`inventory_fx`).  
Policy versioned.  
فروش بدون لایه هزینه → **BLOCKED**.

## F. Scenarios A–G

همه در `zar_accounting_p3c_scenarios_test.dart` → **PASS** (شواهد `zar-p3c-scenarios.txt`).

## G. Weighted average + USD

WAC: 150g / 1.6B → فروش 30g → COGS 320M، مانده 1.28B — PASS  
USD managerial: 1000@100k → فروش 400@110k → margin 4M managerial — PASS (نه سود قانونی FX)

## H. PocketBase parity

P2.1 suite + انواع جدید. Delivery/COGS کامل روی PB: **PARTIAL**.  
ماتریس فیلدبه‌فیلد کامل همه caseهای فروش: **PARTIAL**.

## I. Offline integration

Local commit = `provisional`. Outbox drain → acknowledged.  
HTTP از shell برنامه + process-kill دستگاه: **NOT EXECUTED**.

## J. Screenshots / UI press evidence

- Screenshots دستگاه: **NOT EXECUTED**
- Callback ثبت → SQLite balances: PASS (`zar_accounting_p3c_ui_bridge_test.dart`)
- پر کردن کامل همه فیلدهای ConfirmedQuickAddSheet زیر Persian formatters: **PARTIAL** (callback wiring در shell اثبات شد؛ E2E فرم شکننده)

## K. Full regression

```
flutter test → 594 passed / 0 failed
(docs/stabilization/zar-p3c-flutter-full.txt)

P3-C key accounting + UI bridge → 16 passed
(docs/stabilization/zar-p3c-key-tests.txt)

PB P2.1 → all PASS including Scenario E
(docs/stabilization/zar-p3c-pb.txt)
```

## L. Remaining blockers

1. PB delivery هنوز inventory/COGS کامل را mirror نمی‌کند (PARTIAL)
2. Outbox HTTP از shell واقعی + device kill: NOT EXECUTED
3. Screenshots دستگاه: NOT EXECUTED
4. جواهرات / specific identification: roadmap
5. تسعیر رسمی FX: نیازمند AccountingPolicy تأییدشده
6. Cutover تولیدی foundation برای همه کاربران: lab flag

## M. Legacy writer retirement

با `foundationEnabled && !legacyFinancialWritersActive` مسیر مالی فقط Canonical است.  
بازنشستگی کامل projectorهای قدیمی: **NOT COMPLETE** (منتظر soak).

## N. Review ZIP

`docs/stabilization/TitanGold-P3C-Review.zip`  
SHA-256: فایل sidecar `.sha256` کنار ZIP مرجع است.  
شامل shell/store/repository callsites.

---

**Stop:** پس از P3-C متوقف. Production deploy انجام نشد.
