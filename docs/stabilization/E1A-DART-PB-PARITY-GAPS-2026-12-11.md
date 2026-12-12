# E1-A — Dart / PocketBase parity gaps (honest inventory)

**Fixture:** `test/fixtures/accounting_parity_fixtures.json`  
**Dart runner:** `test/accounting/zar_accounting_parity_runner_test.dart`

## Asserted today (Dart runner)

| Expected field | Asserted? |
|----------------|-----------|
| journalDebit / journalCredit | Yes (totals) |
| journalCount / obligationCount | Yes |
| targetRemainingDelta | Yes (hardcoded residual check) |
| asOfDay1/2/3 receivable | Yes (historical case) |
| reversesJournalId | Yes (Dart reversal case) |
| lineRoles | Yes (E1-A extension) |
| obligationQty / obligationDirection | Yes (E1-A) |
| cashboxA / capital / receivable | Yes when present (E1-A) |

## Not asserted / gaps retained

| Area | Gap |
|------|-----|
| Account roles | Only when fixture lists `lineRoles`; PB side may differ |
| Individual journal lines | Amounts per line not compared |
| Inventory movements | Movement rows / ownership not in runner |
| Ownership | Owned vs custody not checked |
| Obligations remaining (all cases) | Only selected keys |
| Cost basis | Carrying layers not in shared runner |
| Idempotency | Separate suites; not parity JSON |
| Rejection / conflict sync | E1-A fixture B only; not parity JSON |
| PB engine expected fields | Must not claim parity from debit=credit match alone |

Broader parity remains **open** beyond the E1-A slice.
