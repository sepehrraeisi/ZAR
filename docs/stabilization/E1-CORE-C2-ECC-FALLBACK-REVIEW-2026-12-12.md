# E1-C2 — ECC FALLBACK reviews

**Mode:** ECC not installed → **honest FALLBACK**. No invented agent activity.

## Planning / Architecture (correction pass)

Independent review of tip `95103a3` required bounded fixes only:

1. UI `ZarAmountParser` ≠ posting authority → shared `ZarAssetPostingValidation` on trade/open/delivery.
2. `projectCostBasisHonesty` must not label mutable WAC as confirmed-complete; scope-aware qty/carrying; sensitive gate; consumed by `projectPurchasePosition`.
3. Fixture F must post real COGS / zero-rounding / missing / mismatch — not only synthetic allocate.
4. Fixture B expected must be independent literal under documented half-up₁₂ (not re-derive from SUT).
5. Fixture G must `restoreBackup` into disposable DB and assert COGS after rehydrate.

## TDD

- Independent expected literals written before/with fixtures (WAC 1.28B, COGS 320M, fineness `98.666666666667`, residual 33+33+34, ops 150/1.6B vs conf 100/null).
- Assertions on commands + durable state, not helpers alone.

## Final integrity gate (review of `9fe0a02`)

| Finding | Disposition |
|---------|-------------|
| Mithqal accepted but not converted to grams | Posting returns canonical grams once; gram input is not converted again; payload keeps the submitted unit |
| Caller `minorUnitScale` could override policy | Ignored. Scale comes from the built-in register or trusted catalog codes loaded from `zar_currency_types` |
| Unknown currency accepted by default scale 2 | Fail closed unless the code is built-in or trusted from the workspace catalog |
| Honesty read skipped the sale-layer match | `ZarCostLayerReconciliation` is shared by the sale gate and `projectCostBasisHonesty` |
| Mismatched/rejected/conflict/missing carrying paired with another qty | Carrying stays null; scoped quantity is reported alone |
| Purchase position disclosed profit without the sensitive gate | Profit and carrying are omitted unless `canViewSensitiveFinancial` |

## Independent review findings (correction disposition)

| Finding | Disposition |
|---------|-------------|
| Precision only on UI parser | Shared domain validation at posting boundaries |
| Honesty ignored effect scope | Scope-aware honesty + purchase-position consumer |
| F synthetic zero layer | Real posts: +COGS, floor-zero, missing, mismatch |
| B circular expected | Independent half-up₁₂ literal |
| G export-only | `restoreBackup` round-trip + subsequent sale COGS |
| Existing WAC/COGS valid | Preserved |

## Security / DB

- Denied precision/over-delivery/mismatch: durable contents unchanged.
- Cost honesty requires `canViewSensitiveFinancial`.
- No destructive migrations; foundation lab defaults unchanged.
- Restore into separate unified-memory SQLite only.

## Verification

- Local C2 + C1/E1-A slices PASS; full analyze + flutter test + five CI on tip (see evidence).
- E1-C2 remains **NOT ACCEPTED**.
