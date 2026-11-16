---
name: Heritage of Faith Church
colors:
  surface: '#fff8f4'
  surface-dim: '#e1d8d2'
  surface-bright: '#fff8f4'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#fcf2eb'
  surface-container: '#f6ece5'
  surface-container-high: '#f0e6e0'
  surface-container-highest: '#eae1da'
  on-surface: '#1f1b17'
  on-surface-variant: '#434751'
  inverse-surface: '#34302b'
  inverse-on-surface: '#f9efe8'
  outline: '#737782'
  outline-variant: '#c3c6d3'
  surface-tint: '#315cab'
  primary: '#00377d'
  on-primary: '#ffffff'
  primary-container: '#1f4e9c'
  on-primary-container: '#aac3ff'
  inverse-primary: '#aec6ff'
  secondary: '#8a5100'
  on-secondary: '#ffffff'
  secondary-container: '#ffa538'
  on-secondary-container: '#6c3e00'
  tertiary: '#602b00'
  on-tertiary: '#ffffff'
  tertiary-container: '#833d00'
  on-tertiary-container: '#ffb382'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#d8e2ff'
  primary-fixed-dim: '#aec6ff'
  on-primary-fixed: '#001a43'
  on-primary-fixed-variant: '#0e4491'
  secondary-fixed: '#ffdcbd'
  secondary-fixed-dim: '#ffb86d'
  on-secondary-fixed: '#2c1600'
  on-secondary-fixed-variant: '#683c00'
  tertiary-fixed: '#ffdbc8'
  tertiary-fixed-dim: '#ffb689'
  on-tertiary-fixed: '#311300'
  on-tertiary-fixed-variant: '#743500'
  background: '#fff8f4'
  on-background: '#1f1b17'
  surface-variant: '#eae1da'
typography:
  display-script:
    fontFamily: Kaushan Script
    fontSize: 30px
    fontWeight: '400'
    lineHeight: 38px
  headline-lg:
    fontFamily: Source Sans 3
    fontSize: 28px
    fontWeight: '700'
    lineHeight: 36px
  headline-md:
    fontFamily: Source Sans 3
    fontSize: 22px
    fontWeight: '600'
    lineHeight: 28px
  headline-sm:
    fontFamily: Source Sans 3
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
  scripture-quote:
    fontFamily: Newsreader
    fontSize: 20px
    fontWeight: '400'
    lineHeight: 32px
    letterSpacing: 0.01em
  scripture-quote-mobile:
    fontFamily: Newsreader
    fontSize: 18px
    fontWeight: '400'
    lineHeight: 28px
    letterSpacing: 0.01em
  editorial-body:
    fontFamily: Newsreader
    fontSize: 17px
    fontWeight: '400'
    lineHeight: 28px
  body-lg:
    fontFamily: Source Sans 3
    fontSize: 17px
    fontWeight: '400'
    lineHeight: 26px
  body-md:
    fontFamily: Source Sans 3
    fontSize: 15px
    fontWeight: '400'
    lineHeight: 22px
  body-sm:
    fontFamily: Source Sans 3
    fontSize: 13px
    fontWeight: '400'
    lineHeight: 18px
  label-md:
    fontFamily: Source Sans 3
    fontSize: 15px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: 0.02em
  label-sm:
    fontFamily: Source Sans 3
    fontSize: 12px
    fontWeight: '600'
    lineHeight: 16px
    letterSpacing: 0.04em
rounded:
  sm: 0.125rem
  DEFAULT: 0.25rem
  md: 0.375rem
  lg: 0.5rem
  xl: 0.75rem
  full: 9999px
spacing:
  gutter: 1rem
  gutter-tablet: 1.5rem
  margin: 1rem
  margin-tablet: 2rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2.5rem
---

## Brand & Style

This design system expresses a warm, reverent, and deeply human aesthetic suited for ministry, community connection, and liturgical reading. Drawing from traditional editorial publishing and warm contemporary minimalism, it avoids cold digital tropes, synthetic glows, glassmorphism, and neon accents. 

Visual priority is given to generous parchment-like negative space, clear typographic hierarchy, and tangible material surfaces. The emotional tone evokes sanctuary, grounding, warmth, and pastoral clarity. Every interactive element maintains a minimum 48px touch target to serve congregants across diverse age groups and varying digital proficiencies.

## Colors

The palette grounds itself in natural, tactile tones reminiscent of fine paper stock and deep ink.

### Light Mode (Default)
- **Canvas & Surfaces:** Canvas Background (`#FAF7F2`), Primary Surface (`#FFFFFF`), Secondary Surface / Card Alt (`#F3EEE6`), Border Rule (`#E6DFD3`).
- **Typography:** Text Primary (`#1E1A16`), Text Secondary (`#5C554B`), Text Muted (`#766E62`).
- **Brand Identity:** Brand Core (`#1F4E9C`), Brand Dark / Pressed (`#173C7A`), Brand Tint Surface (`#EAF0F9`).
- **Accent & Feedback:** Accent Fill (`#F29A2E`, requires dark contrast text `#2B1700`), Accent Text / Inline Link (`#9A4F00`), Success (`#15803D`), Error (`#B42318`), Warning (`#A15C07`).

