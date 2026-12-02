# SMS OTP — ops checklist (Melipayamak)

Do **not** put credentials in git, issues, PR bodies, or evidence docs.

## 1. Pattern in Melipayamak panel

1. Create a shared-service **pattern** with one variable for the OTP code
   (e.g. `کد ورود ZAR+: {0}`).
2. Wait until the pattern is **approved** and note numeric `bodyId`.
3. Confirm account credit from the economy package.

## 2. VPS env (outside repo)

Create a root-owned file e.g. `/etc/zar/melipayamak.env` (`chmod 600`):

```bash
ZAR_MELIPAYAMAK_USERNAME=...
ZAR_MELIPAYAMAK_API_KEY=...
ZAR_MELIPAYAMAK_BODY_ID=...
# Never set ZAR_OTP_STUB=1 on production.
```

Wire into `zar-server` systemd via `EnvironmentFile=/etc/zar/melipayamak.env`
(overlay drop-in; do not commit the file).

## 3. IP allowlist

In Melipayamak panel, allow the VPS public IP so API calls are not rejected
(`-111` / `109` class errors in provider docs).

## 4. Deploy gate

Only after steps 1–3:

1. Fresh `zar-backup` + off-site verify
2. Guarded deploy: migration `1793604710` + OTP hooks
3. Postflight health / NRestarts=0 / loopback
4. One real phone smoke: request → SMS arrives → verify → home

## 5. Rollback

Stop using OTP UI (APK rollback) and/or remove EnvironmentFile + revert hooks;
challenges collection can remain empty.
