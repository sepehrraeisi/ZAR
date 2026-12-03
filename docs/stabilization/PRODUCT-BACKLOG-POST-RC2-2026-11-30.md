# Product backlog — post-RC2 (owner packet 2026-11-30)

وضعیت: **Accepted as backlog** + **owner answers locked 2026-11-30 (evening)**  
اجرا: ADRهای Accepted زیر؛ پیاده‌سازی ترجیحاً بعد از بستن RC2
(≥2026-12-02 UTC) مگر P0 آفلاین که می‌تواند زودتر شروع شود.  
مرجع پایدار: این سند + `HANDOFF.md` §0 + `ROADMAP-2026-11.md` فاز ۵.

قانون محصول ثابت: ZAR+ **عملیاتی** است نه GL کامل.

---

## ۰. تا کجا آمده‌ایم

| لایه | وضعیت |
|---|---|
| Stabilization Phase 0–2 | کامل |
| Signup / attribution / encryption / ops2 | Shipped (APK ≥20092) |
| Multi-device technical advertise | Pass؛ تبلیغ عمومی **unlocked** پس از RC2 close (مالک اعلام می‌کند) |
| RC2 soak | **closed Pass** 2026-12-02 (`SOAK-RC2-CLOSE-EVIDENCE-2026-12-02.md`) |
| Period lock | فقط حسابدار |
| Post-RC2 backlog + ADRهای زیر | Locked 2026-11-30 |

---

## ۰.۱ تصمیم‌های قفل‌شده مالک (۲۰۲۶-۱۱-۳۰)

| موضوع | تصمیم |
|---|---|
| آفلاین | کار واقعی آفلاین (فاکتور/ثبت) + سینک بعدی؛ نه فقط‌خواندن. ADR: `OFFLINE-COLD-START-OUTBOX-ADR-2026-11-30.md` **Accepted** |
| چندصندوق | نام‌گذاری چند صندوق؛ اسناد به صندوق وصل شوند (مثلاً خرید دلار از صندوق اصفهان). **انتقال صندوق→صندوق روز اول لازم نیست.** ADR: `MULTI-CASHBOX-ADR-2026-11-30.md` |
| نقره | مالک جزئیات بازار را ندانست → توصیه مهندسی: نقرهٔ **وزنی/آب‌شده** با عیار (پایه ۹۲۵، پشتیبانی ۹۹۹)؛ **بدون** جواهر ساخته/نگین. ADR: `SILVER-ASSET-ADR-2026-11-30.md` |
| خروجی | Excel برای لیست‌های بلند/مانده/روزانه/گزارش؛ PDF زیبای RTL برای شیر یک معامله/صورت‌حساب کلیدی |

---

## ۱. کارهای تقویمی / لانچ

1. بستن RC2 (`SOAK-RC2-CLOSE-CHECKLIST-2026-11-29.md`) ≥2026-12-02
2. تبلیغ عمومی multi-device
3. Period lock — حسابدار
4. چک سلامت روزانه تا close

---

## ۲. backlog محصول (اولویت)

### P0 — آفلاین + outbox — ADR Accepted · slices 1–4 shipped

عارضه: `ZarCloudShell` بدون شبکه خانه را نشان نمی‌دهد.

هدف: cold-start از snapshot محلی + بنر آفلاین + write محلی با
**outbox** بادوام؛ drain با CAS/idempotency موجود؛ 409 → conflict UX.

