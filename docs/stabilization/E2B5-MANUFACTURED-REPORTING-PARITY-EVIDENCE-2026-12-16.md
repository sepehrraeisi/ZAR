# E2-B5 — Exact Hydration & Remap Error Closure (H1/H2)

**وضعیت بسته:** **E2-B5 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**  
**نه:** پذیرش محصولی، تکمیل کامل GLD-01…04 / RPT-14، فعال‌سازی تولید، SKU-WAC، پیکربندی مشترک صنعت روی سرور (E3)، ارتقای readiness رجیستری، استقرار تولید، ادغام در master، force-push.

**شناسه‌های نیازمندی (هماهنگی فقط):** GLD-01، GLD-02، GLD-03، GLD-04، RPT-01…13، ACC/TX/SYS مرتبط — **ناقص تا شواهد مستقل بستهٔ بعدی / E3**.  
**ACC-20 / ACC-21:** همچنان **OPEN**.  
**GATE-05 محصولی / GATE-06 / P6-I1:** OPEN. **ECC:** FALLBACK.

## پایهٔ حکمرانی (immutable)

| نقش | SHA / شناسه دقیق |
| --- | --- |
| **E2-B4 HEAD بازبینی‌شدهٔ پذیرفته** | `62e4afa98ce6363d6baa078b393f11f242085ed5` |
| Semantic Fidelity impl (بازبینی‌شدهٔ ورودی) | `0da4bf9c2b3892747b45cf04d320b4878b16dd5b` |
| Reviewed tip پیش از H1/H2 | `ca610a633b47c7cab49a9e7fc53927e0dd533a24` |
| شاخهٔ B5 | `feature/e2b5-manufactured-reporting-parity` |
| Draft PR | [#203](https://github.com/sepehrraeisi/ZAR/pull/203) — Draft/unmerged؛ base B4 |
| **Implementation SHA (H1/H2)** | **`8c018d187ea091a96bf5e1d648de8679b5c56626`** |
| **Final CI-tested HEAD (مهندسی)** | **`8c018d187ea091a96bf5e1d648de8679b5c56626`** — پنج چک SUCCESS |
| Phase A2 (H1/H2) | **`49878491180`** SUCCESS |
| Supply Chain (H1/H2) | **`49878491306`** SUCCESS |
| Phase A2 / Supply (بازبینی ورودی `ca610a6`) | `49865436217` / `49865436720` SUCCESS |
| ثبت نیازمندی‌ها (۱۵۳) | بدون تغییر InitialStatus |

## تصمیم بازبینی مستقل (ورودی این بسته)

**E2-B5 — NOT ACCEPTED — TWO NARROW CLOSURE ITEMS ONLY (H1/H2)** روی Draft #203.  
پیشرفت Semantic Fidelity / Compound Recovery حفظ شد. فقط: **H1** برابری معنایی کامل هیدریشن + کنترل منفی؛ **H2** حفظ outbox توافق هنگام خطای remap.  
B1–B4، سیزده سناریو، مسیرهای موفق compound D/B/E بازگشایی نشده‌اند.

---

## H1 — هیدریشن معنایی دقیق

- تحت `ZAR_B5_REQUIRE_SYNC=1` نبودن artifact معنایی PB → **fail** (نه return خاموش).
- قرارداد canonical: `jsonEncode(hydrated) == jsonEncode(pbSemantic)` (همان E1-C5).
- حفظ اعداد A–D / M.
- کنترل منفی متمرکز: اختلاف هویت (person) با شمارش‌های برابر → شکست مقایسه.

## H2 — recoverability روی خطای remap

- پس از ack توافق، اگر capture/pull/remap کامل نشود → outbox توافق **حفظ** می‌شود.
- delivery تا اتمام remap توافق POST نمی‌شود (جلوگیری از مرجع محلی کهنه).
- رگرسیون Fixture P: شکست گذرای pull → نگهداشت → retry → هر دو یک‌بار تأیید؛ AP 5M / SID 5M / cash 50M / یک deal.
- marker: `compound-transient-remap-recovery.json`؛ lab جدا در sync lab.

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

## تأیید اجباری CI

### Implementation SHA `0da4bf9…`
| چک | نتیجه |
| --- | --- |
| flutter-checks | SUCCESS |
| pocketbase-authorization | SUCCESS |
| secrets-scan | SUCCESS |
| dependency-sbom | SUCCESS |
| GitGuardian Security Checks | SUCCESS |
| Phase A2 | `49862052635` SUCCESS |
| Supply Chain | `49862052896` SUCCESS |

### Docs tip `d2b227c…` (پین شواهد)
| چک | نتیجه |
| --- | --- |
| پنج چک الزامی | SUCCESS |
| Phase A2 | `49863784243` SUCCESS |
| Supply Chain | `49863784233` SUCCESS |

### گام‌های اجباری داخل flutter-checks (همه conclusion=success)

| گام CI | نتیجه |
| --- | --- |
| Analyze | SUCCESS |
| Run Dart parity fixtures (E1-C5) | SUCCESS |
| Run PocketBase parity, hydration source, and sync round trip | SUCCESS |
| Run manufactured B5 sync lab | SUCCESS |
| Run manufactured B5 Dart shared parity | SUCCESS |
| Run manufactured B5 semantic comparator negatives | SUCCESS |
| Generate manufactured B5 parity snapshots for hydration | SUCCESS |
| Run tests (full Flutter + REQUIRE_SYNC) | SUCCESS |
| Build default ZAR+ web preview | SUCCESS |

**شمارش عددی دقیق PASS/SKIP از لاگ خام CI:** دانلود لاگ Actions بدون `gh` auth → HTTP 403؛ بنابراین شمارش خط‌به‌خط لاگ CI اینجا جایگزین نتایج محلی نشده است. فقط conclusion گام‌ها و پنج چک ثبت می‌شود.

### تأیید محلی پیش از push (جدا از CI — جایگزین CI نیست)

| مورد | نتیجه محلی |
| --- | --- |
| Comparator منفی | ۶/۶ PASS |
| Shared ۱۳ Dart+PB+cross | ۱۳/۱۳ aggregate + ۱۳/۱۳ semantic |
| هیدریشن A–D / M | PASS |
| Compound D/B/E + staged | PASS |
| Flutter + REQUIRE_SYNC | ۹۱۹ PASS / ۳ SKIP |
| E1-C5 Dart/PB cross | ۳۴/۳۴ |
| Web `--release` | SUCCESS |

---

## Scope freeze (بدون تغییر)

بدون بازگشایی B1–B4؛ بدون redesign گزارش؛ بدون E2-C؛ بدون پیکربندی مشترک PB؛ بدون SKU-WAC / custody / transfer / openingInventory؛ بدون سیاست حسابداری جدید؛ بدون موتور/outbox دوم؛ بدون ارتقای readiness؛ بدون redesign UI؛ بدون merge/force/prod.

**توقف:** **E2-B5 — NOT ACCEPTED — PENDING INDEPENDENT REVIEW**
