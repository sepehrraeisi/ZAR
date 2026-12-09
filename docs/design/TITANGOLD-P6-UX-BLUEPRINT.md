# TITAN GOLD — P6 UX Blueprint (conceptual only)

**Status:** Design proposal for post-P5 approval. **No P6 implementation in this PR.**  
**Date:** 2026-12-08  
**Audience:** Owner + design/engineering  
**Constraint:** Persian/RTL, Material 3 tokens in `DESIGN.md` / `ZarTheme`; gold-shop operational density — not a generic SaaS dashboard clone.

---

## 1. Current screen inventory (as-is)

| Area | Primary surfaces | Pain |
| --- | --- | --- |
| Home / shell | `PhaseA2HomeScreen` tabs | Mixed ops + settings gravity; weak “what matters today” hero |
| Cashbox | `CashboxScreen` + tabs | Physical + journal + transfer crowded; reports buried in overflow |
| People | `OperationalPeopleScreen` + person detail | Balances vs executory/custody hard to narrate |
| Quick Add | `ConfirmedQuickAddSheet` | Powerful but long; mode/profile shortcuts weak |
| Settlements / pending | pending + calendar | Overdue story split across calendar and daily report |
| Reports | Daily ops report + new P5 financial hub | Two report worlds; Professional depth still sparse UI |
| Backup / settings | `BackupScreen` sections | Membership, export, shop name, theme compete |
| Accounting prefs | UI mode prefs + industry draft | Mode vs permission confusion risk (P5 gated correctly in code) |

---

## 2. Proposed information architecture

```
Bottom nav (RTL order visual L←R content priority):
  امروز (Today) · صندوق · اشخاص · ثبت سریع · بیشتر

بیشتر → تنظیمات · گزارش‌ها · پشتیبان · اعضا · درباره
گزارش‌ها → ساده (default) | حرفه‌ای (permission-gated)
```

Principles:

- One primary job per root tab.
- Financial Professional never replaces Simple; it drills the same numbers.
- Business profile (gold-only / FX / mixed) changes **shortcuts and empty states**, never ledger rules.

---

## 3. Home dashboard architecture (“امروز”)

First viewport composition (not a KPI dashboard wall):

1. Shop brand / workspace name (hero signal).
2. One sentence status: “امروز: N سررسید · صندوق آماده”.
3. One CTA row: ثبت سریع · سررسیدها · گزارش روز.
4. Below fold: overdue strip, then recent activity.

Avoid: stat-pill clusters, multi-card masonry, purple gradients, English-first chrome.

---

## 4. Unified cashbox

Single surface with three clear layers:

1. **Physical** — owned vs custody quantities per asset (canonical projector).
2. **Money** — TOMAN per till + entity total.
3. **Movement** — transfer / deposit / expense as explicit economic actions.

Navigation: till picker sticky; “گزارش‌های مالی” as first-class entry (not only overflow).  
Multi-cashbox: transfer wizard with from/to confirmation and zero entity P&L messaging.

---

## 5. People and account detail

Person hub sections:

- مانده شناسایی‌شده (AR/AP)
- پیش‌دریافت / ودیعه
- تعهد اجرایی (off-sheet)
- امانت
- تاریخچه اسناد با drill به رویداد حسابداری

Never collapse gram/FX quantities into a fake TOMAN-only total without showing native units.

---

## 6. Quick Add

Keep confirmed sheet, restructure into:

1. Intent chips driven by profile (خرید طلا / فروش ارز / ودیعه / …).
2. Party → asset → qty → rate → cashbox → settle now?
3. Preview of **accounting effect** in plain language (“درآمد ثبت نمی‌شود تا تحویل”).

Mode change and profile change must show zero journal side effects (already a P5 rule).

---

## 7. Transactions / history

Unified timeline with filters: نوع رویداد اقتصادی، صندوق، شخص، قطعی/موقت.  
Row opens document viewer: journal lines + source event + export.

---

## 8. Simple vs Professional experiences

| | Simple | Professional |
| --- | --- | --- |
| Goal | Answer money questions | Audit and close |
| Entry | Cards from canonical reports | List: Journal, GL, TB 6-col, BS, P&L, CF, Inventory, Capital A–D |
| Gate | Always when ledger ready | `canViewProfessionalReports` + feature flag |
| Export | CSV/PDF of same objects | Same exporters, denser columns |

---

## 9. Business-profile shortcuts

- **Gold-only:** hide FX Quick Add defaults; emphasize fineness and WAC.
- **USD/FX:** surface FX inventory and 4400 revenue language.
- **Mixed:** dual chips; warn on wrong-till delivery.

Profiles never invent accounts or bypass CAS.

---

## 10. Reports IA (post-P5)

```
گزارش‌ها
  ├─ روزانه عملیاتی (موجود)
  ├─ خلاصه ساده (P5 hub)
  └─ حرفه‌ای
       ├─ دفتر روزنامه / کل / معین
       ├─ تراز آزمایشی ۶ستونه
       ├─ ترازنامه / سود و زیان / جریان نقد
       ├─ ارزیابی موجودی
       └─ سرمایه (A/B/C/D) + نرخ بازار (مدیریتی)
```

---

## 11. RTL, responsive, empty & offline

- RTL-first layouts; trailing chevrons point “into” content.
- Phone-first; tablet: list+detail for Professional ledgers.
- Empty states explain next action (“اول افتتاحیه یا موجودی اولیه”).
- Offline: show provisional badge; never claim complete sync.
- Accessibility: large toman figures, Persian digits, 48dp targets.

---

## 12. Motion (intentional, sparse)

1. Today status line cross-fade on day change.
2. Quick Add preview slide when economics change.
3. Report completeness chip color settle (complete/incomplete).

No decorative parallax.

---

## 13. Explicit non-goals for P6

- Rebuilding the ledger engine
- Tax forms / official Iranian e-invoice UI
- Auto MTM journals from market quotes
- Replacing PocketBase admin

---

## 14. Suggested delivery slices (when approved)

1. IA + Today tab shell  
2. Cashbox unification polish  
3. Person hub off-sheet clarity  
4. Professional ledger screens (consume P5 objects)  
5. Profile shortcut packs  
6. Visual QA on Samsung + moto e13  

Each slice: branch → CI → PR; no prod without owner ok.
