# Launch / «فقط آپدیت» sign-off checklist

هر ردیف باید نام + تاریخ UTC داشته باشد.

| Area | Owner | Done |
|---|---|---|
| Product: advertise cloud multi-device only after physical soak Pass | مالک محصول | [ ] (soak Pass + APK ≥20091 attribution; owner advertise gate still open) |
| Product: approve signup reopen packet | مالک محصول | [x] 2026-11-28 (deployed `1793604704`) |
| Security: review backup-deny + HTTPS + encryption ADR decision | امنیت | [x] encryption ADR Accepted + APK 20090 enc QA |
| Operations: second-operator restore + release + incident drills logged | عملیات | [ ] |
| Accounting: period lock / reversal ADR accept or defer | حسابدار | [ ] |
| RC soak ≥7d no P0/P1 | مالک + ops | [ ] |

Reference packets: `SIGNUP-REOPEN-LAUNCH-PACKET`, `PERIOD-LOCK-REVERSAL-ADR`,
`LOCAL-DB-ENCRYPTION-ADR`, `OPERATORS-DRILL-TRACKER`, `SOAK-RC2-START`,
`MULTI-DEVICE-PHYSICAL-SOAK-CHECKLIST`.
