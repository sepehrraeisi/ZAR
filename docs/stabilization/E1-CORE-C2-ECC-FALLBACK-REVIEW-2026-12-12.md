# E1-C2 — ECC FALLBACK reviews

**Mode:** ECC not installed → **honest FALLBACK**. No invented agent activity.

## Planning / Architecture

- Audited existing ExactDecimal, zarGramsPerMesghal, ZarMovingWeightedAverage, zarProportionalConsideration, sale COGS gate.
- Preserved algorithms; added `ZarExactMoneyAndMetal` + `projectCostBasisHonesty` without second engine.
- Cost layers remain workspace-wide; cashbox-historical requests return incomplete.

## TDD

- Independent fixtures A–G with precomputed expected amounts (WAC 1.28B / COGS 320M / GP 70M, etc.).

## Independent review findings

| Finding | Disposition |
|---------|-------------|
| TOMAN/IRR + fineness helpers not centralized | Added `zar_exact_money_and_metal.dart` |
| Cashbox-historical carrying could be implied from WAC | Honesty query marks incomplete |
| Existing WAC/COGS valid | Preserved; covered by fixture C/D/F/G |

## Security / DB

- Denied over-delivery: durable exportBackup contents unchanged.
- No destructive migrations; foundation lab defaults unchanged.

## Verification

- Local C2 suite PASS; full analyze + flutter test + five CI on tip (see evidence).
- E1-C2 remains **NOT ACCEPTED**.
