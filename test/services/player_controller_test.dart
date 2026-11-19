import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/models/message.dart';
import 'package:hofapp/core/models/playback_state.dart';
import 'package:hofapp/core/services/audio/hof_audio_handler.dart';
import 'package:hofapp/core/services/audio/player_controller.dart';
import 'package:just_audio/just_audio.dart';

class _FakeAudioPlayer extends Fake implements AudioPlayer {
  final playbackEvents = StreamController<PlaybackEvent>.broadcast();
  final playerStates = StreamController<PlayerState>.broadcast();
  final positions = StreamController<Duration>.broadcast();
  final durations = StreamController<Duration?>.broadcast();
  final buffered = StreamController<Duration>.broadcast();

  bool _playing = false;
  ProcessingState _processingState = ProcessingState.idle;
  Duration _position = Duration.zero;
  double _speed = 1.0;
  String? lastLoadedUrl;
  Duration? lastInitialPosition;
  int setUrlCalls = 0;
  int seekCalls = 0;
  Completer<void>? playCompleter;
  int playCalls = 0;

  @override
  Stream<PlaybackEvent> get playbackEventStream => playbackEvents.stream;

  @override
  Stream<PlayerState> get playerStateStream => playerStates.stream;

  @override
  Stream<Duration> get positionStream => positions.stream;

  @override
  Stream<Duration?> get durationStream => durations.stream;

  @override
  Stream<Duration> get bufferedPositionStream => buffered.stream;

  @override
  bool get playing => _playing;

  @override
  ProcessingState get processingState => _processingState;

  @override
  Duration get position => _position;

  @override
  Duration get bufferedPosition => _position;

  @override
  double get speed => _speed;

