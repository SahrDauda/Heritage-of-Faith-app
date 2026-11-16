# Heritage of Faith Church (HOF) — Mobile App UI System Specification
**Version:** 1.0.0 (Design Deliverable & Architecture Specification)  
**Target Platform:** Mobile (Android Primary — 360 x 800 dp baseline; iOS Secondary)  
**Audience:** Global Charismatic Pentecostal Community across Nigeria & Worldwide Faith Factories  

---

## 1. Design Direction

### 1.1 Intentional Design Principles
1. **Warm Humanist Order over Mechanical Precision:**  
   The UI is structured around clarity, legibility, and family warmth. We deliberately pair steady, legible humanist typography with selective, authentic brush script for moments of spiritual welcome and reflection.
2. **Audio-First & Commute-Optimized:**  
   Audio is a first-class citizen. Every sermon card offers an immediate one-tap audio play action, downloads are manageable down to individual file megabytes, and a persistent 56dp mini-player anchors the experience across all tabs.
3. **Data-Conscious & Offline-Resilient:**  
   Designed for fluctuating networks and metered bandwidth. All image assets are cached with low-resolution progressive placeholders, video players default to audio-only streaming when data-saver is active, and offline content remains 100% accessible with a persistent, non-intrusive offline indicator.
4. **Editorial Restraint & Hierarchical Scale:**  
   No generic repeating card grids. The Home feed employs a dynamic editorial cadence: a prominent 16:9 Live/Hero banner, followed by a compact horizontal continue row, an announcement banner, a 2-column portrait Series shelf, and an editorial text-driven blog preview.
5. **No Accounts, Zero Friction (v1):**  
   Favorites, downloads, and playback timestamps live entirely in local device storage (`localStorage` / SQLite). No login barriers prevent access to the Word.

### 1.2 Explicit Non-Goals & Anti-Patterns (What We Deliberately Avoid)
- **Zero AI/Tech Clichés:** Strictly no neon purple/cyan gradients, frosted glass blur, glowing drop shadows, floating isometric blobs, or "sparkle/magic" icons.
- **Zero Corporate Jargon:** UI copy is direct, gentle, and scriptural. No "Empower your journey", "Unlock your potential", or startup marketing speak.
- **No In-App Payment Infrastructure:** "Give" routes cleanly to the church’s trusted web portal via secure custom tabs, avoiding third-party store transaction overheads and friction.
- **No Uniform "Pill" Overuse:** Radii are disciplined (4dp for tags/chips, 8dp for cards/containers, 12dp for bottom sheets, 24dp for interactive button pills).

---

## 2. Design System Foundations

### 2.1 Color Palette & Tokens
Brand anchor is Royal Navy (`#1F4E9C`). In Dark mode, surfaces use warm carbon tones (`#121316` and `#1A1D24`) rather than cold, sterile jet black, preventing visual fatigue during low-light reading and evening services.

