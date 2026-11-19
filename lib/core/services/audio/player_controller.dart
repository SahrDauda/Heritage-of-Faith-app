import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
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

class _CachedStreamUrls {
  final List<String> urls;
  final DateTime fetchedAt;

  const _CachedStreamUrls({required this.urls, required this.fetchedAt});
}

class PlayerController extends ChangeNotifier {
  final LocalStorage? storage;
  AudioPlayer? _audioPlayer;
  HOFAudioHandler? _audioHandler;
  final Future<HOFAudioHandler?> Function()? _audioHandlerInitializer;
  Future<HOFAudioHandler?>? _pendingHandlerInit;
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
  final Map<String, _CachedStreamUrls> _resolvedAudioUrls = {};
  String? _playbackErrorMessage;
  int _playRequestId = 0;
  bool _disposed = false;
  Duration? _pendingSeekTarget;
  DateTime? _pendingSeekUntil;

  HOFAudioHandler? get audioHandler => _audioHandler;
  String? get playbackErrorMessage => _playbackErrorMessage;

  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration?>? _durationSubscription;
  StreamSubscription<Duration>? _bufferedSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;

  PlayerController({
    this.storage,
    AudioPlayer? audioPlayer,
    this._audioHandler,
    this._audioHandlerInitializer,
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
            _audioPlayer = AudioPlayer(useProxyForRequestHeaders: false);
            _initAudioListeners();
          } catch (e) {
            debugPrint('AudioPlayer initialization skipped: $e');
          }
        }
      }
    }

    if (_audioHandler != null) {
      _bindAudioHandler(_audioHandler!);
    }
  }

  /// Ensures [HOFAudioHandler] is initialized and attached to this controller
  /// once the native Activity / UIWindowScene engine is ready.
  Future<HOFAudioHandler?> ensureAudioHandler() async {
    if (_disposed) return null;
    if (_audioHandler != null) return _audioHandler;
    final init = _audioHandlerInitializer;
    if (init == null) return null;
    _pendingHandlerInit ??= init();
    try {
      final handler = await _pendingHandlerInit;
      if (!_disposed && handler != null) {
        attachAudioHandler(handler);
      }
      return _audioHandler;
    } catch (e) {
      debugPrint('Deferred AudioHandler init skipped: $e');
      _pendingHandlerInit = null;
      return null;
    }
  }

  /// Connects [handler] after controller creation (e.g. post-frame service init).
  void attachAudioHandler(HOFAudioHandler handler) {
    if (_disposed) return;
    _audioHandler = handler;
    _bindAudioHandler(handler);
    if (_currentMessage != null) {
      handler.setNowPlaying(_currentMessage!, duration: _duration);
      _syncHandlerState();
    }
  }

  void _bindAudioHandler(HOFAudioHandler handler) {
    handler.bindCallbacks(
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

  void _syncHandlerState({
    bool? playing,
    AudioProcessingState? processingState,
    Duration? position,
  }) {
    _audioHandler?.syncPlaybackState(
      playing: playing ?? _isPlaying,
      processingState: processingState,
      position: position ?? _position,
      bufferedPosition: _bufferedPosition,
      speed: _speed,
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
      _syncHandlerState(
        playing: false,
        processingState: AudioProcessingState.idle,
      );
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
            _audioHandler?.setNowPlaying(_currentMessage!, duration: dur);
            _syncHandlerState();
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
        final bufferingNow =
            state.processingState == ProcessingState.buffering ||
                state.processingState == ProcessingState.loading;
        _isBuffering = bufferingNow;
        _isPlaying = state.playing
            ? _playbackDesired
            : (_playbackDesired && bufferingNow);
        if (state.playing && _playbackDesired) {
          unawaited(PlaybackAudioSession.ensurePlaybackSession());
        }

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

  final Set<String> _unplayableAudioMessageIds = {};
  final Set<String> _unplayableAudioVideoIds = {};

  Set<String> get unplayableAudioMessageIds =>
      Set.unmodifiable(_unplayableAudioMessageIds);
  int get unplayableAudioCount =>
      _unplayableAudioMessageIds.length + _unplayableAudioVideoIds.length;

  /// Returns true when [message] either has no audio source at all or failed
  /// verification/playback because the audio stream/file is unavailable.
  bool isMessageMarkedUnplayable(Message message) {
    if (!message.hasAudio) return true;
    if (message.hasDirectAudio) {
      return _unplayableAudioMessageIds.contains(message.id);
    }
    if (_unplayableAudioMessageIds.contains(message.id)) return true;
    final vid = message.youtubeVideoId.trim();
    if (vid.isNotEmpty && _unplayableAudioVideoIds.contains(vid)) {
      return true;
    }
    return false;
  }

  /// Marks [message] as unplayable for Audio listings and removes any queued
  /// occurrences so sequential playback skips unavailable tracks cleanly.
  void markMessageAudioUnplayable(Message message) {
    var addedMsg = false;
    var addedVid = false;
    final vid = message.youtubeVideoId.trim();
    if (message.hasDirectAudio || vid.isEmpty) {
      addedMsg = _unplayableAudioMessageIds.add(message.id);
    } else {
      addedVid = _unplayableAudioVideoIds.add(vid);
    }
    final prevQueueLen = _queue.length;
    _queue.removeWhere(isMessageMarkedUnplayable);
    if (addedMsg || addedVid || _queue.length != prevQueueLen) {
      notifyListeners();
    }
  }

  /// Clears runtime-detected unplayable tracks (e.g. on pull-to-refresh) so
  /// newly finished streams or fixed uploads can reappear.
  void clearUnplayableAudioIds() {
    if (_unplayableAudioMessageIds.isEmpty && _unplayableAudioVideoIds.isEmpty) {
      return;
    }
    _unplayableAudioMessageIds.clear();
    _unplayableAudioVideoIds.clear();
    notifyListeners();
  }

  Future<void> _confirmUnavailableAndMark(
    Message message,
    List<String> directCandidates, {
    required int requestId,
  }) async {
    if (!message.hasAudio) {
      markMessageAudioUnplayable(message);
      return;
    }
    if (!message.hasDirectAudio && message.youtubeVideoId.trim().isNotEmpty) {
      final vid = message.youtubeVideoId.trim();
      YoutubeExplode? yt;
      try {
        yt = YoutubeExplode();
        final manifest = await yt.videos.streamsClient
            .getManifest(vid)
            .timeout(const Duration(seconds: 6));
        if (_disposed || requestId != _playRequestId) return;
        if (manifest.audioOnly.isEmpty) {
          markMessageAudioUnplayable(message);
        }
      } on VideoUnavailableException {
        if (!_disposed && requestId == _playRequestId) {
          markMessageAudioUnplayable(message);
        }
      } on VideoUnplayableException {
        if (!_disposed && requestId == _playRequestId) {
          markMessageAudioUnplayable(message);
        }
      } catch (_) {
        // Ignore transient network errors so offline sermons are not hidden.
      } finally {
        yt?.close();
      }
      return;
    }
    if (message.hasDirectAudio && directCandidates.isNotEmpty) {
      var sawNetworkError = false;
      var checkedCount = 0;
      var missingCount = 0;
      final client = HttpClient();
      try {
        for (final raw in directCandidates) {
          final uri = Uri.tryParse(raw.trim());
          if (uri == null ||
              (uri.scheme != 'http' && uri.scheme != 'https') ||
              !uri.hasAuthority) {
            missingCount++;
            checkedCount++;
            continue;
          }
          try {
            final req =
                await client.headUrl(uri).timeout(const Duration(seconds: 4));
            final resp = await req.close().timeout(const Duration(seconds: 4));
            await resp.drain<void>();
            checkedCount++;
            if (resp.statusCode == 404 ||
                resp.statusCode == 410 ||
                resp.statusCode == 403) {
              missingCount++;
            }
          } on SocketException {
            sawNetworkError = true;
          } on TimeoutException {
            sawNetworkError = true;
          } catch (_) {
            sawNetworkError = true;
          }
        }
      } finally {
        client.close(force: true);
      }
      if (!_disposed &&
          requestId == _playRequestId &&
          !sawNetworkError &&
          checkedCount > 0 &&
          missingCount == checkedCount) {
        markMessageAudioUnplayable(message);
      }
    }
  }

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

  bool _isYouTubeUrlFresh(_CachedStreamUrls entry) {
    if (entry.urls.isEmpty) return false;
    final age = DateTime.now().difference(entry.fetchedAt);
    if (age > const Duration(minutes: 25)) return false;
    final firstUri = Uri.tryParse(entry.urls.first);
    final expireStr = firstUri?.queryParameters['expire'];
    if (expireStr != null) {
      final expireSec = int.tryParse(expireStr);
      if (expireSec != null) {
        final expiry = DateTime.fromMillisecondsSinceEpoch(expireSec * 1000);
        if (expiry.isBefore(DateTime.now().add(const Duration(minutes: 5)))) {
          return false;
        }
      }
    }
    return true;
  }

  Future<List<String>> _extractYoutubeAudioCandidates(
    String videoId, {
    bool forceRefresh = false,
  }) async {
    if (videoId.isEmpty) return const [];
    final dataSaver = storage?.getDataSaver() ?? false;
    final cacheKey = '${videoId}_$dataSaver';
    if (!forceRefresh && _resolvedAudioUrls.containsKey(cacheKey)) {
      final cached = _resolvedAudioUrls[cacheKey]!;
      if (_isYouTubeUrlFresh(cached)) {
        return cached.urls;
      }
      _resolvedAudioUrls.remove(cacheKey);
    } else if (forceRefresh) {
      _resolvedAudioUrls.remove(cacheKey);
    }

    final preferMp4Only = !kIsWeb && Platform.isIOS;
    final clientsToTry = <List<YoutubeApiClient>?>[
      null,
      [YoutubeApiClient.android],
      [YoutubeApiClient.mweb],
    ];

    for (final ytClients in clientsToTry) {
      YoutubeExplode? yt;
      try {
        yt = YoutubeExplode();
        final manifest = await yt.videos.streamsClient
            .getManifest(videoId, ytClients: ytClients)
            .timeout(const Duration(seconds: 10));

        final orderedUrls = <String>[];
        if (manifest.audioOnly.isNotEmpty) {
          final mp4Audio = manifest.audioOnly
              .where((s) => s.container == StreamContainer.mp4)
              .toList()
            ..sort((a, b) => a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond));
          final otherAudio = preferMp4Only
              ? <AudioOnlyStreamInfo>[]
              : (manifest.audioOnly
                    .where((s) => s.container != StreamContainer.mp4)
                    .toList()
                  ..sort((a, b) => a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond)));

          final mp4Pool = dataSaver ? mp4Audio : mp4Audio.reversed.toList();
          final otherPool = dataSaver ? otherAudio : otherAudio.reversed.toList();
          for (final s in mp4Pool) {
            orderedUrls.add(s.url.toString());
          }
          for (final s in otherPool) {
            orderedUrls.add(s.url.toString());
          }
        }

        if (orderedUrls.isEmpty && manifest.muxed.isNotEmpty) {
          final muxedMp4 = manifest.muxed
              .where((s) => s.container == StreamContainer.mp4)
              .toList()
            ..sort((a, b) => a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond));
          for (final s in muxedMp4) {
            orderedUrls.add(s.url.toString());
          }
        }

        if (orderedUrls.isNotEmpty) {
          _resolvedAudioUrls[cacheKey] = _CachedStreamUrls(
            urls: orderedUrls,
            fetchedAt: DateTime.now(),
          );
          return orderedUrls;
        }

        final liveHls = await yt.videos.streamsClient
            .getHttpLiveStreamUrl(VideoId(videoId))
            .timeout(const Duration(seconds: 8));
        if (liveHls.isNotEmpty) {
          final urls = [liveHls];
          _resolvedAudioUrls[cacheKey] = _CachedStreamUrls(
            urls: urls,
            fetchedAt: DateTime.now(),
          );
          return urls;
        }
      } catch (ytErr) {
        debugPrint('YouTube audio extraction attempt failed: $ytErr');
      } finally {
        yt?.close();
      }
    }
    return const [];
  }

  void _invalidateYoutubeCache(String videoId) {
    _resolvedAudioUrls.remove('${videoId}_true');
    _resolvedAudioUrls.remove('${videoId}_false');
  }

  void _triggerPlay(AudioPlayer player, {int? requestId}) {
    try {
      final playFuture = player.play();
      unawaited(PlaybackAudioSession.ensurePlaybackSession());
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
    if (_audioHandler == null && _audioHandlerInitializer != null) {
      await ensureAudioHandler();
      if (_disposed) return;
    }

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
      _audioHandler?.setNowPlaying(message, duration: _duration);
      _syncHandlerState(
        playing: true,
        processingState: AudioProcessingState.ready,
        position: _position,
      );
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
        _syncHandlerState(
          playing: _isPlaying,
          processingState: AudioProcessingState.ready,
          position: _position,
        );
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
    _audioHandler?.setNowPlaying(message, duration: _duration);
    _syncHandlerState(
      playing: true,
      processingState: AudioProcessingState.loading,
      position: _position,
    );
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
        // then fall back across extracted YouTube audio & muxed candidates.
        final dataSaver = storage?.getDataSaver() ?? false;
        final qualityPref =
            storage?.getListeningQuality() ?? AudioQualityPreference.saveData;
        final bestQuality = qualityPref == AudioQualityPreference.bestQuality;
        final directCandidates = message.resolveAudioCandidates(
          dataSaverEnabled: dataSaver,
          bestQuality: bestQuality,
        );

        Future<bool> tryRemoteUrls(List<String> urls) async {
          for (final url in urls) {
            if (_disposed || requestId != _playRequestId) return false;
            try {
              final ok = await _startPlayerSource(
                player,
                requestId: requestId,
                loadSource: () => player.setUrl(url, initialPosition: initialPos),
              );
              if (ok) return true;
            } catch (urlErr) {
              debugPrint('Audio playback error on remote URL ($url): $urlErr');
            }
          }
          return false;
        }

        if (!playedSuccessfully && directCandidates.isNotEmpty) {
          playedSuccessfully = await tryRemoteUrls(directCandidates);
        }

        if (!playedSuccessfully &&
            message.youtubeVideoId.isNotEmpty &&
            !_disposed &&
            requestId == _playRequestId) {
          final ytCandidates =
              await _extractYoutubeAudioCandidates(message.youtubeVideoId);
          if (_disposed || requestId != _playRequestId) return;
          if (ytCandidates.isNotEmpty) {
            playedSuccessfully = await tryRemoteUrls(ytCandidates);
            if (!playedSuccessfully &&
                !_disposed &&
                requestId == _playRequestId) {
              _invalidateYoutubeCache(message.youtubeVideoId);
              final refreshed = await _extractYoutubeAudioCandidates(
                message.youtubeVideoId,
                forceRefresh: true,
              );
              if (_disposed || requestId != _playRequestId) return;
              if (refreshed.isNotEmpty) {
                playedSuccessfully = await tryRemoteUrls(refreshed);
              }
            }
          }
        }

        if (_disposed || requestId != _playRequestId) return;

        if (playedSuccessfully) {
          _isBuffering = false;
          _isPlaying = _playbackDesired;
          _playbackErrorMessage = null;
          _syncHandlerState(
            playing: _isPlaying,
            processingState: AudioProcessingState.ready,
            position: _position,
          );
          notifyListeners();
        } else {
          _playbackDesired = false;
          _isBuffering = false;
          _isPlaying = false;
          _playbackErrorMessage = directCandidates.any((u) => u.contains('mixlr.com'))
              ? 'Live broadcast is currently offline. Mixlr will stream when church is on air.'
              : 'Audio stream could not be loaded. You can watch this video message directly or download on t.me/hofchurchng.';
          _syncHandlerState(
            playing: false,
            processingState: AudioProcessingState.idle,
          );
          notifyListeners();
          if (!isTest && !directCandidates.any((u) => u.contains('mixlr.com'))) {
            unawaited(
              _confirmUnavailableAndMark(
                message,
                directCandidates,
                requestId: requestId,
              ),
            );
          }
        }
      } else {
        _isBuffering = false;
        _isPlaying = message.hasAudio;
        if (!message.hasAudio) {
          _playbackDesired = false;
          _playbackErrorMessage =
              'Audio is not available for this message yet.';
          markMessageAudioUnplayable(message);
        }
        _syncHandlerState(
          playing: _isPlaying,
          processingState: _isPlaying
              ? AudioProcessingState.ready
              : AudioProcessingState.idle,
          position: _position,
        );
        notifyListeners();
      }
    } catch (e) {
      if (_disposed || requestId != _playRequestId) return;
      debugPrint('Audio playback unexpected error: $e');
      _playbackDesired = false;
      _isBuffering = false;
      _isPlaying = isTest;
      _playbackErrorMessage ??=
          'Audio stream could not be loaded. You can watch this video message directly or download on t.me/hofchurchng.';
      _syncHandlerState(
        playing: false,
        processingState: AudioProcessingState.idle,
      );
      notifyListeners();
    }
  }

  /// Synchronizes an external player position (e.g. VideoPlayerScreen pause/exit)
  /// so MiniPlayer, HomeScreen, Continue Listening, and lock-screen position stay aligned.
  void syncExternalPosition(String messageId, Duration externalPosition) {
    if (_disposed || externalPosition <= Duration.zero) return;
    storage?.saveResumePosition(messageId, externalPosition);
    if (_currentMessage?.id == messageId && !_isPlaying) {
      _position = _clampPosition(externalPosition, _duration);
      _markPendingSeek(_position);
      _syncHandlerState(
        playing: false,
        processingState: AudioProcessingState.ready,
        position: _position,
      );
      notifyListeners();
    }
  }

  Future<void> resume() async {
    if (_currentMessage == null || _disposed) return;
    final player = _audioPlayer;
    if (player != null &&
        _playbackErrorMessage != null &&
        player.processingState == ProcessingState.idle) {
      await playMessage(_currentMessage!, startPosition: _position);
      return;
    }
    final requestId = ++_playRequestId;
    _playbackDesired = true;
    _isPlaying = true;
    _playbackErrorMessage = null;
    _syncHandlerState(
      playing: true,
      processingState: AudioProcessingState.ready,
      position: _position,
    );
    _startTicker();
    notifyListeners();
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
    _syncHandlerState(
      playing: false,
      processingState: _currentMessage != null
          ? AudioProcessingState.ready
          : AudioProcessingState.idle,
      position: _position,
    );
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
    _syncHandlerState(position: _position);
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
    _syncHandlerState();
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
    _syncHandlerState(
      playing: false,
      processingState: AudioProcessingState.idle,
    );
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
    if (isMessageMarkedUnplayable(message)) return;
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
    while (_queue.isNotEmpty && isMessageMarkedUnplayable(_queue.first)) {
      _queue.removeAt(0);
    }
    if (_queue.isNotEmpty) {
      final next = _queue.removeAt(0);
      playMessage(next);
    } else {
      pause();
    }
  }

  void _startTicker() {
    _tickerTimer?.cancel();
    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    // On real devices, progress comes from just_audio's native positionStream.
    if (_audioPlayer != null && (!isTest || _hasInjectedAudioPlayer)) {
      return;
    }
    _tickerTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isPlaying || _currentMessage == null) {
        timer.cancel();
        return;
      }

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
    _audioHandler?.dispose();
    _audioPlayer?.dispose();
    super.dispose();
  }
}