جزئیات: `OFFLINE-COLD-START-OUTBOX-ADR-2026-11-30.md`  
شواهد: `OFFLINE-COLD-START-OUTBOX-SLICE1-EVIDENCE-2026-11-30.md`,
`OFFLINE-OUTBOX-CATALOG-CASH-EVIDENCE-2026-11-30.md`,
`OFFLINE-AIRPLANE-DEVICE-QA-EVIDENCE-2026-11-30.md` (#145؛ APK ≥20095)

---

### P1 — چندصندوق نام‌دار — ADR Accepted · slice 1 (#109) + slice 2 UI (#120; prod deployed)

- چند `ZarCashbox` با نام دلخواه
- هر ثبت صندوق و اسناد مرتبط به `cashboxId`
- slice 2: فیلتر/نمایش «از صندوق …» روی صندوق، تاریخچه، جزئیات معامله/تعهد
- بدون transfer روز اول

جزئیات: `MULTI-CASHBOX-ADR-2026-11-30.md` · شواهد slice 2: `MULTI-CASHBOX-SLICE2-EVIDENCE-2026-11-30.md` · editor picker: `MULTI-CASHBOX-EDITOR-PICKER-EVIDENCE-2026-11-30.md` (#124) · daily filter: `DAILY-REPORT-CASHBOX-FILTER-EVIDENCE-2026-11-30.md`  
باقیمانده: transfer؛
migrate `1793604705` **deployed** 2026-11-30

---

### P1 — membership ادمین workspace — slice 1 (#118) + revoke enforcement slice 2; prod deployed

افزودن/لغو عضو ثبت‌نام‌شده؛ owner واحد؛ مسیر hook + UI backup. device label ≠ ACL.
Slice 2: kick روی 403 عضویت + پاک‌کردن pin (بدون migration جدید).

جزئیات: `WORKSPACE-MEMBERSHIP-ADR-2026-11-30.md` + `WORKSPACE-MEMBERSHIP-SLICE1-EVIDENCE-2026-11-30.md` + `WORKSPACE-MEMBERSHIP-SLICE2-EVIDENCE-2026-11-30.md`  
`1793604706` **deployed** 2026-11-30؛ باقی‌مانده: دعوت کاربر جدید،
انتقال مالکیت؛ blocklist/kill فوری توکن (بعدی).

---

### P2 — کاتالوگ پیش‌فرض سکه/ارز — shipped (seed weights + TOMAN + cloud push)

Seed ایران بدون overwrite تنظیمات دستی کاربر:

| سکه | وزن ≈ | خلوص |
|---|---|---|
| تمام (بهار/امامی) | ۸٫۱۳۳ g | ۰٫۹۰۰ |
| نیم | ۴٫۰۶۷ g | ۰٫۹۰۰ |
| ربع | ۲٫۰۳۴ g | ۰٫۹۰۰ |
| یک‌گرمی | ۱٫۰۰۰ g | ۰٫۹۹۹ |

ارز: TOMAN، USD، AED (+ قابل بایگانی)

---

### P2 — نقره وزنی — ADR Accepted · slice 1 (#108) + restore (#117) + quick-add UI

`ZarAssetType.silver`؛ وزن+عیار؛ جدا از طلا؛ بدون SKU جواهر؛ restore hook
هم‌تراز validate؛ ثبت سریع نقره (۹۲۵/۹۹۹).

جزئیات: `SILVER-ASSET-ADR-2026-11-30.md`  
شواهد: `SILVER-ASSET-SLICE1-EVIDENCE-2026-11-30.md`,
`SILVER-RESTORE-PARITY-EVIDENCE-2026-11-30.md`,
`SILVER-QUICK-ADD-UI-EVIDENCE-2026-11-30.md`

---

### P2 — خروجی حرفه‌ای (Excel + PDF)

1. **Excel/CSV:** مانده اشخاص + گزارش روزانه + لیست اشخاص/معاملات (**shipped**
   #111/#116؛ evidence `CSV-PEOPLE-BALANCE-EXPORT-EVIDENCE-2026-11-30.md`,
   `CSV-PEOPLE-LIST-EXPORT-EVIDENCE-2026-11-30.md`)؛ لیست تعهدات (#142؛
   `CSV-SETTLEMENTS-LIST-EXPORT-EVIDENCE-2026-11-30.md`)؛ دفتر صندوق
   (`CSV-CASH-JOURNAL-EXPORT-EVIDENCE-2026-11-30.md`)
2. **PDF طراحی‌شده (RTL):** شیر یک معامله/صورت‌حساب (**shipped** #112؛
   evidence `DEAL-RTL-PDF-SHARE-EVIDENCE-2026-11-30.md`)؛ ردیف صندوق/دستگاه
   (#123؛ `DEAL-RTL-PDF-ATTRIBUTION-EVIDENCE-2026-11-30.md`)
3. قالب بصری باید با `DESIGN.md` هم‌خوان باشد

---

## ۳. ترتیب اجرا

```text
1) Offline cold-start + outbox     DONE (#105/#106/#145 airplane QA)
2) Default catalog seed سکه/ارز     DONE
3) Silver domain slice 1 + UI      DONE (#108/#117/#131+); restore hooks deployed
4) Multi-cashbox UI+picker+#123 PDF + daily filter DONE; migrate 4705 deployed
5) Membership slices 1–2 DONE (#118/#128); migrate 4706 deployed
6) Excel/CSV + PDF DONE (#111/#112/#116/#123/#142/#143)
7) RC2 close + public advertise    RC2 **Pass** 2026-12-02; advertise unlocked for owner
```

هر اسلایس: شاخه → تست دامنه → CI → evidence → APK Device QA → HANDOFF §0.

---

## ۴. ثبت تصمیم

- 2026-11-30 — backlog اولیه ثبت شد (#103)
- 2026-11-30 — جواب‌های مالک قفل + ADRهای Offline / multi-cashbox / silver
  Accepted؛ خروجی Excel+PDF به‌روزرسانی شد
- 2026-12-01 — continuum attribution + settings hub؛ soft deferred در §۵ قفل شد

---

## ۵. Soft deferred — تا Pass رها نشوند

| Item | Gate | Status |
|---|---|---|
| RC2 calendar close + public multi-device advertise | ≥2026-12-02 UTC + checklist | **RC2 Pass**; advertise unlocked (owner posts) |
| Period lock / posted-history correction | owner Accept + prod | **shipped** 2026-12-02 (migrate `4711` + owner void; APK ≥20115); accountant period-close UX later if needed |
| Multi-cashbox transfer (صندوق→صندوق) | after day-1 cashbox soak | **prod hooks deployed** 2026-12-02; Device QA on APK ≥20115 |
| Membership ownership transfer | after invite v2 soak | deferred |
| Document activity ADR Accept + public advertise | owner Accept on `DOCUMENT-ACTIVITY-AUDIT-ADR-2026-12-01.md` | Proposed / implemented day-1 |
| Attribution Device QA (Samsung+moto, two emails) | APK ≥20098 | install/home Pass; meta manual optional |
| Membership invite v2 (lookup + pending accept + profile) | ADR `WORKSPACE-MEMBERSHIP-INVITE-V2-ADR-2026-12-01.md` | **merged #158 + prod `4707`/`4708` + APK 20099 home Pass** |
| Invite privacy + active-pin switch + phone/email UX | ADR `WORKSPACE-ACTIVE-PIN-AND-INVITE-PRIVACY-ADR-2026-12-01.md` | **PR #161 + prod hooks; APK 20100** |
| Invite token for unregistered emails | after invite v2 soak | **ADR Proposed** `WORKSPACE-INVITE-TOKEN-ADR-2026-12-02.md` (owner defaults) |
| SMS OTP for phone verify | Melipayamak pattern + VPS env | **code merged path**; evidence `SMS-OTP-MELIPAYAMAK-EVIDENCE-2026-12-02.md`; **prod deploy** after ops checklist |