#### Light Mode Palette
| Token Name | HEX Value | Role & Usage | Contrast vs Background |
| :--- | :--- | :--- | :--- |
| `color.brand.primary` | `#1F4E9C` | Primary actions, headers, active bottom-nav, brand accents | 6.8:1 (WCAG AA/AAA Large) |
| `color.brand.primary-hover` | `#173C7A` | Pressed button states, deep accents | 8.9:1 (WCAG AAA) |
| `color.brand.tint` | `#EEF3FA` | Subtle chip backgrounds, active row fills, audio banner bg | 1.15:1 (Surface) |
| `color.accent.warm` | `#D97706` | Secondary badge accent, "Live Now" indicator, Camp Meeting badge | 4.6:1 (WCAG AA) |
| `color.accent.warm-tint` | `#FEF3C7` | Live status chip background, special announcement fill | 1.2:1 (Surface) |
| `color.neutral.bg` | `#F8F9FA` | Canvas background | N/A (Baseline) |
| `color.neutral.surface` | `#FFFFFF` | Card containers, bottom sheets, app bars, search input | 1.05:1 vs Canvas |
| `color.neutral.surface-subtle` | `#F1F3F5` | Input borders, divider lines, disabled surfaces | 1.12:1 vs Canvas |
| `color.neutral.border` | `#E2E5E9` | 1dp card borders, list dividers | 1.3:1 vs Canvas |
| `color.neutral.border-focus` | `#1F4E9C` | Input active focus outline | 6.8:1 |
| `color.text.primary` | `#1A1D20` | Headings, primary titles, body text | 13.8:1 (WCAG AAA) |
| `color.text.secondary` | `#5A626A` | Subtitles, timestamps, scripture references, metadata | 5.2:1 (WCAG AA) |
| `color.text.tertiary` | `#8A929A` | Inactive nav labels, placeholder text, caption meta | 3.1:1 (Permitted for caption/icons) |
| `color.text.inverse` | `#FFFFFF` | Text on brand buttons, badges, dark hero cards | 13.8:1 vs Primary |
| `color.semantic.success` | `#16A34A` | Download complete, testimony sent confirmation | 4.8:1 (WCAG AA) |
| `color.semantic.warning` | `#CA8A04` | Data-saver notice, cellular download warning | 4.5:1 (WCAG AA) |
| `color.semantic.error` | `#DC2626` | Form validation failure, playback retry alert | 5.6:1 (WCAG AA) |

#### Dark Mode Palette
| Token Name | HEX Value | Role & Usage | Contrast vs Dark BG |
| :--- | :--- | :--- | :--- |
| `color.brand.primary` | `#639BF1` | Primary CTA, active tab highlights, link accents | 7.9:1 (WCAG AAA) |
| `color.brand.primary-hover` | `#4B85E0` | Pressed dark button states | 6.1:1 (WCAG AA) |
| `color.brand.tint` | `#162338` | Highlighted cards, audio player tray | 1.4:1 (Surface) |
| `color.accent.warm` | `#FBBF24` | Live broadcast tag, Camp Meeting badge | 8.8:1 (WCAG AAA) |
| `color.accent.warm-tint` | `#2D2109` | Dark warm badge container | 1.3:1 |
| `color.neutral.bg` | `#111215` | Dark canvas background | N/A (Baseline) |
| `color.neutral.surface` | `#191B20` | Elevated dark cards, sheet backgrounds | 1.2:1 vs Canvas |
| `color.neutral.surface-subtle` | `#23262E` | Secondary dark containers, input backgrounds | 1.5:1 vs Canvas |
| `color.neutral.border` | `#2E333D` | Dark dividers, card outlines | 1.8:1 |
| `color.text.primary` | `#F1F3F5` | Dark mode headings and body copy | 13.5:1 (WCAG AAA) |
| `color.text.secondary` | `#A0A7B1` | Dark mode metadata, captions, secondary copy | 6.4:1 (WCAG AA) |
| `color.text.tertiary` | `#656C76` | Dark mode inactive tabs, placeholders | 3.2:1 |
| `color.text.inverse` | `#111215` | Text on bright accent buttons in dark mode | 13.5:1 |

---

### 2.2 Typography System

#### Typeface Selections
1. **Primary Humanist Sans:** `Plus Jakarta Sans` (Fallback: `Source Sans 3` / `Open Sans`).  
   *Reason:* Highly distinct apertures, clear differentiation between uppercase `I`, lowercase `l`, and digit `1`, tall x-height that remains crisp on 240–320 DPI low-cost Android displays. Free Open Font License (OFL).
2. **Editorial Reading Serif (Blog long-form):** `Newsreader` (Fallback: `Lora`).  
   *Reason:* Designed explicitly for continuous reading on digital screens with optical sizes, graceful italics for scripture pull-quotes, and generous proportioning. OFL.
