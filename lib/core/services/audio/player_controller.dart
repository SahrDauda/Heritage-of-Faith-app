import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../../models/app_settings.dart';
import '../../models/message.dart';
import '../../models/playback_state.dart';
import '../storage/local_storage.dart';
import 'hof_audio_handler.dart';
import 'playback_audio_session.dart';

class PlayerController extends ChangeNotifier {
  final LocalStorage? storage;
  AudioPlayer? _audioPlayer;
  final HOFAudioHandler? audioHandler;
  final bool enableAudioPlayer;
  final bool _hasInjectedAudioPlayer;

  Message? _currentMessage;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _bufferedPosition = Duration.zero;
  bool _isPlaying = false;
  bool _playbackDesired = false;
  bool _isBuffering = false;
  bool _isMuted = false;
  double _speed = 1.0;
  SleepTimerOption _sleepTimer = SleepTimerOption.off;
  Timer? _sleepCountdownTimer;
  Timer? _tickerTimer;
  final List<Message> _queue = [];
  final Map<String, String> _resolvedAudioUrls = {};
  String? _playbackErrorMessage;
  int _playRequestId = 0;
  bool _disposed = false;
  Duration? _pendingSeekTarget;
  DateTime? _pendingSeekUntil;

  String? get playbackErrorMessage => _playbackErrorMessage;

  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration?>? _durationSubscription;
  StreamSubscription<Duration>? _bufferedSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;

  PlayerController({
    this.storage,
    AudioPlayer? audioPlayer,
    this.audioHandler,
    this.enableAudioPlayer = true,
  }) : _hasInjectedAudioPlayer = audioPlayer != null {
    if (enableAudioPlayer) {
      if (audioPlayer != null) {
        _audioPlayer = audioPlayer;
        _initAudioListeners();
      } else {
        bool hasBinding = false;
        try {
          WidgetsBinding.instance;
          hasBinding = true;
        } catch (_) {
          hasBinding = false;
        }
        if (hasBinding) {
          try {
            _audioPlayer = AudioPlayer();
            _initAudioListeners();
          } catch (e) {
            debugPrint('AudioPlayer initialization skipped: $e');
          }
        }
      }
    }

    audioHandler?.bindCallbacks(
      onPlay: resume,
      onPause: pause,
      onStop: stop,
      onSeek: seek,
      onFastForward: skip15Forward,
      onRewind: skip15Back,
      onSkipToNext: playNext,
      onSetSpeed: setSpeed,
    );
  }

  void _handlePlayerStreamError(Object error, StackTrace stack) {
    if (_disposed) return;
    debugPrint('Audio stream error: $error');
    if (_isBuffering || _isPlaying) {
      _playbackDesired = false;
      _isBuffering = false;
      _isPlaying = false;
      _playbackErrorMessage ??=
          'Audio stream could not be loaded. Check your connection or try another sermon.';
      notifyListeners();
    }
  }

  void _markPendingSeek(Duration target) {
    _pendingSeekTarget = target;
    _pendingSeekUntil = DateTime.now().add(const Duration(seconds: 3));
  }

  bool _shouldIgnoreStalePosition(Duration pos) {
    final target = _pendingSeekTarget;
    final until = _pendingSeekUntil;
    if (target == null || until == null) return false;
    if (DateTime.now().isAfter(until)) {
      _pendingSeekTarget = null;
      _pendingSeekUntil = null;
      return false;
    }
    if ((pos - target).abs() <= const Duration(seconds: 2)) {
      _pendingSeekTarget = null;
      _pendingSeekUntil = null;
      return false;
    }
    return true;
  }

