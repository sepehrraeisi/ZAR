# P6.2 Navigation Map

## Mobile (Android phone)

```
Bottom nav (RTL visual order right→left priority):
  امروز · صندوق · اشخاص · ثبت · بیشتر
```

| Tab | Primary surface | Secondary |
| --- | --- | --- |
| امروز | Home dashboard (progressive capital) | Due strip · Quick Add CTA · Notifications |
| صندوق | Unified cashbox (physical / money / movement) | Multi-cashbox sheet · Transfer · Delivery · Capital |
| اشخاص | Directory search | Person account · Receive / Settle |
| ثبت | Quick Add (industry-adaptive intents) | Full tx flows → preview → confirm |
| بیشتر | Hub | Reports · Capital · Settings · Members · Backup · Security · Branches · Roadmap |

## Tablet

- Same IA as mobile with wider content columns (8-col grid).
- Person + history can use split panes when width ≥ 840dp.
- Bottom nav retained; cashbox picker may become side sheet.

## Desktop (Windows)

```
Left rail (RTL app: visual start = right in Persian chrome, logical rail first):
  امروز · صندوق‌ها · اشخاص · تاریخچه · سررسید · ثبت سریع · گزارش‌ها · سرمایه · تنظیمات
```

| Pattern | Use |
| --- | --- |
| Master–detail | People list + person account; journal list + entry |
| Dense tables | TB6 · GL · journal · subsidiary |
| Keyboard | `/` search · `N` quick add · `Esc` dismiss sheet |
| Not allowed | Stretching the phone shell to fill the window |

## Auth / onboarding linear

```
Splash → Login → OTP → Business setup → Industry → Simple/Pro preference → Opening balances → Home
```

## Transaction mental model (plain Persian)

| User action | Accounting meaning shown in preview |
| --- | --- |
| توافق | Agreement / executory — not yet revenue/AR unless rules say so |
| تحویل | Delivery — control transfer; may recognize revenue + COGS |
| دریافت / پرداخت | Payment against recognized debt |
| تسویه | Settlement composition of the above |
| ودیعه / پیش‌دریافت | Contractual liability — not income |
| امانت | Off-sheet custody |
| آورده / برداشت | Capital path — not P&L income/expense |
| انتقال داخلی | Entity P&L zero; eliminated from CF |

## Permission overlay

- Sensitive figures hidden when `canViewSensitive` false → permission-denied state.
- Professional ledgers require `canViewProfessional` — Simple↔Pro toggle never grants access.
- Membership revoke → kick / no workspace data.

## Industry switch

Changes **shortcuts, default forms, presentation density only**.  
Never changes balances, ledger rules, or report math.
