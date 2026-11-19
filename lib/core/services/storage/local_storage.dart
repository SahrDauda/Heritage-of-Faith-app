import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/app_settings.dart';

class LocalStorage {
  final SharedPreferences _prefs;

  LocalStorage(this._prefs);

  static Future<LocalStorage> init() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalStorage(prefs);
  }

  // --- Theme Mode ---
  static const String _keyThemeMode = 'app_theme_mode';

  ThemeMode getThemeMode() {
    final modeStr = _prefs.getString(_keyThemeMode);
    if (modeStr == 'light') return ThemeMode.light;
    if (modeStr == 'dark') return ThemeMode.dark;
    return ThemeMode.system;
  }

  Future<bool> setThemeMode(ThemeMode mode) {
    String value = 'system';
    if (mode == ThemeMode.light) value = 'light';
    if (mode == ThemeMode.dark) value = 'dark';
    return _prefs.setString(_keyThemeMode, value);
  }

  // --- Data Saver & Preferences ---
  static const String _keyDataSaver = 'app_data_saver';
  static const String _keyDownloadWifiOnly = 'app_download_wifi_only';
  static const String _keyListeningQuality = 'app_listening_quality';

  bool getDataSaver() => _prefs.getBool(_keyDataSaver) ?? false;
  Future<bool> setDataSaver(bool enabled) => _prefs.setBool(_keyDataSaver, enabled);

  bool getDownloadWifiOnly() => _prefs.getBool(_keyDownloadWifiOnly) ?? true;
  Future<bool> setDownloadWifiOnly(bool wifiOnly) => _prefs.setBool(_keyDownloadWifiOnly, wifiOnly);

  AudioQualityPreference getListeningQuality() {
    final val = _prefs.getString(_keyListeningQuality);
    return val == 'bestQuality' ? AudioQualityPreference.bestQuality : AudioQualityPreference.saveData;
  }

  Future<bool> setListeningQuality(AudioQualityPreference pref) {
    return _prefs.setString(_keyListeningQuality, pref.name);
  }

  // --- Resume Playback Positions ---
  String _resumeKey(String messageId) => 'resume_pos_$messageId';

  Duration getResumePosition(String messageId) {
    final seconds = _prefs.getInt(_resumeKey(messageId)) ?? 0;
    return Duration(seconds: seconds);
  }

  Future<bool> saveResumePosition(String messageId, Duration position) {
    return _prefs.setInt(_resumeKey(messageId), position.inSeconds);
  }

  // --- Notification Topic Toggles ---
  static const String _keyNotifyNewMessages = 'notify_new_messages';
  static const String _keyNotifyLiveServices = 'notify_live_services';
  static const String _keyNotifyCampMeeting = 'notify_camp_meeting';
  static const String _keyNotifyBlogPosts = 'notify_blog_posts';
  static const String _keyNotificationHistory = 'hof_notifications_v1';
  static const String _keyLastNotifiedMessageId = 'last_notified_message_id_v1';
  static const String _keyLastNotifiedAnnouncementId = 'last_notified_announcement_id_v1';
  static const String _keyLastNotifiedPostId = 'last_notified_post_id_v1';
  static const String _keyLastLiveAlertKey = 'last_live_alert_key_v1';
  static const String _keyRecordedReminderIds = 'recorded_reminder_ids_v1';
  static const String _keyNotificationPermissionAsked =
      'notification_permission_asked_v1';
  static const String _keyNotifLiveFixV2Applied =
      'notif_live_fix_v2_applied';

  bool getNotifyNewMessages() => _prefs.getBool(_keyNotifyNewMessages) ?? true;
  Future<bool> setNotifyNewMessages(bool val) => _prefs.setBool(_keyNotifyNewMessages, val);

  bool getNotifyLiveServices() => _prefs.getBool(_keyNotifyLiveServices) ?? true;
  Future<bool> setNotifyLiveServices(bool val) => _prefs.setBool(_keyNotifyLiveServices, val);

  bool getNotifyCampMeeting() => _prefs.getBool(_keyNotifyCampMeeting) ?? true;
  Future<bool> setNotifyCampMeeting(bool val) => _prefs.setBool(_keyNotifyCampMeeting, val);

  bool getNotifyBlogPosts() => _prefs.getBool(_keyNotifyBlogPosts) ?? false;
  Future<bool> setNotifyBlogPosts(bool val) => _prefs.setBool(_keyNotifyBlogPosts, val);

  String? getNotificationsJson() => _prefs.getString(_keyNotificationHistory);
  Future<bool> setNotificationsJson(String json) =>
      _prefs.setString(_keyNotificationHistory, json);

  String? getLastNotifiedMessageId() =>
      _prefs.getString(_keyLastNotifiedMessageId);
  Future<bool> setLastNotifiedMessageId(String id) =>
      _prefs.setString(_keyLastNotifiedMessageId, id);

  String? getLastNotifiedAnnouncementId() =>
      _prefs.getString(_keyLastNotifiedAnnouncementId);
  Future<bool> setLastNotifiedAnnouncementId(String id) =>
      _prefs.setString(_keyLastNotifiedAnnouncementId, id);

  String? getLastNotifiedPostId() => _prefs.getString(_keyLastNotifiedPostId);
  Future<bool> setLastNotifiedPostId(String id) =>
      _prefs.setString(_keyLastNotifiedPostId, id);

  String? getLastLiveAlertKey() => _prefs.getString(_keyLastLiveAlertKey);
  Future<bool> setLastLiveAlertKey(String key) =>
      _prefs.setString(_keyLastLiveAlertKey, key);
  Future<bool> clearLastLiveAlertKey() => _prefs.remove(_keyLastLiveAlertKey);

  bool hasNotifLiveFixV2Applied() =>
      _prefs.getBool(_keyNotifLiveFixV2Applied) ?? false;
  Future<bool> setNotifLiveFixV2Applied(bool applied) =>
      _prefs.setBool(_keyNotifLiveFixV2Applied, applied);

  List<String> getRecordedReminderIds() =>
      _prefs.getStringList(_keyRecordedReminderIds) ?? const [];

  bool hasAskedNotificationPermission() =>
      _prefs.getBool(_keyNotificationPermissionAsked) ?? false;
  Future<bool> setNotificationPermissionAsked(bool asked) =>
      _prefs.setBool(_keyNotificationPermissionAsked, asked);

  Future<bool> addRecordedReminderId(String id) {
    final list = List<String>.from(getRecordedReminderIds());
    if (!list.contains(id)) {
      list.add(id);
      if (list.length > 60) {
        list.removeRange(0, list.length - 60);
      }
    }
    return _prefs.setStringList(_keyRecordedReminderIds, list);
  }

  // --- Onboarding Status ---
  static const String _keyOnboardingCompleted = 'onboarding_completed';
  static const String _keyLastPlayedMessageId = 'last_played_message_id';
  static const String _keyArticleTextScale = 'article_text_scale';
  static const String _keyDevotionalPaperMode = 'devotional_paper_mode_v1';

  double getArticleTextScale() => _prefs.getDouble(_keyArticleTextScale) ?? 1.0;
  Future<bool> setArticleTextScale(double scale) => _prefs.setDouble(_keyArticleTextScale, scale);

  /// `null` means follow app brightness (Telegram Paper in Light Mode, Night surface in Dark Mode).
  bool? getDevotionalPaperMode() => _prefs.getBool(_keyDevotionalPaperMode);
  Future<bool> setDevotionalPaperMode(bool? paperMode) {
    if (paperMode == null) return _prefs.remove(_keyDevotionalPaperMode);
    return _prefs.setBool(_keyDevotionalPaperMode, paperMode);
  }

  bool isOnboardingCompleted() => _prefs.getBool(_keyOnboardingCompleted) ?? false;
  Future<bool> setOnboardingCompleted(bool completed) =>
      _prefs.setBool(_keyOnboardingCompleted, completed);

  String? getLastPlayedMessageId() => _prefs.getString(_keyLastPlayedMessageId);
  Future<bool> setLastPlayedMessageId(String messageId) =>
      _prefs.setString(_keyLastPlayedMessageId, messageId);

  // --- Offline Downloads & Remote Feeds Cache ---
  static const String _keyDownloadsRegistry = 'offline_downloads_v1';
  static const String _keyAudioIndexCache = 'cached_audio_index_v1';
  static const String _keyMessagesCache = 'cached_messages_v1';
  static const String _keyPostsCache = 'cached_posts_v1';
  static const String _keyBooksCache = 'cached_books_v1';
  static const String _keyCentresCache = 'cached_centres_v1';
  static const String _keyAnnouncementsCache = 'cached_announcements_v1';
  static const String _keyDismissedAnnouncements = 'dismissed_announcements_v1';

  String? getDownloadsRegistryJson() => _prefs.getString(_keyDownloadsRegistry);
  Future<bool> setDownloadsRegistryJson(String json) =>
      _prefs.setString(_keyDownloadsRegistry, json);

  String? getAudioIndexJson() => _prefs.getString(_keyAudioIndexCache);
  Future<bool> setAudioIndexJson(String json) =>
      _prefs.setString(_keyAudioIndexCache, json);

  String? getCachedMessagesJson() => _prefs.getString(_keyMessagesCache);
  Future<bool> setCachedMessagesJson(String json) =>
      _prefs.setString(_keyMessagesCache, json);

  String? getCachedPostsJson() => _prefs.getString(_keyPostsCache);
  Future<bool> setCachedPostsJson(String json) =>
      _prefs.setString(_keyPostsCache, json);

  String? getCachedBooksJson() => _prefs.getString(_keyBooksCache);
  Future<bool> setCachedBooksJson(String json) =>
      _prefs.setString(_keyBooksCache, json);

  String? getCachedCentresJson() => _prefs.getString(_keyCentresCache);
  Future<bool> setCachedCentresJson(String json) =>
      _prefs.setString(_keyCentresCache, json);

  String? getAnnouncementsJson() => _prefs.getString(_keyAnnouncementsCache);
  Future<bool> setAnnouncementsJson(String json) =>
      _prefs.setString(_keyAnnouncementsCache, json);

  List<String> getDismissedAnnouncementIds() =>
      _prefs.getStringList(_keyDismissedAnnouncements) ?? const [];

  Future<bool> dismissAnnouncement(String id) {
    final current = List<String>.from(getDismissedAnnouncementIds());
    if (!current.contains(id)) {
      current.add(id);
    }
    return _prefs.setStringList(_keyDismissedAnnouncements, current);
  }

  // Load consolidated AppSettings
  AppSettings loadSettings() {
    return AppSettings(
      themeMode: getThemeMode(),
      dataSaverEnabled: getDataSaver(),
      downloadWifiOnly: getDownloadWifiOnly(),
      listeningQuality: getListeningQuality(),
      notifyNewMessages: getNotifyNewMessages(),
      notifyLiveServices: getNotifyLiveServices(),
      notifyCampMeeting: getNotifyCampMeeting(),
      notifyBlogPosts: getNotifyBlogPosts(),
    );
  }
}

