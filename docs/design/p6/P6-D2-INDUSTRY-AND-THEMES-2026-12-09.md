# P6-D2 — شش صنف و سه تم مستقل، طراحی برای بررسی

تاریخ: 2026-12-09
مبنا: `a9ffefe650ab0a0ff0d15fda186705204bbc7f74` / Draft PR #188
وضعیت: **طراحی قابل ویرایش برای بررسی؛ نه پذیرش نهایی، نه پیاده‌سازی Flutter.**

## تصمیم مالک

پس از بازخورد قبلی درباره خوانایی C و سبز بیش از حد A، مالک با پیشنهاد سه تم مستقل، C پیش‌فرض، چیدمان خوانای C و دسترسی سریع B موافقت کرد («باشه عالی موافقم پس ادامه بده»). این موافقت به معنای تأیید نهایی تمام صفحات یا مجوز Flutter نیست.

سه تم Atelier (C)، Pulse (B)، Luminous (A)، هرکدام روشن و تاریک؛ حالت مطابق سیستم نیز در تنظیمات طراحی شده است. تم و حالت روشن/تاریک مستقل از Simple/Professional، صنف انتخابی، نقش کاربر، سیاست مالی و داده باشند. ساختار و مسیر عملیات یکسان است؛ هر تم تنها ظاهر را تغییر دهد. انتخاب ظاهر per-user پس از بازگشایی باید حفظ شود؛ تغییر تم نباید پیش‌نویس معامله را پاک کند یا اثر مالی داشته باشد. کاهش شفافیت و حرکت در تنظیمات پیش‌بینی شده است. زمان/سرعت عملیات هنوز آزمون میدانی نشده است.

## اسناد بالادست

[سند مادر](../../product/TITAN-GOLD-MASTER-HANDOFF.md)، [رجیستر ۱۵۳ الزام](../../product/TITAN-GOLD-REQUIREMENTS.csv)، [تحقیق بازار ایران](../../product/TITAN-GOLD-IRAN-MARKET-UX-RESEARCH.md)، [مرحله D1 و بازخورد مالک](P6-D1-FIGMA-REVIEW-2026-12-09.md).

## ۱. برد شش صنف

[۳۲ صفحه قابل ویرایش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-721): ۳۰ صفحه، پنج مسیر مستقل برای هر صنف، به علاوه خانه مختلط و تنظیمات انتخاب چند صنف. همه با داده‌های مصنوعی؛ نه نرخ روز، نه فاکتور معتبر، نه منطق مالی اجراشده.

| صنف | خانه | صندوق/موجودی | خرید | فروش | گزارش |
|---|---|---|---|---|---|
| طلافروشی / GLD | [خانه](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-723) | [صندوق](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-814) | [خرید](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-888) | [فروش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-927) | [گزارش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-966) |
| آب‌شده / MLT | [خانه](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1042) | [صندوق](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1133) | [خرید](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1207) | [فروش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1246) | [گزارش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1285) |
| ارز و صرافی / FX | [خانه](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1361) | [صندوق](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1452) | [خرید](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1526) | [فروش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1565) | [گزارش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1604) |
| سکه / COIN | [خانه](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1680) | [صندوق](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1771) | [خرید](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1850) | [فروش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1889) | [گزارش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-1928) |
| نقره / SLV | [خانه](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-2004) | [صندوق](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-2095) | [خرید](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-2169) | [فروش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-2208) | [گزارش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-2247) |
| جواهر / JWL | [خانه](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-2323) | [صندوق](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-2414) | [خرید](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-2488) | [فروش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-2527) | [گزارش](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-2566) |

- [نمای مختلط آب‌شده، ارز و سکه](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-2642)
- [تنظیمات نوع کسب‌وکار؛ شش گزینه مستقل و چندانتخابی](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=8-2730)

### تمایز صنفی و مثال‌های مصنوعی

- GLD: ویترین و مصنوعات، قطعه، وزن خالص، عیار، اجرت، قیمت توافقی و تفکیک متفرقه/امانی. گردش تعدادی نمونه 50+3-5=48. نمونه خرید 5g×12M+5M اجرت=65M، فروش توافقی نمونه 70M پیش از مالیات.
- MLT: قطعه/انگ، عیار، وزن واقعی و معادل 750، ری‌گیری و شرطی؛ نمونه قطعی 120g و 20g فیزیکی شرطی با عیار نامشخص، مجموع فیزیکی 140g؛ شرطی وارد معادل قطعی نمی‌شود. گردش قطعی 100+50-30=120g. خرید 600M و فروش 390M نمونه.
- FX: مانده مستقل USD/EUR/AED؛ مقدار، نرخ، کارمزد، تحویل ارز، حواله به عنوان قابلیت آینده. گردش USD نمونه 24,250+1,000-400=24,850، خرید 100M، فروش 44M؛ تسعیر و سود رسمی تابع سیاست مصوب.
- COIN: هویت نوع سکه، سال ضرب در صورت کاربرد، تعداد، قیمت واحد؛ 23+2-1=24 سکه تمام. خرید 180M و فروش 93M؛ حباب وابسته به نرخ مرجع معتبر.
- SLV: شمش 999 و مصنوعات 925 تفکیک؛ 1,100+250-100=1,250g شمش، خرید 30M و فروش 13M، امانت جدا.
- JWL: شناسه قطعه، نوع سنگ و قیراط، وزن خالص فلز، عیار و گواهی نمونه؛ خرید توافقی 85M و فروش توافقی 98M، اختلاف 13M پیش از هزینه و مالیات نه سود خالص. فیلدهای کامل شناسنامه و اجرت/گواهی در ادامه طراحی لازم‌اند.

