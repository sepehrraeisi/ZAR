# Ops accounting page audit — method + findings (2026-12-05)

## Methods applied (finance/accounting QA)

Mapped from common ledger/fintech practice to ZAR+ operational scope (not full GL):

| Method | ZAR application |
|---|---|
| Cross-surface reconciliation | Same event must agree on Home pending, People مانده, Person detail, History, Cashbox journal, Cashbox تعهدهای آینده |
| Lifecycle matrix | open / completed / cancelled × receive / pay × buy / sell × partial |
| Validation false-positive hunt | Empty/invalid document save must not show English / opaque rejects |
| Sign / POV | Market: بدهکار = طلب شما؛ طلبکار = بدهی شما |
| Multi-asset isolation | No cross-net of TOMAN ↔ USD ↔ gold ↔ coin |
| Physical vs commercial | Till journal ≠ commercial deal position |
| Immutability | Cash journal append-only; corrections via reversal |

## Page sweep

| Surface | Result |
|---|---|
| Home | Physical hero + pending cards; silver in summary (prior fix). |
| اشخاص / جزئیات | Open FX + standalone open TOMAN in live buckets; market badges; provenance uses live ledger (prior fix). |
| صندوق | Transfer label de-dupe already in `cashJournalLabel`. English validation strings that hit UI **localized this pass**. |
| تاریخچه | پرداخت chip + calendarAt filter (prior). |
| ثبت سریع / ویرایش | FormatException already mapped to Persian in editors. |
| تخصیص پرداخت | `Source exceeded` → Persian this pass. |

## Fixed this pass

### Validation UX
- Cash `FormatException` strings → Persian (`zar_cash_entry`, fineness, allocation).
- Cashbox catch uses `zarUserFacingFormatException` so remaining English domain messages map or fall back to Persian.

### P0 accounting (audit follow-up)
1. Open TOMAN+`dealId` skipped in live ledger **only while** linked deal still posts commercial TOMAN (`zarDealPostsCommercialToman`).
2. Allocation `obligations` use the same rule (no deal + installment double target).
3. `cancelDeal` cascades cancel of linked open settlements.
4. Cashbox receive/pay/opening sheet supports **نقره**.
5. Home physical hero never `cashAdd`s gold/silver across finenesses (single → grams; multi → «N عیار»).
6. History «لغو شده» includes cancelled deals.
7. Person «تعهدات باز» copy clarified (deal TOMAN vs scheduled list).

## Still open / backlog
1. Device re-verify on Samsung/moto when USB returns (tablet smoke after APK ≥20129).
2. Internal persistence FormatExceptions (local DB decode) may still be English — not user document-save paths.
3. Whole-Toman metal rate stays (money invariant); message is Persian. Same-day future due now allows today.

## Follow-up closed
- User-facing domain / allocation / amount-parser / delivery English → Persian.
- `OperationalInventoryScreen` wired: Home «موقعیت تجاری» + Settings فهرست‌ها.
- Cashbox future due: reject only calendar days before today.

## Tests
`customer_balance_asset_breakdown_test` — cancelled-deal orphan open + allocation parity cases added.
