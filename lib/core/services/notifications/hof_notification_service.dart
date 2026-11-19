import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../models/announcement.dart';
import '../../models/app_notification.dart';
import '../repositories/announcements_repository.dart';
import '../repositories/live_repository.dart';
import '../repositories/messages_repository.dart';
import '../repositories/posts_repository.dart';
import '../storage/local_storage.dart';
import 'device_notification_bridge.dart';

/// Coordinates in-app notifications, unread badge count, foreground banners,
/// and phone OS local + scheduled 30-minute reminders (Sunday, Wednesday, 40 DOT).
class HofNotificationService extends ChangeNotifier {
  final LocalStorage? storage;
  final DeviceNotificationBridge bridge;
  final MessagesRepository? messagesRepository;
  final LiveRepository? liveRepository;
  final AnnouncementsRepository? announcementsRepository;
  final PostsRepository? postsRepository;
  final DateTime Function() _nowProvider;
  final bool enablePeriodicTimer;

  static const int _maxStoredNotifications = 40;
  static const int _baseScheduledReminderId = 2000;

  final List<AppNotification> _notifications = [];
  AppNotification? _activeBanner;
  OsNotificationPermissionStatus _permissionStatus =
      OsNotificationPermissionStatus.notDetermined;
  bool _initialized = false;
  bool _disposed = false;
  bool _isChecking = false;
  Timer? _periodicTimer;
  Timer? _bannerTimer;
  void Function(String? payload)? _tapRouter;

