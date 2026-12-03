# صف کار مرتب — به‌روز ۲۰۲۶-۱۲-۰۳ (Asia/Tehran)

## انجام‌شده (اخیر)

| کار | وضعیت |
|---|---|
| قفل دوره + owner void | prod + APK |
| تأیید الگوی ملی‌پیامک `605305` | تأیید مالک |
| OTP Melipayamak روی پرود | migrate `1793604710` + `zar_otp*` + body-parse fix |
| لاگین phone-first (موبایل→کد؛ ایمیل اختیاری) | روی شاخه + APK **20116**؛ موتو QA Pass مالک |
| برندینگ تایتان‌گلد + فیکس نام فروشگاه/ناوبری صندوق + ZAR-OPS-001 | روی شاخه PR (هنوز ممکن است روی `master` نباشد) |

---

## باقی‌مانده — ترتیب پیشنهادی

| # | کار | وضعیت / یادداشت |
|---:|---|---|
| **1** | Merge PR [#179](https://github.com/sepehrraeisi/ZAR/pull/179) / [#180](https://github.com/sepehrraeisi/ZAR/pull/180) روی `master` | Actions قبلاً checks نمی‌ساخت → merge بلاک؛ بعد از سبز شدن checks |
| **2** | بستن حلقه OTP روی سامسونگ | ورود موفق با پیامک/ایمیل بعد از clear سشن؛ smoke واقعی SMS روی شماره مالک |
| **3** | Device QA انتقال صندوق→صندوق | hooks پرود آماده‌اند؛ تست دو صندوق + evidence کوتاه |
| **4** | تبلیغ عمومی چنددستگاه | گیت فنی باز (RC2 Pass)؛ اعلام/پست با مالک |
| **5** | قابل‌فروش کردن اندروید | پولیش UX / باگ روزمره / پایداری (قبل از PWA) — شامل بهبود صفحه خطای cold-start (جزئیات خطا + خروج از حساب) اگر هنوز commit نشده |
| **6** | Invite token (ایمیل ثبت‌نشده) | ADR Proposed |
| **7** | انتقال مالکیت workspace | بعد از #6 |
| **8** | Document activity ADR Accept | day-1 پیاده؛ Accept رسمی مالک |
| **9** | PWA | عمداً بعد از #5 |

### کوتاه

1. merge به `master`  
2. smoke OTP سامسونگ  
3. QA انتقال صندوق  
4. اعلام عمومی  
5. پولیش اندروید فروش‌پذیر  
6. invite-token → ownership → activity ADR  
7. PWA آخر  

درس deploy: `ZAR-OPS-001` / `RELEASE-RUNBOOK.md` §۵.۱ — هوک‌های مشترک را بدون union با host overwrite نکن.
