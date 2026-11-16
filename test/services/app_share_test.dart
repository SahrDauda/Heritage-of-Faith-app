import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/constants/external_links.dart';
import 'package:hofapp/core/models/announcement.dart';
import 'package:hofapp/core/models/live_status.dart';
import 'package:hofapp/core/models/message.dart';
import 'package:hofapp/core/models/series.dart';
import 'package:hofapp/core/services/audio/player_controller.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/repositories/live_repository.dart';
import 'package:hofapp/core/services/repositories/mock/mock_data_seed.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/services/repositories/youtube_messages_repository.dart';
import 'package:hofapp/core/services/share/app_share.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/connect/centre_detail_screen.dart';
import 'package:hofapp/screens/connect/locations_map_screen.dart';
import 'package:hofapp/screens/home/home_screen.dart';
import 'package:hofapp/screens/live/live_service_screen.dart';
import 'package:hofapp/screens/messages/message_detail_screen.dart';
import 'package:hofapp/screens/messages/series_detail_screen.dart';
import 'package:hofapp/screens/more/more_tab_screen.dart';
import 'package:hofapp/screens/video/video_player_screen.dart';
import 'package:hofapp/widgets/player/full_audio_player_sheet.dart';

class _TestLiveRepo implements LiveRepository {
  final LiveStatus status;
  _TestLiveRepo(this.status);

  @override
  Future<LiveStatus> getLiveStatus() async => status;
}

