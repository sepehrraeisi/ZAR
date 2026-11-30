# Evidence — Document activity timeline (slice B day-1)

تاریخ: 2026-12-01  
ADR: `DOCUMENT-ACTIVITY-AUDIT-ADR-2026-12-01.md` (**Proposed**)  
وضعیت: **Implemented Option A (capped `activityLog`)** awaiting owner Accept for public advertise

## What landed

- Domain: `ZarDocumentActivityEvent` + `activityLog` (max 40) on deals/settlements.
- Bridge appends create/update/complete/cancel with actor + deviceRef + Persian summary.
- Codec/backup carry optional `activityLog`.
- Server structural validate via `zarDomainOptionalActivityLog`.
- UI: «فعالیت» section on deal detail + settlement action sheet.

## Explicit non-goals (day-1)

- New PocketBase collection
- SIEM / forensic export
- Activity on people/cash

## Tests

- `test/zar_document_activity_test.dart`
- Bridge + history detail widget coverage of timeline rows