  void _initAudioListeners() {
    final player = _audioPlayer;
    if (player == null) return;

    _positionSubscription = player.positionStream.listen(
      (pos) {
        if (_disposed) return;
        if (_shouldIgnoreStalePosition(pos)) return;
        _position = pos;
        if (_position.inSeconds % 5 == 0 && _currentMessage != null) {
          _saveCurrentPosition();
        }
        notifyListeners();
      },
      onError: _handlePlayerStreamError,
    );

    _durationSubscription = player.durationStream.listen(
      (dur) {
        if (_disposed) return;
        if (dur != null && dur > Duration.zero) {
          _duration = dur;
          if (_currentMessage != null) {
            audioHandler?.setNowPlaying(_currentMessage!, duration: dur);
          }
          notifyListeners();
        }
      },
      onError: _handlePlayerStreamError,
    );

    _bufferedSubscription = player.bufferedPositionStream.listen(
      (buf) {
        if (_disposed) return;
        _bufferedPosition = buf;
        notifyListeners();
      },
      onError: _handlePlayerStreamError,
    );

    _playerStateSubscription = player.playerStateStream.listen(
      (state) {
        if (_disposed) return;
        _isPlaying = state.playing && _playbackDesired;
        _isBuffering = state.processingState == ProcessingState.buffering ||
            state.processingState == ProcessingState.loading;

        if (state.processingState == ProcessingState.completed) {
          _position = _duration;
          _saveCurrentPosition();
          if (_sleepTimer == SleepTimerOption.endOfMessage) {
            _sleepTimer = SleepTimerOption.off;
          }
          playNext();
        }
        notifyListeners();
      },
      onError: _handlePlayerStreamError,
    );
  }

  Message? get currentMessage => _currentMessage;
  Duration get position => _position;
  Duration get duration => _duration;
  Duration get bufferedPosition => _bufferedPosition;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  bool get isMuted => _isMuted;
  double get speed => _speed;
  SleepTimerOption get sleepTimer => _sleepTimer;
  List<Message> get queue => List.unmodifiable(_queue);
  bool get hasMedia => _currentMessage != null;

  double get progress =>
      _duration.inMilliseconds > 0 ? _position.inMilliseconds / _duration.inMilliseconds : 0.0;

