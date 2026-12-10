# TITAN GOLD — تصمیم مالک برای شروع اجرای مرحله‌ای P6، ورود سریع و داشبورد شخصی

تاریخ ثبت: 2026-12-09.
مبنا: `7633d9261d68c8157e9b37449a50c5e1690cdb6f` / Draft PR #188، پایه P5: `232c2612032b87f8ff94447dd5a7acf70a16ee14`.
منبع: پیام اخیر مالک، درخواست اثر انگشت/تشخیص چهره پس از ورود اولیه برای سرعت و کاهش SMS، داشبورد ویجتی با افزودن/حذف/جابجایی ساده، و درخواست شروع پیاده‌سازی پس از محدودیت Figma.
مرجع: [سند مادر](TITAN-GOLD-MASTER-HANDOFF.md)، [رجیستر](TITAN-GOLD-REQUIREMENTS.csv)، [تحقیق ایران](TITAN-GOLD-IRAN-MARKET-UX-RESEARCH.md)، [ورود و تجربه](TITAN-GOLD-AUTH-AND-EXPERIENCE-MODES.md)، [D2](../design/p6/P6-D2-INDUSTRY-AND-THEMES-2026-12-09.md)، [D3](../design/p6/P6-D3-DAILY-OPERATIONS-AND-WINDOWS-2026-12-09.md).
وضعیت: **درخواست مالک برای شروع توسعه ثبت شد. پیشنهاد اجرای کنترل‌شده I1؛ نه پذیرش نهایی طراحی یا قابلیت و نه مجوز انتشار.**

## ۱. گیت شروع پیاده‌سازی — ثبت تصمیم و تفسیر محدود

مالک گفت «حالا که الان ما به محدودیت فیگما خوردیم، الان شروع کنیم به پیاده سازی. چی کار باید بکنیم؟». این درخواست، مبنای آغاز توسعه آزمایشی رابط کاربری روی شاخه مجزا است، نه پذیرش ضمنی تمام طرح‌های باقی‌مانده. پیش‌نویس P6.2 همچنان رد شده است. GATE-06 در رجیستر باز می‌ماند؛ به جای مسدود کردن همه توسعه تا تکمیل Figma، مجوز محدود I1 (زیرساخت UI و برش عمودی اولیه) ثبت می‌شود. در صورت ابهام در جزئیات بصری، نسخه اجرایی lab برای بازبینی مالک ارائه شود؛ هیچ مرحله بعدی، تغییر موتور، merge یا production بدون گیت خودش مجاز نیست. طرح‌های پذیرفته‌نشده دسکتاپ/تبلت/لوگو/گزارش‌ها و گردش تخصصی نباید تکمیل اعلام شوند. این پیوست جدید، تنها در محدوده مجوز I1، جایگزین عبارت تاریخی «هیچ Flutter قبل از تأیید طراحی» می‌شود؛ بقیه محدودیت‌ها پابرجاست.

## ۲. ورود سریع دستگاه — جزئیات تکمیلی UX-16 / SYS-16 / SYS-13 / SYS-14

