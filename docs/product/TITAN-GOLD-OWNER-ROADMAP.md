# TITAN GOLD / ZAR+ — نقشه راه جامع و گزارش پیشرفت مالک
**تاریخ مبنا: ۲۰۲۶-۱۲-۲۶ | Owner roadmap and progress snapshot**

این سند، توضیح یکپارچه و قابل فهم نقشه راه برای مالک، توسعه‌دهنده و بازبین است. به درخواست مالک در ۲۱ دسامبر ۲۰۲۶ تهیه شده است. این سند مکمل است، نه جایگزین سند مادر، ADR مهندسی اول، رجیستر ۱۵۳ الزام، Project State یا شواهد هر بسته. هیچ مجوز تازه برای پیاده‌سازی، تغییر سیاست، پذیرش مهندسی، merge یا انتشار صادر نمی‌کند.

## ۱. هدف و اصول ثابت
- محصول: تایتان گلد، نرم‌افزار عملیاتی و حسابداری بازار ایران؛ شش صنف اصلی (طلای ساخته، آب‌شده، ارز، سکه/شمش، نقره، جواهر) به صورت مستقل و ترکیبی.
- یک موتور مالی و دفتر کل مشترک؛ تخصصی‌سازی واقعی فرم، اعتبارسنجی، هویت دارایی، موجودی، تعهد و گزارش؛ نه فقط تغییر نام و رنگ.
- تفکیک معامله، تحویل، دریافت/پرداخت، مالکیت، امانت، پیش‌دریافت/پیش‌پرداخت و بدهی/طلب؛ ثبت دوبل و اعداد دقیق. ذخیره مبلغ صحیح به تومان؛ مهاجرت به ریال رد شده است.
- Flutter فارسی/RTL، SQLite/Drift و PocketBase؛ اندروید و ویندوز، آفلاین و همگام‌سازی. حالت ساده و حرفه‌ای یک موتور و مجوزهای واقعی دارند.
- تصمیم مصوب ۲۰۲۶-۱۲-۱۰: اول مهندسی و مسیر اجرایی قابل آزمایش، سپس طراحی بصری حرفه‌ای صفحه‌به‌صفحه با تأیید مالک، سپس آمادگی تجاری. مهندسی اول به معنای حذف UI کاربردی یا فراموش کردن طراحی نیست.
- ۱۵۳ شناسه و معیار پذیرش اصلی حفظ می‌شوند؛ هیچ الزام به دلیل دشواری، تعویق یا سبز شدن CI حذف یا کامل اعلام نمی‌شود.

## ۲. تصویر کلی مسیر
| مرحله | خروجی | وضعیت در تاریخ مبنا |
| --- | --- | --- |
| P1–P5 | مبانی مالی، ذخیره، عملیات، همگام‌سازی و گزارش | پذیرش تاریخی محدود DEV |
| P6-I1 | برش آزمایشی رابط و ورود | باز / NOT ACCEPTED؛ P6.2 رد شده |
| E0 | ممیزی و برنامه‌ریزی ۱۵۳ الزام | مبنای برنامه‌ریزی پذیرفته، نه تکمیل محصول |
| E1 | هسته حسابداری و قراردادها | بسته‌های E1-A تا E1-C5 پذیرفته DEV |
| Documentation gate | مرجع واحد وضعیت، شواهد و موانع | پذیرفته فقط حاکمیت مستندات |
| E2 | تخصصی‌سازی شش صنف و عملیات مرتبط | در جریان؛ E2-C4 پذیرفته DEV/LAB؛ E2-C5 پذیرفته DEV محدود؛ E2-D پذیرفته DEV محدود؛ E2-E پذیرفته DEV محدود سکه-only؛ E2-F پذیرفته DEV محدود نقره وزنی؛ E2-G پذیرفته DEV محدود جواهر؛ E2-H پذیرفته DEV محدود بانک/POS/چک؛ دامنه E2-TX-core با `6521987453` پذیرفته شد؛ پیاده‌سازی تاریخی E2-TX-14 `91e80ea…` با بازبینی `6522523371` پذیرفته نشد؛ اصلاح یکپارچه `2f52d17…` با بازبینی `6523001584` پذیرفته نشد؛ بستن باقیمانده `bc40df5…` با بازبینی `6527903271` پذیرفته نشد؛ اصلاح نهایی باریک `2ef49ae…` با بازبینی `6529156478` پذیرفته نشد؛ پیاده‌سازی محدود DEV E2-TX-14 `7d1d31f…` با بازبینی `6530202273` پذیرفته شد؛ TX-14/GLD-03 PLANNED می‌مانند؛ بازبینی تاریخی `6521940998` پذیرفته نشد |
| E3 | زیرساخت، امنیت و دوام داده | پیش رو؛ بخشی از قابلیت‌ها موجود ولی پذیرش کامل باز |
| E4 | رفتار و یکپارچگی محصول | پیش رو |
| E5 | پذیرش مهندسی جامع | پیش رو |
| D | طراحی نهایی UI/UX | پیش رو؛ طرح‌های قبلی محفوظ |
| R | آمادگی عرضه و مجوز انتشار | پیش رو |

ترتیب، وابستگی‌محور است؛ موانع امنیتی/زیرساختی ضروری می‌توانند با مجوز مشخص زودتر حل شوند. پایان یک بسته DEV مساوی تکمیل الزام محصول یا آمادگی تجاری نیست.

