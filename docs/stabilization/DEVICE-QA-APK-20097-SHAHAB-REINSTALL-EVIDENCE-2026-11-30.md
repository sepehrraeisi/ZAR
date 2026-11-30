# Device QA — APK 20097 reinstall + shahab login (moto e13)

Date: 2026-11-30 ~23:45 Tehran  
APK: versionCode **20097** (existing arm64 release; SHA-256
`C0781793…95EBB`)  
Account: `shahab@zarplus.cloud` → workspace **گالری طلای مهر**  
Server: `https://app.titangold.ir`

## Steps

1. `adb uninstall com.zarplus.app` → Success  
2. `adb install -r` arm64 release → Success; versionCode **20097**  
3. Fresh login as `shahab@zarplus.cloud` (password from prior local QA
   store; verified via PocketBase auth API before UI)  
4. Home loaded: موجودی صندوق ۲۵۰٬۰۰۰ تومان؛ اعلان/دریافتنی SoakAir…  
5. Backup settings shows `shahab@zarplus.cloud` + server URL  
6. Device label set to **moto-e13**  
7. Force-stop / reopen → home **گالری طلای مهر** again (no cold-fail)

## Notes

- Prior cold-fail «تلاش دوباره» was empty local pin after broken session;
  clean reinstall + online login restored pin/mirror.  
- `adb input text` cannot type `@` literally on this device; login used
  `KEYCODE_AT` between `shahab` and `zarplus.cloud`.

## Related

`DEVICE-QA-APK-20097-EVIDENCE-2026-11-30.md` (retry UI Pass)
