# TITAN GOLD — ADR: Engineering first, professional UI/UX second

**Date:** 2026-12-10  
**Decision owner:** Product owner, following explicit agreement in conversation.  
**Status:** Approved change of delivery sequence; not acceptance of current software or permission to release.  
**Scope:** All six industries and all 153 original requirement IDs; supplements, never deletes, the [master handoff](TITAN-GOLD-MASTER-HANDOFF.md), [register](TITAN-GOLD-REQUIREMENTS.csv), [market research](TITAN-GOLD-IRAN-MARKET-UX-RESEARCH.md), [auth and modes](TITAN-GOLD-AUTH-AND-EXPERIENCE-MODES.md), [P6 implementation/personalization](TITAN-GOLD-P6-IMPLEMENTATION-GATE-AND-PERSONALIZATION.md), and D1/D2/D3 designs.

## 1. تصمیم و دلیل

مالک پس از مشاهده اجرای نسخه آزمایشی متوجه شد Agent ممکن است فقط روی صفحات قبلی تغییرات کوچک اعمال و وجود تیتر/دکمه/کارت و تست را به اشتباه تکمیل UI تلقی کند. مالک و بازبین توافق کردند اولویت از بازطراحی همزمان به تکمیل مهندسی منتقل شود. طراحی بصری حرفه‌ای پس از تثبیت عملکرد، صفحه به صفحه و با تأیید مالک انجام شود. امکان استفاده از طراح حرفه‌ای انسانی در آینده باز است. فعلاً Cursor Local انتخاب مالک است؛ Cursor Cloud تنها ارزیابی شد و نصب/مهاجرت/اشتراک آن مجاز نشده است.

مهندسی اول به معنی «فقط سرور و هیچ UI» نیست. رابط فعلی و صفحات کمینه آزمون، ابزار اجرای واقعی عملیات و مشاهده نتایج هستند، نه محصول گرافیکی نهایی. منطق interaction، validation، auth، settings، profile، permissions و widget persistence باید مهندسی و تست شوند؛ ظاهر، ترکیب‌بندی، گرافیک نهایی، motion و brand به مرحله طراحی تفصیلی منتقل می‌شوند. نه UI تزئینی جدید برای تیک زدن نیازمندی، نه API/engine بدون امکان اجرای گردش واقعی. قرارداد ورودی/خروجی و مسیر حداقلی هر صفحه از همان ابتدا مشخص شود؛ تکمیل این قراردادها به انتهای کار موکول نشود.

## 2. نقطه شروع و حفاظت از کار موجود

- PR #186 / P1–P4 foundation: `de83806cfa562537fcf538e68ea476c6258cfbf4`؛ پذیرش قبلی محدود به توسعه، نه انتشار.
- PR #187 / P5: `232c2612032b87f8ff94447dd5a7acf70a16ee14`؛ نیازمند ممیزی موارد باز، خصوصاً GATE-05 و coverage واقعی.
- PR #188 / طراحی و SoT: مبنای قبل از این ADR `15362a29c519314a737d5b995c355ce67e75e152`؛ draft.
- PR #189 / P6-I1: در زمان ثبت این تصمیم head مشاهده‌شده `cbe360a0029c9fddca4ee2296c62121e883a68d4`؛ draft، unmerged. گزارش پیشین از lab مستقل `com.zarplus.app.p6lab`، داشبورد و ورود جدید، 17 تست targeted و blockerهای biometric/workspace، hydrate و شش صنف حکایت داشت؛ این ADR ممیزی آخرین سورس، شات یا تست نیست و هیچ نتیجه جدیدی را قبول نمی‌کند.
- P6-I1 **OPEN / NOT ACCEPTED**. دستور تثبیت قبلی باید به نقطه امن برسد، WIP و شواهد review/commit/push شوند، هیچ تغییر جاری دور ریخته نشود. گزارش دقیق آخرین SHA و blockers. فعلاً P6-I2/I3 بصری و P7 implementation جدید شروع نشود.
- این ADR فقط ترتیب کار را تغییر می‌دهد؛ اجازه rewrite موتور، حذف قابلیت، پذیرش طراحی، شروع همه P7 یا merge/deploy نمی‌دهد. پس از ممیزی E0، هر بسته مهندسی با scope/IDs و تأیید مالک/بازبین آغاز شود. ممنوعیت قدیمی «شروع P7» تا گیت E0 و مجوز بسته مشخص برقرار است؛ پس از آن فقط بسته مهندسی مصوب مجاز است. GATE-06 برای تأیید طراحی نهایی همچنان OPEN؛ P6.2 همچنان REJECTED. هیچ وضعیت رجیستر به صرف این ADR عوض نشود.
- GitHub مرجع؛ اسناد جدید در PR188 ثبت می‌شوند، نه تغییر همزمان شاخه فعال Cursor. پس از تثبیت PR189، fetch و مقایسه ancestor/status، انتقال non-destructive این اسناد با روش reviewed در شاخه کاری؛ no force push/reset/clean، no merge of PRs/master. اگر شاخه diverged یا conflict دارد، توقف و گزارش؛ حفظ WIP و هر دو نسخه سند. اجرای همزمان Agentهای نویسنده روی یک worktree ممنوع.