## ۳. مسیر طی‌شده: E1
| بسته | خروجی پذیرفته در محدوده توسعه | PR |
| --- | --- | --- |
| E1-A | قراردادهای دستورات و خواندن گزارش، مرجع مالی واحد و کنترل دسترسی | #190 |
| E1-B | مرزبندی لایه‌ها و جلوگیری از منطق مالی موازی در UI | #191 |
| E1-C1 | تعهد، تحویل، پرداخت، پیش‌پرداخت/امانت، ثبت اتمیک و outbox | #192 |
| E1-C2 | دقت پول/وزن، بهای تمام‌شده و WAC/COGS | #193 |
| E1-C3 | مرجوعی، اصلاح، سند کنترل‌شده، قفل دوره | #194 |
| E1-C4 | دفتر کل، تراز آزمایشی، سود و زیان، ترازنامه، گزارش و سرمایه | #195 |
| E1-C5 | برابری Dart/SQLite و PocketBase در سناریوهای مشترک، رد داده ناسالم | #196 |
| Documentation gate | ردیابی شواهد، رجیستر و موانع | #197 |

شواهد دقیق SHA/CI در Project State محفوظ است. سیاست‌های باز تاریخی، ACC-20/21، GATE-05 محصول و RPT-14 بسته نشده‌اند. بازنویسی بسته پذیرفته بدون نقص مشخص مجاز نیست.

## ۴. مرحله جاری: E2 — تخصصی‌سازی بازار
### E2-A — زیرساخت چندصنفی (DEV پذیرفته، #198)
انتخاب و ترکیب صنف، کاتالوگ دارایی فعال، تفکیک قابلیت/آمادگی/مجوز، توقف معامله جدید بدون حذف سابقه و تسویه تعهد قبلی. تنظیمات مشترک سرور و چند دستگاه هنوز E3 است.

### E2-B — طلای ساخته (پنج بسته DEV پذیرفته)
| بسته | خروجی | PR |
| --- | --- | --- |
| B1 | هویت قطعه/SKU، کاتالوگ و جداسازی از آب‌شده | #199 |
| B2 | قیمت، اجرت، تخفیف و snapshot نسخه‌دار؛ مالیات صرفاً پیش‌نمایش فرضی در دامنه مجاز | #200 |
| B3 | خرید، دریافت، پیش‌پرداخت، بدهی و بهای مشخص قطعه (SID) | #201 |
| B4 | فروش، تحویل، COGS، تسویه و مرجوعی قطعه | #202 |
| B5 | گزارش، Quick Add محدود، برابری PocketBase و بازیابی همگام‌سازی | #203 |

GLD-01…04/TX-14 و RPT-14 به طور کامل محصولی پذیرفته نشده‌اند؛ SKU-WAC و سیاست‌های خارج از دامنه و رابط نهایی باز هستند.

### E2-C — طلای آب‌شده (نقطه فعلی)
طراحی پایه #204 پذیرفته در محدوده DEV. 
| بسته | خروجی | وضعیت |
| --- | --- | --- |
| C1 | هویت محموله، عیار، ری‌گیری/انگ، منشأ و سابقه | DEV پذیرفته #205؛ F16 sync باز |
| C2 | وزن، مثقال، معادل عیار و نرخ/قیمت دقیق | DEV پذیرفته #206 |
| C3 | خرید/فروش/تسویه/مرجوعی، اتصال معتبر محموله و WAC | DEV پذیرفته #210؛ C5 remap هم‌دستگاهی در C5 محدود پذیرفته شد؛ F16 باز |
| C4 | تبدیل فیزیکی بدون کسری در آزمایشگاه؛ ذوب و سیاست کسری واقعی در مسیر سیاست | ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY؛ #211 طراحی، #212 اجرا، #218 CI pin |
| C5 | پنج مسیر کاربردی، گزارش، parity و بازیابی تعهد وزنی | ACCEPTED — BOUNDED DEV SCOPE ONLY؛ eng `90d9698…`؛ review `6464261629`؛ #221 / CI pin #223 |