3. **Accent Script:** `Caveat` or `Marck Script` (Fallback: `Playball`).  
   *Reason:* Organic, brush-derived warm handwriting with natural swashes that echoes the "Heritage" wordmark. Used strictly for welcome moments, verse flourishes, and emotional anchors (never for functional UI or navigation). OFL.

#### Complete Type Scale
| Token | Font Family | Weight | Size (sp) | Line Height (dp) | Letter Spacing | Purpose & Placement |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `text.display.script` | Caveat | Bold (700) | 32sp | 38dp | -0.5px | Welcome hero moment, Camp Meeting spiritual motif |
| `text.title.large` | Plus Jakarta Sans | Bold (700) | 22sp | 28dp | -0.2px | App bar title, Message detail headline |
| `text.title.medium` | Plus Jakarta Sans | SemiBold (600)| 18sp | 24dp | -0.1px | Section headers ("Recent Series", "Faith Factories") |
| `text.title.small` | Plus Jakarta Sans | SemiBold (600)| 15sp | 20dp | 0.0px | Card titles, book titles, modal headers |
| `text.body.editorial` | Newsreader | Regular (400) | 17sp | 27dp | +0.1px | Blog long-form body text (comfortable reading) |
| `text.body.editorial-quote`| Newsreader | Italic (400) | 18sp | 28dp | 0.0px | Scripture pull-quotes, testimonies excerpts |
| `text.body.large` | Plus Jakarta Sans | Regular (400) | 15sp | 22dp | 0.0px | Primary descriptions, testimony form inputs |
| `text.body.medium` | Plus Jakarta Sans | Regular (400) | 13sp | 18dp | 0.0px | List item subtitles, metadata descriptions |
| `text.label.large` | Plus Jakarta Sans | SemiBold (600)| 14sp | 18dp | +0.2px | Button labels, bottom sheet actions |
| `text.label.medium` | Plus Jakarta Sans | Medium (500) | 12sp | 16dp | +0.3px | Filter chips, tab labels, segment controls |
| `text.label.small` | Plus Jakarta Sans | Medium (500) | 10sp | 12dp | +0.4px | Bottom navigation labels, badge status |
| `text.caption` | Plus Jakarta Sans | Regular (400) | 11sp | 14dp | +0.1px | Audio duration, file size, download badge |

---

### 2.3 Spacing, Layout & Touch Grid
- **Base Grid:** 4dp / 8dp hard grid.
- **Spacing Scale:**
  - `space.2`: 2dp (micro alignment)
  - `space.4`: 4dp (badge padding, icon-text gap)
  - `space.8`: 8dp (internal card gap, compact margins)
  - `space.12`: 12dp (row gaps, standard chip padding)
  - `space.16`: 16dp (standard screen margin, card padding)
  - `space.20`: 20dp (section separation on compact screens)
  - `space.24`: 24dp (major section separation)
  - `space.32`: 32dp (header to content separation)
  - `space.40`: 40dp (modal and empty state breathing room)
- **Screen Margins:** 16dp horizontal gutter on 360dp width; scales comfortably to 20dp on 412dp devices.
- **Touch Targets:** Absolute minimum 48 x 48 dp hit box for all interactive controls (play/pause, close icons, bottom nav items).
- **Corner Radii:**
  - `radius.xs`: 4dp (tags, status pills)
  - `radius.sm`: 8dp (cards, poster artwork, thumbnail images)
  - `radius.md`: 12dp (modals, bottom sheets, full player artwork)
  - `radius.full`: 999dp (primary action buttons, filter chips)
- **Elevation & Shadows:**
  - `elevation.flat`: 0dp (1dp border `#E2E5E9` instead of shadow)
  - `elevation.subtle`: `0px 2px 6px rgba(0, 0, 0, 0.05)` (cards on canvas)
  - `elevation.nav`: `0px -2px 8px rgba(0, 0, 0, 0.06)` (bottom navigation & mini-player)
  - `elevation.modal`: `0px 8px 24px rgba(0, 0, 0, 0.12)` (dialogs & bottom sheets)

