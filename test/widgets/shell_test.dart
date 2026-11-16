import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hofapp/core/models/message.dart';
import 'package:hofapp/core/services/notifications/device_notification_bridge.dart';
import 'package:hofapp/core/services/notifications/hof_notification_service.dart';
import 'package:hofapp/core/services/audio/player_controller.dart';
import 'package:hofapp/core/services/connectivity/connectivity_service.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/services/storage/local_storage.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/shell/app_shell.dart';
import 'package:hofapp/widgets/dialogs/external_link_sheet.dart';

void main() {
  group('Shell & Widget Tests', () {
    testWidgets('AppShell displays all 5 tabs and switches content', (tester) async {
      final playerController = PlayerController();
      final connectivityService = ConnectivityService();
      final downloadManager = DownloadManager();
      final messagesRepository = MockMessagesRepository();
      final postsRepository = MockPostsRepository();
      final announcementsRepository = MockAnnouncementsRepository();
      final liveRepository = MockLiveRepository();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: AppShell(
            playerController: playerController,
            connectivityService: connectivityService,
            downloadManager: downloadManager,
            messagesRepository: messagesRepository,
            postsRepository: postsRepository,
            announcementsRepository: announcementsRepository,
            liveRepository: liveRepository,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify all 5 tab labels are visible
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Messages'), findsOneWidget);
      expect(find.text('Read'), findsOneWidget);
      expect(find.text('Connect'), findsOneWidget);
      expect(find.text('More'), findsOneWidget);

      // Verify Home content is initially rendered
      expect(find.text('Heritage of Faith Church'), findsOneWidget);

      // Tap Messages tab
      await tester.tap(find.text('Messages'));
      await tester.pumpAndSettle();
      expect(find.text('RECENT SERIES'), findsOneWidget);

      // Tap Read tab
      await tester.tap(find.text('Read'));
      await tester.pumpAndSettle();
      expect(find.text('FEATURED ARTICLE'), findsOneWidget);

      // Tap Connect tab
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      expect(find.text('Faith Factories, Events & Testimonies'), findsOneWidget);

      // Tap More tab
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('MINISTRY & GIVING'), findsOneWidget);

      playerController.dispose();
      connectivityService.dispose();
      downloadManager.dispose();
    });

    testWidgets('PersistentMiniPlayer appears and controls playback', (tester) async {
      final playerController = PlayerController();
      final connectivityService = ConnectivityService();
      final downloadManager = DownloadManager();
      final messagesRepository = MockMessagesRepository();
      final postsRepository = MockPostsRepository();
      final announcementsRepository = MockAnnouncementsRepository();
      final liveRepository = MockLiveRepository();

      final testMessage = Message(
        id: 'msg_sonship_1',
        title: 'Spirit of Sonship — Part 1',
        speaker: 'Pastor Wale',
        date: DateTime.now(),
        seriesId: 'series_sonship',
        partNumber: 1,
        scriptureRef: 'Romans 8:14',
        scriptureTranslation: 'NKJV',
        duration: const Duration(minutes: 50),
        youtubeVideoId: 'video_1',
        audioUrl: 'https://example.com/audio.mp3',
        standardAudioSizeBytes: 24 * 1024 * 1024,
        highAudioSizeBytes: 48 * 1024 * 1024,
        thumbnailUrl: '',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: AppShell(
            playerController: playerController,
            connectivityService: connectivityService,
            downloadManager: downloadManager,
            messagesRepository: messagesRepository,
            postsRepository: postsRepository,
            announcementsRepository: announcementsRepository,
            liveRepository: liveRepository,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 1000));

      // Initially no mini-player since no media is loaded
      expect(find.text('Spirit of Sonship — Part 1'), findsNothing);

      // Load media
      playerController.playMessage(testMessage);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Mini player is now visible with title and speaker
      expect(find.text('Spirit of Sonship — Part 1'), findsOneWidget);
      expect(find.text('Pastor Wale'), findsOneWidget);

      // Pause via mini-player
      expect(playerController.isPlaying, isTrue);
      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(playerController.isPlaying, isFalse);

      playerController.dispose();
      connectivityService.dispose();
      downloadManager.dispose();
    });

    testWidgets('ExternalLinkSheet displays domain and action buttons', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  ExternalLinkSheet.show(
                    context,
                    url: 'https://hofng.org/giving',
                    destinationName: 'HOF Online Giving',
                  );
                },
                child: const Text('Open Link'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Link'));
      await tester.pumpAndSettle();

      expect(find.text('Opens in your browser'), findsOneWidget);
      expect(find.textContaining('hofng.org'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      // Tap Cancel closes sheet
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Opens in your browser'), findsNothing);
    });

    testWidgets('AppBar bell opens NotificationSettingsSheet and persists preference changes', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorage(prefs);

      final playerController = PlayerController(storage: storage);
      final connectivityService = ConnectivityService();
      final downloadManager = DownloadManager(storage: storage);
      final messagesRepository = MockMessagesRepository();
      final postsRepository = MockPostsRepository();
      final announcementsRepository = MockAnnouncementsRepository();
      final liveRepository = MockLiveRepository();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: AppShell(
            playerController: playerController,
            connectivityService: connectivityService,
            downloadManager: downloadManager,
            messagesRepository: messagesRepository,
            postsRepository: postsRepository,
            announcementsRepository: announcementsRepository,
            liveRepository: liveRepository,
            storage: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();

      expect(find.text('Notification Preferences'), findsOneWidget);
      expect(storage.getNotifyBlogPosts(), isFalse);
      expect(storage.getNotifyLiveServices(), isTrue);

      await tester.tap(find.text('Devotional Blog Articles'));
      await tester.pumpAndSettle();
      expect(storage.getNotifyBlogPosts(), isTrue);

      await tester.tap(find.text('Live Services'));
      await tester.pumpAndSettle();
      expect(storage.getNotifyLiveServices(), isFalse);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Notification Preferences'), findsNothing);

      playerController.dispose();
      connectivityService.dispose();
      downloadManager.dispose();
    });

    testWidgets(
      'Notification bell badge, inbox list, active banner, and zero 320px/130% overflow',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = LocalStorage(prefs);

        final playerController = PlayerController(storage: storage);
        final connectivityService = ConnectivityService();
        final downloadManager = DownloadManager(storage: storage);
        final messagesRepo = _MutableTestMessagesRepo();
        final postsRepo = MockPostsRepository();
        final announcementsRepo = MockAnnouncementsRepository();
        final liveRepo = MockLiveRepository();
        final bridge = _RecordingNotificationBridge();

        final notificationService = HofNotificationService(
          storage: storage,
          bridge: bridge,
          messagesRepository: messagesRepo,
          liveRepository: liveRepo,
          announcementsRepository: announcementsRepo,
          postsRepository: postsRepo,
          nowProvider: () => DateTime.utc(2026, 11, 16, 14, 0),
          enablePeriodicTimer: false,
        );

        await tester.runAsync(() async {
          await notificationService.initialize();
          // Post a brand new message
          messagesRepo.latest = Message(
            id: 'msg_fresh_999',
            title: 'Walking In Divine Persuasion',
            speaker: 'Rev. Peter Alabi',
            date: DateTime(2026, 11, 16),
            seriesId: 'series_sonship',
            partNumber: 2,
            scriptureRef: 'Romans 4:21',
            scriptureTranslation: 'KJV',
            duration: const Duration(minutes: 42),
            youtubeVideoId: 'vid_999',
            audioUrl: 'https://example.com/fresh.mp3',
            standardAudioSizeBytes: 12000000,
            highAudioSizeBytes: 24000000,
            thumbnailUrl: '',
          );
          await notificationService.checkForUpdates();
        });
        expect(bridge.osShownCount, 1);

        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: AppShell(
                playerController: playerController,
                connectivityService: connectivityService,
                downloadManager: downloadManager,
                messagesRepository: messagesRepo,
                postsRepository: postsRepo,
                announcementsRepository: announcementsRepo,
                liveRepository: liveRepo,
                storage: storage,
                notificationService: notificationService,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Active banner + unread badge on Bell render with zero overflow
        expect(find.text('New Message Posted'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);

        // Dismiss banner cleanly
        await tester.tap(find.byTooltip('Dismiss notification'));
        await tester.pumpAndSettle();
        expect(find.text('New Message Posted'), findsNothing);
        // Unread badge remains until opened or marked read
        expect(find.text('1'), findsOneWidget);

        // Tap Bell -> Notification inbox renders ask-permission prompt, notification item & preferences at 320px/1.3x
        await tester.tap(find.byTooltip('Notifications'));
        await tester.pumpAndSettle();
        expect(find.text('Notifications'), findsOneWidget);
        expect(
          find.text('RECEIVE NOTIFICATIONS?'),
          findsOneWidget,
        );
        expect(find.text('Allow'), findsOneWidget);

        // Tap Allow -> transitions to denied -> Phone Settings, then opens settings to enable Phone on
        await tester.tap(find.text('Allow'));
        await tester.pumpAndSettle();
        expect(find.text('Phone Settings'), findsOneWidget);

        await tester.tap(find.text('Phone Settings'));
        await tester.pumpAndSettle();
        expect(bridge.openSettingsCalls, 1);
        expect(find.text('Phone on'), findsOneWidget);

        expect(find.text('New Message Posted'), findsOneWidget);
        expect(find.text('Mark all read'), findsOneWidget);
        expect(find.text('Notification Preferences'), findsOneWidget);

        // Mark all read clears unread count badge
        await tester.tap(find.text('Mark all read'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(find.text('1'), findsNothing);

        notificationService.dispose();
        playerController.dispose();
        connectivityService.dispose();
        downloadManager.dispose();
      },
    );
  });
}

class _MutableTestMessagesRepo extends MockMessagesRepository {
  Message? latest;

  @override
  Future<Message> getLatestMessage() async {
    return latest ?? await super.getLatestMessage();
  }
}

class _RecordingNotificationBridge extends DeviceNotificationBridge {
  int osShownCount = 0;
  int openSettingsCalls = 0;
  OsNotificationPermissionStatus status =
      OsNotificationPermissionStatus.notDetermined;

  @override
  Future<OsNotificationPermissionStatus> getPermissionStatus() async => status;

  @override
  Future<bool> hasPermission() async =>
      status == OsNotificationPermissionStatus.granted;

  @override
  Future<bool> requestPermission() async {
    status = OsNotificationPermissionStatus.denied;
    return false;
  }

  @override
  Future<bool> openNotificationSettings() async {
    openSettingsCalls++;
    status = OsNotificationPermissionStatus.granted;
    return true;
  }

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    osShownCount++;
  }

  @override
  Future<void> syncScheduledReminders(reminders) async {}
}

