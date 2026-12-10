# Six-Industry Adaptive Model (P6.3)

One app · one accounting engine · one database · one unified cashbox.  
Industry selection = **UX adaptation only** (shortcuts, forms, inventory presentation, specialized reports).  
Never mutates balances, ledger rules, or historical holdings.

## Industries (independent — not Gold/FX/Mixed)

| ID | Persian | Design focus |
| --- | --- | --- |
| `retail_gold` | طلافروشی | Product inventory, gross/net metal, purity, labor, item pricing, retail sale |
| `melted_gold` | طلای آب‌شده | Assay, ingot ID, purity, weight, mithqal, reference fineness, quotes, settlement |
| `fx` | ارز و صرافی | Multi-currency balances, buy/sell rates, inventory, spreads, trading P&L |
| `coin` | سکه | Type, denomination, mint/year, qty, unit cost, market, premium |
| `silver` | نقره | Purity, weight, bullion + manufactured, silver rates, inventory |
| `jewelry` | جواهر | Piece ID, stones, carat, metal weight, labor, certificates, acquisition cost, catalog |

**Mixed** = multi-select combination of the above — never a seventh “fake” industry that replaces them.  
**Do not** merge `retail_gold` with `melted_gold`.

## Shared surfaces (always available)

People · cashboxes · financial reports · accounting history · capital · backup · membership.

## After concept approval — required adaptive previews

For **each** of the six industries + one mixed example:

- Home dashboard  
- Cashbox / inventory view  
- Buy transaction  
- Sell transaction  
- Relevant specialized reporting  

P7-only specialty may appear as **برنامهٔ آینده** badges — never as live controls.

## Profile change safety

Turning an industry off hides shortcuts/forms only. Historical rows for that asset class remain visible in history, cashbox layers, and reports.
