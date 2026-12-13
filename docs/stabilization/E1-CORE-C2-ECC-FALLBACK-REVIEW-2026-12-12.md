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

## Residual sale-cost review (`122d5f8` → `99c3b70`)

Independent review: the sale gate called `quantitiesMatch` only. After a provisional purchase and sale were both rejected, operational quantity returned to 100g while the mutable layer still held carrying `1,066,666,667`.

| Finding | Disposition |
|---------|-------------|
| Equal quantity treated as valid carrying | `_deliverySaleRecognition` now calls existing operational `ZarCostLayerReconciliation.reconcile` before `allocateCogs` |
| Contaminated, mismatched, or unavailable carrying | Sale command denied; no financial mutation |
| Provisional but consistent cost | Still sells. Clean acknowledged sale still sells |
| WAC rewrite or second engine | Not done. No historical reconstruction and no automatic repair |

TDD: fixture I states the independent carrying literal and the durable-unchanged deny before relying on the gate. ECC remains FALLBACK.

## Verification

- Local analyze 0 errors (25 pre-existing infos). C2 A–I **12 PASS**. Full Flutter **724 PASS / 2 SKIP**.
- Five CI SUCCESS on `39f125c2fdedcd1ba66c8f8ae284867c406a6240` (public check-runs). Prior tip `122d5f8` stays five CI SUCCESS.
- E1-A failure at `909e659` is superseded. Not reopened.
- Custom currency catalog lifecycle and end-to-end hydration stay in later acceptance.
- Independent review accepted E1-C2 **DEV SCOPE ONLY** at `34acf6c`. Product IDs stay unclosed. ACC-20/21 stay open. Two snapshot SKIPs retained.