## 3. معماری هدف (باید ممیزی شود، نه ادعای وضع موجود)

Presentation (Flutter screens, themes, widgets, accessibility) → application/use-case layer (typed commands, read models, validation, transaction orchestration, real permissions, session/sync states) → domain/accounting/business logic → persistence/adapters (SQLite/Drift and PocketBase authoritative path). Dependency rules واضحة: UI نباید محاسبه مالی موازی، ساخت journal/fulfilment خام، netting ضمنی یا دور زدن validation و permissions داشته باشد. یک engine و ledger برای همه فعالیت‌ها/تم‌ها/حالت‌ها؛ per-workspace isolation و exact arithmetic. لایه سرویس باید مستقل از Flutter rendering با unit/integration test قابل بررسی باشد؛ از abstraction مناسب موجود استفاده و فقط در صورت شواهد نیاز refactor کوچک و محافظت‌شده انجام شود. تعریف API/DTO/command/read-model contracts، errors، permissions، readiness، idempotency، offline/pending/confirmed/rejected، scope/date/unit و schema از آغاز هر بسته. Presentation نباید تاریخچه یا مبلغ را تولید کند؛ backend هم نباید تصمیم گرافیکی بگیرد. قراردادها versioned و قابل تست؛ تغییر قرارداد با impact analysis و regression، بدون engine دوم.

## 4. مسیر پیشنهادی مرحله‌ای (برچسب‌های E برای مدیریت جدید؛ IDهای P/رجیستر ثابت‌اند)