void main() {
  final capturedShares = <String>[];

  setUp(() {
    capturedShares.clear();
    AppShare.testShareOverride = (
      String text, {
      String? subject,
      Rect? sharePositionOrigin,
    }) async {
      capturedShares.add(text);
    };
  });

  tearDown(() {
    AppShare.testShareOverride = null;
  });

  group('AppShare unit builders & model URL helpers', () {
    test('Message and Series URLs and share payloads include YouTube links', () {
      final msg = MockDataSeed.messagesList.first;
      expect(
        msg.youtubeWatchUrl,
        'https://www.youtube.com/watch?v=${msg.youtubeVideoId}',
      );
      expect(msg.hasDisplayableScripture, isTrue);

      final messagePayload = AppShare.buildMessageShareText(msg);
      expect(messagePayload, contains(msg.title));
      expect(messagePayload, contains(msg.speaker));
      expect(
        messagePayload,
        contains('https://www.youtube.com/watch?v=${msg.youtubeVideoId}'),
      );

      final audioOnly = Message(
        id: 'audio_1',
        title: 'Prayer Charge',
        speaker: 'Rev. Peter Alabi',
        date: DateTime(2026, 11, 16),
        seriesId: 'series_40_dot',
        partNumber: 1,
        scriptureRef: 'Audio Message',
        scriptureTranslation: 'NKJV',
        duration: const Duration(minutes: 40),
        youtubeVideoId: '',
        audioUrl: 'https://hofng.org/audio/prayer.mp3',
        standardAudioSizeBytes: 1024,
        highAudioSizeBytes: 2048,
        thumbnailUrl: '',
      );
      expect(audioOnly.youtubeWatchUrl, isEmpty);
      expect(audioOnly.hasDisplayableScripture, isFalse);
      final audioPayload = AppShare.buildMessageShareText(audioOnly);
      expect(audioPayload, contains('https://hofng.org/audio/prayer.mp3'));
      expect(audioPayload, isNot(contains('Scripture: Audio Message')));

      final series40Dot = YouTubeMessagesRepository.officialSeriesList.first;
      expect(
        YouTubeMessagesRepository.playlistUrlForSeries(series40Dot.id),
        'https://www.youtube.com/playlist?list=PLdqEAf5FSWQw',
      );
      final seriesPayload = AppShare.buildSeriesShareText(series40Dot);
      expect(
        seriesPayload,
        contains('https://www.youtube.com/playlist?list=PLdqEAf5FSWQw'),
      );
    });

    test('Live, Centre, Event, Book, Article, Announcement & Church builders include canonical links', () {
      const live = LiveStatus(
        state: LiveState.liveNow,
        streamTitle: '40 DOT Evening Service',
        streamDescription: 'Live broadcast from LTV 8 Compound',
        youtubeVideoId: 'live_abc123',
        audioStreamUrl: 'https://listen.mixlr.com/8ab52fbebd925e2c2e98f8aa6d66028b',
      );
      final livePayload = AppShare.buildLiveShareText(live);
      expect(livePayload, contains('https://www.youtube.com/watch?v=live_abc123'));
      expect(livePayload, contains('https://listen.mixlr.com/8ab52fbebd925e2c2e98f8aa6d66028b'));

      final centre = MockDataSeed.centresList.first;
      final centrePayload = AppShare.buildCentreShareText(centre);
      expect(centrePayload, contains(centre.name));
      expect(centrePayload, contains(centre.googleMapsDirectionsUrl));

      final event = MockDataSeed.eventsList.first;
      final eventPayload = AppShare.buildEventShareText(event);
      expect(eventPayload, contains(event.title));
      expect(eventPayload, contains(event.registrationUrl));

      final book = MockDataSeed.booksList.first;
      final bookPayload = AppShare.buildBookShareText(book);
      expect(bookPayload, contains(book.storeUrl));

      final post = MockDataSeed.blogPosts.first;
      final postPayload = AppShare.buildArticleShareText(post);
      expect(postPayload, contains('https://hofng.org/${post.slug}/'));

      final annSeries = Announcement(
        id: 'ann_series',
        title: '40 Days of Transformation',
        body: 'Watch the daily messages.',
        actionLabel: 'Open Series',
        actionType: AnnouncementActionType.series,
        actionTarget: 'series_40_dot',
        date: DateTime(2026, 11, 16),
      );
      expect(
        AppShare.buildAnnouncementShareText(annSeries),
        contains('https://www.youtube.com/playlist?list=PLdqEAf5FSWQw'),
      );

      final scripturePayload = AppShare.buildScriptureShareText(
        MockDataSeed.messagesList.first,
        'For as many as are led by the Spirit of God',
      );
      expect(
        scripturePayload,
        contains('https://www.youtube.com/watch?v=1Jy5IFFSwqY'),
      );

      expect(AppShare.buildChurchShareText(), contains(ExternalLinks.youtube));
      expect(AppShare.buildChurchShareText(), contains(ExternalLinks.website));
    });
  });

  group('Anywhere-sharing UI integration & 320px/130% overflow checks', () {
    testWidgets('SeriesDetailScreen shares individual YouTube video link & series playlist without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final messagesRepo = MockMessagesRepository();
      final playerController = PlayerController();
      final downloadManager = DownloadManager();
      const series = Series(
        id: 'series_PLdqEAf5FSWQw',
        title: '40 Days of Transformation (40 DOT)',
        description: 'An intensive journey in the Word.',
        artworkUrl: '',
        year: 2026,
        messageCount: 13,
        category: 'sunday',
      );
      // MockMessagesRepository returns messages matching seriesId; pass series_sonship so cards appear.
      const testSeries = Series(
        id: 'series_sonship',
        title: 'Spirit of Sonship',
        description: 'Walking in spiritual sonship.',
        artworkUrl: '',
        year: 2026,
        messageCount: 4,
        category: 'sunday',
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: SeriesDetailScreen(
              series: testSeries,
              messagesRepository: messagesRepo,
              playerController: playerController,
              downloadManager: downloadManager,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Tap card Share pill in Videos mode
      await tester.ensureVisible(find.text('Share').first);
      await tester.tap(find.text('Share').first);
      await tester.pump();
      expect(capturedShares.length, 1);
      expect(capturedShares.last, contains('https://www.youtube.com/watch?v='));

      // Switch to Audio mode inside SeriesDetailScreen and tap trailing Share icon
      await tester.ensureVisible(find.text('Audio'));
      await tester.tap(find.text('Audio'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Share video link').first);
      await tester.pump();
      expect(capturedShares.length, 2);
      expect(capturedShares.last, contains('https://www.youtube.com/watch?v='));

      // Tap Share Series in AppBar
      await tester.tap(find.byTooltip('Share Series'));
      await tester.pump();
      expect(capturedShares.length, 3);
      expect(capturedShares.last, contains(series.year.toString()));

      // Also verify mapped 40 DOT series URL when passed
      await AppShare.shareSeries(null, series);
      expect(
        capturedShares.last,
        contains('https://www.youtube.com/playlist?list=PLdqEAf5FSWQw'),
      );

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('VideoPlayerScreen & MessageDetailScreen & FullAudioPlayerSheet share YouTube video links', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final messagesRepo = MockMessagesRepository();
      final playerController = PlayerController();
      final downloadManager = DownloadManager();
      final videoMsg = MockDataSeed.messagesList.firstWhere((m) => m.hasVideo);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: VideoPlayerScreen(
              message: videoMsg,
              playerController: playerController,
              downloadManager: downloadManager,
              messagesRepository: messagesRepo,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byTooltip('Share Video'),
        ),
      );
      await tester.pump();
      expect(
        capturedShares.last,
        contains('https://www.youtube.com/watch?v=${videoMsg.youtubeVideoId}'),
      );

      await tester.ensureVisible(find.text('Share Video'));
      await tester.tap(find.text('Share Video'));
      await tester.pump();
      expect(capturedShares.length, 2);

      // MessageDetailScreen
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: MessageDetailScreen(
              message: videoMsg,
              messagesRepository: messagesRepo,
              playerController: playerController,
              downloadManager: downloadManager,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Share'));
      await tester.pump();
      expect(
        capturedShares.last,
        contains('https://www.youtube.com/watch?v=${videoMsg.youtubeVideoId}'),
      );

      // FullAudioPlayerSheet
      playerController.playMessage(videoMsg);
      playerController.pause();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => FullAudioPlayerSheet.show(
                  context,
                  playerController: playerController,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Share message'));
      await tester.pump();
      expect(
        capturedShares.last,
        contains('https://www.youtube.com/watch?v=${videoMsg.youtubeVideoId}'),
      );

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('LiveServiceScreen, HomeScreen hero, LocationsMapScreen & MoreTabScreen share cleanly', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final messagesRepo = MockMessagesRepository();
      final postsRepo = MockPostsRepository();
      final announcementsRepo = MockAnnouncementsRepository();
      final liveRepo = _TestLiveRepo(
        const LiveStatus(
          state: LiveState.liveNow,
          streamTitle: '40 DOT Evening Broadcast',
          streamDescription: 'Live from Ikeja',
          youtubeVideoId: 'live_yt_99',
        ),
      );
      final playerController = PlayerController();
      final downloadManager = DownloadManager();

      // 1. LiveServiceScreen
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: LiveServiceScreen(
              liveRepository: liveRepo,
              messagesRepository: messagesRepo,
              playerController: playerController,
              downloadManager: downloadManager,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Share Live Stream'));
      await tester.pump();
      expect(
        capturedShares.last,
        contains('https://www.youtube.com/watch?v=live_yt_99'),
      );

      await tester.ensureVisible(find.text('Share Stream Link'));
      await tester.tap(find.text('Share Stream Link'));
      await tester.pump();
      expect(capturedShares.length, 2);

      // 2. HomeScreen hero Share button
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: HomeScreen(
              messagesRepository: messagesRepo,
              postsRepository: postsRepo,
              announcementsRepository: announcementsRepo,
              liveRepository: _TestLiveRepo(const LiveStatus(state: LiveState.offline)),
              playerController: playerController,
              downloadManager: downloadManager,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Share'));
      await tester.tap(find.text('Share'));
      await tester.pump();
      expect(capturedShares.last, contains('https://www.youtube.com/watch?v='));

      // 3. LocationsMapScreen & CentreDetailScreen
      final centre = MockDataSeed.centresList.first;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: LocationsMapScreen(centres: MockDataSeed.centresList, initialCentre: centre),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Share Location'));
      await tester.pump();
      expect(capturedShares.last, contains(centre.googleMapsDirectionsUrl));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: CentreDetailScreen(centre: centre),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Share Centre'));
      await tester.pump();
      expect(capturedShares.last, contains(centre.googleMapsDirectionsUrl));

      // 4. MoreTabScreen church/YouTube share
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MoreTabScreen(
            playerController: playerController,
            downloadManager: downloadManager,
            messagesRepository: messagesRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Share HOF Church & YouTube'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Share HOF Church & YouTube'));
      await tester.pump();
      expect(capturedShares.last, contains(ExternalLinks.youtube));

      playerController.dispose();
      downloadManager.dispose();
    });
  });
}