---

### 2.4 Iconography Specification
- **Family:** Custom redrawn SVG icon set based on *Lucide / Feather* foundation, refined with softly rounded terminals (`stroke-linecap="round"` `stroke-linejoin="round"`) and an optical stroke weight of **1.75dp at 24 x 24 dp**.
- **Branded Motif:** The open-circle motif from the HOF logo is subtly mirrored in the bottom-nav active markers, the "Faith Factory" church marker, and the audio waveform indicator.
- **Navigation Set:**
  1. `Home`: Outline roof with open entrance; Solid filled on active.
  2. `Messages`: Outline sound-wave + play triangle; Solid filled on active.
  3. `Read`: Outline open book with soft page curve; Solid filled on active.
  4. `Connect`: Outline dual overlapping circles with warm node; Solid filled on active.
  5. `More`: Outline 4-dot rounded square cluster; Solid filled on active.
- **Accessibility:** All icon buttons are paired with `aria-label` or visible text labels.

---

### 2.5 Imagery & Series Artwork Guidelines
- **Congregation Photography:** Candid, natural lighting during real HOF services. Diverse ages (youth, families, elders). Never stock corporate smiles.
- **Series Posters:** 3:4 portrait aspect ratio (e.g., 120 x 160 dp on shelves, 240 x 320 dp in detail views). Consistent contrast treatment so white title text remains readable.
- **Progressive Loading & Data-Saver:** Low-quality blurred color placeholder (`LQIP`) using dominant brand tones while loading. On cellular with Data-Saver enabled, high-resolution hero banners load at 50% scale or display as crisp SVG solid typography cards.

---

### 2.6 Motion & Micro-Interactions
- **Principles:** Functional, subtle, respectful. Never decorative animation for the sake of flair.
- **Durations & Easings:**
  - `motion.quick`: 150ms `cubic-bezier(0.2, 0.0, 0.0, 1.0)` (Button press, checkbox toggle).
  - `motion.standard`: 250ms `cubic-bezier(0.4, 0.0, 0.2, 1.0)` (Tab switch fade, search field expand).
  - `motion.expand`: 320ms `cubic-bezier(0.0, 0.0, 0.2, 1.0)` (Mini-player sliding up into Full Player).
- **Reduced Motion:** If `prefers-reduced-motion: reduce` is detected, all transitions collapse to instant 0ms state swaps or gentle 100ms opacity fades.

---

## 3. Comprehensive Component Library

1. **Top App Bar (56dp):**
   - Brand state: Left full HOF logo lockup (28dp height), Right Audio Mini-Status indicator or Search icon.
   - Sub-page state: Left back chevron (48dp touch target), Center page title (18sp SemiBold), Right action (Share / Filter).
2. **Bottom Navigation Bar (64dp + System Inset):**
   - 5 equal slots (72dp each on 360dp width). 24dp icon + 4dp space + 10sp label. Active color: `color.brand.primary`; Inactive: `color.text.tertiary`.
3. **Persistent Mini-Player (56dp):**
   - Anchored directly above the bottom navigation bar.
   - Left 40x40dp series thumbnail with 4dp radius; Center title + speaker marquee/truncated text; Right 48x48dp Play/Pause toggle and Dismiss cross.
   - Background: `color.brand.tint` with top 1dp border.
4. **Hero Message Card:**
   - 16:9 ratio (328 x 184 dp). Rich dark backdrop, "LATEST MESSAGE" or "LIVE NOW" pill badge. Direct one-tap play CTA and duration badge.
5. **Series Poster Card:**
   - 3:4 ratio (112 x 150 dp). Series artwork, title in 2 lines max, year & part count caption.
6. **Blog Post Row:**
   - 80x80dp thumbnail on right, title (2 lines), 1-line snippet, reading time and date on left.
