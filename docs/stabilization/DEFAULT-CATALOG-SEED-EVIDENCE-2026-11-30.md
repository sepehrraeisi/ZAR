# Default catalog seed (weights + TOMAN + cloud push) — Evidence

تاریخ UTC: 2026-11-30  
مرجع: `PRODUCT-BACKLOG-POST-RC2-2026-11-30.md` §P2 کاتالوگ پیش‌فرض

## Scope

- Official coin seeds now carry market `defaultWeightGrams` +
  `defaultFineness` (تمام/نیم/ربع ۹۰۰؛ یک‌گرمی ۹۹۹).
- Currency seed adds **TOMAN** (plus existing USD/AED/…).
- Local `ensureReady` still inserts missing ids only (never overwrites edits).
- Cloud hybrid repo after online snapshot: seeds local gaps then upserts
  newly added defaults to the server (`ensureDefaultCatalogs`).

## Verification

- Targeted catalog/offline/coin tests Pass
- Full `flutter test` — **433** All tests passed