اعداد صفحات مثال آموزشی هستند، و مثال‌های خرید و فروش و داشبورد الزاماً دفتر یک دوره واحد نیستند مگر گردش نمونه صریحاً چنین تعریف شده باشد. برچسب «طرح قابلیت تخصصی آینده» به معنای عدم ادعای اجرای منطق تخصصی P7 است. رندر نمونه فرم جواهر بررسی شد؛ برچسب دریافت/تحویل هر صنف در فرم‌ها اختصاصی شد و تفکیک وزن فیزیکی/قطعی آب‌شده اصلاح گردید. تمام 32 صفحه به صورت جداگانه تست بصری یا کاربردپذیری نشده‌اند.

## ۲. برد ظاهر و تنظیمات

[شش پیش‌نمایش یکسان از نظر چیدمان و داده + تنظیمات ظاهر](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=10-1914). هفت صفحه قابل ویرایش:

| تم | روشن | تاریک |
|---|---|---|
| Atelier — پیش‌فرض | [روشن](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=10-1916) | [تاریک](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=10-2162) |
| Pulse | [روشن](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=10-1998) | [تاریک](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=10-2244) |
| Luminous — زمردی متعادل | [روشن](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=10-2080) | [تاریک](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=10-2326) |

[تنظیمات ظاهر](https://www.figma.com/design/HlXPMwJCJGelg22zseBY3w?node-id=10-2408): انتخاب تم، روشن/تاریک/مطابق سیستم، کاهش شفافیت/حرکت. رندر کلی برد 7 صفحه مشاهده شد. پیش‌نمایش‌ها نمونه‌های استاتیک با توکن‌های رنگ قابل ویرایش هستند، نه سوئیچ تعاملی واقعی. پوشش کامل تمام صفحات در هر تم، فونت بزرگ، کنتراست، حرکت و performance هنوز باز است. شیشه برای ناوبری، کنترل‌ها و سطح منتخب؛ متن مالی خوانا.

## ۳. Requirement Coverage Matrix

| ID | مدرک فعلی | وضعیت باز |
|---|---|---|
| PRD-04/07/09، UX-15، GLD/MLT/FX/COIN/SLV/JWL | ۳۰ صفحه صنفی + Mixed و انتخاب چند صنف | نمونه طراحی اولیه؛ گردش تعاملی، جزئیات فیلدها و اعتبارسنجی بازار/منطق P7 باز |
| UX-02/03/05/06/08/09/17 | جهت ظاهری مورد موافقت مالک، ۶ ترکیب + تنظیمات، داده یکسان | توکن‌ها/کامپوننت نهایی، کنتراست رسمی، fallback و تست تنظیمات در دستگاه واقعی باز |
| UX-10/11/13/14/19 | خانه، صندوق، فرم‌های خرید/فروش و گزارش تخصصی | تمام عملیات مشترک و تخصصی، پیش‌نمایش اثر مالی، تحویل جزئی/تسویه/اصلاح/امانات و گزارش‌های رسمی باز |
| UX-07/16/18/20/21/22 | طراحی موبایل با داده مصنوعی، بدون موتور جدید | desktop/tablet، onboarding، حالت‌ها، mapping قدیم/جدید، تست سرعت و خوانایی باز |
| GATE-04/06/07 | تصمیم و شواهد ثبت شده؛ شاخه Draft | طراحی نهایی مالک، نیازسنجی عملی و گیت پیاده‌سازی باز |

## ۴. گیت و مسیر بعدی

تکمیل گردش عملیات مشترک (حساب شخص، ته‌حساب، تسویه چنددارایی، پیش‌پرداخت/امانت، تحویل جزئی، انتقال و هزینه و سرمایه)، همه گزارش‌های رسمی، onboarding/تنظیمات/امنیت/بکاپ/خطا، دسکتاپ و تبلت، prototype تعاملی و تطبیق با نرم‌افزار قبلی. سپس بازبینی و تأیید مالک. هیچ وضعیت ACCEPTED برای قابلیت واقعی صرفاً از روی mockup داده نشود.

اسناد و 39 صفحه جدید Figma (32+7)؛ بردهای D1 حفظ شده‌اند. هیچ تغییر Flutter، موتور، داده، رجیستر، main/master، merge، force-push یا deploy انجام نشده است. نیازسنجی میدانی و آزمون نرم‌افزارهای بازار هنوز انجام نشده است.

## ادامه D3

[۱۹ صفحه عملیات روزمره، سناریوهای عددی و فایل مستقل ویندوز](P6-D3-DAILY-OPERATIONS-AND-WINDOWS-2026-12-09.md). [ورود و حالت ساده/حرفه‌ای](../../product/TITAN-GOLD-AUTH-AND-EXPERIENCE-MODES.md) با درخواست جدید مالک. طراحی ویندوز و ورود در Figma هنوز به دلیل محدودیت Starter باز است.
