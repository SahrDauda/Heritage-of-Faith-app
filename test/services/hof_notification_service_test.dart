import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/models/announcement.dart';
import 'package:hofapp/core/models/app_notification.dart';
import 'package:hofapp/core/models/live_status.dart';
import 'package:hofapp/core/models/message.dart';
import 'package:hofapp/core/models/post.dart';
import 'package:hofapp/core/services/api/dio_client.dart';
import 'package:hofapp/core/services/notifications/device_notification_bridge.dart';
import 'package:hofapp/core/services/notifications/hof_notification_service.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/services/repositories/real_live_repository.dart';
import 'package:hofapp/core/services/storage/local_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ShownCall {
  final int id;
  final String title;
  final String body;
  final String? payload;

  const _ShownCall({
    required this.id,
    required this.title,
    required this.body,
    required this.payload,
  });
}

class _FakeNotificationBridge extends DeviceNotificationBridge {
  OsNotificationPermissionStatus status =
      OsNotificationPermissionStatus.notDetermined;
  bool grantOnRequest = true;
  int requestCalls = 0;
  int openSettingsCalls = 0;
  final List<_ShownCall> shown = [];
  List<dynamic> lastSyncedReminders = [];
  String? initialPayload;
  void Function(String? payload)? registeredTapHandler;

  @override
  Future<bool> hasPermission() async =>
      status == OsNotificationPermissionStatus.granted;

  @override
  Future<OsNotificationPermissionStatus> getPermissionStatus() async => status;

  @override
  Future<bool> openNotificationSettings() async {
    openSettingsCalls++;
    status = OsNotificationPermissionStatus.granted;
    return true;
  }

  @override
  Future<bool> requestPermission() async {
    requestCalls++;
    if (grantOnRequest) {
      status = OsNotificationPermissionStatus.granted;
      return true;
    }
    status = OsNotificationPermissionStatus.denied;
    return false;
  }

  @override
  Future<String?> consumeInitialPayload() async {
    final p = initialPayload;
    initialPayload = null;
    return p;
  }

  @override
  void setTapHandler(void Function(String? payload) onTap) {
    registeredTapHandler = onTap;
  }

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    shown.add(_ShownCall(id: id, title: title, body: body, payload: payload));
  }

  @override
  Future<void> syncScheduledReminders(reminders) async {
    lastSyncedReminders = List.from(reminders);
  }
}

class _MutableMessagesRepo extends MockMessagesRepository {
  Message current;
  _MutableMessagesRepo(this.current);

  @override
  Future<Message> getLatestMessage() async => current;

  @override
  Future<List<Message>> getMessages({
    String? category,
    String? seriesId,
    int? year,
    String? speaker,
  }) async =>
      [current];
}

class _MutableLiveRepo extends MockLiveRepository {
  LiveStatus status;
  _MutableLiveRepo(this.status);

  @override
  Future<LiveStatus> getLiveStatus() async => status;
}

class _MutableAnnouncementsRepo extends MockAnnouncementsRepository {
  List<Announcement> announcements;
  _MutableAnnouncementsRepo(this.announcements);

  @override
  Future<List<Announcement>> getActiveAnnouncements() async => announcements;
}

class _MutablePostsRepo extends MockPostsRepository {
  Post latest;
  _MutablePostsRepo(this.latest);

  @override
  Future<Post> getLatestPost() async => latest;
}

Message _makeMessage({
  required String id,
  required String title,
  String speaker = 'Rev. Peter Alabi',
}) {
  return Message(
    id: id,
    title: title,
    speaker: speaker,
    date: DateTime(2026, 11, 16),
    seriesId: 'series_test',
    partNumber: 1,
    scriptureRef: 'Romans 8:14',
    scriptureTranslation: 'NKJV',
    duration: const Duration(minutes: 40),
    youtubeVideoId: 'vid_$id',
    audioUrl: 'https://example.com/$id.mp3',
    standardAudioSizeBytes: 12000000,
    highAudioSizeBytes: 24000000,
    thumbnailUrl: '',
  );
}

Post _makePost({required String id, required String title}) {
  return Post(
    id: id,
    title: title,
    slug: id,
    excerpt: 'Study',
    author: 'HOF Editorial',
    date: DateTime(2026, 11, 16),
    readingTimeMinutes: 4,
    categories: const ['Faith'],
    contentHtml: '<p>Word</p>',
    featuredImageUrl: '',
  );
}

