# TITAN GOLD — P6 UX Redesign (Design Only)

**Branch:** `feature/p6-ux-redesign`  
**Base:** `feature/p5-financial-reporting` (`232c261`)  
**Status:** Draft design review — **no functional UI implementation**  
**Constraint:** Persian/RTL · professional gold & FX traders · Simple ≠ second ledger

## Visual preview (open these)

| Deliverable | Link |
| --- | --- |
| **Interactive prototype** (10+ screens, 3 themes × light/dark) | [`prototype/index.html`](./prototype/index.html) |
| Direction 1 — Emerald home | [`mockups/p6-dir1-emerald-home.jpg`](./mockups/p6-dir1-emerald-home.jpg) |
| Direction 2 — Graphite cashbox | [`mockups/p6-dir2-graphite-cashbox.jpg`](./mockups/p6-dir2-graphite-cashbox.jpg) |
| Direction 3 — Ivory simple reports | [`mockups/p6-dir3-ivory-reports.jpg`](./mockups/p6-dir3-ivory-reports.jpg) |
| Blueprint (prior) | [`../TITANGOLD-P6-UX-BLUEPRINT.md`](../TITANGOLD-P6-UX-BLUEPRINT.md) |

> After push: open the prototype via GitHub  
> `https://htmlpreview.github.io/?https://github.com/sepehrraeisi/ZAR/blob/feature/p6-ux-redesign/docs/design/p6/prototype/index.html`  
> or download/`file://` open locally.

## Three visual directions

1. **Emerald / Champagne** — deep green surfaces, warm champagne gold accents, soft ivory type.
2. **Graphite / Refined Gold** — cool charcoal structure, thin gold rules, high contrast amounts.
3. **Ivory / Restrained Gold** — paper-like light field, minimal gold for hierarchy only.

Each direction ships **light + dark** tokens in the prototype theme switcher.

Avoided: purple SaaS gradients, oversized empty hero voids, generic KPI masonry, English-first chrome.

## Navigation map (proposed)

```
Bottom nav (RTL visual priority):
  امروز · صندوق · اشخاص · ثبت · بیشتر

بیشتر →
  گزارش‌ها (ساده | حرفه‌ای*)
  سرمایه و نرخ بازار*
  پشتیبان / بازیابی
  اعضا و دسترسی*
  تنظیمات و پروفایل کسب‌وکار
  درباره

* permission-gated (canViewSensitive / canViewProfessional / manage)
```

## Current → proposed screen mapping

| Current surface | Proposed P6 surface | Notes |
| --- | --- | --- |
| `PhaseA2HomeScreen` tabs | **امروز** dashboard | Brand + today’s dues + one CTA row |
| `CashboxScreen` | **صندوق یکپارچه** | Physical / money / movement layers |
| `CashboxCatalogScreen` | Till / branch picker sheet | Multi-cashbox + transfer wizard |
| `OperationalPeopleScreen` | **اشخاص** list | Search + confirmed/pending chips |
| Person detail (ops) | **حساب شخص** | AR/AP · advances · executory · custody |
| `ConfirmedQuickAddSheet` | **ثبت سریع** intents | Profile-driven chips; effect preview |
| Pending / calendar | **سررسیدها** | Actionable overdue strip |
| `OperationalHistoryScreen` | **تاریخچه** timeline | Economic type + sync state filters |
| Daily ops report | Simple reports subset | Same canonical numbers |
| `FinancialReportsHubScreen` | Simple + Professional hubs | Journal/GL/TB/Inventory **views** land here |
| Capital / market (hub tiles) | **سرمایه** + **نرخ بازار** | Managerial quotes; no MTM journals |
| `BackupScreen` | Backup / restore | Separate from theme prefs |
| Membership admin | Members & permissions | Sensitive ≠ Professional |
| Industry / experience prefs | Onboarding + settings | Never mutates ledger |
| Coin/FX catalogs | Settings → catalogs | Hidden when profile excludes |

Unsupported specialized jewelry/silver/coin workflows stay **roadmap** badges — never fake-ready.

## Adaptive profiles

| Profile | Shortcuts | Hidden |
| --- | --- | --- |
| Gold-only | خرید/فروش طلا، عیار، WAC | FX Quick Add defaults |
| FX-only | USD/AED، درآمد 4400 | Gold fineness density |
| Mixed | Dual chips | — |
| Future jewelry/silver/coin | Roadmap empty states | Not offered as working |

Profile / Simple↔Professional **never** changes balances.

## Design tokens (summary)

See CSS variables in `prototype/index.html` (`--tg-*`). Shared structure:

- Type: Vazirmatn / system Persian stack; amounts `tabular-nums`, ≥18sp body for money.
- Radius: 12–16dp interactive only; no card-for-decoration.
- Motion: 2–3 intentional transitions (nav, sheet, amount reveal).
- States designed: empty · loading · offline · sync error · permission denied.

## Owner decision needed before implementation

1. Pick primary visual direction (1 / 2 / 3) and default light vs dark.
2. Approve nav IA (bottom five).
3. Confirm Professional report list order.
4. Then only: implement Flutter UI against approved tokens — no parallel ledger.
