# AGENTS.md — Standing Engineering Rules for Heritage of Faith Church (HOF)

## 1. Stack & Architecture
- Flutter (Dart, Material 3).
- State Management: `ChangeNotifier`, `ValueNotifier`, `ListenableBuilder`, and `Navigator`. Strictly NO third-party state frameworks (no Riverpod, Bloc, GetX, MobX).
- Player: One shared `PlayerController` (`ChangeNotifier`) owns playback state across mini-player, full player, and lists.
- Strict Dependency Approval: No package creep. Every package must be approved with a stated justification.
- Clean Code: Zero `flutter analyze` issues (0 errors, 0 warnings, 0 hints). Use modern Flutter APIs (e.g. `Color.withValues()`, no deprecated APIs).

## 2. Audience & Data-Saver Reality
- Mid-range and budget Android devices on unstable/expensive mobile data.
- Data-saver is a first-class citizen: audio-first preference, lazy loading, lightweight placeholders, and Wi-Fi-only download controls.
- Audio resilience: background playback, lock-screen controls, resume position, 15-second skip, sleep timer, and audio focus handling.

## 3. Humanist Design Philosophy (Anti-AI Clichés)
### BANNED:
- Backdrop blur / glassmorphism (`BackdropFilter`), glowing drop shadows, blurred circles, gradient surfaces, neon or purple-blue gradients.
- Sparkle, star, wand, or "AI" icons. Emoji used as icons or decoration.
- Icons beside every label; icons must serve navigation, action, or status only.
- Fake statistics: NO viewer counts, NO "seats filling" alerts, NO decorative charts, NO invented numbers.
- Pulsing or pinging decorations (only a single static dot for verified live streams).
- Stock or AI-generated portraits. Use authentic church photography or typographic covers.
- Generic startup copy ("unlock", "elevate", "seamless", "empower", "journey", "Welcome back!").
- Invented church facts: addresses, phone numbers, doctrines, or pastor names.
- Identical white rounded cards repeating down a screen. Vary rhythm (hero, shelf, compact list, text block).

### VALUED:
- Restraint, hierarchy, warmth, generous reading whitespace, high-density lists.
- Plain, warm, short copy as written by pastoral staff.
- Tactile feedback: explicit pressed states on every interactive element.
- Minimum 48 x 48 dp touch targets.

## 4. Brand Tokens & Typography
- Colors (Single source of truth: `lib/core/theme/app_colors.dart`; never hardcode hex):
  - Light: bg `#FAF7F2`, surface `#FFFFFF`, surfaceAlt `#F3EEE6`, border `#E6DFD3`, textPrimary `#1E1A16`, textSecondary `#5C554B`, textMuted `#766E62`, brand `#1F4E9C`, brandDark `#173C7A`, brandTint `#EAF0F9`, accentFill `#F29A2E` (with `#2B1700` text), accentText `#9A4F00`, success `#15803D`, error `#B42318`, warning `#A15C07`.
  - Dark: bg `#0E1522`, surface `#162033`, surfaceAlt `#1D2A42`, border `#2A3852`, textPrimary `#F2EEE7`, textSecondary `#C3BDB1`, textMuted `#9A9488`, brandOnDark `#8DB0EE`, accentFill `#F2A743` (with `#2B1700` text), success `#4ADE80`, error `#F87171`.
  - WCAG AA: All text/surface pairs verified ≥ 4.5:1 (≥ 3:1 for large text).
- Typography:
  - Script: `Kaushan Script` (Strictly max 1 phrase per screen: Splash, Welcome, Home greeting, Salvation, Give interstitial, Testimony success).
  - Sans: `Source Sans 3` for all general UI.
  - Serif: `Newsreader` for scripture, blog titles, and article body.
  - Scale: hold layouts up to 130% OS text scaling with 0 overflow.
- Radii: 6dp (chips), 10dp (cards, inputs, list rows), 12dp (buttons), 14dp (hero card, bottom sheet corners), full (play trigger & avatars).

## 5. Navigation & External Actions
- Exactly 5 bottom tabs: Home, Messages, Read, Connect, More. No drawer.
- Header: Church wordmark or ring logo + notification bell. NO user profile avatar.
- Persistent mini-player directly above the bottom bar.
- All external links (giving, bookstore, registration, social media) must route through the shared `ExternalLinkSheet` ("Opens in your browser" with Continue/Cancel).

## 6. Offline & Network Discipline
- Every network call wrapped in try/catch with user-friendly errors.
- Cache-first strategy for Messages, Series, Posts, Books, Centres, and Events.
- Persistent offline banner with last-updated timestamp when disconnected.
- Audio only for offline downloads in v1.