  HofNotificationService({
    this.storage,
    DeviceNotificationBridge? bridge,
    this.messagesRepository,
    this.liveRepository,
    this.announcementsRepository,
    this.postsRepository,
    DateTime Function()? nowProvider,
    bool? enablePeriodicTimer,
  })  : bridge = bridge ?? DeviceNotificationBridge(),
        _nowProvider = nowProvider ?? DateTime.now,
        enablePeriodicTimer = enablePeriodicTimer ??
            (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST'));

  List<AppNotification> get notifications => List.unmodifiable(_notifications);
  int get unreadCount => _notifications.where((n) => !n.isRead).length;
  AppNotification? get activeBanner => _activeBanner;
  OsNotificationPermissionStatus get permissionStatus => _permissionStatus;
  bool get osPermissionGranted =>
      _permissionStatus == OsNotificationPermissionStatus.granted;
  bool get isPermissionDeniedByOs =>
      _permissionStatus == OsNotificationPermissionStatus.denied;

  /// Returns the earliest upcoming 30-minute reminder matching active toggles.
  ScheduledReminder? get nextScheduledReminder {
    final nowUtc = _nowProvider().toUtc();
    final upcoming = computeReminders(from: _nowProvider())
        .where((r) => r.triggerAtUtc.isAfter(nowUtc))
        .toList()
      ..sort((a, b) => a.triggerAtUtc.compareTo(b.triggerAtUtc));
    return upcoming.isNotEmpty ? upcoming.first : null;
  }

  void attachTapRouter(void Function(String? payload) onRoute) {
    _tapRouter = onRoute;
    bridge.setTapHandler(onRoute);
  }

  Future<void> initialize() async {
    if (_initialized || _disposed) return;
    _initialized = true;

    _hydrateHistory();
    await _sanitizeLegacyFalseLiveAlertsIfNeeded();
    _permissionStatus = await bridge.getPermissionStatus();
    bridge.setTapHandler((payload) => _tapRouter?.call(payload));

    final initialPayload = await bridge.consumeInitialPayload();
    if (initialPayload != null && initialPayload.isNotEmpty) {
      _tapRouter?.call(initialPayload);
    }

    await syncSchedules();
    await checkForUpdates();

    if (enablePeriodicTimer && !_disposed) {
      _periodicTimer = Timer.periodic(
        const Duration(minutes: 3),
        (_) => checkForUpdates(),
      );
    }
  }

  /// Clears any false-positive pre-fix `liveNow` entries once on upgrade.
  Future<void> _sanitizeLegacyFalseLiveAlertsIfNeeded() async {
    final store = storage;
    if (store == null || store.hasNotifLiveFixV2Applied()) return;
    final hadFalseLive =
        _notifications.any((n) => n.type == AppNotificationType.liveNow);
    if (hadFalseLive) {
      _notifications.removeWhere((n) => n.type == AppNotificationType.liveNow);
      _persistHistory();
    }
    await store.clearLastLiveAlertKey();
    await store.setNotifLiveFixV2Applied(true);
  }

  void _hydrateHistory() {
    final raw = storage?.getNotificationsJson();
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final loaded = decoded
            .whereType<Map>()
            .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
            .where((n) => n.id.isNotEmpty && n.title.isNotEmpty)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        _notifications
          ..clear()
          ..addAll(loaded.take(_maxStoredNotifications));
      }
    } catch (_) {}
  }

  void _persistHistory() {
    if (storage == null) return;
    try {
      storage!.setNotificationsJson(
        jsonEncode(_notifications.map((n) => n.toJson()).toList()),
      );
    } catch (_) {}
  }

  /// Re-checks device permission status (e.g., when returning from Phone Settings).
  Future<void> refreshPermissionStatus() async {
    final next = await bridge.getPermissionStatus();
    if (next != _permissionStatus) {
      _permissionStatus = next;
      if (!_disposed) notifyListeners();
    }
  }

  /// Requests OS notification permission and re-syncs device reminders.
  Future<bool> requestPermissionAndSync() async {
    final granted = await bridge.requestPermission();
    _permissionStatus = granted
        ? OsNotificationPermissionStatus.granted
        : await bridge.getPermissionStatus();
    await syncSchedules();
    if (!_disposed) notifyListeners();
    return granted;
  }

  /// Opens the phone's OS notification settings page for this app.
  Future<bool> openPhoneNotificationSettings() async {
    final opened = await bridge.openNotificationSettings();
    await refreshPermissionStatus();
    return opened;
  }

  Future<void> onPreferencesChanged() async {
    if (_permissionStatus == OsNotificationPermissionStatus.notDetermined &&
        ((storage?.getNotifyLiveServices() ?? true) ||
            (storage?.getNotifyNewMessages() ?? true) ||
            (storage?.getNotifyCampMeeting() ?? true) ||
            (storage?.getNotifyBlogPosts() ?? false))) {
      final granted = await bridge.requestPermission();
      _permissionStatus = granted
          ? OsNotificationPermissionStatus.granted
          : await bridge.getPermissionStatus();
    }
    await syncSchedules();
    if (!_disposed) notifyListeners();
  }

  /// Builds 7 days of concrete WAT-anchored 30-minute advance reminders for
  /// Sunday Celebration (8:30 AM WAT), Wednesday Midweek (5:30 PM WAT), and
  /// active 40 Days of Transformation sessions (5:30 AM, 11:30 AM, 5:30 PM WAT).
  List<ScheduledReminder> computeReminders({
    DateTime? from,
    int days = 7,
  }) {
    final notifyServices = storage?.getNotifyLiveServices() ?? true;
    final notify40Dot = storage?.getNotifyCampMeeting() ?? true;
    if (!notifyServices && !notify40Dot) return const [];

    final baseUtc = (from ?? _nowProvider()).toUtc();
    final startDate = DateTime.utc(baseUtc.year, baseUtc.month, baseUtc.day);
    final fortyDotStart = DateTime.utc(2026, 11, 1);
    final fortyDotEnd = DateTime.utc(2026, 12, 10);

    final reminders = <ScheduledReminder>[];
    int nextId = _baseScheduledReminderId;

    void addReminder({
      required String key,
      required String title,
      required String body,
      required DateTime triggerAtUtc,
    }) {
      reminders.add(
        ScheduledReminder(
          id: nextId++,
          key: key,
          title: title,
          body: body,
          triggerAtUtc: triggerAtUtc,
          actionType: 'live',
        ),
      );
    }

    for (int offset = 0; offset <= days; offset++) {
      final day = startDate.add(Duration(days: offset));
      final dateStamp =
          '${day.year}${day.month.toString().padLeft(2, '0')}${day.day.toString().padLeft(2, '0')}';
      final is40DotDay =
          !day.isBefore(fortyDotStart) && !day.isAfter(fortyDotEnd);

      // Sunday Celebration Service (9:00 AM WAT -> reminder at 8:30 AM WAT = 07:30 UTC)
      if (notifyServices && day.weekday == DateTime.sunday) {
        addReminder(
          key: 'rem_sunday_$dateStamp',
          title: 'Sunday Service in 30 minutes',
          body:
              'Sunday Celebration Service starts at 9:00 AM (WAT). Tap to join live in video or audio-only.',
          triggerAtUtc: DateTime.utc(day.year, day.month, day.day, 7, 30),
        );
      }

      // 40 DOT Morning (6:00 AM WAT -> 5:30 AM WAT = 04:30 UTC)
      if (notify40Dot && is40DotDay) {
        addReminder(
          key: 'rem_40dot_morning_$dateStamp',
          title: '40 DOT Morning in 30 minutes',
          body:
              '40 Days of Transformation Morning session starts at 6:00 AM (WAT) at Faith Factory 2 & online.',
          triggerAtUtc: DateTime.utc(day.year, day.month, day.day, 4, 30),
        );
        // 40 DOT Afternoon (12:00 PM WAT -> 11:30 AM WAT = 10:30 UTC)
        addReminder(
          key: 'rem_40dot_afternoon_$dateStamp',
          title: '40 DOT Afternoon in 30 minutes',
          body:
              '40 Days of Transformation Afternoon session begins at 12:00 PM (WAT).',
          triggerAtUtc: DateTime.utc(day.year, day.month, day.day, 10, 30),
        );
      }

      // Evening slot (6:00 PM WAT -> 5:30 PM WAT = 16:30 UTC)
      final hasEvening40Dot = notify40Dot && is40DotDay;
      final hasMidweek = notifyServices && day.weekday == DateTime.wednesday;
      if (hasEvening40Dot && hasMidweek) {
        addReminder(
          key: 'rem_wednesday_40dot_$dateStamp',
          title: '40 DOT Evening & Midweek Service in 30 minutes',
          body:
              'Evening gathering begins at 6:00 PM (WAT). Watch live or listen audio-only.',
          triggerAtUtc: DateTime.utc(day.year, day.month, day.day, 16, 30),
        );
      } else if (hasEvening40Dot) {
        addReminder(
          key: 'rem_40dot_evening_$dateStamp',
          title: '40 DOT Evening in 30 minutes',
          body:
              '40 Days of Transformation Evening session begins at 6:00 PM (WAT). Join live or in person.',
          triggerAtUtc: DateTime.utc(day.year, day.month, day.day, 16, 30),
        );
      } else if (hasMidweek) {
        addReminder(
          key: 'rem_wednesday_$dateStamp',
          title: 'Midweek Service in 30 minutes',
          body:
              'Wednesday Midweek Service begins at 6:00 PM (WAT). Join live for the Word and prayer.',
          triggerAtUtc: DateTime.utc(day.year, day.month, day.day, 16, 30),
        );
      }
    }

    return reminders;
  }

  /// Syncs future 30-min reminders with iOS/Android OS schedulers and records
  /// any recently crossed reminders inside the in-app notification tray.
  Future<void> syncSchedules() async {
    final nowUtc = _nowProvider().toUtc();
    final all = computeReminders(from: nowUtc);
    final futureReminders = all
        .where((r) => r.triggerAtUtc.isAfter(nowUtc))
        .toList();

    await _reconcileDueReminders(all, nowUtc);
    await bridge.syncScheduledReminders(futureReminders);
  }

  Future<void> _reconcileDueReminders(
    List<ScheduledReminder> reminders,
    DateTime nowUtc,
  ) async {
    final recorded = (storage?.getRecordedReminderIds() ?? const []).toSet();
    final cutoff = nowUtc.subtract(const Duration(minutes: 45));
    bool addedAny = false;

    for (final rem in reminders) {
      if (rem.triggerAtUtc.isAfter(nowUtc) || rem.triggerAtUtc.isBefore(cutoff)) {
        continue;
      }
      if (recorded.contains(rem.key)) continue;

      await storage?.addRecordedReminderId(rem.key);
      recorded.add(rem.key);

      final isLiveForegroundEdge =
          nowUtc.difference(rem.triggerAtUtc) <= const Duration(minutes: 2);
      final notification = AppNotification(
        id: rem.key,
        type: AppNotificationType.serviceReminder,
        title: rem.title,
        body: rem.body,
        createdAt: rem.triggerAtUtc.toLocal(),
        actionType: rem.actionType,
        actionTarget: rem.actionTarget,
      );
      _insertInAppNotification(
        notification,
        showBanner: isLiveForegroundEdge,
        showOsPhoneAlert: false, // OS already handles scheduled time on phone.
      );
      addedAny = true;
    }

    if (addedAny && !_disposed) {
      notifyListeners();
    }
  }

  /// Checks repositories for live streams, newly posted messages, devotionals,
  /// and blog posts, surfacing both in-app and OS notifications for updates.
  Future<void> checkForUpdates({bool showOsNotifications = true}) async {
    if (_disposed || _isChecking) return;
    _isChecking = true;
    try {
      await _reconcileDueReminders(
        computeReminders(from: _nowProvider()),
        _nowProvider().toUtc(),
      );
      await _checkLiveStatus(showOsNotifications: showOsNotifications);
      await _checkLatestMessage(showOsNotifications: showOsNotifications);
      await _checkLatestAnnouncement(showOsNotifications: showOsNotifications);
      await _checkLatestBlogPost(showOsNotifications: showOsNotifications);
    } catch (e) {
      debugPrint('Notification check skipped: $e');
    } finally {
      _isChecking = false;
    }
  }

  Future<void> _checkLiveStatus({required bool showOsNotifications}) async {
    if (liveRepository == null || !(storage?.getNotifyLiveServices() ?? true)) {
      return;
    }
    try {
      final live = await liveRepository!.getLiveStatus();
      if (!live.isLive || _disposed) return;

      final now = _nowProvider();
      final key =
          'live_${live.youtubeVideoId ?? live.streamTitle}_${now.year}_${now.month}_${now.day}';
      if (storage?.getLastLiveAlertKey() == key) return;

      await storage?.setLastLiveAlertKey(key);
      await _emitNotification(
        AppNotification(
          id: key,
          type: AppNotificationType.liveNow,
          title: 'Live Service Is On Air',
          body: live.streamTitle,
          createdAt: now,
          actionType: 'live',
        ),
        showOsPhoneAlert: showOsNotifications,
      );
    } catch (_) {}
  }

  Future<void> _checkLatestMessage({required bool showOsNotifications}) async {
    if (messagesRepository == null || !(storage?.getNotifyNewMessages() ?? true)) {
      return;
    }
    try {
      final latest = await messagesRepository!.getLatestMessage();
      if (_disposed || latest.id.isEmpty) return;

      final previousId = storage?.getLastNotifiedMessageId();
      await storage?.setLastNotifiedMessageId(latest.id);
      if (previousId == null || previousId == latest.id) return;

      await _emitNotification(
        AppNotification(
          id: 'msg_${latest.id}',
          type: AppNotificationType.newMessage,
          title: 'New Message Posted',
          body: '${latest.title} • ${latest.speaker}',
          createdAt: _nowProvider(),
          actionType: 'message',
          actionTarget: latest.id,
        ),
        showOsPhoneAlert: showOsNotifications,
      );
    } catch (_) {}
  }

  Future<void> _checkLatestAnnouncement({
    required bool showOsNotifications,
  }) async {
    if (announcementsRepository == null ||
        !((storage?.getNotifyCampMeeting() ?? true) ||
            (storage?.getNotifyBlogPosts() ?? false))) {
      return;
    }
    try {
      final list = await announcementsRepository!.getActiveAnnouncements();
      if (_disposed || list.isEmpty) return;
      final top = list.first;
      if (top.id.isEmpty) return;

      final previousId = storage?.getLastNotifiedAnnouncementId();
      await storage?.setLastNotifiedAnnouncementId(top.id);
      if (previousId == null || previousId == top.id) return;

      await _emitNotification(
        AppNotification(
          id: 'ann_${top.id}',
          type: AppNotificationType.devotional,
          title: top.eyebrow ?? 'New Church Update',
          body: top.title,
          createdAt: _nowProvider(),
          actionType: top.actionType == AnnouncementActionType.devotional
              ? 'devotional'
              : 'announcement',
          actionTarget: top.id,
        ),
        showOsPhoneAlert: showOsNotifications,
      );
    } catch (_) {}
  }

  Future<void> _checkLatestBlogPost({required bool showOsNotifications}) async {
    if (postsRepository == null || !(storage?.getNotifyBlogPosts() ?? false)) {
      return;
    }
    try {
      final post = await postsRepository!.getLatestPost();
      if (_disposed || post.id.isEmpty) return;

      final previousId = storage?.getLastNotifiedPostId();
      await storage?.setLastNotifiedPostId(post.id);
      if (previousId == null || previousId == post.id) return;

      await _emitNotification(
        AppNotification(
          id: 'post_${post.id}',
          type: AppNotificationType.blogPost,
          title: 'New Devotional Article',
          body: post.title,
          createdAt: _nowProvider(),
          actionType: 'read',
          actionTarget: post.id,
        ),
        showOsPhoneAlert: showOsNotifications,
      );
    } catch (_) {}
  }

  Future<void> _emitNotification(
    AppNotification notification, {
    required bool showOsPhoneAlert,
  }) async {
    _insertInAppNotification(
      notification,
      showBanner: true,
      showOsPhoneAlert: showOsPhoneAlert,
    );
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _insertInAppNotification(
    AppNotification notification, {
    required bool showBanner,
    required bool showOsPhoneAlert,
  }) {
    if (_notifications.any((n) => n.id == notification.id)) return;
    _notifications.insert(0, notification);
    if (_notifications.length > _maxStoredNotifications) {
      _notifications.removeRange(_maxStoredNotifications, _notifications.length);
    }
    _persistHistory();

    if (showBanner) {
      _activeBanner = notification;
      _bannerTimer?.cancel();
      if (enablePeriodicTimer) {
        _bannerTimer = Timer(const Duration(seconds: 7), dismissBanner);
      }
    }

    if (showOsPhoneAlert) {
      final osId = notification.id.hashCode & 0x7fffffff;
      bridge.showNow(
        id: osId < 3000 ? osId + 3000 : osId,
        title: notification.title,
        body: notification.body,
        payload: '${notification.actionType}:${notification.actionTarget ?? ''}',
      );
    }
  }

  void dismissBanner() {
    _bannerTimer?.cancel();
    if (_activeBanner != null) {
      _activeBanner = null;
      if (!_disposed) notifyListeners();
    }
  }

  void markRead(String notificationId) {
    final idx = _notifications.indexWhere((n) => n.id == notificationId);
    if (idx == -1 || _notifications[idx].isRead) return;
    _notifications[idx] = _notifications[idx].copyWith(isRead: true);
    _persistHistory();
    if (!_disposed) notifyListeners();
  }

  void markAllRead() {
    bool changed = false;
    for (int i = 0; i < _notifications.length; i++) {
      if (!_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) {
      _persistHistory();
      if (!_disposed) notifyListeners();
    }
  }

  void removeNotification(String notificationId) {
    final before = _notifications.length;
    _notifications.removeWhere((n) => n.id == notificationId);
    if (_activeBanner?.id == notificationId) {
      _bannerTimer?.cancel();
      _activeBanner = null;
    }
    if (_notifications.length != before) {
      _persistHistory();
      if (!_disposed) notifyListeners();
    }
  }

  void clearAllNotifications() {
    if (_notifications.isEmpty && _activeBanner == null) return;
    _notifications.clear();
    _bannerTimer?.cancel();
    _activeBanner = null;
    _persistHistory();
    if (!_disposed) notifyListeners();
  }

  /// Summarizes active notification categories and OS alert status for settings UI.
  static String formatPreferencesSummary(
    LocalStorage? storage, {
    HofNotificationService? service,
  }) {
    final enabled = <String>[
      if (storage?.getNotifyLiveServices() ?? true) 'Live Services',
      if (storage?.getNotifyNewMessages() ?? true) 'Messages',
      if (storage?.getNotifyCampMeeting() ?? true) '40 DOT & Events',
      if (storage?.getNotifyBlogPosts() ?? false) 'Blog',
    ];
    final categoriesText =
        enabled.isEmpty ? 'All alerts paused' : enabled.join(', ');
    if (service == null) return categoriesText;
    final phoneStatus =
        service.osPermissionGranted ? 'Phone on' : 'Phone off';
    return '$phoneStatus • $categoriesText';
  }

  @override
  void dispose() {
    _disposed = true;
    _periodicTimer?.cancel();
    _bannerTimer?.cancel();
    super.dispose();
  }
}
