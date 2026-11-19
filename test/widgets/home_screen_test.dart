import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/models/announcement.dart';
import 'package:hofapp/core/models/live_status.dart';
import 'package:hofapp/core/services/audio/player_controller.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/repositories/announcements_repository.dart';
import 'package:hofapp/core/services/repositories/mock/mock_data_seed.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/services/repositories/remote_announcements_repository.dart';
import 'package:hofapp/core/services/storage/local_storage.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/home/home_screen.dart';
import 'package:hofapp/screens/messages/series_detail_screen.dart';
import 'package:hofapp/screens/read/devotional_reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CustomLiveRepository extends MockLiveRepository {
  final LiveStatus status;
  _CustomLiveRepository(this.status);

  @override
  Future<LiveStatus> getLiveStatus() async => status;
}

class _CustomAnnouncementsRepository implements AnnouncementsRepository {
  final List<Announcement> items;
  _CustomAnnouncementsRepository(this.items);

  @override
  Future<List<Announcement>> getActiveAnnouncements() async => items;
}

void main() {
  group('HomeScreen Tests', () {
    testWidgets('HomeScreen renders all sections in Normal state', (tester) async {
      final messagesRepository = MockMessagesRepository();
      final postsRepository = MockPostsRepository();
      final announcementsRepository = MockAnnouncementsRepository();
      final liveRepository = _CustomLiveRepository(const LiveStatus(state: LiveState.offline));
      final playerController = PlayerController();
      final downloadManager = DownloadManager();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: HomeScreen(
            messagesRepository: messagesRepository,
            postsRepository: postsRepository,
            announcementsRepository: announcementsRepository,
            liveRepository: liveRepository,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );

      await tester.pumpAndSettle();

      // 1. Greeting
      expect(find.text('Grace and Peace.'), findsOneWidget);
      expect(find.text('Heritage of Faith Church'), findsOneWidget);

      // 2. Hero latest message
      expect(find.text('LATEST MESSAGE'), findsOneWidget);
      expect(find.text('Spirit of Sonship — Part 4'), findsAtLeastNWidgets(1));
      expect(find.text('Listen Audio'), findsOneWidget);

      // 3. Continue listening
      expect(find.text('CONTINUE LISTENING'), findsOneWidget);

      // 4. Dynamic Church Spotlight / Announcements Card
      expect(find.text('1 / 4'), findsOneWidget);
      expect(find.byTooltip('Next notice'), findsOneWidget);

      // 5. Recent Series shelf
      expect(find.text('RECENT TEACHING SERIES'), findsOneWidget);
      expect(find.text('See All'), findsOneWidget);

      // 6. Editorial blog preview
      expect(find.text('FROM THE BLOG'), findsOneWidget);
      expect(find.textContaining('Fear No Evil'), findsOneWidget);

      // 7. Give row
      expect(find.text('Give'), findsOneWidget);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('Tapping Give opens ExternalLinkSheet', (tester) async {
      final messagesRepository = MockMessagesRepository();
      final postsRepository = MockPostsRepository();
      final announcementsRepository = MockAnnouncementsRepository();
      final liveRepository = _CustomLiveRepository(const LiveStatus(state: LiveState.offline));
      final playerController = PlayerController();
      final downloadManager = DownloadManager();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: HomeScreen(
            messagesRepository: messagesRepository,
            postsRepository: postsRepository,
            announcementsRepository: announcementsRepository,
            liveRepository: liveRepository,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Give'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Give'));
      await tester.pumpAndSettle();

      expect(find.text('Opens in your browser'), findsOneWidget);
      expect(find.textContaining('hofng.org'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);

      playerController.dispose();
      downloadManager.dispose();
    });

    // [Tapping Know Jesus test removed as Know Jesus was commented out per user request]

    testWidgets('HomeScreen renders LIVE NOW banner when stream is live', (tester) async {
      final messagesRepository = MockMessagesRepository();
      final postsRepository = MockPostsRepository();
      final announcementsRepository = MockAnnouncementsRepository();
      final liveRepository = _CustomLiveRepository(
        const LiveStatus(
          state: LiveState.liveNow,
          streamTitle: 'Sunday Celebration Service Live',
          streamDescription: 'Streaming live from Ikeja Mega Factory',
          youtubeVideoId: 'live_id',
        ),
      );
      final playerController = PlayerController();
      final downloadManager = DownloadManager();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: HomeScreen(
            messagesRepository: messagesRepository,
            postsRepository: postsRepository,
            announcementsRepository: announcementsRepository,
            liveRepository: liveRepository,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.textContaining('LIVE NOW'), findsWidgets);
      expect(find.text('Sunday Celebration Service Live'), findsOneWidget);
      expect(find.byTooltip('Switch to Audio'), findsOneWidget);
      expect(find.byTooltip('Full Screen'), findsOneWidget);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('Tapping Play on Latest Message starts in-card VidMate player', (tester) async {
      final messagesRepository = MockMessagesRepository();
      final postsRepository = MockPostsRepository();
      final announcementsRepository = MockAnnouncementsRepository();
      final liveRepository = _CustomLiveRepository(const LiveStatus(state: LiveState.offline));
      final playerController = PlayerController();
      final downloadManager = DownloadManager();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: HomeScreen(
            messagesRepository: messagesRepository,
            postsRepository: postsRepository,
            announcementsRepository: announcementsRepository,
            liveRepository: liveRepository,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Play Message'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byTooltip('Pause'), findsOneWidget);
      expect(find.byTooltip('Switch to Audio'), findsOneWidget);
      expect(find.text('1x'), findsOneWidget);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('Changing isTabActive to false pauses inline Home player', (tester) async {
      final messagesRepository = MockMessagesRepository();
      final postsRepository = MockPostsRepository();
      final announcementsRepository = MockAnnouncementsRepository();
      final liveRepository = _CustomLiveRepository(const LiveStatus(state: LiveState.offline));
      final playerController = PlayerController();
      final downloadManager = DownloadManager();
      final isTabActive = ValueNotifier<bool>(true);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ValueListenableBuilder<bool>(
            valueListenable: isTabActive,
            builder: (context, active, _) => HomeScreen(
              messagesRepository: messagesRepository,
              postsRepository: postsRepository,
              announcementsRepository: announcementsRepository,
              liveRepository: liveRepository,
              playerController: playerController,
              downloadManager: downloadManager,
              isTabActive: active,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Play Message'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byTooltip('Pause'), findsOneWidget);

      // Switching away from Home tab should stop active inline Hero playback
      isTabActive.value = false;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byTooltip('Pause'), findsNothing);
      expect(find.byTooltip('Play'), findsOneWidget);

      isTabActive.dispose();
      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('Starting another message in PlayerController pauses inline Home player', (tester) async {
      final messagesRepository = MockMessagesRepository();
      final postsRepository = MockPostsRepository();
      final announcementsRepository = MockAnnouncementsRepository();
      final liveRepository = _CustomLiveRepository(const LiveStatus(state: LiveState.offline));
      final playerController = PlayerController();
      final downloadManager = DownloadManager();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: HomeScreen(
            messagesRepository: messagesRepository,
            postsRepository: postsRepository,
            announcementsRepository: announcementsRepository,
            liveRepository: liveRepository,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Play Message'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byTooltip('Pause'), findsOneWidget);

      final otherMessage = MockDataSeed.messagesList.firstWhere(
        (m) => m.id != MockDataSeed.messagesList.first.id,
      );
      playerController.playMessage(otherMessage);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byTooltip('Pause'), findsNothing);
      expect(find.byTooltip('Play'), findsOneWidget);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets(
      'Dynamic devotional spotlight cycles, opens DevotionalReaderScreen without 320px overflow, and routes to series',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = LocalStorage(prefs);

        final day16Items = RemoteAnnouncementsRepository.buildDynamicFallbacks(
          now: DateTime(2026, 11, 16, 8, 0),
        );
        final announcementsRepository = _CustomAnnouncementsRepository([
          ...day16Items,
          Announcement(
            id: 'test_series_sonship',
            eyebrow: 'RECOMMENDED',
            title: 'Spirit of Sonship Series',
            body: 'Listen to all messages in Spirit of Sonship.',
            icon: AnnouncementIcon.headphones,
            actionLabel: 'Open Series',
            actionType: AnnouncementActionType.series,
            actionTarget: 'series_sonship',
            dismissible: true,
            priority: 50,
            date: DateTime(2026, 11, 16),
          ),
        ]);

        final messagesRepository = MockMessagesRepository();
        final postsRepository = MockPostsRepository();
        final liveRepository =
            _CustomLiveRepository(const LiveStatus(state: LiveState.offline));
        final playerController = PlayerController(storage: storage);
        final downloadManager = DownloadManager(storage: storage);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: HomeScreen(
                messagesRepository: messagesRepository,
                postsRepository: postsRepository,
                announcementsRepository: announcementsRepository,
                liveRepository: liveRepository,
                playerController: playerController,
                downloadManager: downloadManager,
                storage: storage,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Fully Persuaded — Salvation 1'), findsOneWidget);
        expect(find.text('1 Timothy 2:4 KJV'), findsOneWidget);
        expect(find.text('Read Devotional'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.text('Read Devotional'));
        await tester.tap(find.text('Read Devotional'));
        await tester.pumpAndSettle();

        expect(find.byType(DevotionalReaderScreen), findsOneWidget);
        expect(find.textContaining('Sōzō'), findsOneWidget);
        expect(find.text('PRAYER'), findsOneWidget);
        expect(find.text('Open in Telegram'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Close devotional'));
        await tester.pumpAndSettle();

        // Cycle to the last item (dismissible Spirit of Sonship card).
        await tester.ensureVisible(find.byTooltip('Previous notice'));
        await tester.tap(find.byTooltip('Previous notice'));
        await tester.pumpAndSettle();

        expect(find.text('Spirit of Sonship Series'), findsOneWidget);
        expect(find.byTooltip('Dismiss notice'), findsOneWidget);

        await tester.ensureVisible(find.text('Open Series'));
        await tester.tap(find.text('Open Series'));
        await tester.pumpAndSettle();
        expect(find.byType(SeriesDetailScreen), findsOneWidget);

        Navigator.of(tester.element(find.byType(SeriesDetailScreen))).pop();
        await tester.pumpAndSettle();

        // Dismiss the dismissible spotlight and verify persistence in storage.
        await tester.ensureVisible(find.byTooltip('Dismiss notice'));
        await tester.tap(find.byTooltip('Dismiss notice'));
        await tester.pumpAndSettle();
        expect(
          storage.getDismissedAnnouncementIds(),
          contains('test_series_sonship'),
        );

        playerController.dispose();
        downloadManager.dispose();
      },
    );

    testWidgets(
      'HomeScreen hides fallback weekly service reminder while Live Broadcast is active',
      (tester) async {
        final items = RemoteAnnouncementsRepository.buildDynamicFallbacks(
          now: DateTime(2026, 12, 20, 9, 30),
        );
        final announcementsRepository = _CustomAnnouncementsRepository(items);
        final messagesRepository = MockMessagesRepository();
        final postsRepository = MockPostsRepository();
        final liveRepository = _CustomLiveRepository(
          const LiveStatus(
            state: LiveState.liveNow,
            streamTitle: 'Sunday Live Service',
            streamDescription: 'Broadcasting live',
          ),
        );
        final playerController = PlayerController();
        final downloadManager = DownloadManager();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: HomeScreen(
              messagesRepository: messagesRepository,
              postsRepository: postsRepository,
              announcementsRepository: announcementsRepository,
              liveRepository: liveRepository,
              playerController: playerController,
              downloadManager: downloadManager,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Fallback has 4 items, but service_times_live is suppressed when Live Now.
        expect(find.text('1 / 3'), findsOneWidget);
        expect(find.text('Daily Devotionals & Word on Telegram'), findsOneWidget);

        playerController.dispose();
        downloadManager.dispose();
      },
    );
  });
}