| بسته | خروجی لازم | گیت بعدی |
|---|---|---|
| E-0 — ممیزی و تثبیت | کامل کردن evidence فعلی I1؛ source-to-ID audit هر 153 الزام و تمام پیوست‌ها؛ بررسی معماری، bugs، policies، پوشش test/runtime، upgrade/hydration، امنیت، readiness؛ baseline و گزارش معماری واقعی، نه فهرست ظاهری | بازبین و مالک backlog اولویت‌دار را تأیید کنند؛ ECC pilot در شاخه/محیط مستقل و مستند |
| E-1 — هسته و قراردادها | رفع نقص canonical writer/readers، exact money/quantity، double-entry، COGS، تعهد/تحویل/پرداخت، advance/deposit/custody، reversal و period lock، شخص/صندوق/شعبه، confirmed/provisional، P5 safeguards و گزارش‌های رسمی، قرارداد use case/read model | fixtures مستقل و تطبیق SQLite/PocketBase، گزارش‌ها، actual operation، هیچ عدد ساختگی یا P&L دوباره |
| E-2 — منطق بازار و شش صنف | manufactured gold، melted gold، FX، coin/bar، silver، jewelry به صورت مستقل + mixed؛ عیار، ری‌گیری/انگ، conditional vs confirmed، نرخ/هویت دارایی، اجرت/هزینه، piece-level/stone/carat، settlement multi-asset، bank/POS/check، reversal/return، انبارگردانی، قابلیت‌های مرتبط P7 و مقررات/سیاست‌های باز با تأیید حسابدار | هر صنف fixture واقعی بازار و walkthrough؛ lifecycle و ارزش‌گذاری، موجودی، تعهد و شخص، no cross-asset silent conversion؛ بانک/چک قبل از وصول cash نشوند |
| E-3 — زیرساخت و امنیت | phone-first OTP + email/password، biometric quick unlock با نشست معتبر/permission/expiry/fallback و offline معتبر، membership/role، outbox/idempotency/replay، snapshot/ack، backup v11/restore reauth، encryption، crash/restart/upgrade/migration، multi-device/Android/Windows و lab segregation؛ رفع blocker واقعی نه bypass | failure paths، real lab server/device، revoke، hydrate و upgrade بدون تخریب، restore آزمایشی، حساسیت داده، خروجی گزارش و شواهد واقعی |
| E-4 — رفتار محصول و یکپارچگی | Simple پیش‌فرض/Professional در همان صفحه، پروفایل چندصنفی و full view، سه تم و preferences (رفتار/persistence)، widget dashboard add/hide/reorder/save/cancel/reset با canonical source و permission، تنظیمات و onboarding، notifications، exports، workflows کامل از مسیر اجرایی کمینه؛ API contract inventory و testability؛ UI مرجع برای تست، بدون ادعای طراحی نهایی | integration/e2e، قیاس پیش/پس restart و user/workspace، تمام 153 ID + پیوست‌ها mapped، test data، bug backlog؛ مستقل از ظاهر |
| E-5 — پذیرش مهندسی قبل از طراحی | اجرای همه workflowهای ضروری، رگرسیون کامل، پنج CI، actual Android/Windows/PocketBase lab، حسابدار متخصص برای سیاست‌های باز، کارایی/حفاظت/restore، traceability و review مستقل، blockerهای unresolved با severity/مالک/اقدام | گیت مهندسی explicit؛ هیچ وعده zero defects یا «همه کامل» بدون شواهد. مانع بحرانی باز = عدم عبور |
| D — بازطراحی UI/UX صفحه‌به‌صفحه | یک صفحه یا گردش محدود در هر نوبت؛ baseline قدیم، mock/prototype، actual implementation و رندر، ارزیابی مالک قبل از صفحه بعدی؛ home، صندوق، شخص، quick add، خرید/فروش/تسویه، گزارش، auth، settings، brand؛ همه شش صنف، حالت Simple/Pro، A/B/C × light/dark، mobile/tablet/Windows | GATE-06 و UX-01/03/04…22 با کیفیت واقعی؛ ظاهر مدرن شیشه‌ای کنترل‌شده، RTL، readability، performance و workflow usability؛ تست مالی بدون تغییر ارقام |
| R — آمادگی عرضه | P8/GATE-08، security/privacy/accountant signoff، device QA، backup/release/rollback، owner approval و سیاست قانونی/تجاری | مجوز انتشار مستقل، نه CI یا عکس |

ترتیب E1–E4 به معنی صف کاملاً خطی نیست؛ dependency و ریسک تعیین می‌کند، مثلاً blocker auth/hydration می‌تواند قبل از تخصصی‌ها بررسی شود. قراردادهای application و UI از E0 به بعد هم‌زمان با کار مهندسی ثبت شوند. همه این بسته‌ها proposed planning labels هستند؛ فقط E0 پس از اتمام checkpoint فعلی قابل شروع است. برای E1–E5 گزارش scope، source impact و معیار پذیرش و اجازه مرحله‌ای لازم است.

## 5. معیار خروجی و جلوگیری از checklist theater