  @override
  Future<Duration?> setUrl(
    String url, {
    Map<String, String>? headers,
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) async {
    setUrlCalls++;
    lastLoadedUrl = url;
    lastInitialPosition = initialPosition;
    _position = initialPosition ?? Duration.zero;
    _processingState = ProcessingState.ready;
    return const Duration(minutes: 60);
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    seekCalls++;
    if (position != null) {
      _position = position;
    }
  }

  @override
  Future<void> setSpeed(double speed) async {
    _speed = speed;
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> play() {
    playCalls++;
    _playing = true;
    _processingState = ProcessingState.ready;
    playerStates.add(PlayerState(_playing, _processingState));
    // Mimic just_audio: Future resolves only when paused, stopped, or completed.
    playCompleter = Completer<void>();
    return playCompleter!.future;
  }

  @override
  Future<void> pause() async {
    _playing = false;
    playCompleter?.complete();
    playCompleter = null;
    playerStates.add(PlayerState(_playing, _processingState));
  }

  @override
  Future<void> stop() async {
    _playing = false;
    _processingState = ProcessingState.idle;
    playCompleter?.complete();
    playCompleter = null;
    playerStates.add(PlayerState(_playing, _processingState));
  }

  @override
  Future<void> dispose() async {
    playCompleter?.complete();
    playCompleter = null;
    await playbackEvents.close();
    await playerStates.close();
    await positions.close();
    await durations.close();
    await buffered.close();
  }
}

void main() {
  group('PlayerController Tests', () {
    final testMessage1 = Message(
      id: 'msg_1',
      title: 'Spirit of Sonship — Part 1',
      speaker: 'Pastor Wale',
      date: DateTime(2025, 1, 5),
      seriesId: 'series_sonship',
      partNumber: 1,
      scriptureRef: 'Romans 8:14',
      scriptureTranslation: 'NKJV',
      duration: const Duration(minutes: 60),
      youtubeVideoId: 'video_1',
      audioUrl: 'https://example.com/audio1.mp3',
      standardAudioSizeBytes: 24 * 1024 * 1024,
      highAudioSizeBytes: 48 * 1024 * 1024,
      thumbnailUrl: '',
    );

    final testMessage2 = Message(
      id: 'msg_2',
      title: 'Spirit of Sonship — Part 2',
      speaker: 'Pastor Wale',
      date: DateTime(2025, 1, 12),
      seriesId: 'series_sonship',
      partNumber: 2,
      scriptureRef: 'Romans 8:15',
      scriptureTranslation: 'NKJV',
      duration: const Duration(minutes: 55),
      youtubeVideoId: 'video_2',
      audioUrl: 'https://example.com/audio2.mp3',
      standardAudioSizeBytes: 22 * 1024 * 1024,
      highAudioSizeBytes: 44 * 1024 * 1024,
      thumbnailUrl: '',
    );

    test('Initial state is empty', () {
      final controller = PlayerController();
      expect(controller.hasMedia, isFalse);
      expect(controller.isPlaying, isFalse);
      expect(controller.currentMessage, isNull);
      expect(controller.position, Duration.zero);
      expect(controller.speed, 1.0);
      expect(controller.sleepTimer, SleepTimerOption.off);
      expect(controller.queue, isEmpty);
      controller.dispose();
    });

    test('playMessage updates current message and playback state', () {
      final controller = PlayerController();
      controller.playMessage(testMessage1);

      expect(controller.hasMedia, isTrue);
      expect(controller.currentMessage?.id, 'msg_1');
      expect(controller.isPlaying, isTrue);
      expect(controller.duration, const Duration(minutes: 60));
      controller.dispose();
    });

    test('togglePlayPause toggles isPlaying', () {
      final controller = PlayerController();
      controller.playMessage(testMessage1);
      expect(controller.isPlaying, isTrue);

      controller.togglePlayPause();
      expect(controller.isPlaying, isFalse);

      controller.togglePlayPause();
      expect(controller.isPlaying, isTrue);
      controller.dispose();
    });

    test('seek clamped properly', () {
      final controller = PlayerController();
      controller.playMessage(testMessage1);

      controller.seek(const Duration(minutes: 30));
      expect(controller.position, const Duration(minutes: 30));

      // Seek beyond duration clamped to duration
      controller.seek(const Duration(minutes: 100));
      expect(controller.position, const Duration(minutes: 60));

      // Seek negative clamped to zero
      controller.seek(const Duration(minutes: -10));
      expect(controller.position, Duration.zero);
      controller.dispose();
    });

    test('skip 15 forward and backward', () {
      final controller = PlayerController();
      controller.playMessage(testMessage1);
      controller.seek(const Duration(seconds: 40));

      controller.skip15Forward();
      expect(controller.position, const Duration(seconds: 55));

      controller.skip15Back();
      expect(controller.position, const Duration(seconds: 40));
      controller.dispose();
    });

    test('setSpeed changes playback speed', () {
      final controller = PlayerController();
      controller.setSpeed(1.25);
      expect(controller.speed, 1.25);

      controller.setSpeed(1.5);
      expect(controller.speed, 1.5);
      controller.dispose();
    });

    test('setSleepTimer updates option', () {
      final controller = PlayerController();
      controller.setSleepTimer(SleepTimerOption.fifteenMinutes);
      expect(controller.sleepTimer, SleepTimerOption.fifteenMinutes);

      controller.setSleepTimer(SleepTimerOption.off);
      expect(controller.sleepTimer, SleepTimerOption.off);
      controller.dispose();
    });

    test('Queue operations: add, remove, clear, and playNext', () {
      final controller = PlayerController();
      controller.playMessage(testMessage1);

      controller.addToQueue(testMessage2);
      expect(controller.queue.length, 1);
      expect(controller.queue.first.id, 'msg_2');

      controller.playNext();
      expect(controller.currentMessage?.id, 'msg_2');
      expect(controller.queue, isEmpty);

      controller.addToQueue(testMessage1);
      expect(controller.queue.length, 1);
      controller.clearQueue();
      expect(controller.queue, isEmpty);
      controller.dispose();
    });

    test('playMessage respects startPosition, toggleMute, and stop', () async {
      final controller = PlayerController();
      await controller.playMessage(
        testMessage1,
        startPosition: const Duration(minutes: 12),
      );

      expect(controller.position, const Duration(minutes: 12));
      expect(controller.isPlaying, isTrue);
      expect(controller.isMuted, isFalse);

      await controller.toggleMute();
      expect(controller.isMuted, isTrue);

      await controller.setMuted(false);
      expect(controller.isMuted, isFalse);

      await controller.stop();
      expect(controller.isPlaying, isFalse);

      controller.dispose();
    });

    test(
      'playMessage and resume return immediately while just_audio play future stays pending',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final controller = PlayerController(audioPlayer: fakePlayer);

        await controller.playMessage(testMessage1).timeout(
              const Duration(milliseconds: 500),
            );

        expect(fakePlayer.lastLoadedUrl, 'https://example.com/audio1.mp3');
        expect(fakePlayer.playCalls, 1);
        expect(controller.isPlaying, isTrue);
        expect(controller.isBuffering, isFalse);
        expect(controller.playbackErrorMessage, isNull);

        await controller.pause();
        expect(controller.isPlaying, isFalse);

        await controller.resume().timeout(
              const Duration(milliseconds: 500),
            );
        expect(fakePlayer.playCalls, 2);
        expect(controller.isPlaying, isTrue);

        controller.dispose();
      },
    );

    test(
      'HOFAudioHandler broadcasts playing changes from playerStateStream',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final handler = HOFAudioHandler(fakePlayer);
        final emitted = <bool>[];
        final sub = handler.playbackState.listen((state) {
          emitted.add(state.playing);
        });

        fakePlayer.playerStates.add(
          PlayerState(true, ProcessingState.ready),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(emitted, contains(true));

        fakePlayer.playerStates.add(
          PlayerState(false, ProcessingState.ready),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(emitted.last, isFalse);

        await sub.cancel();
        await handler.dispose();
        await fakePlayer.dispose();
      },
    );

    test(
      'playMessage passes initialPosition to setUrl and ignores stale position stream ticks',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final controller = PlayerController(audioPlayer: fakePlayer);
        const targetPos = Duration(minutes: 14, seconds: 25);

        await controller.playMessage(testMessage1, startPosition: targetPos);

        expect(fakePlayer.setUrlCalls, 1);
        expect(fakePlayer.lastInitialPosition, targetPos);
        expect(fakePlayer.seekCalls, 0);
        expect(controller.position, targetPos);

        // Stale 0:00 position event right after loading must not overwrite target.
        fakePlayer.positions.add(Duration.zero);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(controller.position, targetPos);

        // On-target progress event updates normally.
        const nextPos = Duration(minutes: 14, seconds: 26);
        fakePlayer.positions.add(nextPos);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(controller.position, nextPos);

        controller.dispose();
      },
    );

    test(
      're-calling playMessage for the same loaded message seeks without reloading URL',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final controller = PlayerController(audioPlayer: fakePlayer);

        await controller.playMessage(
          testMessage1,
          startPosition: const Duration(minutes: 5),
        );
        expect(fakePlayer.setUrlCalls, 1);

        await controller.pause();
        const resumedVideoPos = Duration(minutes: 19, seconds: 10);
        await controller.playMessage(
          testMessage1,
          startPosition: resumedVideoPos,
        );

        expect(fakePlayer.setUrlCalls, 1);
        expect(fakePlayer.seekCalls, 1);
        expect(fakePlayer.playCalls, 2);
        expect(controller.position, resumedVideoPos);
        expect(controller.isPlaying, isTrue);

        controller.dispose();
      },
    );

    test(
      'HOFAudioHandler exposes lock-screen play, pause, rewind, fastForward, seek and syncs via PlayerController',
      () async {
        final fakePlayer = _FakeAudioPlayer();
        final handler = HOFAudioHandler(fakePlayer);
        final controller = PlayerController(
          audioPlayer: fakePlayer,
          audioHandlerInitializer: () async => handler,
        );

        await controller.playMessage(
          testMessage1,
          startPosition: const Duration(seconds: 30),
        );
        expect(controller.audioHandler, isNotNull);
        expect(handler.mediaItem.value?.title, testMessage1.title);
        expect(handler.playbackState.value.playing, isTrue);
        expect(handler.playbackState.value.androidCompactActionIndices, [0, 1, 2]);
        expect(
          handler.playbackState.value.controls.map((c) => c.action),
          [MediaAction.rewind, MediaAction.pause, MediaAction.fastForward, MediaAction.stop],
        );
        expect(
          handler.playbackState.value.systemActions,
          containsAll([
            MediaAction.play,
            MediaAction.pause,
            MediaAction.playPause,
            MediaAction.fastForward,
            MediaAction.rewind,
            MediaAction.seek,
          ]),
        );

        await handler.fastForward();
        expect(controller.position, const Duration(seconds: 45));
        expect(handler.playbackState.value.updatePosition, const Duration(seconds: 45));

        await handler.rewind();
        expect(controller.position, const Duration(seconds: 30));
        expect(handler.playbackState.value.updatePosition, const Duration(seconds: 30));

        await handler.pause();
        expect(controller.isPlaying, isFalse);
        expect(handler.playbackState.value.playing, isFalse);

        // External video pause/exit sync updates paused audio position and handler state
        controller.syncExternalPosition(testMessage1.id, const Duration(minutes: 4, seconds: 10));
        expect(controller.position, const Duration(minutes: 4, seconds: 10));
        expect(
          handler.playbackState.value.updatePosition,
          const Duration(minutes: 4, seconds: 10),
        );

        await handler.play();
        expect(controller.isPlaying, isTrue);
        expect(handler.playbackState.value.playing, isTrue);

        controller.dispose();
      },
    );
  });
}