7. **Buttons:**
   - Primary: 48dp height, full radius or 8dp radius, `#1F4E9C` fill, white bold text.
   - Secondary / Outlined: 48dp height, 1.5dp `#1F4E9C` border, transparent fill.
   - Ghost / Text: 48dp touch target, transparent bg, `#1F4E9C` text.
8. **Segmented Control (40dp):**
   - 2 or 3 tabs (e.g., "Video" vs "Audio", "Blog" vs "Books"). Pill toggle with sliding white active thumb.
9. **Offline Banner (36dp):**
   - Full width `#1A1D20` strip with cloud-offline icon and text: "You're offline. Playing downloaded items."

---

## 4. Screen Architecture & Wireframe Specifications (360 x 800 dp)

### 4.1 Splash & First-Run Welcome
- **Visual Structure:**
  - Clean white canvas (dark carbon in Dark Mode).
  - Center: HOF Emblem + flowing script "Welcome Home" (32sp Caveat) + tagline "Raising Stronger Believers, Families, Local Churches."
  - Bottom container: Plain language explanation for notifications ("Stay informed when Sunday service goes live or a new series drops. You can change this anytime.").
  - "Continue" 48dp Primary button + "Skip for now" ghost button.

### 4.2 Home Screen (Normal & Live States)
- **Top Bar (56dp):** HOF Wordmark logo + Give heart icon shortcut.
- **Section 1 (Hero - 200dp):**
  - Normal State: Latest Sunday Message ("Walking in Sonship — Part 3", Pastor Wale). Direct Audio / Video play triggers.
  - Live State: Warm Gold pulsing border (`#D97706`), "LIVE NOW • Sunday Celebration Service", red live dot, "Join Stream" button.
- **Section 2 (Continue Listening - 68dp):** Compact horizontal progress card showing "Faith in Hard Times (34/58 min)" with play resumption button.
- **Section 3 (Announcement Strip - 60dp):** Camp Meeting 2025 registration callout in warm tint container.
- **Section 4 (Recent Series - 210dp):** Horizontal scrolling carousel of 3:4 series posters.
- **Section 5 (From the Blog - 110dp):** Editorial preview with Newsreader serif title.
- **Section 6 (Give & Salvation Entrances - 90dp):** Two balanced cards: "Give" (external link) & "Know Jesus / Salvation" (comforting pastoral guide).

### 4.3 Messages Suite
- **Header Segment:** [ Video | Audio ] 40dp toggle.
- **Filter Row:** [ All Series ▾ ] [ Topics ▾ ] [ Year ▾ ] chips.
- **Detail View:**
  - Top 16:9 Video/Audio player header.
  - Title, Speaker, Date, Scripture references (`Romans 8:14-17`).
  - Action Bar: [ Download (24 MB) ] [ Save ] [ Share ] [ Scripture ].
  - "Next in this Series" 3-card stack.
- **Full Audio Player Sheet:**
  - 240x240dp artwork with 12dp radius.
  - Title and scripture marquee.
  - Interactive scrubber with remaining time.
  - Controls: 15s skip backward, Play/Pause (64dp target), 15s skip forward.
  - Bottom bar: Speed toggle (1.0x, 1.25x, 1.5x), Sleep timer, Audio quality (Standard / High).

### 4.4 Read Suite (Blog & Books)
- **Segment:** [ Church Blog | Books & Resources ]
- **Blog Reader:** 
  - Generous 16dp margins, `Newsreader` 17sp font, 1.6 line height.
  - Floating sticky bottom pill: [ Text Size A- A+ ] [ Save for Offline ] [ Share ].
- **Books Grid:** 
  - 2-column book cover display, author name, "Available on Store" link-out tag.

### 4.5 Connect Suite
- **Centres ("Faith Factories"):**
  - Location search + distance filter.
  - Cards: Centre name (e.g., "HOF Mega Factory, Ikeja"), Service Times (Sunday 8:00 AM, 10:00 AM; Wednesday 6:30 PM), Address, [ Call ] [ Directions ] buttons.
