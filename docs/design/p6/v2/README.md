# TITAN GOLD — P6.2 High-Fidelity Product Design

**Branch:** `feature/p6-ux-redesign`  
**Visual direction (owner-approved):** Emerald / Champagne Gold  
**Status:** Design-only Draft review — **Flutter production UI not started**

## P5 safety gate

Verified on PR #187 HEAD `232c2612032b87f8ff94447dd5a7acf70a16ee14` (all 5 CI checks PASS):

1. Confirmed obligation remaining ignores provisional fulfilments.
2. Custody / off-sheet quantities respect confirmed scope.
3. Unavailable market / gold-equivalent is not replaced by book equity.

P6 design introduces **no** new financial calculation logic.

## Direct preview links

| Asset | Link |
| --- | --- |
| **Hi-Fi interactive prototype** | [prototype/index.html](./prototype/index.html) · [htmlpreview](https://htmlpreview.github.io/?https://github.com/sepehrraeisi/ZAR/blob/feature/p6-ux-redesign/docs/design/p6/v2/prototype/index.html) |
| Design tokens | [tokens.json](./tokens.json) |
| Brand guidelines + logos | [brand/BRAND-GUIDELINES.md](./brand/BRAND-GUIDELINES.md) |
| Screen inventory matrix | [SCREEN-INVENTORY.md](./SCREEN-INVENTORY.md) |
| Navigation map | [NAVIGATION-MAP.md](./NAVIGATION-MAP.md) |
| Component gallery | [components/index.html](./components/index.html) · [htmlpreview](https://htmlpreview.github.io/?https://github.com/sepehrraeisi/ZAR/blob/feature/p6-ux-redesign/docs/design/p6/v2/components/index.html) |
| P5 safety gate note | [P5-SAFETY-GATE.md](./P5-SAFETY-GATE.md) |
| Static previews | [previews/](./previews/) |

### Logo concepts (choose one system)

- [A Mintmark](./brand/logo-concept-a-mintmark.jpg)
- [B Wordmark](./brand/logo-concept-b-wordmark.jpg)
- [C Hex Icon](./brand/logo-concept-c-hexicon.jpg) ← recommended app icon

### High-resolution previews

- [Splash dark](./previews/preview-splash-dark.jpg)
- [Home light mobile](./previews/preview-home-light-mobile.jpg)
- [Cashbox dark desktop](./previews/preview-cashbox-dark-desktop.jpg)
- [Quick Add gold-only](./previews/preview-quickadd-gold-only.jpg)
- [Person FX dark](./previews/preview-person-fx-dark.jpg)
- [Trial balance desktop light](./previews/preview-trialbalance-desktop-light.jpg)

## Prototype capabilities

- Light / Dark (Emerald system)
- Mobile + Desktop shells (desktop ≠ stretched phone)
- Simple / Professional
- Industry: Gold-only · FX-only · Mixed
- Transaction flows with plain-Persian previews
- Empty · Loading · Offline · Sync error · Permission denied
- Synthetic data only

## Navigation map

```
Mobile bottom: امروز · صندوق · اشخاص · ثبت · بیشتر
Desktop rail: امروز · صندوق‌ها · اشخاص · تاریخچه · سررسید · ثبت · گزارش‌ها · سرمایه · تنظیمات
```

## Approval needed before Flutter implementation

1. Logo system (A/B/C or mix).
2. Confirm hi-fi home progressive disclosure.
3. Confirm desktop information density.
4. Then implement Flutter UI against tokens — preserve all accounting behavior.
