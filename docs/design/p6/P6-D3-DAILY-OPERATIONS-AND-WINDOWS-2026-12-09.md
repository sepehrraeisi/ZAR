# P6-D3 — عملیات مشترک بازار و برنامه طراحی ویندوز

تاریخ 2026-12-09، Draft PR #188، مبنا `c96f1084d947ce4b726efe4958c6c187fd225492`.
[سند مادر](../../product/TITAN-GOLD-MASTER-HANDOFF.md)، [رجیستر](../../product/TITAN-GOLD-REQUIREMENTS.csv)، [تحقیق ایران](../../product/TITAN-GOLD-IRAN-MARKET-UX-RESEARCH.md)، [D2](P6-D2-INDUSTRY-AND-THEMES-2026-12-09.md). وضعیت: طراحی اولیه برای بررسی، بدون Flutter.

## خروجی موبایل

[برد ۱۹ صفحه قابل ویرایش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2004) ساخته شد. ابزار Figma در زمان ساخت موفق بود و وجود بردهای قبلی را تأیید کرد. رندر صفحه خرید جزئی مشاهده شد؛ کل ۱۹ صفحه رندر/تست مستقل نشده‌اند. پس از خطای quota، مالک پروژه‌های قبلی Figma را پاک کرد و تلاش تازه برای خواندن فایل نیز به دلیل همان محدودیت رد شد؛ سلامت دسترسی فعلی به بردها پس از حذف پروژه‌ها قابل تأیید مجدد نیست. پیش از هر حذف یا تغییر، فایل‌های Titan حفظ شوند.

| صفحه | لینک Figma | Requirement |
|---|---|---|
| فهرست اشخاص | [People](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2006) | UX-12 |
| ته‌حساب | [Person](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2083) | UX-12 |
| ثبت سریع | [QuickAdd](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2158) | UX-13/TX-19 |
| دریافت طلب | [Collect](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2205) | TX-04 |
| دریافت در انتظار تأیید | [Pending](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2241) | ACC-23 |
| خرید و تحویل جزئی | [PartialBuy](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2276) | TX-01/03 |
| پرداخت بدهی | [Pay](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2319) | TX-04 |
| دریافت وزنی جزئی | [WeightDelivery](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2355) | TX-03 |
| پیش‌پرداخت | [SupplierAdvance](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2394) | TX-05 |
| پیش‌دریافت | [CustomerAdvance](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2433) | TX-06 |
| استرداد ودیعه | [Deposit](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2472) | TX-07 |
| بازگشت امانت | [Custody](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2508) | TX-08 |
| انتقال صندوق | [Transfer](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2552) | TX-09 |
| تسویه چنددارایی (آینده) | [MultiAsset](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2591) | TX-16 |
| هزینه | [Expense](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2632) | TX-10 |
| برداشت مالک | [OwnerCapital](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2668) | TX-12 |
| افتتاحیه | [Opening](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2704) | TX-11 |
| اصلاح و برگشت (آینده) | [Correction](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2745) | TX-13 |
| تاریخچه | [History](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=12-2777) | TX-20 |

## سناریوها و قواعد مرجع (مستقل، داده مصنوعی)

