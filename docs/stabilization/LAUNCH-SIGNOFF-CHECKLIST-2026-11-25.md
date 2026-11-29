# Launch / «فقط آپدیت» sign-off checklist

هر ردیف باید نام + تاریخ UTC داشته باشد.

| Area | Owner | Done |
|---|---|---|
| Product: multi-device technical advertise prerequisites (soak + attribution) | مالک محصول | [x] 2026-11-29 (physical soak Pass + APK 20091 dual-USB stamp smoke) |
| Product: public advertise cloud multi-device | مالک محصول | [ ] (deferred to RC2 soak close ≥2026-12-02 UTC; optional 14d) |
| Product: approve signup reopen packet | مالک محصول | [x] 2026-11-28 (deployed `1793604704`) |
| Security: review backup-deny + HTTPS + encryption ADR decision | امنیت | [x] encryption ADR Accepted + APK 20090 enc QA |
| Operations: second-operator restore + release + incident drills logged | عملیات | [x] 2026-11-29 (`OPS2-DRILLS-EVIDENCE-2026-11-29.md`; APK 20092) |
| Accounting: period lock / reversal ADR accept or defer | حسابدار | [ ] |
| RC soak ≥7d no P0/P1 | مالک + ops | [ ] (day ~5–6 mid-window Pass `SOAK-RC2-MIDWINDOW-2026-11-29.md`; close via `SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md` ≥2026-12-02 UTC) |

Reference packets: `SIGNUP-REOPEN-LAUNCH-PACKET`, `PERIOD-LOCK-REVERSAL-ADR`,
`LOCAL-DB-ENCRYPTION-ADR`, `OPERATORS-DRILL-TRACKER`, `SOAK-RC2-START`,
`MULTI-DEVICE-PHYSICAL-SOAK-CHECKLIST`.