**مرز فعلی:** پذیرش مستقل C4 در SHA مهندسی `17109cfc26455b442d6649b754c5392a99a721d9` و مستندات بازبینی‌شده `db5c0d2560d499ccf7ee64f7f4679e8e7781b10c`، review `6446699074`. وضعیت: **E2-C4 — ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY**. اصلاحات R1a/R2a/R3a/R4a/R5 در همین دامنهٔ محدود حل‌شده ثبت شد. پنج بررسی CI لازم روی SHA مهندسی از طریق Draft CI pin [#218](https://github.com/sepehrraeisi/ZAR/pull/218) موفق بود (Phase A2 `50848136696` / Supply `50848136550`)؛ pinهای تاریخی ادغام نمی‌شوند. Flutter محلی و CI: **۱۰۳۱ PASS / ۱ SKIP**. آزمون متمرکز C4: **۲۷ PASS**. CI مستندات به‌صورت بازگشتی ادعا نمی‌شود. MLT-03/TX-15 محصولی ناقص می‌مانند. محدودیت‌ها: فقط DEV/LAB جداشده؛ محدودیت محافظه‌کارانهٔ ترتیب علّی و سقف ۱۶ نامزد؛ امکان نگهداری کاذب محافظه‌کارانه و هزینهٔ محاسباتی؛ SKIP تخلیه زنده بکاپ PASS نیست؛ تأیید مستقل حسابدار ثبت نشده؛ D6/D7/D8 مسدود؛ D5/D9 تجاری فعال نشده؛ تومان صحیح بدون تغییر.

**مثال مفهومی C4:** ۷۵ گرم عیار ۷۴۰ معادل ۷۴ گرم عیار ۷۵۰ است (۵۵٫۵ گرم طلای خالص). محاسبه معادل به تنهایی حرکت فیزیکی، سند مالی یا تغییر استخر هزینه نیست. فقط تبدیل فیزیکی بدون کسری با ورودی/خروجی معتبر و قواعد مصوب آزمایشگاه می‌تواند هزینه کل را حفظ کند و سود/زیان ایجاد نکند. C4-NOLOSS-DEV-GOV-v0.2 فقط DEV/LAB؛ D5/D9 تجاری فعال نشده، D6/D7/D8 مسدود، تأیید مستقل متخصص ثبت نشده؛ MLT-03/TX-15 محصولی باز و MLT-01/02/04 جزئی.

**مرز C5:** پذیرش مستقل review `6464261629` روی SHA مهندسی `90d969819c337b46c73c089e4b69aecdf557d84b`، مستندات شواهد `bce3da6f3ffb5b37876ac82cc201e38ab651087c` و pointer `15a6cbf77641e700711b97d5e6598153c09d4080`. وضعیت: **E2-C5 — ACCEPTED — BOUNDED DEV SCOPE ONLY**. ثبت پذیرش: `973dcfb37cdbbeddd230c01f3fff24634bb46541`. R1، R2، R3، R3a، R3b و R4 بسته‌اند. پنج بررسی CI لازم روی SHA مهندسی از طریق Draft CI pin [#223](https://github.com/sepehrraeisi/ZAR/pull/223) موفق بود؛ pin بدون تغییر می‌ماند و ادغام نمی‌شود. Draft [#221](https://github.com/sepehrraeisi/ZAR/pull/221) Draft/unmerged. Flutter **۱۰۷۱ PASS / ۱ SKIP**. SKIP تخلیه زنده بکاپ PASS نیست. MLT-01/02/04 جزئی می‌مانند. F16 معوق است. C5 بدون رگرسیون مشخص بازگشایی نمی‌شود. شواهد: `docs/stabilization/E2C5-MELTED-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-21.md`.

**مرز E2-D:** پذیرش مستقل review `6478409523` روی SHA مهندسی `ae37d91f5bcee749f3a7c71a1f3ae2b321e23896`، مستندات شواهد `b7c849c30a9e4b43959546b8ec36a9a88474fc93` و pointer `4ec0037687ed3f6452f5ee11927d46eb3ad83ad2`. وضعیت: **E2-D — ACCEPTED — BOUNDED DEV SCOPE ONLY**. R1، R2، R3، R4-A و R4-B بسته‌اند. پنج بررسی CI لازم روی SHA مهندسی از طریق Draft CI pin [#225](https://github.com/sepehrraeisi/ZAR/pull/225) موفق بود؛ pin بدون تغییر می‌ماند و ادغام نمی‌شود. Draft [#224](https://github.com/sepehrraeisi/ZAR/pull/224) Draft/unmerged. Flutter **۱۱۲۹ PASS / ۱ SKIP**. SKIP تخلیه زنده بکاپ PASS نیست. FX-01/02/03 جزئی می‌مانند. FX-04 رسمی باز می‌ماند. پیش‌شرط اختیاری هزینه حمل برای مسیر آفلاین DEV محافظت‌شده پذیرفته شد، نه اجرای سراسری سرور تولید. E2-D بدون رگرسیون مشخص بازگشایی نمی‌شود. شواهد: `docs/stabilization/E2D-FX-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-22.md`.

**مرز E2-E:** پذیرش مستقل review `6494046172` روی SHA مهندسی `4b2bcef3108148a343bb6df824fc38e30b49b675`، درخت `1ca79bc5e7116959e1a168952a6ef681570a79ff` و pointer `ecc1b2c4faec5311c17ca5dd6767d84084a5226e`. وضعیت: **E2-E — ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY**. پنج بررسی CI لازم روی SHA مهندسی از طریق Draft CI pin [#227](https://github.com/sepehrraeisi/ZAR/pull/227) موفق بود؛ pin بدون تغییر می‌ماند و ادغام نمی‌شود. Draft [#226](https://github.com/sepehrraeisi/ZAR/pull/226) Draft/unmerged. Flutter **۱۱۶۰ PASS / ۲ SKIP**. هیچ SKIP PASS نیست. دامنه سکه-only است؛ شمش معوق می‌ماند؛ COIN-01 تکمیل اعلام نمی‌شود. E2-E بدون رگرسیون مشخص بازگشایی نمی‌شود. شواهد: `docs/stabilization/E2E-COIN-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-23.md`.

**گام بعدی مشروط:** بازبینی مستقل اصلاح R1–R5 پیاده‌سازی E2-TX-15 روی SHA مهندسی `cc9fd1fbdec62e194d1a9545384a3d8998bbc9d2`. بازبینی مستقل `6533506445` SHA مهندسی اصلی `383057cd70b49f9581003b76a2f54632d2827653` را **NOT ACCEPTED** دانست و این حکم حفظ می‌شود. مالک TX15-D1=A، D2=A، D3/D4/D5 معوق، D6=A، D7=A را تأیید و پیاده‌سازی capture-only را مجاز کرد. این پیاده‌سازی هنوز پذیرفته نشده است. پذیرش مستقل دامنه `6521987453` روی pointer `c2655aefa2b104d7040b5c95cb98d93bca949011` / blob `5385554b63d7e69329784cf993f23c83733765f8`. بازبینی تاریخی `6521940998` روی pointer `e4036a8b8d4266438acccc2b5af0aa9452e50ddd` / blob `d59a5bb4deb1e29822aa2eccd40297dc77160a71` همچنان **NOT ACCEPTED YET** است. SHA مهندسی تاریخی E2-TX-14 `91e80ea1aabd44ac6f70ea754e5b87c874000650` / درخت `3490b1051dd41178d6096f240ba39851d5aa4e8e` با بازبینی `6522523371` پذیرفته نشد. پین تاریخی #245 حفظ شد. SHA مهندسی اصلاح `2f52d17b63b9d7a424fe807c79e8f842b2781aeb` / درخت `43a5de9f77ec8beb9f70c9d8328863a4d552c89e` با بازبینی `6523001584` پذیرفته نشد. پین اصلاح #246 حفظ شد. SHA مهندسی باقیمانده `bc40df5583a2baac58056dc5c9362e9e80485046` / درخت `3859cf5566e0d722084f0f638fb13c7c92794b2c` با بازبینی `6527903271` پذیرفته نشد. پین باقیمانده #247 حفظ شد. SHA مهندسی نهایی باریک `2ef49ae40da62cda189d1bb701625d0ccc0cf8d6` / درخت `a1531f3dbe8ed4d4a4f9a3ec4ba238937c983be0` با بازبینی `6529156478` پذیرفته نشد. پین نهایی باریک #248 حفظ شد. SHA مهندسی پذیرفته E2-TX-14 `7d1d31f15e9c7d80cdfb70e7f7e07012e6d2e446`. درخت `b3bee14f0ae22f32804fda9d607e6c640534b7a6`. شواهد بازبینی‌شده `f6f6c8f106b68e54f38a000a4caf242c57d60748`. pointer بازبینی‌شده `c958a935febd410b842a8f755bc55bfeba152eba`. پذیرش مستقل `6530202273`. Draft #244. پین CI پذیرفته #249. پین‌های تاریخی #245 تا #248 حفظ شدند. وضعیت: **E2-TX-14 IMPLEMENTATION — ACCEPTED — BOUNDED MANUFACTURED GOLD WAGE / DISCOUNT DEV SCOPE ONLY**. TX14-R2a-final-c CLOSED. TX-14/GLD-03 PLANNED می‌مانند. پیاده‌سازی capture-only E2-TX-15 روی `383057c…` با بازبینی `6533506445` پذیرفته نشد. اصلاح R1–R5 روی `cc9fd1f…` هنوز پذیرفته نشده است. TX-15/MLT-03 PLANNED می‌مانند. TX-16 مجاز نیست. وضعیت E2-G: **E2-G IMPLEMENTATION — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.** پذیرش مستقل `6516278225`. SHA مهندسی پذیرفته `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb`. درخت `1479814da3224ef7e1bd498dc958dfa08191093b`. شواهد بازبینی‌شده `029fc76d8eee03a687fcac0080146c9780b2f31f`. pointer بازبینی‌شده `4cc86df6c577d90f3f044ddc94986ea14e2642ca`. وضعیت دامنه E2-H: **E2-H DESIGN/SCOPE — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.** پذیرش مستقل `6516408994`. بازبینی تاریخی `6516359487` روی دامنه اصلاح‌نشده همچنان **NOT ACCEPTED YET** است. بازبینی مستقل `6516989977` SHA مهندسی تاریخی `059bd2cdd8456612069c96205de8c59def44f17f` / درخت `98f42e448144d172563c43bb7fa6533394a3e081` را **NOT ACCEPTED** دانست. پین تاریخی #239 حفظ شد. بازبینی باقیمانده `6517399071` SHA مهندسی اصلاح‌شده `9115f2905ab9dca5329181fdf9479273621ac315` / درخت `d827104b7aa70acd53397768f13a492cc23caf8a` را **NOT ACCEPTED** دانست. پین اصلاح #240 حفظ شد. بازبینی مستقل `6521054069` SHA مهندسی باقیمانده `3700d93a851102274b88f0f9e3b8a12ded4b67a9` / درخت `590ab76bfbd2cb6d20e013caa4a8a28fba498fe8` را **NOT ACCEPTED** دانست. پین باقیمانده #241 حفظ شد. وضعیت پیاده‌سازی: **E2-H IMPLEMENTATION — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY.** SHA مهندسی باقیمانده باریک `3a0cb254e0bef958ba70e1cd045273475529fb98`. درخت `445949fed1ffaed8dda3cee66cf2e2fb4ea3b2d3`. پین باقیمانده باریک #242. بازبینی مستقل `6521463845` SHA مهندسی باقیمانده باریک `3a0cb254e0bef958ba70e1cd045273475529fb98` / درخت `445949fed1ffaed8dda3cee66cf2e2fb4ea3b2d3` را **NOT ACCEPTED** دانست. پین بستن باریک #243. SHA مهندسی پذیرفته `9d43c2db546585b9f7ae8cac75b6c2daef5bf56c`. درخت `443f860880f4885016d2540be582b28bfce041e7`. پذیرش مستقل `6521852428`. H-R2b/H-R5c CLOSED. SHA شواهد باقیمانده `a1e4f4193bb710ee3ac94b2c86ce42c2bd513ce1` فقط مستنداتی است. SHA شواهد باقیمانده باریک `cbbe1581e0768c345e3e8603e9eab41395db963d` فقط مستنداتی است. SHA شواهد بستن باریک `5d643c055fe2c7d4674580a6d3960cf857610856` فقط مستنداتی است. وضعیت E2-F: **E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY.** پذیرش مستقل `6514459116`. SHA مهندسی پذیرفته `fd3ca0282b167cdb6ff55f54cc7c6089b7eaa260`. درخت `81e83dc0160eb7bd14bcef11d139ae94a6dce24f`. شواهد بازبینی‌شده `6a7614438f99613ab3bb1b437b3f3aa1c60b1231`. pointer بازبینی‌شده `d0eab4dcba332e8fa8440732d666ed95e2053c22`. وضعیت دامنه E2-G: **E2-G DESIGN/SCOPE — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.** پذیرش مستقل `6514581153` روی pointer `241229529eede09a17bb8e3693ee225d2ca5495a`. بازبینی تاریخی `6514524062` همچنان **NOT ACCEPTED YET** است. وضعیت پیاده‌سازی: **E2-G IMPLEMENTATION — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY.** پذیرش مستقل `6516278225`. SHA مهندسی تاریخی `e9632da36f595e8d955f14c5e5bb932bff3ac14e` با بازبینی `6515172019` پذیرفته نشد. SHA مهندسی اصلاح‌شده `4df3f697cf6174b08d86358d71664233e9aa7e3e` با بازبینی `6515646826` پذیرفته نشد. SHA مهندسی باقیمانده `cf16962df99108f77968aadbe2e4462f455a4769` با بازبینی `6515976495` پذیرفته نشد. SHA مهندسی نهایی باریک `5b40c134fc32c42e9b9f1f96ce61f68800b4c3cb`. درخت `1479814da3224ef7e1bd498dc958dfa08191093b`. پین‌های تاریخی #234 و #235 و #236 حفظ شدند؛ پین نهایی باریک #237 است. SHA شواهد اصلاح‌شده `9fbc2eada479987d01365fac2437d21dd8cd60bf` فقط مستنداتی است. SHA شواهد باقیمانده `a0ba9200a2786715ee85bcebf8d43063c408db14` و pointer `b6634625c1c91908e3309f4bf17a52d9d690b30a` فقط مستنداتی است. SHA شواهد نهایی باریک `029fc76d8eee03a687fcac0080146c9780b2f31f` فقط مستنداتی است. JWL-01 DESIGN و JWL-02/03/04 PLANNED می‌مانند. خودپذیرشی ممنوع است.

### صنف‌ها و عملیات باقی‌مانده
| بسته | خروجی برنامه‌ریزی‌شده، نه مجوز اجرا |
| --- | --- |
| E2-D ارز/صرافی | کاتالوگ چند ارز، حساب اشخاص، موجودی و استخر هزینه مستقل، خرید/فروش تومان‌محور، نرخ توافقی دقیق و نقل قول جهتی، spread و سود مدیریتی؛ کارمزد و تبدیل FX به FX و تبدیل طلا به ارز معوق؛ FX-04 رسمی نیازمند سیاست |
| E2-E سکه/شمش | پذیرش مستقل bounded DEV سکه-only روی `4b2bcef…`. محصول: هویت نوع/سال/تعداد صحیح یا واحد وزنی معتبر شمش. شمش معوق تا قرارداد هویت/واحد مصوب؛ COIN-01 تکمیل نیست |
| E2-F نقره | پذیرش مستقل bounded DEV نقره وزنی روی `fd3ca02…`. هویت `silver:<عیار>`، WAC مستقل، گرم و مثقال مصوب، حساب `1410`/`4200`، hold تاریخی `1400`. شمش و مصنوعات نقره تا قرارداد مصوب معوق می‌مانند؛ SLV-01 تکمیل نیست |
| E2-G جواهر | دامنه اصلاح‌شده با `6514581153` پذیرفته شد. پیاده‌سازی تاریخی `e9632da…` با `6515172019` پذیرفته نشد. مهندسی اصلاح‌شده `4df3f69…` با `6515646826` پذیرفته نشد. مهندسی باقیمانده `cf16962…` با `6515976495` پذیرفته نشد. مهندسی نهایی باریک `5b40c13…` با `6516278225` در دامنه محدود DEV پذیرفته شد. قطعه یکتا، سنگ/فلز جدا، SID، خرید/فروش/مرجوعی و امانت محدود. اجرت TX-14، بهای صفر موفق، و ارزش‌گذاری رسمی معوق |
| E2-TX-core | دامنه با `6521987453` پذیرفته شد. بازبینی تاریخی `6521940998` پذیرفته نشد. پیاده‌سازی تاریخی E2-TX-14 `91e80ea…` با `6522523371` پذیرفته نشد. اصلاح یکپارچه `2f52d17…` با `6523001584` پذیرفته نشد. بستن باقیمانده `bc40df5…` با `6527903271` پذیرفته نشد. اصلاح نهایی باریک `2ef49ae…` با `6529156478` پذیرفته نشد. پیاده‌سازی محدود DEV E2-TX-14 `7d1d31f…` با `6530202273` پذیرفته شد. TX-14/GLD-03 PLANNED می‌مانند. پیاده‌سازی capture-only E2-TX-15 روی `383057c…` با بازبینی `6533506445` پذیرفته نشد. اصلاح R1–R5 روی `cc9fd1f…` هنوز پذیرفته نشده است. TX-15/MLT-03 PLANNED می‌مانند. TX-16 مجاز نیست |
| E2-H بانک/POS/چک | دامنه با `6516408994` پذیرفته شد. پیاده‌سازی تاریخی و اصلاحی پذیرفته نشدند. مهندسی بستن `9d43c2d…` با `6521852428` در دامنه محدود DEV پذیرفته شد. H-R2b/H-R5c CLOSED. TX-17/TX-18 PLANNED می‌مانند. چک وصول‌نشده و POS تسویه‌نشده نقد نیستند |

برای هر صنف قرارداد طراحی و نمونه عددی مستقل، مسیرهای واقعی کاربردی، کنترل دسترسی، تست مثبت/منفی، دوام داده و گزارش لازم است. جزئیات ریزبسته‌های D…H پس از بررسی و مجوز مشخص می‌شوند؛ هیچ زمان یا درصد تکمیل ساختگی تعیین نمی‌شود.

## ۵. E3 — زیرساخت و امنیت
ورود phone-first OTP و جایگزین ایمیل/رمز؛ biometric quick unlock فقط با نشست معتبر و fallback؛ membership/role، جداسازی workspace، تنظیمات صنفی مشترک نسخه‌دار/CAS؛ outbox، replay، snapshot/ack، offline و pending/confirmed/rejected؛ backup v11 و restore با reauth، رمزنگاری و امنیت؛ crash/restart/upgrade/migration؛ رفع 404 و hydrate ناسالم؛ دستگاه واقعی اندروید و ویندوز، محیط آزمایش جدا. اثبات با failure path، revoke، آزمایش بازیابی و چند دستگاه. SKIP تخلیه زنده بکاپ و follow-up تاریخ fulfilment at/effectiveAt (E1-C5) باز هستند.

## ۶. E4 — رفتار محصول و یکپارچگی
حالت ساده پیش‌فرض و حرفه‌ای در همان صفحه بدون افزایش مجوز؛ انتخاب و ترکیب صنف و full view؛ onboarding و تنظیمات؛ داشبورد شخصی با add/hide/reorder/save/cancel/reset و persistence؛ رفتار سه تم؛ ثبت سریع، صندوق/شخص/شعبه، خرید/فروش/تسویه، جست‌وجو، فیلتر، اعلان و خروجی؛ قراردادهای گزارش و مسیر اجرایی کمینه، از ابتدا تا انتها. منبع مالی واحد، آزمون بعد از restart و تغییر user/workspace؛ طراحی گرافیکی نهایی هنوز D است.

## ۷. E5 — پذیرش مهندسی
ممیزی تک‌تک ۱۵۳ الزام و پیوست‌ها، سناریوهای واقعی هر صنف و ترکیبی، تطبیق گزارش‌ها، امنیت، کارایی، Android/Windows/PocketBase lab، upgrade/restore، بازبینی مستقل و CI؛ تعیین تکلیف سیاست‌ها با متخصص و مالک. مانع بحرانی باز = عدم عبور. RPT-14 و الزامات بصری با وضعیت واقعی و وابستگی D ثبت می‌شوند، نه پذیرش ساختگی.

## ۸. D — طراحی حرفه‌ای صفحه‌به‌صفحه
صفحه اصلی/داشبورد، صندوق و موجودی، اشخاص، ثبت سریع، خرید/فروش/تسویه/مرجوعی، گزارش، ورود، تنظیمات و اعلان؛ شش صنف و ترکیبی، Simple/Pro، A/B/C با C پیش‌فرض، روشن/تاریک، فارسی/RTL، موبایل/تبلت/ویندوز، خوانایی، شیشه‌ای کنترل‌شده و مدرن، accessibility و performance. برای هر صفحه: baseline، prototype، پیاده‌سازی واقعی، رندر و تست گردش، تأیید مالک قبل از صفحه بعد. GATE-06 و UX-01 باز؛ طرح‌های Figma قبلی و تصمیمات مالک حفظ می‌شوند. تغییر ظاهر نباید اعداد مالی را تغییر دهد.

## ۹. R — آمادگی عرضه تجاری
تأیید حسابدار و سیاست‌های قانونی/مالیاتی، امنیت/حریم خصوصی، زیرساخت سرور، QA دستگاه، نصب و migration، پشتیبان/restore و rollback، کارایی، گیت P8/GATE-08 و مجوز مستقل مالک. پذیرش DEV یا CI سبز اجازه انتشار، merge یا فعال‌سازی production نیست.

## ۱۰. اندازه‌گیری پیشرفت و موارد باز
Snapshot جدول پوشش در مبنای این سند (۱۵۳ شناسه):
| وضعیت | تعداد |
| --- | ---: |
| ACCEPTED_BOUNDED_DEV_PACKAGE | 44 |
| PARTIAL_IMPLEMENTATION | 56 |
| DESIGN_ONLY | 29 |
| NOT_IMPLEMENTED | 17 |
| BLOCKED_POLICY | 7 |
| مجموع | 153 |

این شمارش پوشش است، نه درصد تکمیل محصول؛ حجم الزامات متفاوت است. ۱۰۷ ردیف VerifiedPR خالی/تأییدنشده؛ ۱۳ ردیف کوتاه تاریخی در CSV اصلی ثبت شده و معنایشان تغییر نکرده است. رجیستر اصلی blob `0d75ef3e1e0fb49782445a1cb72bc1b43c47c55f`. هیچ برآورد زمان یا درصد واقعی از این اعداد قابل استنتاج نیست.

موانع اصلی باقی‌مانده: سیاست تاریخی WAC، backdated correction، mixed-cost و zero-COGS return، FX رسمی، تورم/NRV، ACC-20/21 و مالیات، سیاست C4، RPT-14، shared PB config، biometric/workspace، live backup drain، Windows/device، امنیت/cutover/rollback، GATE-05/06 محصول و ECC FALLBACK. فهرست کامل و مالک/وابستگی هر مانع در blockers register است. هیچ مورد تعویقی حذف نشده است.

## ۱۱. کنترل مسیر و نگهداری مستندات
- Cursor مجری؛ بازبین نتیجه را با کد، شواهد و سناریوی مستقل بررسی می‌کند. بسته پذیرفته بدون ایراد مشخص دوباره باز نمی‌شود.
- هر بسته فقط در دامنه و شناسه‌های مصوب؛ تصمیم جدید مالی/تجاری نیازمند مالک و متخصص در جای لازم؛ تست سبز کافی نیست.
- بعد از هر پذیرش/رد یا تغییر مسیر، Project State، coverage matrix، blockers و شواهد همان بسته را به‌روز کنید؛ این نقشه را نیز با تاریخ و checkpoint تازه هماهنگ کنید، بدون حذف snapshot تاریخی یا تغییر InitialStatus. اگر داده متفاوت شد، Project State و شواهد دقیق اولویت دارند.
- در گزارش پایان هر بسته: کار انجام‌شده، شناسه‌ها، SHA پیاده‌سازی/شواهد، نتیجه تست و runtime، محدودیت‌ها، مرحله بعد مجاز. وضعیت DEV، محصول و production جدا.
- این نقشه پس از بازبینی مستقل دامنهٔ E2-F و اصلاح مستنداتی همان دامنه روی شاخه `feature/e2e-coin-fivepath-integration` همگام شد. Draft [#215](https://github.com/sepehrraeisi/ZAR/pull/215) منبع مستندات مالک است و ادغام نمی‌شود. وضعیت C4: **ACCEPTED — BOUNDED DEV/LAB SCOPE ONLY**. وضعیت C5: **ACCEPTED — BOUNDED DEV SCOPE ONLY**. وضعیت E2-D: **ACCEPTED — BOUNDED DEV SCOPE ONLY**. وضعیت E2-E: **ACCEPTED — BOUNDED COIN-ONLY DEV SCOPE ONLY**. وضعیت E2-F: **E2-F — ACCEPTED — BOUNDED WEIGHT-METAL SILVER DEV SCOPE ONLY**. وضعیت E2-G دامنه: **E2-G DESIGN/SCOPE — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY**. وضعیت E2-G پیاده‌سازی: **E2-G IMPLEMENTATION — ACCEPTED — BOUNDED UNIQUE-PIECE JEWELRY DEV SCOPE ONLY**. وضعیت دامنه E2-H: **E2-H DESIGN/SCOPE — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY**. وضعیت پیاده‌سازی E2-H: **E2-H IMPLEMENTATION — ACCEPTED — BOUNDED TOMAN BANK / POS / WHOLE-CHECK DEV SCOPE ONLY**. پذیرش مستقل `6521852428`. وضعیت E2-TX-core: **DESIGN/SCOPE ACCEPTED — BOUNDED STAGED DEV SCOPE ONLY**. پذیرش مستقل `6521987453`. بازبینی تاریخی `6521940998` همچنان NOT ACCEPTED YET است. وضعیت E2-TX-14: **E2-TX-14 IMPLEMENTATION — ACCEPTED — BOUNDED MANUFACTURED GOLD WAGE / DISCOUNT DEV SCOPE ONLY**. پذیرش مستقل `6530202273`. بازبینی تاریخی `6522523371` روی `91e80ea…` پذیرفته نشد. بازبینی `6523001584` روی `2f52d17…` پذیرفته نشد. بازبینی `6527903271` روی `bc40df5…` پذیرفته نشد. بازبینی `6529156478` روی `2ef49ae…` پذیرفته نشد. TX-14/GLD-03 PLANNED می‌مانند. پیاده‌سازی capture-only E2-TX-15 روی `383057c…` با بازبینی `6533506445` پذیرفته نشد. اصلاح R1–R5 روی `cc9fd1f…` هنوز پذیرفته نشده است. TX-15/MLT-03 PLANNED می‌مانند. TX-16 مجاز نیست.

## ۱۲. مراجع رسمی
- [Project State](TITAN-GOLD-PROJECT-STATE.md) — وضعیت جاری و SHAهای پذیرفته
- [Master Handoff](TITAN-GOLD-MASTER-HANDOFF.md) — دامنه محصول، اصول و سناریوها
- [Engineering-first ADR](TITAN-GOLD-ENGINEERING-FIRST-ADR.md) — ترتیب مصوب
- [Requirements CSV](TITAN-GOLD-REQUIREMENTS.csv) — ۱۵۳ شناسه و معیارهای ثابت
- [Coverage matrix](../stabilization/TITAN-GOLD-CURRENT-COVERAGE-MATRIX-2026-12-14.md) — وضعیت پوشش
- [Blockers register](../stabilization/TITAN-GOLD-CURRENT-BLOCKERS-AND-DECISIONS-2026-12-14.md) — موانع و تصمیم‌ها
- [E2 proposal](../stabilization/E2-INDUSTRY-SPECIALIZATION-PROPOSAL-2026-12-14.md) — طرح ریزبسته‌ها (وضعیت جاری از Project State)
- [E2-C contract](../stabilization/E2C-MELTED-GOLD-DESIGN-CONTRACT-2026-12-18.md) — قرارداد آب‌شده و C5
- [C4 implementation evidence](../stabilization/E2C4-NOLOSS-TRANSFORMATION-LAB-IMPLEMENTATION-EVIDENCE-2026-12-21.md) — ثبت پذیرش مستقل bounded DEV/LAB؛ پذیرش تازهٔ محصول نیست
- [C5 five-path scope preparation](../stabilization/E2C5-MELTED-FIVE-PATH-SCOPE-PREPARATION-2026-12-21.md) — مرز دامنهٔ پذیرفته‌شده  
- [C5 five-path implementation evidence](../stabilization/E2C5-MELTED-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-21.md) — پذیرش مستقل bounded DEV ثبت شد؛ پذیرش محصول نیست
- [E2-D FX design and implementation scope](../stabilization/E2D-FX-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-22.md) — قرارداد دامنهٔ مصوب  
- [E2-D FX five-path implementation evidence](../stabilization/E2D-FX-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-22.md) — پذیرش مستقل bounded DEV ثبت شد؛ پذیرش محصول نیست  
- [E2-E coin/bullion design and implementation scope](../stabilization/E2E-COIN-BULLION-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-23.md) — قرارداد دامنهٔ مصوب سکه-only
- [E2-E coin five-path implementation evidence](../stabilization/E2E-COIN-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-23.md) — پذیرش مستقل bounded DEV سکه-only ثبت شد؛ پذیرش محصول نیست
- [E2-F silver design and implementation scope](../stabilization/E2F-SILVER-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-24.md) — قرارداد دامنهٔ مصوب مالک برای DEV محدود
- [E2-F silver five-path implementation evidence](../stabilization/E2F-SILVER-FIVE-PATH-INTEGRATION-EVIDENCE-2026-12-24.md) — پذیرش مستقل bounded DEV نقره وزنی ثبت شد؛ پذیرش محصول نیست
- [E2-H bank/POS/check implementation evidence](../stabilization/E2H-BANK-POS-CHECK-IMPLEMENTATION-EVIDENCE-2026-12-26.md) — پذیرش مستقل bounded DEV ثبت شد؛ TX-17/TX-18 PLANNED می‌مانند
- [E2-TX-core design and implementation scope](../stabilization/E2TX-CORE-DESIGN-AND-IMPLEMENTATION-SCOPE-2026-12-27.md) — دامنه پذیرفته‌شده staged DEV؛ بازبینی تاریخی `6521940998` پذیرفته نشد
- [E2-TX-14 implementation evidence](../stabilization/E2TX14-MANUFACTURED-WAGE-DISCOUNT-IMPLEMENTATION-EVIDENCE-2026-12-27.md) — پذیرش مستقل `6530202273` در دامنه محدود DEV؛ بازبینی‌های تاریخی `6522523371`، `6523001584`، `6527903271` و `6529156478` برای snapshotهای اصلی پذیرفته نشدند؛ TX-14/GLD-03 PLANNED می‌مانند
- [E2-TX-15 owner decision package](../stabilization/E2TX15-OWNER-DECISION-PACKAGE-2026-12-28.md) — TX15-D1 تا TX15-D7 و مجوز مالک ثبت شد؛ پیاده‌سازی هنوز پذیرفته نشده است
- [E2-TX-15 implementation evidence](../stabilization/E2TX15-STOCKTAKE-CAPTURE-IMPLEMENTATION-EVIDENCE-2026-12-28.md) — پیاده‌سازی capture-only DEV؛ snapshot اصلی `383057c…` با `6533506445` پذیرفته نشد؛ اصلاح R1–R5 روی `cc9fd1f…`؛ SHA مستندات شواهد اصلاح `6e5b1736de32e5ae16bf1dfdc029325bc1543015`؛ pointer `965c9f98b27e7631722389b6820666e5695700c3`؛ در انتظار بازبینی مستقل
- [Product index](README.md) — فهرست مراجع
