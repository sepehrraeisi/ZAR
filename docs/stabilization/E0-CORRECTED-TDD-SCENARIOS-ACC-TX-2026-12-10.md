# E0 CORRECTED — independent Expected scenarios (ACC + TX)

**Role:** ECC FALLBACK [TDD Guide](70427ccc-bcc4-4621-a535-64d1fff232b8)  
**Source:** AcceptanceCriteria in `TITAN-GOLD-REQUIREMENTS.csv` only (not implementation).  
**Use:** E1/E1-A fixture design — scenarios are Expected, not proof of completion.

Full 44 one-line scenarios and related `test/accounting/*` file map are retained from that FALLBACK review.

## Gaps called out by TDD FALLBACK (by filename alone)

| Cluster | Note |
| --- | --- |
| ACC-14 / ACC-17 | Few dedicated filenames for مثقال math / 33+33+34 residual |
| ACC-21 | Policy decision — no product test expected until signed |
| TX-14..18 | Discount/melt/FX-convert/bank/check — sparse or absent dedicated suites |

## Related suites (high-signal)

- `test/accounting/zar_accounting_foundation_test.dart`
- `test/accounting/zar_accounting_p3c_scenarios_test.dart` / `p3c_ui_bridge_test.dart`
- `test/accounting/zar_accounting_p5_corrections_test.dart`
- `test/zar_period_lock_conflict_test.dart`
- `test/zar_deal_pricing_test.dart`
- `fixtures/accounting_parity_fixtures.json`
