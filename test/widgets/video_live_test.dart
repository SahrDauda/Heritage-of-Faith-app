import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/models/live_status.dart';
import 'package:hofapp/core/services/audio/player_controller.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/repositories/mock/mock_data_seed.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/live/live_service_screen.dart';
import 'package:hofapp/screens/video/video_player_screen.dart';
import 'package:hofapp/widgets/common/shimmer_loading.dart';
import 'package:hofapp/widgets/player/full_audio_player_sheet.dart';
import 'package:hofapp/widgets/player/in_card_media_player.dart';
import 'package:hofapp/widgets/player/youtube_sync_helper.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

class _CustomLiveRepo extends MockLiveRepository {
  final LiveStatus status;
  _CustomLiveRepo(this.status);

  @override
  Future<LiveStatus> getLiveStatus() async => status;
}

class _DelayedLiveRepo extends MockLiveRepository {
  final Completer<LiveStatus> completer = Completer<LiveStatus>();

  @override
  Future<LiveStatus> getLiveStatus() => completer.future;
}

void main() {
  group('Phase 4: Video and Live Tests', () {
    testWidgets('VideoPlayerScreen renders video controls and allows audio switch', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final playerController = PlayerController();
      final downloadManager = DownloadManager();
      final videoMsg = MockDataSeed.messagesList.firstWhere((m) => m.hasVideo);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: VideoPlayerScreen(
            message: videoMsg,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Verify title, in-player HUD controls (1x speed + Switch to Audio icon), and scripture
      expect(find.text(videoMsg.title), findsOneWidget);
      expect(find.text('1x'), findsOneWidget);
      expect(find.byTooltip('Switch to Audio'), findsOneWidget);
      expect(find.text('SCRIPTURE FOCUS'), findsOneWidget);

      // Tap Switch to Audio icon in video HUD
      await tester.tap(find.byTooltip('Switch to Audio'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(playerController.currentMessage?.id, videoMsg.id);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('LiveServiceScreen renders Offline state with weekly schedule', (tester) async {
      final messagesRepo = MockMessagesRepository();
      final playerController = PlayerController();
      final downloadManager = DownloadManager();
      final liveRepo = _CustomLiveRepo(const LiveStatus(state: LiveState.offline));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: LiveServiceScreen(
            liveRepository: liveRepo,
            messagesRepository: messagesRepo,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Next Live Service'), findsOneWidget);
      expect(find.text('SUNDAY'), findsOneWidget);
      expect(find.text('WEDNESDAY'), findsOneWidget);
      expect(find.text('Celebration Service'), findsOneWidget);
      expect(find.text('Midweek Teaching Service'), findsOneWidget);
      expect(find.text('Notify Me When Live'), findsOneWidget);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('LiveServiceScreen renders LIVE NOW with Audio-Only toggle', (tester) async {
      final messagesRepo = MockMessagesRepository();
      final playerController = PlayerController();
      final downloadManager = DownloadManager();
      final liveRepo = _CustomLiveRepo(const LiveStatus(
        state: LiveState.liveNow,
        streamTitle: 'Sunday Celebration Service',
        streamDescription: 'Walking in the reality of our inheritance in Christ.',
      ));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: LiveServiceScreen(
            liveRepository: liveRepo,
            messagesRepository: messagesRepo,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('LIVE NOW'), findsOneWidget);
      expect(find.byTooltip('Pause'), findsOneWidget);
      expect(find.byTooltip('Rewind 15s'), findsOneWidget);
      expect(find.byTooltip('Forward 15s'), findsOneWidget);
      expect(find.byTooltip('Switch to Audio'), findsOneWidget);
      expect(find.text('1x'), findsOneWidget);
      expect(find.text('Sunday Celebration Service'), findsOneWidget);
      expect(find.text('Audio-Only Mode (Data Saver)'), findsOneWidget);

      // Toggle Audio-Only switch
      await tester.scrollUntilVisible(find.byType(Switch), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(find.text('LIVE AUDIO STREAM'), findsOneWidget);
      expect(find.text('Switch to Video'), findsOneWidget);

      // Switch back to video
      await tester.tap(find.text('Switch to Video'));
      await tester.pumpAndSettle();

      expect(find.text('LIVE NOW'), findsOneWidget);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('LiveServiceScreen shows ShimmerLiveService while loading', (tester) async {
      final messagesRepo = MockMessagesRepository();
      final playerController = PlayerController();
      final downloadManager = DownloadManager();
      final liveRepo = _DelayedLiveRepo();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: LiveServiceScreen(
            liveRepository: liveRepo,
            messagesRepository: messagesRepo,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ShimmerLiveService), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      liveRepo.completer.complete(const LiveStatus(state: LiveState.offline));
      await tester.pumpAndSettle();
      expect(find.byType(ShimmerLiveService), findsNothing);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('LiveServiceScreen renders Starting Soon countdown', (tester) async {
      final messagesRepo = MockMessagesRepository();
      final playerController = PlayerController();
      final downloadManager = DownloadManager();
      final startTime = DateTime.now().add(const Duration(hours: 2, minutes: 15));
      final liveRepo = _CustomLiveRepo(LiveStatus(
        state: LiveState.startingSoon,
        streamTitle: 'Midweek Teaching Service',
        scheduledStartTime: startTime,
      ));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: LiveServiceScreen(
            liveRepository: liveRepo,
            messagesRepository: messagesRepo,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('STARTING SOON'), findsOneWidget);
      expect(find.text('Midweek Teaching Service'), findsOneWidget);
      expect(find.text('HRS'), findsOneWidget);
      expect(find.text('MIN'), findsOneWidget);
      expect(find.text('SEC'), findsOneWidget);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('LiveServiceScreen renders Ended state with library link', (tester) async {
      final messagesRepo = MockMessagesRepository();
      final playerController = PlayerController();
      final downloadManager = DownloadManager();
      final liveRepo = _CustomLiveRepo(const LiveStatus(state: LiveState.ended));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: LiveServiceScreen(
            liveRepository: liveRepo,
            messagesRepository: messagesRepo,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Broadcast Concluded'), findsOneWidget);
      expect(find.text('Browse Messages Library'), findsOneWidget);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('LiveServiceScreen zero overflow at 320x640 with 130% text scale', (tester) async {
      final messagesRepo = MockMessagesRepository();
      final playerController = PlayerController();
      final downloadManager = DownloadManager();
      final liveRepo = _CustomLiveRepo(const LiveStatus(
        state: LiveState.liveNow,
        streamTitle: 'Sunday Celebration Service',
        streamDescription: 'Walking in the reality of our inheritance in Christ.',
      ));

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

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

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('InCardMediaPlayer defers onSeekTo until scrubber drag ends', (tester) async {
      final seekCalls = <double>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: InCardMediaPlayer(
                  youtubeController: null,
                  thumbnailUrl: '',
                  videoBadgeLabel: 'VIDEO',
                  audioBadgeLabel: 'AUDIO MODE',
                  isAudioMode: true,
                  isPlaying: true,
                  isMuted: false,
                  playbackRate: 1.0,
                  position: const Duration(seconds: 60),
                  duration: const Duration(seconds: 300),
                  onTogglePlayPause: () {},
                  onSeekRelative: (_) {},
                  onSeekTo: seekCalls.add,
                  onCyclePlaybackRate: () {},
                  onToggleMute: () {},
                  onToggleAudioMode: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sliderFinder = find.byType(Slider);
      expect(sliderFinder, findsOneWidget);

      final center = tester.getCenter(sliderFinder);
      final gesture = await tester.startGesture(center);
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();

      // Seeking must not fire continuously mid-drag
      expect(seekCalls, isEmpty);

      await gesture.up();
      await tester.pump();

      expect(seekCalls.length, 1);
      expect(seekCalls.first, greaterThan(60.0));
    });

    testWidgets('LiveServiceScreen respects initialAudioOnly and plays audio in PlayerController', (tester) async {
      final messagesRepo = MockMessagesRepository();
      final playerController = PlayerController();
      final downloadManager = DownloadManager();
      final liveRepo = _CustomLiveRepo(const LiveStatus(
        state: LiveState.liveNow,
        streamTitle: 'Sunday Service Live',
        streamDescription: 'Streaming live from Ikeja',
        youtubeVideoId: 'live_abc',
      ));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: LiveServiceScreen(
            liveRepository: liveRepo,
            messagesRepository: messagesRepo,
            playerController: playerController,
            downloadManager: downloadManager,
            initialAudioOnly: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(playerController.currentMessage?.id, 'live_service_live_abc');
      expect(playerController.isPlaying, isTrue);
      expect(find.text('Switch to Video'), findsOneWidget);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('VideoPlayerScreen switches from Video to Audio and back to Video cleanly', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final playerController = PlayerController();
      final downloadManager = DownloadManager();
      final videoMsg = MockDataSeed.messagesList.firstWhere((m) => m.hasVideo);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: VideoPlayerScreen(
            message: videoMsg,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Switch to Audio'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(playerController.currentMessage?.id, videoMsg.id);
      expect(playerController.isPlaying, isTrue);
      expect(find.byTooltip('Switch to Video'), findsOneWidget);

      await tester.tap(find.byTooltip('Switch to Video'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(playerController.isPlaying, isFalse);
      expect(find.byTooltip('Switch to Audio'), findsOneWidget);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets(
      'VideoPlayerScreen resumes from PlayerController position and speed and preserves seeks across switches',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final playerController = PlayerController();
        final downloadManager = DownloadManager();
        final videoMsg = MockDataSeed.messagesList.firstWhere((m) => m.hasVideo);
        const startPos = Duration(minutes: 14, seconds: 25);

        await playerController.setSpeed(1.5);
        await playerController.playMessage(videoMsg, startPosition: startPos);
        expect(playerController.isPlaying, isTrue);
        expect(playerController.position, startPos);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: VideoPlayerScreen(
              message: videoMsg,
              playerController: playerController,
              downloadManager: downloadManager,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(playerController.isPlaying, isFalse);
        final initialHud = tester.widget<InCardMediaPlayer>(
          find.byType(InCardMediaPlayer),
        );
        expect(initialHud.position, startPos);
        expect(initialHud.playbackRate, 1.5);

        // Seek forward 15s while in Video mode, then switch Video -> Audio -> Video.
        initialHud.onSeekRelative(15);
        await tester.pump();

        const seekedPos = Duration(minutes: 14, seconds: 40);
        expect(
          tester.widget<InCardMediaPlayer>(find.byType(InCardMediaPlayer)).position,
          seekedPos,
        );

        await tester.tap(find.byTooltip('Switch to Audio'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(playerController.isPlaying, isTrue);
        expect(playerController.position, seekedPos);
        expect(playerController.speed, 1.5);

        await tester.tap(find.byTooltip('Switch to Video'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(playerController.isPlaying, isFalse);
        expect(
          tester.widget<InCardMediaPlayer>(find.byType(InCardMediaPlayer)).position,
          seekedPos,
        );

        playerController.dispose();
        downloadManager.dispose();
      },
    );

    testWidgets(
      'FullAudioPlayerSheet shows Switch to Video without overflow at 320px/1.3x scale and opens VideoPlayerScreen at timestamp',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final playerController = PlayerController();
        final downloadManager = DownloadManager();
        final videoMsg = MockDataSeed.messagesList.firstWhere((m) => m.hasVideo);
        const audioPos = Duration(minutes: 8, seconds: 45);

        await playerController.playMessage(videoMsg, startPosition: audioPos);
        expect(playerController.isPlaying, isTrue);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: TextButton(
                    onPressed: () {
                      FullAudioPlayerSheet.show(
                        context,
                        playerController: playerController,
                        downloadManager: downloadManager,
                      );
                    },
                    child: const Text('Open Sheet'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();

        expect(find.byTooltip('Switch to Video'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Switch to Video'));
        await tester.pumpAndSettle();

        expect(find.byType(VideoPlayerScreen), findsOneWidget);
        expect(playerController.isPlaying, isFalse);
        expect(
          tester.widget<InCardMediaPlayer>(find.byType(InCardMediaPlayer)).position,
          audioPos,
        );
        expect(tester.takeException(), isNull);

        playerController.dispose();
        downloadManager.dispose();
      },
    );

    test(
      'YoutubePlaybackSync queues unready actions until isReady and filters stale position ticks',
      () {
        final controller = YoutubePlayerController(initialVideoId: 'dQw4w9WgXcQ');
        final sync = YoutubePlaybackSync();
        const target = Duration(minutes: 10, seconds: 5);

        expect(controller.value.isReady, isFalse);
        sync.seekAndPlay(
          controller,
          seekTo: target,
          play: true,
          rate: 1.5,
          mute: true,
        );

        expect(sync.shouldIgnoreStalePosition(Duration.zero), isTrue);
        expect(
          sync.currentPosition(controller, fallback: Duration.zero),
          target,
        );

        controller.updateValue(controller.value.copyWith(isReady: true));
        sync.flushIfReady(controller);

        expect(sync.shouldIgnoreStalePosition(target), isFalse);
        expect(
          sync.shouldIgnoreStalePosition(const Duration(minutes: 10, seconds: 6)),
          isFalse,
        );

        const progressed = Duration(minutes: 10, seconds: 7);
        controller.updateValue(controller.value.copyWith(position: progressed));
        expect(
          sync.currentPosition(controller, fallback: Duration.zero),
          progressed,
        );

        controller.dispose();
      },
    );

    testWidgets(
      'VideoPlayerScreen switches to full-bleed landscape stage on phone landscape orientation without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(800, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final playerController = PlayerController();
        final downloadManager = DownloadManager();
        final videoMsg = MockDataSeed.messagesList.firstWhere((m) => m.hasVideo);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: VideoPlayerScreen(
              message: videoMsg,
              playerController: playerController,
              downloadManager: downloadManager,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppBar), findsNothing);
        final hud = tester.widget<InCardMediaPlayer>(
          find.byType(InCardMediaPlayer),
        );
        expect(hud.expandToFill, isTrue);
        expect(find.byTooltip('Exit Full Screen'), findsOneWidget);
        expect(tester.takeException(), isNull);

        playerController.dispose();
        downloadManager.dispose();
      },
    );
  });
}

