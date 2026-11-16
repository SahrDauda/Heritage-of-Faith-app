abstract class AppEndpoints {
  // WordPress REST API (hofng.org)
  static const String wpBaseUrl = 'https://hofng.org/wp-json/wp/v2';
  static const String wpPosts = '/posts';
  static const String wpCategories = '/categories';

  // Portable sermon audio manifest (audio_index.json on Cloudflare R2, Supabase, or CDN).
  // Override at build time with: --dart-define=HOF_AUDIO_INDEX_URL=https://.../audio_index.json
  static const String audioIndexUrl = String.fromEnvironment(
    'HOF_AUDIO_INDEX_URL',
    defaultValue: 'https://fconykxyhhiimeaoasoc.supabase.co/storage/v1/object/public/hof-audio/audio_index.json',
  );

  // Portable dynamic announcements feed (announcements.json on Supabase, R2, or CDN).
  // Override at build time with: --dart-define=HOF_ANNOUNCEMENTS_URL=https://.../announcements.json
  static const String announcementsUrl = String.fromEnvironment(
    'HOF_ANNOUNCEMENTS_URL',
    defaultValue: 'https://fconykxyhhiimeaoasoc.supabase.co/storage/v1/object/public/hof-audio/announcements.json',
  );

  // Church content CMS / API endpoints (TODO: To be supplied by the church media team)
  static const String apiBaseUrl = 'https://api.hofng.org/v1'; // TODO: Confirm backend host
  static const String messages = '/messages';                  // TODO: Confirm
  static const String series = '/series';                      // TODO: Confirm
  static const String centres = '/centres';                    // TODO: Confirm
  static const String events = '/events';                      // TODO: Confirm
  static const String announcements = '/announcements';        // TODO: Confirm
  static const String liveStatus = '/live-status';             // TODO: Confirm
  static const String testimonies = '/testimonies';            // TODO: Confirm
}