- اولین احراز هویت آنلاین با موبایل + OTP یا ایمیل و رمز؛ بعد از موفقیت و ایجاد نشست معتبر، پیشنهاد اختیاری «فعال‌سازی ورود سریع»؛ نمایش امکان واقعی سخت‌افزار/ثبت بیومتریک. هرگز اجباری نیست.
- پس از opt-in، هنگام باز کردن برنامه قفل محلی با رابط امن خود سیستم‌عامل ظاهر شود؛ بعد از موفقیت و اعتبار مجوز/نشست محلی، workspace صحیح باز شود. در foreground/background، relock طبق سیاست امنیتی مشخص (پیشنهاد timeout قابل تنظیم؛ مقدار نهایی نیازمند review). تعداد پیامک کاهش یابد، نه تضمین عدم نیاز به SMS برای همیشه.
- Android از API احراز هویت دستگاه و احراز قوی در صورت نیاز؛ Windows Hello ممکن است PIN دستگاه را نیز قبول کند و Flutter local_auth در Windows اجبار biometricOnly ندارد. نام Face ID فقط برای پلتفرم Apple پشتیبانی‌شده؛ هدف فعلی Android/tablet/Windows، نه تعهد انتشار iOS. عدم حمایت یا لغو prompt یا شکست، مسیر جایگزین امن PIN/credential دستگاه یا ورود آنلاین؛ هرگز unlock موفق جعلی.
- local_auth رسمی Flutter گزینه بررسی است، نه تحمیل نسخه یا بسته. پیش از اضافه کردن، سازگاری Flutter/Dart و min SDK و Android activity و Windows build بررسی شود. local_auth فقط احراز محلی است؛ boolean موفقیت جایگزین credential معتبر، کنترل دسترسی یا کلید رمزگذاری‌شده نیست. ذخیره امن کلید/نشست با مکانیزم سیستم‌عامل و اتصال به identity/workspace، invalidate در logout/revocation/expiry/تغییر ثبت بیومتریک طبق سیاست؛ fail closed اگر کلید/مجوز نامعتبر است.
- نه تصویر چهره/اثر انگشت، نه رمز یا OTP خام، نه token در log/backup/shared_preferences. از سیستم عامل برای تطبیق استفاده شود. قابلیت offline فقط برای حساب محلی معتبر با داده حفاظت‌شده، نه احراز جدید cloud. قطعی شبکه از لغو راه دور آگاه نمی‌شود؛ lease/re-auth و محدودیت cache، رفتار reconnect و کاربر revoked باید به شکل صریح تعیین و آزمون شوند. قفل و logout نباید outbox یا داده مالی را بی‌اجازه پاک کنند؛ حفاظت در app switcher/اعلان/route مستقیم نیز بررسی شود.
- عملیات حساس (restore owner password طبق SYS-12، امنیت حساب، نقش‌ها) همچنان re-auth مجاز مخصوص خود را نیاز دارند؛ باز شدن محلی جایگزین آن نیست. ورود خودکار در دستگاه جدید یا نشست منقضی ممنوع. در صورت نبود SMS واقعی، مسیر lab با ایمیل/fixture مشخص و وضعیت واقعی production باز گزارش شود.
- منابع فنی بررسی 2026-12-09: [Flutter local_auth](https://pub.dev/packages/local_auth)، [Android biometric authentication](https://developer.android.com/identity/sign-in/biometric-auth). این منابع تنها امکان فنی را تأیید می‌کنند، نه امنیت یا آمادگی پیاده‌سازی Titan.

## ۳. داشبورد ویجتی شخصی — جزئیات UX-10 / PRD-07 / PRD-08 / UX-05 / UX-07 / UX-09 / UX-17 / UX-21 / UX-22

درخواست مالک: صفحه اول شبیه مجموعه ویجت‌ها باشد تا کاربر با کمترین پیچیدگی اولویت‌ها را تغییر دهد، اضافه/کم کند و بچیند. منظور ویجت داخل خود اپ است، نه ویجت صفحه اصلی Android/Windows یا اجرای کد ثالث. پیشنهاد پایه v1 (محدوده I1):
- پیش‌فرض مفید برحسب صنف/ترکیب و Simple/Pro، حتی بدون تنظیم دستی. خانه همیشه مسیر ثبت سریع، ناوبری اصلی و هشدارهای مهم را حفظ کند. ثبت سریع و وضعیت sync/تعارض/محدودیت مجوز نباید با شخصی‌سازی پنهان یا از دسترس خارج شوند.
- دکمه واضح «چیدمان صفحه» یا «ویرایش خانه»؛ در حالت معمول جابجایی تصادفی ممنوع. حالت ویرایش: دسته کشیدن drag handle، جابجایی بالا/پایین با دکمه و keyboard/screen reader، حذف از خانه با تأیید مناسب (فقط پنهان کردن نما، نه حذف داده)، «افزودن ویجت»، ذخیره/لغو و بازگشت به چیدمان پیش‌فرض. ترجیحاً undo در ویرایش. لمس هدف حداقل 48dp. توضیح فارسی کوتاه.
- کتابخانه اولیه ویجت‌ها: وجه نقد/صندوق، موجودی هر دارایی مرتبط (طلا/آب‌شده/ارز/سکه/نقره/جواهر با readiness واقعی)، طلب/بدهی، مانده تحویل، امانت، سود خالص دوره، سرمایه دفتری، ارزش روز و معادل طلا، نرخ‌ها، آخرین گردش، سررسید و یادآوری، میانبرهای روزانه. ویجت‌های فاقد مدل اجرایی یا مجوز به عنوان ویجت عملیاتی عرضه نشوند؛ تا P7/گیت مربوط، وضعیت در رجیستر باز بماند. نمودار جعلی یا نرخ ساختگی ممنوع.
- مدل typed WidgetDefinition: id پایدار، عنوان/واحد، source canonical، permission، readiness، profile relevance، sizeهای پشتیبانی‌شده، default rank. WidgetInstance/config: id، order، size (در v1 فقط یک/دو ستون یا اندازه‌های محدود و معتبر)، visible، فیلترهای مجاز. نسخه schema و default fallback برای ویجت ناشناخته/حذف‌شده، migration و عدم duplicate. ذخیره ترجیح per-user + workspace و layout class؛ بدون تغییر مالی. تم و mode و profile مستقل؛ تغییر پروفایل، تنظیمات ویجت مرتبط قبلی را در صورت بازگشت حفظ کند؛ دارایی تاریخی غیرصفر همچنان از نمای جامع قابل دسترسی باشد.
- در v1 از grid/flow کنترل‌شده و reorder، نه canvas آزاد پیکسلی؛ یک یا دو ستون موبایل بسته به عرض/بزرگی فونت، تبلت/Windows grid و ستون‌های مناسب؛ در عرض کم ویجت تمام‌عرض، بدون overlap/clipping. تغییر اندازه پیشرفته، drag دو بعدی آزاد، sync cloud تنظیمات بین دستگاه‌ها، ویجت سیستم عامل و widget marketplace خارج از v1؛ پیشنهاد بعدی، نه حذف یا ادعای تکمیل.
- حفظ تم C/Atelier پیش‌فرض، B/Pulse و A/Luminous تعدیل‌شده، سه تم × دو mode روشن/تاریک و سیستم، کاهش motion/transparency، فارسی/RTL. هیچ حالت ظاهری/چیدمانی عدد و مجوز را تغییر ندهد.
- منبع widget فقط همان accounting/read-model/scope معتبر: قطعی و عملیاتی جدا؛ missing/stale نرخ/COGS با unavailable/partial و تاریخ/واحد، نه صفر ساختگی؛ ارزش دفتری جایگزین ارزش بازار نشود. sensitive metrics فقط برای نقش واقعی مجاز و قبل از render/export/cache؛ پنهان کردن کارت به معنی کنترل دسترسی نیست. invalid/rejected داده و workspace دیگر هرگز نمایش داده نشوند.
- ترجیحات غیرحساس در storage مناسب موجود پروژه، با namespace واضح. هیچ secret یا snapshot مالی در preferences ویجت. backup v11 کامل و restore فعلی حفظ شود؛ اگر افزودن prefs جدید مستلزم تغییر codec است، با versioned compatibility و تست صریح انجام شود. Reset layout فقط تنظیمات UI را reset کند.

## ۴. اجرای محدود P6-I1 (پیشنهاد مسیر مهندسی)

شاخه جدید `feature/p6-ui-implementation` از آخرین HEAD مستندشده شاخه `feature/p6-ux-redesign` (پس از این commit)، Draft PR stacked با base همان شاخه طراحی. P4 PR186 و P5 PR187 و طراحی PR188 حفظ شوند. قبل از checkout، git status / worktree list / fetch / remote HEAD؛ کار محلی و V3 دست‌نخورده، no reset/clean/stash/delete/force. اگر worktree درگیر است، worktree جدید امن. سند مادر و قواعد، DESIGN.md، UI فعلی، auth/session/secure storage، home projector و permission واقعی را بررسی کن.

I1:
1. audit baseline و inventory screen/routes/auth/prefs/permission با فایل و تست واقعی؛ reuse نه rewrite.
2. theme tokens/components مشترک و adaptive shell آزمایشی، سه تم و light/dark/system، RTL، reduced effects، Simple/Professional در همان صفحه و حفظ draft.
3. یک Home canonical به صورت vertical slice با widget registry، editor ساده، persist/reset و defaultهای شش صنف؛ فقط قابلیت آماده به عنوان عملیاتی، خروجی واقعی به کمک model موجود. نمونه اولیه قابل اجرای Android/Windows؛ old UI entry/fallback در محیط dev حفظ شود؛ تغییر UI نباید migration مالی یا داده حذف کند.
4. طراحی/پیاده‌سازی صفحه ورود phone-first و ایمیل بر روی auth واقعی موجود، و secure biometric/local unlock با سازوکار معتبر. اگر security/session یا provider مانع است، fail closed، feature unavailable و گزارش blocker؛ نه حساب ساختگی یا bypass. آزمایش بیومتریک واقعی در دستگاه پشتیبانی‌شده؛ Windows Hello/PIN حسب دستگاه.
5. نمونه actual app + screenshots از Android/Windows (در حد امکانات محیط)، comparison قبلی و جدید، report IDs/paths/tests/exact SHA. تکمیل همه صفحات/گزارش‌ها، P7 تخصصی، brand/logo نهایی و polish با owner review در I2/I3 و مراحل مصوب؛ هیچ قابلیت خارج I1 تکمیل اعلام نشود.

## ۵. معیارهای پذیرش مرحله I1

| IDهای موجود | تست و مدرک |
|---|---|
| UX-16 / SYS-16 / SYS-13/14 | اولین ورود معتبر، opt-in، relaunch موفق با biometric بدون SMS جدید، cancel/failure/no hardware/fallback، logout/expired/revoked/cross-workspace؛ آفلاین بعد از login و reconnect؛ restore owner auth حفظ؛ واقعی بودن provider و دستگاه اعلام شود. Mock فقط unit test؛ عدم ادعای device pass با mock. |
| UX-10 / PRD-07/08 | افزودن/جابجایی/حذف نمای ویجت، keyboard alternative، save/cancel/reset و restart؛ default شش صنف و mixed، disabled historical assets؛ persisted isolated by user/workspace، no duplicate/clipping، old schema fallback. |
| UX-05/06/08/09 / PRD-05 | سه تم و دو mode/سیستم، کاهش افکت، RTL و عدد خوانا، Simple/Pro در صفحه با حفظ فرم؛ all same canonical values, permissions, no JE. |
| UX-22 / ACC-23 / GATE-05 | P5 fixture: cash570M، gold120g/carrying1.28B، AR240M، liability50M، book2.04B، market2.20B و profit50M؛ داده واقعی engine fixture نه hardcode UI. طلب 100M + وصول40M pending: confirmed100M/operational60M؛ rejected exclusion و unavailable market no book substitution. |
| SYS-01/07/08/11/12/14 | بدون شکستن atomicity/outbox/backup v11/restore reauth/security؛ تست regression و real snapshot جدا اگر skip. |
| UX-07/20/21 / GATE-03/06 | Android و Windows build و در صورت دسترسی actual app، UI inspection و مقایسه قدیم، desktop/tablet coverage محدود I1، blockers/skips صریح، review مالک قبل از I2. |

Full analyze/regression، CI هر پنج check، آزمون مسیر واقعی UI و PB lab بدون داده/production، بدون ZIP/APK در Git. PR report شامل Requirement Coverage Matrix و باقی‌مانده. هیچ وضعیت ACCEPTED تنها با commit یا CI سبز نشود. ثبت این سند، نه اجرای I1 و نه پذیرش نهایی است.


## Later owner decision — engineering-first sequencing (2026-12-10)

See [Engineering-first ADR](TITAN-GOLD-ENGINEERING-FIRST-ADR.md) and [ECC workflow](TITAN-GOLD-ECC-CURSOR-WORKFLOW.md). P6-I1 remains OPEN / NOT ACCEPTED. Preserve and stabilize current work and evidence; then E0 audit and separately approved engineering packages. I2/I3 visual redesign is deferred to owner-reviewed page-by-page phase D, not cancelled. Keep biometric, widget behavior, three themes, mode/profile, financial invariants and all acceptance criteria. No automatic P7 implementation authorization or release.