- **Events & Camp Meeting:**
  - Date countdown, theme banner, daily schedule overview, "Register Free" web CTA.
- **Send Testimony:**
  - Clean form: Name (optional checkbox for anonymous), Centre, Category dropdown, Story input (multiline 140dp), [ Submit Testimony ] button.

### 4.6 More Suite & Settings
- **List items:** Downloads Manager (shows MB used, e.g. "4 Messages • 142 MB"), Saved Items, Appearance (Light / Dark / System), Data-Saver Mode toggle, Notification settings, Salvation / Know Jesus, About HOF.

---

## 5. Key User Flows (Annotated Sequences)

### Flow A: Open App & Play Latest Message (Time to Word < 3 seconds)
1. User taps HOF app icon.
2. Home screen displays immediate cached hero card: "Walking in Sonship — Part 3".
3. User taps "Listen (Audio)" button directly on the hero.
4. Persistent 56dp mini-player slides up seamlessly at bottom without full-screen jarring navigation; audio streams immediately in data-saving AAC format.

### Flow B: Download a Message & Play Offline
1. On Messages screen, user taps Download icon on "Fervent Prayer Part 2".
2. System displays subtle modal sheet: "Audio (18 MB - Fast download)" vs "Video (110 MB)".
3. User selects Audio. Download indicator animates around icon with percentage.
4. Once completed, user enters transit (offline). App displays top calm strip: "Offline mode active".
5. User navigates to Downloads in More tab (or filtered Messages) and plays track instantly with 0ms buffering.

### Flow C: Find a Centre & Get Directions
1. User taps "Connect" tab.
2. System queries location (or user enters "Lagos").
3. Card displays "Faith Mega Factory, Anthony Village" with next service time ("Today 6:30 PM").
4. User taps "Directions" → triggers Android intent to Google Maps / Apple Maps directly.

### Flow D: Submit a Testimony
1. User taps "Send a Testimony" in Connect tab.
2. Simple form opens with warm pastoral header: "Overcoming by the Word of our Testimony".
3. User inputs title and story, selects whether to allow reading during service.
4. Taps "Share with Pastoral Team". Smooth transition to peaceful success screen with scripture reference (`Revelation 12:11`).

---

## 6. App Icon & Splash Deliverable

### 6.1 App Icon Specification
- **Challenge:** The full logo with the long wordmark "Heritage OF FAITH" becomes illegible at 48x48 dp launcher sizes.
- **Solution:** A refined **Iconic Mark**:
  - The distinctive royal blue open circle ring.
  - Centered inside is the iconic brush-script swashed capital **"H"** rendered in high-contrast solid stroke.
  - Android Adaptive Icon: 108 x 108 dp asset (inner 72dp safe zone).
  - Background: Crisp White `#FFFFFF` for default; Deep Carbon `#191B20` for Android dynamic dark themed icon.
  - Foreground: Royal Navy `#1F4E9C` (or `#639BF1` in dark mode).

---

## 7. Developer Handoff Notes & Open Questions

### 7.1 Asset Export List
- Vector SVGs: App icon, Bottom nav icons (outline & active), Faith Factory pin, Audio waveform icon.
- Fonts: `Plus Jakarta Sans` (400, 500, 600, 700), `Newsreader` (400, 400 Italic, 600), `Caveat` (700).
- Image crops: 16:9 for hero/live, 3:4 for series posters, 1:1 for book covers, 16:9 for centre facility photography.

### 7.2 Open Questions & Leadership Confirmations
1. **Brand Blue Verification:** Is the exact primary hex `#1F4E9C` or does the church media team have an official brand guide Pantone/HEX code?
2. **Web Giving Provider:** Does the "Give" action link to Paystack, Flutterwave, or a dedicated church domain (e.g., `hofchurch.org/give`)?
3. **Centres Database:** Will Faith Factory locations and service times be delivered via a headless WordPress REST API endpoint or a custom Firebase/JSON feed?
