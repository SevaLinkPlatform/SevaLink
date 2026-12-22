# SevaLink Unified Design System

SevaLink shares one visual identity across the **Client app**, **Worker app**, and **Admin web panel**.

## 1. Visual Direction

- **Product:** On-demand Sri Lankan local services marketplace connecting households with NIC-verified tradespeople, overseen by an operations admin desk.
- **Character:** Grounded, trustworthy, warm-utilitarian.
- **World:** Terracotta brick, workshop kraft paper, and crisp job-order dockets — sunlit local craft and dependable trade.
- **Primary Moments:**
  - *Mobile (Client & Worker):* Live 8-step job milestone & route docket and real trade/worker photography carry the color while chrome stays quiet.
  - *Admin Web:* Primary platform analytics chart (one terracotta accent series on muted gridlines) and the worker KYC verification docket.
- **Signature Detail:** Flat Vermilion-Terracotta accent (`#D94111`) paired with `1px` warm-stone hairlines, uniform `Lucide` line icons, and tabular LKR currency figures (`Rs. 12,500`).

## 2. Color Tokens

### Brand Accent (Derived from `logo.png`)

| Token | Light | Dark | Usage |
|---|---|---|---|
| `accent` | `#D94111` | `#E85A2C` | Primary CTA, active selection, key chart series (4.7:1+ contrast with white) |
| `accent-hover` | `#B8350C` | `#F06A3E` | Pressed / hover state on primary actions |
| `copper` | `#E86F2C` | `#F28749` | Warm highlight accent for stars, pins, and trade SVGs |
| `accent-soft` | `#FFF1EB` | `#2C1812` | Active tab tint, subtle highlight chips |

### Neutral Ramp (Warm Stone / Graphite-Warm)

| Role | Light (Default) | Dark / Admin Sidebar |
|---|---|---|
| Canopy / Deepest | `#1C1917` | `#171514` |
| Page Background | `#F3EFE8` | `#111113` |
| Card / Surface | `#FFFFFF` | `#1B1B1F` |
| Surface 2 / Raised | `#FAF8F4` | `#202025` |
| Inset Well / Hover | `#EAE4DA` | `#26262C` |
| Hairline Border | `#DFD8CC` (`rgba(24,24,27,0.08)`) | `#2D2D34` (`rgba(255,255,255,0.08)`) |
| Text Primary | `#18181B` | `#F4F4F5` |
| Text Secondary | `#52525B` | `#A1A1AA` |
| Text Muted / Icons | `#71717A` | `#71717A` |

### Semantic Colors (Strictly for Meaning — Never Decorative)

| Meaning | Light Ink | Light Tint | Dark Ink | Dark Tint |
|---|---|---|---|---|
| Positive (Verified, Completed, Paid) | `#15803D` | `#EDF7F0` | `#4CC38A` | `#14291E` |
| Warning (Pending, In Progress, Assigned) | `#B45309` | `#FEF7E6` | `#F59E0B` | `#2B2110` |
| Danger (Rejected, Cancelled, Complaint) | `#DC2626` | `#FEF2F2` | `#F87171` | `#2C1616` |
| Info (Open Job, New Quote) | `#1D4ED8` | `#EFF6FF` | `#60A5FA` | `#152033` |

## 3. Typography

- **Web (Admin):** `DM Sans` for interface text; `JetBrains Mono` for tabular figures, IDs, and LKR amounts.
- **Mobile (Flutter):** Bundled offline `DMSans` (`400, 500, 600`) for interface text and `JetBrainsMono` (`500, 600`) with `FontFeature.tabularFigures()` for `Rs.` currency (`Rs. 4,500`, never `4.5K`), ratings, distances, timers, and `#SV-` docket codes. Always write rate units in full (`per hour` or `per task`, never `/hr`).
- **Weights:** Strictly `400` (regular), `500` (medium), and `600` (semibold for key emphasis). No `700–900` display weights, no italic emphasis, no gradient text.
- **Case:** Sentence case everywhere (never uppercase tracked labels like `NAVIGATION` or `CATEGORY`).
- **Copy:** Warm, respectful, concise labels — time-of-day greetings on Home canopies (`Good morning/afternoon/evening, <FirstName>`), `Verified specialists` (never `"pros"`), no exclamation marks in UI chrome, and state-relevant details only on Home live banners.

## 4. Spacing, Radii & Icons

- **Spacing Grid:** Strict `4px` scale (`4, 8, 12, 16, 20, 24, 32`).
  - Control padding: `8–12px` vertical, `14–16px` horizontal.
  - Card padding: `16–20px` (mobile), `20–24px` (admin).
  - Section gap: `24–32px`.
- **Nested Radii:**
  - Badges / chips / small tags: `6px`
  - Inputs / buttons / list rows: `10px`
  - Cards: `14px`
  - Modals / bottom sheets: `18px`
- **Icons & Custom Vectors:** `lucide-react` on Admin, `lucide_icons` + `flutter_svg` on Flutter. The 8 core trades use custom brand-paletted single-tile SVG icons (`assets/icons/trades/*.svg` via `SevaTradeCatalog`), and key empty/stage moments use 5 Storyset-style spot SVGs (`assets/illustrations/*.svg` via `SevaIllustration`) restricted strictly to the Charcoal / Warm Stone / Vermilion-Terracotta / Copper palette. Zero emojis in UI chrome.

## 5. Motion & Microinteractions

- **Easing Curve:** Single ease-out curve everywhere — CSS `cubic-bezier(0.22, 1, 0.36, 1)` / Flutter `SevaMotion.easeOut` (`Cubic(0.22, 1.0, 0.36, 1.0)`).
- **Durations:**
  - `150ms`: hover, press scale (`0.98`), toggle transitions
  - `200ms`: modals, popovers, tab/content switches (`AnimatedSwitcher`)
  - `300ms`: page/route fade+rise (`8px`) transitions
- **Rules:** Transition only `color`, `background-color`, `border-color`, `opacity`, and `transform`. Never use `transition-all`, `animate-pulse`/`animate-ping` on static elements, `hover:scale` jumps on cards, or colored box-shadow glows.

---
Implementations: [`sevalink-app/lib/core/themes/app_theme.dart`](../sevalink-app/lib/core/themes/app_theme.dart) · [`sevalink-admin/src/index.css`](../sevalink-admin/src/index.css)