- طلب قطعی 100M؛ دریافت 40M. پس از تأیید طلب 60M؛ در pending قطعی هنوز 100M و عملیاتی 60M. در reject/conflict مانده قطعی بدون اثر. وصول درآمد نیست.
- خرید توافق 100g عیار750 به 1B؛ دریافت 40g، پرداخت 300M: ورود 40g، خروج 300M، بدهی بابت تحویل 100M، 60g مانده تحویل به ما و ارزش توافق باز 600M. پس از پرداخت 100M بدهی قطعی صفر، توافق باز همان 600M. پیش‌پرداخت 300M قبل تحویل: پیش‌پرداخت 300M، بدهی قطعی و موجودی صفر، مانده پرداخت توافق 700M.
- دریافت جزئی 4g از تعهد 10g: 6g مانده تحویل؛ اثر پولی از معامله معتبر، نه نرخ روز. فروش توافقی 300M، پیش‌دریافت 100M قبل تحویل: liability100M، درآمد و COGS صفر، مانده توافق دریافت200M.
- ودیعه 50M با استرداد20M: مانده30M، سود صفر. 100g متعلق به کسب‌وکار + 50g امانت = 150g فیزیکی؛ بازگشت20g، فیزیکی130g، امانت30g، موجودی کسب‌وکار100g؛ سود/سرمایه بی‌تغییر.
- انتقال 30g تهران به شهرکرد: 100→70g،20→50g، مجموع120g. انتقال نقدی مستقل 50M شهرکرد به تهران از 500M/100M به550M/50M، مجموع600M. اثر بر سود و اشخاص صفر.
- تسویه چنددارایی (TX-16/P7): طلب 100M، دریافت 40M تومان +200USD با نرخ توافق 300k تومان/USD =60M، مانده صفر فقط با سیاست و اجرای معتبر. نرخ توافقی از نرخ بازار/سود رسمی جدا؛ نمونه غیرعملیاتی.
- هزینه20M، خروج وجه20M، هزینه20M؛ برداشت مالک10M از سرمایه2B، سرمایه1.99B بدون اثر سود. افتتاحیه وجه1B و طلای100g به بهای تاریخی1B، حقوق مالکانه2B در مثال بدون بدهی؛ نه جریان نقدی جدید و نه درآمد.
- برگشت و اصلاح نیازمند حفظ سند، بهای اصلی، تفکیک گردش واقعی/تسویه، مجوز و قفل دوره؛ قابلیت تکمیل‌نشده P7. تاریخچه شامل pending/rejected با وضعیت و فیلتر؛ مانده قطعی فقط scope معتبر.

## ویندوز — فایل مستقل، هنوز خالی

[Windows Workstation](https://www.figma.com/design/2JDI0LndGoQmvSvpg5Esx5) ایجاد شد. فایل موجود موبایل/تبلت: [Creative Lab](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w). انتخاب مالک جداسازی فایل‌ها برای نظم و طراحی مستقل Windows است؛ نه دو نرم‌افزار/دفتر/موتور. Figma Starter سقف فراخوانی حساب/seat دارد، ایجاد فایل جدا یا پاک‌کردن فایل‌های دیگر آن را reset نکرد. ساخت سه صفحه ویندوز قبلاً با خطای rate limit متوقف شد. فایل ویندوز به عنوان طراحی تکمیل‌شده محسوب نمی‌شود.

مشخصات اجرایی پیشنهادی: 1440×900، sidebar راست RTL شناور با خانه/صندوق/اشخاص/ثبت/گزارش و گردش/سررسید/تنظیمات؛ header دارای scope/شعبه و وضعیت؛ جدول readable با ستون‌ها، فیلتر و keyboard. سه نمونه نخست: خانه (fixture P5: cash570M، gold120g carrying1.28B، AR240M، deposit liability50M، assets2.09B، book equity2.04B، market net2.20B و profit50M)؛ صندوق چندشعبه (T06 بالا)؛ اشخاص master-detail با 100M confirmed/60M operational و 40M pending. بدون کشیدن طرح موبایل روی دسکتاپ. Tablet split-pane، هر سه تم و هر دو mode، focus و keyboard، مقیاس متن، نمودار فقط با داده معتبر. هیچ کد Flutter یا journal تولید نشود.

## پوشش و گیت

TX-01…13 و TX-19/20، UX-11…14 نمونه بصری جزئی؛ TX-16 برنامه‌ریزی P7. همه ۲۰ عملیات هنوز کامل طراحی/اجرا نشده‌اند: دریافت ودیعه و امانت، آورده مالک، تحویل فروش، جزئیات معامله، سررسید و اعلان، برگشت، تخفیف/اجرت، تبدیل و تعدیل، بانک و چک، حالت خطا، permission و offline هنوز نیازمند تکمیل مسیرها هستند. UX-07 ویندوز/تبلت باز؛ RPT-04…09 و سایر گزارش‌ها باز. UX-16/PRD-05 در [پیوست ورود و حالت تجربه](../../product/TITAN-GOLD-AUTH-AND-EXPERIENCE-MODES.md) با جزئیات جدید مالک ثبت شدند. UX-20/21/22 و GATE-06 همچنان باز. هیچ وضعیت ACCEPTED ایجاد نشده، هیچ merge/force/production یا تغییر کد انجام نشده است.
