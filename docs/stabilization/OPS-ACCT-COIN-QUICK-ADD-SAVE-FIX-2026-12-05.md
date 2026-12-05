# Coin quick-add save fix (2026-12-05)

## User report
Buy coin for مهیار with future date/time → UI: «اطلاعات ثبت نشد. دوباره تلاش کنید.» Device smoke earlier did **not** cover this path (home/people/commercial only).

## Root cause
1. Coin catalog ids (`coin-emami`, …) are a **global** PocketBase PK. Local seed can show a type that is missing (or owned by another workspace) on the current workspace → server rejects deal with «missing coin type», client swallowed it as a generic retry message.
2. Error surfacing hid the real reason.

## Fix
- Before coin deal/settlement save: ensure each referenced coin type is upserted; on 403 «another workspace», clone a scoped `zarNewId('coin')` row and remap lines.
- Fresh catalog gaps: same scoped clone when legacy seed push collides.
- Quick-add shows `zarUserFacingSaveError` / FormatException Persian copy (incl. missing coin type).
- Coin quick-add now calls `onSaved` like other assets.

## Build
`--build-number=18130` (install on device after build).
