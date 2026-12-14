# E1-C4 — ECC FALLBACK

**Mode:** ECC is not installed. This is an honest FALLBACK. No invented agent activity. ECC does not replace the Titan Gold source of truth.

## Planner / Architect

The path already existed: posted event and journal, ledger, `ZarReportingEngine`, application queries, hub cards, and CSV export of a built report. P5 already produced the numerical fixture. The gaps were reconciliation, historical carrying honesty, journal audit fields, parent rollup, hub cash classification by code prefix, and cash-purchase fulfilments that obligation scope could not explain. Those were closed on the existing engine. No second engine. No P5 rewrite. No visual redesign. RPT-14 stays design.

## TDD

Independent literals were written in `test/accounting/zar_e1_core_c4_reporting_integrity_test.dart` before treating the engine result as accepted: the P5 book (owner capital 1,990,000,000 versus book equity 2,040,000,000 versus market net worth 2,200,000,000) and the C3 return after collection (sales returns 40,000,000, net COGS 30,000,000, refund payable 40,000,000, cash still 100,000,000, equity 80,000,000).

## Code review

- Account roles and typed classifications are used. The hub no longer sums cash by account-code prefix.
- Gross-margin percent is not an input to net profit.
- Current profit is rolled into equity once. A return is not a second retained-earnings plug.
- Opening balances are not period cash inflows. Internal transfers are eliminated.
- Market quotes do not post journals. Book equity stays the book figure when a quote is applied.
- Unknown carrying is unavailable. Current WAC is not written onto an as-of row. A pooled inventory family is not given one historical carrying figure.
- Confirmed and operational scopes stay different. Operational completeness stays incomplete.
- Sensitive profit is null without `canViewSensitiveFinancial`. UI mode and industry profile are not report inputs.

## Security / database

Reports are rebuilt from persisted SQLite, then from `exportBackup` restored into a separate disposable database. The P5 reconciliation and the return net profit survive that restore. A denied or incomplete history does not become a zero. The injected AR-remaining case changes only the in-memory obligation used by that test; it is not a recovery workflow.

Create-time fulfilments for an obligation stored already reduced use the same shape as update fulfilments. They explain quantity. They do not change the posted amount. Memory and SQLite ids differ; restore reads the SQLite row.

## Verification

On the first implementation `baca7694fefd1b56752e976ff275ef5a34c65e8e`: analyze exit 0 with 25 pre-existing infos; `flutter test` 766 PASS / 2 SKIP. Five CI SUCCESS was observed on `3abeecf275d913a1ef4c8064cbf6f3d6e7b51337` and registration `a5327ae0a97c860356d156ca8c08861452b21835` (conclusions only; job logs not read). That HEAD was not accepted.

The bounded gate `339f5dc6f57261a51bc44399beff2752e12a8553` compares inventory carrying with the control account, refuses cancelling cashbox and person gaps, keeps historical carrying unavailable when a later event exists, and sends the hub and CSV through one scoped snapshot. Local `flutter test` on that tree: 773 PASS / 2 SKIP. Analyze exit 0, 25 pre-existing infos. Five CI SUCCESS was later observed on gate evidence `43a0bef78d4e13fc194914d54b02b85133fa7b2d` and on registration `4586a90710bab2d217d4b3a44b05a8f488d263b4` (public check-run conclusions only; Actions job logs were not read by this fallback). The owner verified the Actions logs on `4586a90` as 773 PASS / 2 SKIP. That HEAD was not accepted.

The residual `be48edb2cdb91834209f286b4a6205ecb3d11f56` withholds market net worth unless carrying is attributed and inventory control accounts reconcile, and it materializes the authorized report instead of leaving a live store reader. Local `flutter test`: 779 PASS / 2 SKIP. Analyze exit 0, 25 pre-existing infos. Five CI SUCCESS was later observed on residual evidence `61e0e476d3707bc431577013e7779048f0e23ee0` and registration `754155ee8dc7876d2409ce1469aab9b524d80649` (public check-run conclusions only; Actions job logs were not read by this fallback). The owner verified the Actions logs on `754155e` as 779 PASS / 2 SKIP. That HEAD was not accepted.

The temporal gate `c390256b96a657c7f50251b466c0d3f3440cfa8f` rejects conflicting `asOf` and period ends, resolves one closing date for the whole snapshot, and includes cash-flow completeness in the definitive flag. Local `flutter test`: 781 PASS / 2 SKIP. Analyze exit 0, 25 pre-existing infos. Five CI SUCCESS was later observed on temporal evidence `dd69dd3af560343ecd09f5578dbd2b0445298703` (public check-run conclusions only; Actions job logs were not read). This note does not claim CI on the registration commit. A later independent review accepted exact HEAD `ecca8618ebbda74f801200e620cd4edb5476e4e6` as **ACCEPTED — DEV SCOPE ONLY** after reading the Actions logs (781 PASS / 2 SKIP, five CI SUCCESS). That acceptance is not product acceptance. See evidence section 11.

## Not done by this fallback

No professional report UI. No PDF completion claim. No invented historical WAC, FX, inflation, or NRV policy. ACC-20 and ACC-21 stay open. C3 acceptance at `edc2847749ea2166c29b5dd35675b7def3196d25` is not reopened. C4 dev-scope acceptance does not by itself perform C5 parity.
