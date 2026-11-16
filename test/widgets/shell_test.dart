import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hofapp/core/models/message.dart';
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
  });
}

