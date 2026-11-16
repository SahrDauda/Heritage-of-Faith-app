---
name: Heritage of Faith
colors:
  surface: '#f6f9ff'
  surface-dim: '#d3dbe4'
  surface-bright: '#f6f9ff'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#edf4fe'
  surface-container: '#e7eff8'
  surface-container-high: '#e1e9f2'
  surface-container-highest: '#dbe3ed'
  on-surface: '#151c23'
  on-surface-variant: '#434751'
  inverse-surface: '#293138'
  inverse-on-surface: '#eaf1fb'
  outline: '#737782'
  outline-variant: '#c3c6d3'
  surface-tint: '#315cab'
  primary: '#00377d'
  on-primary: '#ffffff'
  primary-container: '#1f4e9c'
  on-primary-container: '#aac3ff'
  inverse-primary: '#aec6ff'
  secondary: '#904d00'
  on-secondary: '#ffffff'
  secondary-container: '#fe932c'
  on-secondary-container: '#663500'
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
  secondary-fixed: '#ffdcc3'
  secondary-fixed-dim: '#ffb77d'
  on-secondary-fixed: '#2f1500'
  on-secondary-fixed-variant: '#6e3900'
  tertiary-fixed: '#ffdbc8'
  tertiary-fixed-dim: '#ffb689'
  on-tertiary-fixed: '#311300'
  on-tertiary-fixed-variant: '#743500'
  background: '#f6f9ff'
  on-background: '#151c23'
  surface-variant: '#dbe3ed'
  primary-dark: '#173C7A'
  brand-tint: '#EEF3FA'
  warm-tint: '#FEF3C7'
  surface-subtle: '#F1F3F5'
  border-subtle: '#E2E5E9'
  text-primary: '#1A1D20'
  text-tertiary: '#8A929A'
  semantic-success: '#16A34A'
  semantic-warning: '#CA8A04'
  semantic-error: '#DC2626'
typography:
  display:
    fontFamily: Plus Jakarta Sans
    fontSize: 30px
    fontWeight: '700'
    lineHeight: 38px
  headline-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 24px
    fontWeight: '700'
    lineHeight: 32px
  headline-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 20px
    fontWeight: '600'
    lineHeight: 28px
  headline-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
  scripture-quote:
    fontFamily: Newsreader
    fontSize: 20px
    fontWeight: '500'
    lineHeight: 30px
  scripture-body:
    fontFamily: Newsreader
    fontSize: 17px
    fontWeight: '400'
    lineHeight: 28px
  body-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  body-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  label-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 20px
  label-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '600'
    lineHeight: 16px
  label-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 11px
    fontWeight: '500'
    lineHeight: 14px
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  margin: 1rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2rem
---

# Heritage of Faith Church (HOF) — Mobile App UI System Specification
**Version:** 1.0.0
**Target Platform:** Mobile (Android Primary — 360 x 800 dp baseline)

## Brand Identity & Colors
Brand anchor is Royal Navy (`#1F4E9C`).
- Primary: `#1F4E9C`
- Primary Dark/Hover: `#173C7A`
- Brand Tint: `#EEF3FA`
- Warm Accent / Live Now: `#D97706`
- Warm Tint / Announcement: `#FEF3C7`
- Background Canvas: `#F8F9FA`
- Surface Card: `#FFFFFF`
- Surface Subtle / Inputs: `#F1F3F5`
- Border: `#E2E5E9`
- Text Primary: `#1A1D20`
- Text Secondary: `#5A626A`
- Text Tertiary: `#8A929A`
- Text Inverse: `#FFFFFF`
- Semantic Success: `#16A34A`
- Semantic Warning: `#CA8A04`
- Semantic Error: `#DC2626`

## Typography
- Primary Humanist Sans: Plus Jakarta Sans (Titles, Labels, Controls, Body)
- Editorial Reading Serif: Newsreader (Long-form blog reading, scripture pull-quotes)
- Accent Script: Caveat (700) (Moments of welcome, spiritual motifs only)

## Layout & Touch
- Base Grid: 4dp / 8dp grid
- Touch Targets: Min 48x48dp
- Radii: 4dp chips/tags, 8dp cards, 12dp bottom sheets, 999dp buttons/pills
- Screen padding: 16dp
- 5 Bottom Navigation tabs: Home, Messages, Read, Connect, More
- Persistent Mini-Player: 56dp anchored above bottom nav
