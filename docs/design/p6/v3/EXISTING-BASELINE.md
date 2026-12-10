# Existing Titan Gold UI — Quality Baseline

P6 redesign must **beat** this baseline, not discard it. Source: live Flutter app (`ZarTheme` / `DESIGN.md`) + Device QA screenshots APK 20119.

## Captured screenshots (actual app)

| File | Screen |
| --- | --- |
| [baseline/existing-cash-transfer-in.png](./baseline/existing-cash-transfer-in.png) | صندوق · مانده و گردش |
| [baseline/existing-cash-transfer-out.png](./baseline/existing-cash-transfer-out.png) | صندوق · جریان خروجی |
| [baseline/existing-cash-transfer-form.png](./baseline/existing-cash-transfer-form.png) | شیت انتقال بین صندوق‌ها |

## Navigation that already works

```
خانه · صندوق · تقویم · اشخاص · تاریخچه
FAB خانه: ثبت سریع
صندوق actions: دریافت · پرداخت · سایر عملیات
```

Code: `lib/repository_phase_a2_app_v2.dart` NavigationBar + `ConfirmedQuickAddSheet`.

## Strengths to preserve

1. **Operational density** — tool for daily shop work, not a marketing dashboard.
2. **Persian-first RTL** — Vazirmatn, Persian digits, start-aligned hierarchy.
3. **Calm paper / charcoal** — elevation 0; hierarchy from surface tones + hairlines (`DESIGN.md`).
4. **Gold as accent only** — never means profit; semantic green/red for in/out.
5. **Cashbox craft** — tabs (مانده و گردش / تحویل / تعهدها), dual balance cards, filter chips, day strip, timeline, strong action row.
6. **Form craft** — filled inputs r14, floating labels, focused gold border, clear primary CTA.
7. **Home rhythm** — shop header → cash hero → commitments → overdue / today lists (`PhaseA2HomeScreen`).
8. **Touch targets & FAB** — ثبت سریع reachable without hunting.

## Key screen paths

| Surface | Path |
| --- | --- |
| Theme | `lib/features/theme/zar_theme.dart` |
| Home | `lib/main_phase_a2.dart` → `PhaseA2HomeScreen` |
| Cashbox | `lib/features/inventory/cashbox_screen.dart` |
| People | `lib/features/people/operational_people_screen.dart` |
| Quick Add | `lib/features/editors/confirmed_quick_add_sheet.dart` |
| Reports hub | `lib/features/reports/financial_reports_hub_screen.dart` |

## Why P6.2 failed relative to this baseline

| Existing app | Rejected P6.2 |
| --- | --- |
| Dense operational lists & filters | Sparse generic card grids |
| Real Material controls & sheets | Placeholder HTML inputs |
| Professional iconography | Emoji / toy chips |
| Proven cashbox workflow | Restyled wireframes |
| Consistent type scale | Uneven “template” typography |

**Rule:** any proposed concept must show a *measurable* upgrade in hierarchy, brand, and industry adaptivity while keeping the operational clarity above.
