abstract class AppConstants {
  static const String appName = 'Heritage of Faith';
  static const String appTagline = 'Raising Stronger Believers, Families, Local Churches.';
  static const String defaultTranslation = 'NKJV';
  static const String churchTimeZone = 'Africa/Lagos';

  // Toggle for mock data vs remote network repositories
  // (Real YouTube, WordPress, WooCommerce, and Mixlr repos are wired in main.dart;
  //  announcements remain seed-backed until the church CMS endpoint is published.)
  static const bool kUseMockRepositories = false;

  // Pagination & limits
  static const int defaultPageSize = 20;
  static const int maxTestimonyCharacters = 1500;

  // Network timeouts
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 20);

  // Storage threshold
  static const int lowStorageThresholdBytes = 200 * 1024 * 1024; // 200 MB
}

