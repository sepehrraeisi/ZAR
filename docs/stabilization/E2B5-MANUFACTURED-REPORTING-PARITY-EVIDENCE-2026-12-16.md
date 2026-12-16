# E2-B5 — وفاداری معنایی و بازیابی ترکیبی (Semantic Fidelity & Compound Recovery)

**وضعیت بسته:** **E2-B5 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**نه:** پذیرش محصولی، تکمیل کامل GLD-01…04 / RPT-14، فعال‌سازی تولید، SKU-WAC، پیکربندی مشترک صنعت روی سرور (E3)، ارتقای readiness رجیستری، استقرار تولید، ادغام در master، force-push.

**شناسه‌های نیازمندی (هماهنگی فقط):** GLD-01، GLD-02، GLD-03، GLD-04، RPT-01…13، ACC/TX/SYS مرتبط — **ناقص تا شواهد مستقل بستهٔ بعدی / E3**.  
**ACC-20 / ACC-21:** همچنان **OPEN**.  
**GATE-05 محصولی / GATE-06 / P6-I1:** OPEN. **ECC:** FALLBACK.

## پایهٔ حکمرانی (immutable)

| نقش | SHA / شناسه دقیق |
| --- | --- |
| **E2-B4 HEAD بازبینی‌شدهٔ پذیرفته** | `62e4afa98ce6363d6baa078b393f11f242085ed5` |
| مهندسی قبلی (پنج چک SUCCESS) | `09860e29a417efca0abeaae18f6470e0e478824c` |
| پیاده‌سازی R1–R3 | `34252d48820ddff4a2fc09d317e5b22de3d9ab20` |
| HEAD بازبینی‌شدهٔ قبلی (شکست هیدریشن CI) | `26b84967749eef5eb8c874c39dc19018524165e9` |
| پیاده‌سازی Final Evidence F1–F3 | `b3c11d0fdeb4f52ca513d4e9f5ae838f325e9382` |
| tip بازبینی‌شدهٔ ورودی این residual | `490e501884881cd1ae0cbacf3dbb0ad6dcb8f2f0` |
| شاخهٔ B5 | `feature/e2b5-manufactured-reporting-parity` |
| Draft PR | [#203](https://github.com/sepehrraeisi/ZAR/pull/203) — Draft/unmerged؛ base B4 |
| **پیاده‌سازی Semantic Fidelity / Compound Recovery (این بسته)** | *working tree محلی تأیید شده — Implementation SHA پس از commit درخواستی مالک* |
| ثبت نیازمندی‌ها (۱۵۳) | بدون تغییر InitialStatus / acceptance / CSV byte-stable برای InitialStatus |

## تصمیم بازبینی مستقل (ورودی این بسته)

**E2-B5 — NOT ACCEPTED — SEMANTIC FIDELITY & COMPOUND RECOVERY ONLY** روی Draft #203.  
پیشرفت تأییدشدهٔ F1–F3 حفظ شد. فقط شکاف‌های باقی‌مانده: **F2** (هویت معنایی در مقایسهٔ cross-engine + کنترل منفی) و **F3-D/E/B** (replay کامل Quick Add پس از HTTP، رد واقعی period-lock، بازیابی ack→remap).  
B1–B4، R1 گزارش، مسیر موفق Fixture P، و سیزده سناریوی lifecycle بازگشایی نشده‌اند.

---

## F2 — حفظ هویت معنایی در مقایسه

### ریشه
- نرمال‌سازی قبلی `step`/`person`/`cashbox`/`effectiveAt` را به `_` یا نقش‌های تک‌placeholder می‌کاست و با اشتراک کلیدها تفاوت‌ها را پنهان می‌کرد.

### اصلاح
- `_semantic_for_cross_engine`: نگاشت ۱:۱ گام‌ها به `type#ordinal`؛ حفظ `person`/`cashbox` پس از reverse map فیکسچر (`main`/`sup-1`/`cust-1`)؛ حفظ دقیق `effectiveAt`/`openedAt` پس از هم‌ترازی ساعت سناریو بین Dart و PB (`_day = 2026-06-04T16:00Z`).
- لایه‌های تهی (qty=0 و carrying=0) فقط به‌صورت متقارن حذف می‌شوند؛ لایه‌های غیرتهی هرگز collapse نمی‌شوند.
- `_projection_cross_match`: کلیدهای اجباری از `aggregateExpectKeys` (expect مستقل) — نه اشتراک نرم کلیدهای emitted.
- کنترل منفی واقعی: `server/tests/pocketbase_manufactured_b5_semantic_negative_test.py` روی همان comparator (شخص، صندوق، return/acquisition، effectiveAt، فیلد اجباری غایب، لایهٔ اضافی).

### شمارش مشاهده‌شده (تازه)

| متریک | Dart | PocketBase | Cross |
| --- | ---: | ---: | ---: |
| sharedScenarios | ۱۳ | ۱۳ | — |
| aggregateComparisons | ۱۳ | ۱۳ | ۱۳ |
| semanticComparisons | ۱۳ | ۱۳ | ۱۳ |
| durableRejection (PB primary) | — | ۳ | — |
| semantic negative controls | — | ۶/۶ PASS | — |

Oracleهای A–D و M حفظ شده‌اند.

---

## F3 — شواهد ترکیبی واقعی

### D — replay کامل Quick Add پس از HTTP sync
- پس از compound موفق + drain + remap: reopen SQLite → HTTP sync تأییدشده → reopen دوباره → همان Quick Add کامل.
- همهٔ receiptها replayed؛ بدون رویداد/ژورنال/حرکت/تعهد/fulfilment/outbox جدید؛ بدون deal تکراری؛ `opsWriter` اجرا نشد؛ برابری durable؛ payload تغییر یافته همچنان reject (E2-A).

### B — بازیابی قطع ack→remap
- توافق HTTP ack شد و رویداد acknowledged علامت خورد؛ outbox توافق تا remap نگه داشته شد (قرارداد جدید).
- پس از reopen + drain: هر دو تأیید؛ delivery با obligation authoritative remap شد؛ بدون ادعای sync کاذب با مرجع کهنه؛ بدون اثر مالی تکراری.

### E — رد واقعی HTTP / قفل دوره
- period lock سروری روی lab یکبارمصرف؛ drain ترکیبی → وضعیت rejected/conflict؛ بدون لایهٔ manufactured تأییدشده؛ نقد پایه حفظ شد.
- رگرسیون واحد «وضعیت محلی rejected» در remap integrity حفظ شد ولی به‌عنوان رد سرور شمرده نشد.

### Sync lab (isolated PB هر مسیر)
| مسیر | marker | نتیجه |
| --- | --- | --- |
| Compound Fixture P + Quick Add replay | `compound-sync-result.json` | PASS (`replayAfterSync`) |
| Ack→remap recovery | `compound-ack-remap-recovery.json` | PASS |
| Period-lock HTTP reject | `compound-period-lock-reject.json` | PASS |
| Staged sync roundtrip | `sync-result.json` | PASS |

---

## تفکیک شواهد (الزامی)

| لایه | نقش |
| --- | --- |
| Oracle تجمیعی مستقل | expect سناریو / A–D و M literals |
| اعتبار ساختاری | ژورنال متوازن، ref تعهد، fulfilment حل‌شده |
| مقایسهٔ معنایی cross-engine | `_semantic_for_cross_engine` + `same` پس از reverse/step |
| هیدریشن دقیق | اسنپ‌شات تازه + اعداد A–D/M + سند معنایی مشاهده‌شده |

---

## تأیید اجباری (محلی، تازه)

| مورد | نتیجه |
| --- | --- |
| Comparator منفی | PASS (۶ کنترل) |
| Shared ۱۳ سناریو Dart+PB+cross | ۱۳/۱۳ aggregate + ۱۳/۱۳ semantic |
| هیدریشن اجباری A–D / M | PASS |
| Compound D/B/E + staged HTTP | PASS |
| Remap integrity (واحد) | PASS |
| Flutter کامل + `ZAR_B5_REQUIRE_SYNC=1` | **۹۱۹ PASS / ۳ SKIP** |
| Analyze (`--no-fatal-infos`) | فقط infoهای از پیش؛ بدون error/warning جدید |
| E1-C5 Dart | ۳۴/۳۴ |
| E1-C5 PB + cross | ۳۴/۳۴ aggregate+semantic |
| E1-C5 corruption / negatives | ۱۳/۱۳ و ۹/۹ |
| B4 / B1 / E2-A regression slice | PASS (در isolation؛ suite کامل در Flutter کامل) |
| Web `--release` | SUCCESS (`build/web`) |
| پنج چک CI روی tip نهایی | **پس از commit+push — در انتظار** |

### SKIPهای مشاهده‌شده (صادقانه)

در اجرای کامل با `ZAR_B5_REQUIRE_SYNC=1`: **۳ SKIP** (کاهش نسبت به ۴ SKIP قبلی چون هیدریشن manufactured و markerهای compound در همان tree موجود بودند). SKIPهای باقی‌مانده مربوط به env ناقص CI محلی‌اند (sync acceptance / C5 sync lab / backup-v11 credentials) — **SKIP جدید برای سبز کردن B5 اضافه نشده**.

---

## Scope freeze (بدون تغییر)

بدون بازگشایی B1–B4؛ بدون redesign گزارش؛ بدون E2-C؛ بدون پیکربندی مشترک PB؛ بدون SKU-WAC / custody / transfer / openingInventory؛ بدون سیاست حسابداری جدید؛ بدون موتور/outbox دوم؛ بدون ارتقای readiness؛ بدون redesign UI؛ بدون merge/force/prod.

**توقف:** **E2-B5 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
