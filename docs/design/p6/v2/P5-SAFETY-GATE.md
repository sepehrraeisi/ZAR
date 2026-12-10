# P5 Safety Gate (checked before P6.2 hi-fi)

**PR:** https://github.com/sepehrraeisi/ZAR/pull/187  
**HEAD:** `232c2612032b87f8ff94447dd5a7acf70a16ee14`  
**CI:** flutter-checks · pocketbase-authorization · secrets-scan · dependency-sbom · GitGuardian — all PASS

| Safeguard | Status | Evidence |
| --- | --- | --- |
| Confirmed obligations ignore provisional fulfilments | Corrected + pushed | `zar_reporting_engine.dart` fulfilment loop filters `includesEvent`; test A1 in `zar_accounting_p5_corrections_test.dart` |
| Custody / off-sheet scoped | Corrected + pushed | Balance-sheet custody aggregation filters movement event scope; test A2 |
| Market / gold-eq not substituted with book | Corrected + pushed | `ZarGoldEquivalentCapital.marketAvailable` + `unavailable`; test A3 |

Unresolved financial issues are **not** treated as closed. Accounting fixes stay on the P5 branch. P6.2 design does not add calculation logic.