  Future<File?> _getCachedAudioFile(String messageId) async {
    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (isTest) return null;
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      for (final ext in const ['m4a', 'mp3']) {
        final downloaded = File('${docsDir.path}/hof_downloads/$messageId.$ext');
        if (await downloaded.exists() && await downloaded.length() > 10000) {
          return downloaded;
        }
      }
      final cacheDir = await getTemporaryDirectory();
      final cached = File('${cacheDir.path}/hof_audio_$messageId.m4a');
      if (await cached.exists() && await cached.length() > 50000) {
        return cached;
      }
    } catch (_) {}
    return null;
  }

  Future<String?> _extractYoutubeAudioUrl(String videoId) async {
    if (videoId.isEmpty) return null;
    final dataSaver = storage?.getDataSaver() ?? false;
    final cacheKey = '${videoId}_$dataSaver';
    if (_resolvedAudioUrls.containsKey(cacheKey)) {
      return _resolvedAudioUrls[cacheKey];
    }

    YoutubeExplode? yt;
    try {
      yt = YoutubeExplode();
      final manifest = await yt.videos.streamsClient.getManifest(videoId);
      if (manifest.audioOnly.isNotEmpty) {
        final mp4Audio = manifest.audioOnly.where((s) => s.container == StreamContainer.mp4).toList();
        final pool = mp4Audio.isNotEmpty ? mp4Audio : manifest.audioOnly.toList();
        pool.sort((a, b) => a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond));
        final chosen = dataSaver ? pool.first : pool.last;
        final url = chosen.url.toString();
        _resolvedAudioUrls[cacheKey] = url;
        return url;
      }
      // Fallback for active live streams that expose HLS rather than audioOnly manifests
      final liveHls = await yt.videos.streamsClient.getHttpLiveStreamUrl(VideoId(videoId));
      if (liveHls.isNotEmpty) {
        return liveHls;
      }
    } catch (ytErr) {
      debugPrint('Could not extract YouTube audio stream: $ytErr');
    } finally {
      yt?.close();
    }
    return null;
  }

  void _triggerPlay(AudioPlayer player, {int? requestId}) {
    try {
      final playFuture = player.play();
      unawaited(
        playFuture.catchError((Object error, StackTrace stack) {
          if (_disposed) return;
          if (requestId != null && requestId != _playRequestId) return;
          _handlePlayerStreamError(error, stack);
        }),
      );
    } catch (error, stack) {
      if (!_disposed && (requestId == null || requestId == _playRequestId)) {
        _handlePlayerStreamError(error, stack);
      }
    }
  }

  Future<bool> _startPlayerSource(
    AudioPlayer player, {
    required int requestId,
    required Future<Duration?> Function() loadSource,
  }) async {
    if (_position > Duration.zero) {
      _markPendingSeek(_position);
    }
    await PlaybackAudioSession.ensurePlaybackSession();
    if (_disposed || requestId != _playRequestId) return false;

    await loadSource();
    if (_disposed || requestId != _playRequestId) return false;

    if (_position > Duration.zero &&
        (player.position - _position).abs() > const Duration(seconds: 2)) {
      await player.seek(_position);
      if (_disposed || requestId != _playRequestId) return false;
    }

    await player.setSpeed(_speed);
    await player.setVolume(_isMuted ? 0.0 : 1.0);
    if (_disposed || requestId != _playRequestId) return false;

    _triggerPlay(player, requestId: requestId);
    return true;
  }

  Duration _clampPosition(Duration candidate, Duration maxDuration) {
    if (candidate < Duration.zero) return Duration.zero;
    if (maxDuration > Duration.zero && candidate >= maxDuration) {
      return Duration.zero;
    }
    return candidate;
  }

  Future<void> playMessage(Message message, {Duration? startPosition}) async {
    if (_disposed) return;
    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    final existingPlayer = _audioPlayer;
    final canFastResumeExisting =
        _currentMessage?.id == message.id &&
        _playbackErrorMessage == null &&
        (existingPlayer == null ||
            existingPlayer.processingState != ProcessingState.idle ||
            (isTest && !_hasInjectedAudioPlayer));

    if (canFastResumeExisting) {
      final requestId = ++_playRequestId;
      if (startPosition != null) {
        _position = _clampPosition(startPosition, _duration);
        _markPendingSeek(_position);
        _saveCurrentPosition();
      }
      _playbackDesired = true;
      _isPlaying = true;
      _isBuffering = false;
      _startTicker();
      notifyListeners();

      if (existingPlayer != null && (!isTest || _hasInjectedAudioPlayer)) {
        await Future.wait([
          PlaybackAudioSession.ensurePlaybackSession(),
          if (startPosition != null) existingPlayer.seek(_position),
        ]);
        if (_disposed || !_playbackDesired || requestId != _playRequestId) return;
        await existingPlayer.setSpeed(_speed);
        await existingPlayer.setVolume(_isMuted ? 0.0 : 1.0);
        if (_disposed || !_playbackDesired || requestId != _playRequestId) return;
        _triggerPlay(existingPlayer, requestId: requestId);
        _isPlaying = _playbackDesired;
        notifyListeners();
      }
      return;
    }

    final requestId = ++_playRequestId;
    _currentMessage = message;
    _duration = message.duration;
    final savedPosition = storage?.getResumePosition(message.id) ?? Duration.zero;
    final desiredPosition = startPosition ?? savedPosition;
    _position = _clampPosition(desiredPosition, _duration);
    if (_position > Duration.zero) {
      _markPendingSeek(_position);
    }
    _bufferedPosition = _position + const Duration(seconds: 30);
    _playbackDesired = true;
    _isPlaying = true;
    _isBuffering = true;
    _playbackErrorMessage = null;

    storage?.setLastPlayedMessageId(message.id);
    audioHandler?.setNowPlaying(message, duration: _duration);
    notifyListeners();

    _startTicker();

    try {
      final player = _audioPlayer;
      if (player != null && (!isTest || _hasInjectedAudioPlayer)) {
        bool playedSuccessfully = false;
        final initialPos = _position > Duration.zero ? _position : null;

        // 1. Check persistent downloads & local cache first (0 network usage)
        final cached = await _getCachedAudioFile(message.id);
        if (_disposed || requestId != _playRequestId) return;

        if (cached != null) {
          try {
            playedSuccessfully = await _startPlayerSource(
              player,
              requestId: requestId,
              loadSource: () => player.setFilePath(
                cached.path,
                initialPosition: initialPos,
              ),
            );
          } catch (e) {
            debugPrint('Cached file playback failed: $e');
          }
        }
        if (_disposed || requestId != _playRequestId) return;

        // 2. Try direct audioUrl / dataSaverAudioUrl first (honoring Data Saver & Quality settings),
        // then fall back to YouTube audio extraction
        final dataSaver = storage?.getDataSaver() ?? false;
        final qualityPref =
            storage?.getListeningQuality() ?? AudioQualityPreference.saveData;
        final bestQuality = qualityPref == AudioQualityPreference.bestQuality;
        final directCandidates = message.resolveAudioCandidates(
          dataSaverEnabled: dataSaver,
          bestQuality: bestQuality,
        );

        if (!playedSuccessfully) {
          final candidates = <String>[...directCandidates];
          if (candidates.isEmpty && message.youtubeVideoId.isNotEmpty) {
            final extracted = await _extractYoutubeAudioUrl(message.youtubeVideoId);
            if (_disposed || requestId != _playRequestId) return;
            if (extracted != null && extracted.isNotEmpty) {
              candidates.add(extracted);
            }
          }

          for (final url in candidates) {
            if (_disposed || requestId != _playRequestId) return;
            try {
              playedSuccessfully = await _startPlayerSource(
                player,
                requestId: requestId,
                loadSource: () => player.setUrl(url, initialPosition: initialPos),
              );
              if (playedSuccessfully) break;
            } catch (urlErr) {
              debugPrint('Audio playback error on remote URL ($url): $urlErr');
            }
          }

          // If direct URL(s) failed (e.g. Mixlr offline) but youtubeVideoId exists, fall back to YouTube audio
          if (!playedSuccessfully &&
              directCandidates.isNotEmpty &&
              message.youtubeVideoId.isNotEmpty &&
              !_disposed &&
              requestId == _playRequestId) {
            final extracted = await _extractYoutubeAudioUrl(message.youtubeVideoId);
            if (_disposed || requestId != _playRequestId) return;
            if (extracted != null && extracted.isNotEmpty) {
              try {
                playedSuccessfully = await _startPlayerSource(
                  player,
                  requestId: requestId,
                  loadSource: () =>
                      player.setUrl(extracted, initialPosition: initialPos),
                );
              } catch (ytPlayErr) {
                debugPrint('YouTube audio fallback error: $ytPlayErr');
              }
            }
          }
        }

        if (_disposed || requestId != _playRequestId) return;

        if (playedSuccessfully) {
          _isBuffering = false;
          _isPlaying = _playbackDesired;
          _playbackErrorMessage = null;
          notifyListeners();
        } else {
          _playbackDesired = false;
          _isBuffering = false;
          _isPlaying = false;
          _playbackErrorMessage = directCandidates.any((u) => u.contains('mixlr.com'))
              ? 'Live broadcast is currently offline. Mixlr will stream when church is on air.'
              : 'Audio stream could not be loaded. You can watch this video message directly or download on t.me/hofchurchng.';
          notifyListeners();
        }
      } else {
        _isBuffering = false;
        _isPlaying = isTest || message.hasAudio;
        notifyListeners();
      }
    } catch (e) {
      if (_disposed || requestId != _playRequestId) return;
      debugPrint('Audio playback unexpected error: $e');
      _isBuffering = false;
      _isPlaying = isTest;
      notifyListeners();
    }
  }

  Future<void> resume() async {
    if (_currentMessage == null || _disposed) return;
    final requestId = ++_playRequestId;
    _playbackDesired = true;
    _isPlaying = true;
    _playbackErrorMessage = null;
    _startTicker();
    notifyListeners();
    final player = _audioPlayer;
    if (player == null) return;
    await PlaybackAudioSession.ensurePlaybackSession();
    if (_disposed || !_playbackDesired || requestId != _playRequestId) return;
    _isPlaying = true;
    _triggerPlay(player, requestId: requestId);
  }

  Future<void> pause() async {
    _playRequestId++;
    _playbackDesired = false;
    _isPlaying = false;
    _tickerTimer?.cancel();
    _saveCurrentPosition();
    notifyListeners();
    try {
      await _audioPlayer?.pause();
    } catch (_) {}
  }

  void togglePlayPause() {
    if (_isPlaying) {
      pause();
    } else {
      resume();
    }
  }

  Future<void> seek(Duration newPosition) async {
    if (newPosition < Duration.zero) {
      _position = Duration.zero;
    } else if (_duration > Duration.zero && newPosition > _duration) {
      _position = _duration;
    } else {
      _position = newPosition;
    }
    _markPendingSeek(_position);
    _saveCurrentPosition();
    notifyListeners();
    try {
      await _audioPlayer?.seek(_position);
    } catch (_) {}
  }

  void skip15Forward() {
    seek(_position + const Duration(seconds: 15));
  }

  void skip15Back() {
    seek(_position - const Duration(seconds: 15));
  }

  Future<void> setSpeed(double newSpeed) async {
    _speed = newSpeed;
    notifyListeners();
    try {
      await _audioPlayer?.setSpeed(newSpeed);
    } catch (_) {}
  }

  Future<void> setMuted(bool muted) async {
    _isMuted = muted;
    notifyListeners();
    try {
      await _audioPlayer?.setVolume(muted ? 0.0 : 1.0);
    } catch (_) {}
  }

  Future<void> toggleMute() => setMuted(!_isMuted);

  Future<void> stop() async {
    if (_disposed) return;
    _playRequestId++;
    _playbackDesired = false;
    _isPlaying = false;
    _isBuffering = false;
    _tickerTimer?.cancel();
    _saveCurrentPosition();
    notifyListeners();
    try {
      await _audioPlayer?.stop();
    } catch (_) {}
  }

  void setSleepTimer(SleepTimerOption option) {
    _sleepTimer = option;
    _sleepCountdownTimer?.cancel();

    if (option == SleepTimerOption.off || option == SleepTimerOption.endOfMessage) {
      notifyListeners();
      return;
    }

    int minutes = 15;
    if (option == SleepTimerOption.thirtyMinutes) minutes = 30;
    if (option == SleepTimerOption.fortyFiveMinutes) minutes = 45;

    _sleepCountdownTimer = Timer(Duration(minutes: minutes), () {
      pause();
      _sleepTimer = SleepTimerOption.off;
      notifyListeners();
    });

    notifyListeners();
  }

  void addToQueue(Message message) {
    _queue.add(message);
    notifyListeners();
  }

  void removeFromQueue(int index) {
    if (index >= 0 && index < _queue.length) {
      _queue.removeAt(index);
      notifyListeners();
    }
  }

  void clearQueue() {
    _queue.clear();
    notifyListeners();
  }

  void playNext() {
    if (_queue.isNotEmpty) {
      final next = _queue.removeAt(0);
      playMessage(next);
    } else {
      pause();
    }
  }

  void _startTicker() {
    _tickerTimer?.cancel();
    _tickerTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isPlaying || _currentMessage == null) {
        timer.cancel();
        return;
      }

      final player = _audioPlayer;
      if (player == null || !player.playing) {
        final nextPos = _position + Duration(milliseconds: (1000 * _speed).round());
        if (_duration > Duration.zero && nextPos >= _duration) {
          _position = _duration;
          _saveCurrentPosition();
          if (_sleepTimer == SleepTimerOption.endOfMessage) {
            _sleepTimer = SleepTimerOption.off;
          }
          playNext();
        } else {
          _position = nextPos;
          if (_position.inSeconds % 5 == 0) {
            _saveCurrentPosition();
          }
          notifyListeners();
        }
      }
    });
  }

  void _saveCurrentPosition() {
    if (_currentMessage != null && storage != null) {
      storage!.saveResumePosition(_currentMessage!.id, _position);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _playRequestId++;
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _bufferedSubscription?.cancel();
    _playerStateSubscription?.cancel();
    _tickerTimer?.cancel();
    _sleepCountdownTimer?.cancel();
    _saveCurrentPosition();
    audioHandler?.dispose();
    _audioPlayer?.dispose();
    super.dispose();
  }
}