void main() {
  group('HofNotificationService Tests', () {
    late LocalStorage storage;
    late _FakeNotificationBridge bridge;
    late _MutableMessagesRepo messagesRepo;
    late _MutableLiveRepo liveRepo;
    late _MutableAnnouncementsRepo announcementsRepo;
    late _MutablePostsRepo postsRepo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      storage = LocalStorage(prefs);
      bridge = _FakeNotificationBridge();
      messagesRepo = _MutableMessagesRepo(
        _makeMessage(id: 'msg_1', title: 'First Message'),
      );
      liveRepo = _MutableLiveRepo(
        const LiveStatus(state: LiveState.offline, streamTitle: 'Offline'),
      );
      announcementsRepo = _MutableAnnouncementsRepo([
        Announcement(
          id: 'ann_1',
          title: 'Day 16 — Fully Persuaded',
          body: 'Devotional body',
          actionType: AnnouncementActionType.devotional,
          eyebrow: '40 DOT • DAY 16',
          date: DateTime(2026, 11, 16),
        ),
      ]);
      postsRepo = _MutablePostsRepo(_makePost(id: 'post_1', title: 'Article 1'));
    });

    test(
      'computeReminders schedules Sunday, Wednesday, and 40 DOT 30-min WAT alerts and stops 40 DOT after Dec 10',
      () {
        final service = HofNotificationService(
          storage: storage,
          bridge: bridge,
          nowProvider: () => DateTime.utc(2026, 11, 15, 3, 0),
          enablePeriodicTimer: false,
        );

        final during40Dot = service.computeReminders(
          from: DateTime.utc(2026, 11, 15, 3, 0),
          days: 4,
        );
        final keys = during40Dot.map((r) => r.key).toList();
        expect(keys, contains('rem_sunday_20261115'));
        expect(keys, contains('rem_40dot_morning_20261115'));
        expect(keys, contains('rem_40dot_afternoon_20261115'));
        expect(keys, contains('rem_40dot_evening_20261115'));
        expect(keys, contains('rem_wednesday_40dot_20261118'));

        final sunday = during40Dot.firstWhere(
          (r) => r.key == 'rem_sunday_20261115',
        );
        // 8:30 AM WAT == 07:30 UTC
        expect(sunday.triggerAtUtc, DateTime.utc(2026, 11, 15, 7, 30));

        final wed = during40Dot.firstWhere(
          (r) => r.key == 'rem_wednesday_40dot_20261118',
        );
        // 5:30 PM WAT == 16:30 UTC
        expect(wed.triggerAtUtc, DateTime.utc(2026, 11, 18, 16, 30));

        final after40Dot = service.computeReminders(
          from: DateTime.utc(2026, 12, 11, 0, 0),
          days: 6,
        );
        final afterKeys = after40Dot.map((r) => r.key).toList();
        expect(afterKeys.any((k) => k.contains('40dot')), isFalse);
        expect(afterKeys, contains('rem_sunday_20261213'));
        expect(afterKeys, contains('rem_wednesday_20261216'));

        service.dispose();
      },
    );

    test(
      'syncSchedules records due 30-min reminders into in-app tray once and syncs future schedules to bridge',
      () async {
        // 10 mins after 40 DOT Morning (04:30 UTC = 5:30 AM WAT)
        final now = DateTime.utc(2026, 11, 16, 4, 40);
        final service = HofNotificationService(
          storage: storage,
          bridge: bridge,
          nowProvider: () => now,
          enablePeriodicTimer: false,
        );

        await service.syncSchedules();
        expect(
          service.notifications.any((n) => n.id == 'rem_40dot_morning_20261116'),
          isTrue,
        );
        expect(
          bridge.lastSyncedReminders
              .every((r) => r.triggerAtUtc.isAfter(now)),
          isTrue,
        );

        final countBefore = service.notifications.length;
        await service.syncSchedules();
        expect(service.notifications.length, countBefore);
        service.dispose();
      },
    );

    test(
      'checkForUpdates emits both in-app and OS phone alerts when a new message or live stream or devotional arrives',
      () async {
        // 14:00 UTC (3:00 PM WAT) sits outside any 30-min reminder window.
        var now = DateTime.utc(2026, 11, 16, 14, 0);
        final service = HofNotificationService(
          storage: storage,
          bridge: bridge,
          messagesRepository: messagesRepo,
          liveRepository: liveRepo,
          announcementsRepository: announcementsRepo,
          postsRepository: postsRepo,
          nowProvider: () => now,
          enablePeriodicTimer: false,
        );

        await service.initialize();
        // Initial baseline seeds without noisy backfill notifications
        expect(service.unreadCount, 0);
        expect(bridge.shown, isEmpty);

        // New sermon posted
        messagesRepo.current = _makeMessage(
          id: 'msg_2',
          title: 'The Lordship of the Word',
        );
        await service.checkForUpdates();

        expect(service.unreadCount, 1);
        expect(service.activeBanner?.title, 'New Message Posted');
        expect(
          service.activeBanner?.body,
          'The Lordship of the Word • Rev. Peter Alabi',
        );
        expect(bridge.shown.length, 1);
        expect(bridge.shown.first.title, 'New Message Posted');
        expect(bridge.shown.first.payload, 'message:msg_2');

        // Live broadcast goes on air
        liveRepo.status = const LiveStatus(
          state: LiveState.liveNow,
          streamTitle: 'Midweek Transformation Service',
          youtubeVideoId: 'live_xyz',
        );
        await service.checkForUpdates();

        expect(service.unreadCount, 2);
        expect(bridge.shown.length, 2);
        expect(bridge.shown.last.title, 'Live Service Is On Air');
        expect(bridge.shown.last.payload, 'live:');

        // Dismiss banner keeps notification in bell tray until marked read
        service.dismissBanner();
        expect(service.activeBanner, isNull);
        expect(service.unreadCount, 2);

        service.markAllRead();
        expect(service.unreadCount, 0);

        // Persistence restores history in fresh instance
        final restored = HofNotificationService(
          storage: storage,
          bridge: bridge,
          nowProvider: () => now,
          enablePeriodicTimer: false,
        );
        await restored.initialize();
        expect(restored.notifications.length, 2);
        expect(restored.unreadCount, 0);

        service.dispose();
        restored.dispose();
      },
    );

    test(
      'preference toggles suppress disabled categories and route initial cold-start payload',
      () async {
        await storage.setNotifyLiveServices(false);
        await storage.setNotifyCampMeeting(false);
        await storage.setNotifyNewMessages(false);

        bridge.initialPayload = 'message:msg_1';
        String? routed;

        final service = HofNotificationService(
          storage: storage,
          bridge: bridge,
          messagesRepository: messagesRepo,
          nowProvider: () => DateTime.utc(2026, 11, 15, 6, 0),
          enablePeriodicTimer: false,
        );
        service.attachTapRouter((payload) => routed = payload);

        await service.initialize();
        expect(routed, 'message:msg_1');
        expect(service.computeReminders(), isEmpty);

        messagesRepo.current = _makeMessage(
          id: 'msg_99',
          title: 'Muted Message',
        );
        await service.checkForUpdates();
        expect(bridge.shown, isEmpty);
        expect(service.notifications, isEmpty);

        final granted = await service.requestPermissionAndSync();
        expect(granted, isTrue);
        expect(bridge.requestCalls, 1);
        expect(service.osPermissionGranted, isTrue);

        service.dispose();
      },
    );

    test(
      'openPhoneNotificationSettings opens device settings and refreshes denied -> granted status',
      () async {
        bridge.grantOnRequest = false;
        final service = HofNotificationService(
          storage: storage,
          bridge: bridge,
          nowProvider: () => DateTime.utc(2026, 11, 16, 14, 0),
          enablePeriodicTimer: false,
        );

        await service.initialize();
        expect(
          service.permissionStatus,
          OsNotificationPermissionStatus.notDetermined,
        );

        final granted = await service.requestPermissionAndSync();
        expect(granted, isFalse);
        expect(service.isPermissionDeniedByOs, isTrue);

        final opened = await service.openPhoneNotificationSettings();
        expect(opened, isTrue);
        expect(bridge.openSettingsCalls, 1);
        expect(service.osPermissionGranted, isTrue);

        service.dispose();
      },
    );

    test(
      'removeNotification, clearAllNotifications, and formatPreferencesSummary work correctly',
      () async {
        final service = HofNotificationService(
          storage: storage,
          bridge: bridge,
          messagesRepository: messagesRepo,
          nowProvider: () => DateTime.utc(2026, 11, 15, 7, 35),
          enablePeriodicTimer: false,
        );

        await service.initialize();
        expect(service.notifications.length, greaterThanOrEqualTo(1));

        final firstId = service.notifications.first.id;
        service.removeNotification(firstId);
        expect(service.notifications.any((n) => n.id == firstId), isFalse);

        service.clearAllNotifications();
        expect(service.notifications, isEmpty);
        expect(storage.getNotificationsJson(), '[]');

        await storage.setNotifyBlogPosts(true);
        await storage.setNotifyCampMeeting(false);
        final summary = HofNotificationService.formatPreferencesSummary(
          storage,
          service: service,
        );
        expect(summary, contains('Live Services'));
        expect(summary, contains('Messages'));
        expect(summary, contains('Blog'));
        expect(summary, isNot(contains('40 DOT & Events')));

        service.dispose();
      },
    );

    test(
      'RealLiveRepository ignores upcoming YouTube streams and pre-fix false live alerts are sanitized once',
      () async {
        // 1. Scheduled upcoming stream with `"status":"LIVE"` sidebar artifact must NOT count as live
        final upcomingClient = _FakeLiveDioClient(
          mixlrResponse: {'is_live': false, 'broadcast_ids': []},
          youtubeLiveHtml:
              '<html>"status":"LIVE_STREAM_OFFLINE" "isUpcoming":true "status":"LIVE"</html>',
          youtubeRssXml:
              '<feed><title>HoFChurchGlobal</title><entry><yt:videoId>futureVid11</yt:videoId><title>HOFCHURCHGLOBAL | DAY 16 EVENING - 40 DOT</title></entry></feed>',
        );
        final realRepo = RealLiveRepository(client: upcomingClient);
        final upcomingStatus = await realRepo.getLiveStatus();
        expect(upcomingStatus.isLive, isFalse);

        // 2. Mixlr-only live broadcast must NOT leak an upcoming RSS video title/ID
        final mixlrOnlyClient = _FakeLiveDioClient(
          mixlrResponse: {
            'is_live': true,
            'broadcast_ids': ['12345'],
            'current_broadcast': {'title': 'Prayer & Worship Live'},
          },
          youtubeLiveHtml: '<html>"status":"LIVE_STREAM_OFFLINE" "isUpcoming":true</html>',
          youtubeRssXml:
              '<feed><title>HoFChurchGlobal</title><entry><yt:videoId>futureVid11</yt:videoId><title>DAY 16 EVENING - 40 DOT</title></entry></feed>',
        );
        final mixlrStatus =
            await RealLiveRepository(client: mixlrOnlyClient).getLiveStatus();
        expect(mixlrStatus.isLive, isTrue);
        expect(mixlrStatus.streamTitle, 'Prayer & Worship Live');
        expect(mixlrStatus.youtubeVideoId, isNull);

        // 3. Genuine YouTube on-air broadcast (`"isLiveNow":true` without upcoming/offline) returns liveNow
        final activeYoutubeClient = _FakeLiveDioClient(
          mixlrResponse: {'is_live': false},
          youtubeLiveHtml:
              '<html><head><link rel="canonical" href="https://www.youtube.com/watch?v=liveVid1234"><meta name="title" content="HOFCHURCHGLOBAL | Midweek Service Live"></head><body>"isLiveNow":true "status":"LIVE"</body></html>',
          youtubeRssXml: '',
        );
        final activeYtStatus =
            await RealLiveRepository(client: activeYoutubeClient).getLiveStatus();
        expect(activeYtStatus.isLive, isTrue);
        expect(activeYtStatus.youtubeVideoId, 'liveVid1234');
        expect(activeYtStatus.streamTitle, 'Midweek Service Live');

        // 4. Pre-fix bogus liveNow stored in LocalStorage gets sanitized once on initialize
        await storage.setNotificationsJson(
          jsonEncode([
            AppNotification(
              id: 'live_old_false',
              type: AppNotificationType.liveNow,
              title: 'Live Service Is On Air',
              body: 'DAY 16 EVENING - 40 DOT',
              createdAt: DateTime.utc(2026, 11, 16, 10, 56),
              actionType: 'live',
            ).toJson(),
          ]),
        );
        await storage.setLastLiveAlertKey('live_old_false');

        final sanitizedService = HofNotificationService(
          storage: storage,
          bridge: bridge,
          liveRepository: realRepo,
          nowProvider: () => DateTime.utc(2026, 11, 16, 15, 0),
          enablePeriodicTimer: false,
        );
        await sanitizedService.initialize();
        expect(
          sanitizedService.notifications
              .any((n) => n.id == 'live_old_false'),
          isFalse,
        );
        expect(storage.hasNotifLiveFixV2Applied(), isTrue);
        sanitizedService.dispose();
      },
    );
  });
}

class _FakeLiveDioClient extends DioClient {
  final Map<String, dynamic> mixlrResponse;
  final String youtubeLiveHtml;
  final String youtubeRssXml;

  _FakeLiveDioClient({
    required this.mixlrResponse,
    required this.youtubeLiveHtml,
    required this.youtubeRssXml,
  });

  @override
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    if (path.contains('api.mixlr.com')) return mixlrResponse;
    if (path.contains('/live')) return youtubeLiveHtml;
    if (path.contains('feeds/videos.xml')) return youtubeRssXml;
    return null;
  }
}