### Dark Mode (Sanctuary / Night Mode)
- **Canvas & Surfaces:** Canvas Background (`#0E1522`), Primary Surface (`#162033`), Secondary Surface (`#1D2A42`), Border Rule (`#2A3852`).
- **Typography:** Text Primary (`#F2EEE7`), Text Secondary (`#C3BDB1`), Text Muted (`#9A9488`).
- **Brand & Accents:** Brand on Dark (`#8DB0EE`), Accent Fill (`#F2A743`), Success (`#4ADE80`), Error (`#F87171`).

Never blend accent colors into linear gradients. Use colors as solid, honest ink washes.

## Typography

Typography governs the spiritual and liturgical atmosphere of the interface:
- **Kaushan Script:** Used exclusively as an organic brand motif for moments of reflection, seasonal greetings, or sermon series headers. Maximum usage is strictly one phrase per screen view. Never use for labels, buttons, or technical UI.
- **Source Sans 3:** The structural workhorse for all standard headings, navigation bars, body text, inputs, and button microcopy. It provides human warmth without technical sterility.
- **Newsreader:** Reserved for scripture passages, devotional reads, and long-form pastoral letters. Render in natural serif line-height to encourage immersive meditation.

## Layout & Spacing

The layout model adheres to a mobile-first 4-column layout that shifts to 8 columns on tablet devices. 

- **Outer Margins:** Fixed at 16px (`1rem`) on phone widths, scaling to 32px (`2rem`) on tablet devices.
- **Interaction Floor:** Interactive targets must enforce a minimum dimension of 48×48px. Where visual size is smaller (e.g., small radio buttons or icon toggles), apply transparent padding to uphold the 48px hit territory.
- **Rhythm:** Spacing follows a 4px/8px structural base. Vertical stack spacing prioritizes grouping: 8px between closely paired text labels, 16px between distinct form fields, and 24px–40px separating devotional modules.

## Elevation & Depth

This design system rejects heavy cast shadows, drop-shadow blurs, and glassmorphism. Depth is created through tonal layering and tactile boundaries:

- **Level 0 (Base Canvas):** `#FAF7F2` (light) / `#0E1522` (dark).
- **Level 1 (Card & Content Blocks):** `#FFFFFF` (light) / `#162033` (dark), outlined with a crisp 1px solid rule `#E6DFD3` (light) or `#2A3852` (dark). No shadow is used under normal circumstances.
- **Level 2 (Modals, Overlays, Floating Action Bars):** Elevated cleanly using an ambient, warm tone shadow: `0 4px 20px -2px rgba(30, 26, 22, 0.08)` in light mode, and `0 4px 24px -2px rgba(0, 0, 0, 0.45)` in dark mode, paired with the structural 1px border.
- **Inset (Well/Nested Items):** `#F3EEE6` (light) / `#1D2A42` (dark) without border or shadow.

## Shapes

The shape hierarchy follows a calibrated, architectural curve scale:
- **`radius.sm` (6px):** Checkboxes, form text inputs, small badges, and utility chips.
- **`radius.md` (10px):** Primary and secondary buttons, prayer cards, and small media items.
- **`radius.lg` (14px):** Feed cards, devotional quote containers, and bottom sheet sheets.
- **`radius.full` (9999px):** Filter tags, circular avatar portraits, and audio play/pause controls.

## Components

### Buttons
- **Primary:** Background `#1F4E9C` (`#8DB0EE` in dark), text `#FFFFFF` (`#0E1522` in dark), 48px height, 10px corner radius, bold Source Sans 3 label. Active/pressed state shifts to `#173C7A`.
- **Accent (Call-to-Giving / RSVP):** Background `#F29A2E`, text `#2B1700`, 48px height, 10px corner radius.
- **Secondary / Outline:** Background transparent, 1px border `#E6DFD3` (`#2A3852` in dark), text `#1E1A16` (`#F2EEE7` in dark), 48px height.
- **Ghost / Tertiary:** Background transparent, text `#1F4E9C`, 48px min-size touch bounding box.

### Chips & Filter Tags
- **Filter Chip:** 36px height nestled within a 48px touch boundary, fully rounded (9999px), border `#E6DFD3`. Selected state: fill `#1F4E9C` with white text.

### Form Inputs
- **Text Fields:** 48px fixed height, `#FFFFFF` background (`#162033` in dark), 1px solid `#E6DFD3` border, 6px radius. Text `#1E1A16`, placeholder `#766E62`. Focus indicator applies 2px solid `#1F4E9C` without glowing halos.

### Checkboxes & Radio Buttons
- 20×20px visual glyph, 6px radius for checkboxes, circular for radios. Centers inside a 48×48px clickable region. Unselected border `#E6DFD3`; checked fill `#1F4E9C` with white checkmark.

### Cards
- **Scripture Verse Card:** Background `#F3EEE6` (`#1D2A42` in dark), 14px radius, 16px padding. Typography set in Newsreader italic/serif, accompanied by a subtle left border accent in `#1F4E9C` (3px wide).
- **Event / Sermon Feed Card:** Background `#FFFFFF` (`#162033` in dark), 1px border `#E6DFD3`, 14px radius, 16px padding.

### Audio Player Bar (Sermons)
- Docked bottom element, `#FFFFFF` surface with Level 2 subtle elevation. Includes 48px circular play/pause button (`#1F4E9C` background) and Source Sans 3 track metadata.