هر task/PR باید الزام را از روی source/acceptance واقعی بخواند، ID، Expected عددی/رفتاری مستقل پیش از implementation، path/function/command، positive/negative/boundary tests، actual UI/API/DB/log در جای لازم، exact SHA و status را ثبت کند. Mock، enum، widget presence، screenshot، unit test، green CI به‌تنهایی اثبات workflow نیست. Unsupported/blocked/skipped/partial را جدا کن؛ test skip علت و جبران داشته باشد. یک آزمون که همان implementation را دوباره حساب می‌کند Expected مستقل نیست.

E0 باید جدول 153 ردیف + cross-reference پیوست‌ها تولید کند، نه تغییر خودسرانه رجیستر. ستون‌ها: ID، actual evidence/path، current status، correctness/security impact، dependency، expected scenario، missing test/runtime، package، policy owner، blocker. وضعیت‌های تاریخی BASELINE/PARTIAL/DESIGN/... حفظ شوند تا شواهد تازه و تأیید مالک. Financial-policy decisions (FX classification/tax/inflation, NRV, valuation, conditional gold, fees) با حسابدار و دامنه مصوب؛ نادیده گرفتن آنها یا نسبت دادن سود غیرمجاز ممنوع.

در مرحله D، تست کاربردی و بصری مستقل: مقایسه قدیم/جدید با رندر واقعی، hierarchy/spacing/type/color/interaction، خوانایی فارسی، theme consistency، task time/tap/errors، دسترسی، رفتار موبایل و دسکتاپ، review مالک. وجود یک تیتر، چند کارت یا تغییر palette به معنی طراحی نیست. تمام design evidence گذشته حفظ شود، اما mockup Figma و HTML یا رنگ انتخابی جای پذیرش نهایی را نمی‌گیرد.

## 6. ECC و گردش توسعه

مالک خواسته [ECC](https://github.com/affaan-m/ECC) در Cursor Local به کار گرفته شود. [پروتکل ECC برای Cursor](TITAN-GOLD-ECC-CURSOR-WORKFLOW.md) جزو مطالعه اجباری قبل از برنامه‌ریزی/تغییر است. ECC مکمل روش مهندسی، نه مرجع حسابداری یا جایگزین سند مادر و بازبین. نصب، سازگاری و اجرای واقعی هنوز تأیید نشده است. ابتدا در E0 با مسیر امن و project-local pilot شود؛ عدم پشتیبانی یک نقش یا hook شفاف گزارش شود. هیچ claim خودکار کیفیت یا تکمیل از ECC. هیچ خرید اشتراک، سرویس ابری، GitHub App یا MCP اضافی بدون تأیید مالک.

## 7. نتیجه این تصمیم

اول قابلیت‌های دقیق، کامل، قابل آزمون و قابل اتصال به هر رابط حرفه‌ای. سپس طراحی بصری حرفه‌ای با حوصله و مالکیت مستقل. نه فراموش شدن طراحی، نه توسعه بی‌ضابطه، نه ادعای بی‌عیب بودن. این ADR ترتیب قدیمی «P6 تمام طراحی/اجرا پیش از P7» را در سطح برنامه‌ریزی تغییر می‌دهد، نه معنای الزام‌ها و پذیرش‌های تاریخی. تمام 153 ID بدون حذف/تغییر باقی می‌مانند.

## Later amendment note (2026-12-14) — does not rewrite this ADR

E1-A…E1-C5 are now each **ACCEPTED — DEV SCOPE ONLY** under this sequencing ADR. Immutable C5 reviewed HEAD: `7e68311653c24545f5bea643696b6a63f45f71e7`; implementation: `08281918b17bcd344ccaf3ea487cee3a73ca1fd7`. Current resume entry: `TITAN-GOLD-PROJECT-STATE.md`. Next **proposed** package is E2 (not authorized by this amendment alone). Product acceptance, GATE-06, ACC-20/21, RPT-14 DESIGN, and production rules of this ADR remain unchanged.

## Dated roadmap companion (2026-12-21; no ADR amendment)

[Owner roadmap and progress overview](TITAN-GOLD-OWNER-ROADMAP.md) consolidates the approved sequence and remaining work in Persian. It does not change this ADR, authorize a package, or accept C4 or any product requirement. Project State and package evidence govern current status.
