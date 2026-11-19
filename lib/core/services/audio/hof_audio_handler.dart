import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../../models/message.dart';

/// Bridges [AudioPlayer] and [PlayerController] with Android/iOS lock-screen
/// controls and media notifications via `audio_service`.
class HOFAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer _player;
  StreamSubscription<PlaybackEvent>? _eventSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;
  int? _lastQueueIndex;

  Future<void> Function()? _onPlay;
  Future<void> Function()? _onPause;
  Future<void> Function()? _onStop;
  Future<void> Function(Duration position)? _onSeek;
  VoidCallback? _onFastForward;
  VoidCallback? _onRewind;
  VoidCallback? _onSkipToNext;
  Future<void> Function(double speed)? _onSetSpeed;

  HOFAudioHandler(this._player) {
    _eventSubscription = _player.playbackEventStream.listen(
      (event) {
        _lastQueueIndex = event.currentIndex;
        playbackState.add(_buildPlaybackState());
      },
      onError: (Object error, StackTrace stack) {
        debugPrint('HOFAudioHandler playbackEvent error: $error');
      },
    );
    _playerStateSubscription = _player.playerStateStream.listen(
      (state) {
        playbackState.add(
          _buildPlaybackState(
            playing: state.playing,
            processingState: state.processingState,
          ),
        );
      },
      onError: (Object error, StackTrace stack) {
        debugPrint('HOFAudioHandler playerState error: $error');
      },
    );
  }

  /// Connects UI/storage-aware [PlayerController] callbacks so notification
  /// and lock-screen actions stay synchronized with app state.
  void bindCallbacks({
    required Future<void> Function() onPlay,
    required Future<void> Function() onPause,
    required Future<void> Function() onStop,
    required Future<void> Function(Duration position) onSeek,
    required VoidCallback onFastForward,
    required VoidCallback onRewind,
    required VoidCallback onSkipToNext,
    required Future<void> Function(double speed) onSetSpeed,
  }) {
    _onPlay = onPlay;
    _onPause = onPause;
    _onStop = onStop;
    _onSeek = onSeek;
    _onFastForward = onFastForward;
    _onRewind = onRewind;
    _onSkipToNext = onSkipToNext;
    _onSetSpeed = onSetSpeed;
  }

  /// Broadcasts the current [Message] metadata to the system media session.
  void setNowPlaying(Message message, {Duration? duration}) {
    final effectiveDuration = (duration != null && duration > Duration.zero)
        ? duration
        : (message.duration > Duration.zero ? message.duration : null);
    final isLive = message.seriesId == 'live_service';
    mediaItem.add(
      MediaItem(
        id: message.id,
        album: 'Heritage of Faith Church',
        title: message.title,
        artist: message.speaker,
        playable: true,
        duration: effectiveDuration,
        artUri: message.thumbnailUrl.isNotEmpty
            ? Uri.tryParse(message.thumbnailUrl)
            : null,
        extras: <String, dynamic>{'isLive': isLive},
      ),
    );
  }

  /// Pushes an explicit [PlaybackState] snapshot so Android/iOS lock-screen
  /// controls and progress bars reflect seeks, pauses, and speed immediately.
  void syncPlaybackState({
    bool? playing,
    AudioProcessingState? processingState,
    Duration? position,
    Duration? bufferedPosition,
    double? speed,
  }) {
    final mappedProcessing = const {
      ProcessingState.idle: AudioProcessingState.idle,
      ProcessingState.loading: AudioProcessingState.loading,
      ProcessingState.buffering: AudioProcessingState.buffering,
      ProcessingState.ready: AudioProcessingState.ready,
      ProcessingState.completed: AudioProcessingState.completed,
    }[_player.processingState]!;

    playbackState.add(
      _buildState(
        playing: playing ?? _player.playing,
        processingState: processingState ?? mappedProcessing,
        position: position ?? _player.position,
        bufferedPosition: bufferedPosition ?? _player.bufferedPosition,
        speed: speed ?? _player.speed,
      ),
    );
  }

  @override
  Future<void> play() async {
    if (_onPlay != null) {
      await _onPlay!();
    } else {
      await _player.play();
    }
  }

  @override
  Future<void> pause() async {
    if (_onPause != null) {
      await _onPause!();
    } else {
      await _player.pause();
    }
  }

  @override
  Future<void> stop() async {
    if (_onStop != null) {
      await _onStop!();
    } else {
      await _player.stop();
    }
    playbackState.add(
      playbackState.value.copyWith(
        playing: false,
        processingState: AudioProcessingState.idle,
      ),
    );
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    if (_onSeek != null) {
      await _onSeek!(position);
    } else {
      await _player.seek(position);
    }
  }

  @override
  Future<void> fastForward() async {
    if (_onFastForward != null) {
      _onFastForward!();
    } else {
      await _player.seek(_player.position + const Duration(seconds: 15));
    }
  }

  @override
  Future<void> rewind() async {
    if (_onRewind != null) {
      _onRewind!();
    } else {
      final target = _player.position - const Duration(seconds: 15);
      await _player.seek(target < Duration.zero ? Duration.zero : target);
    }
  }

  @override
  Future<void> skipToNext() async {
    _onSkipToNext?.call();
  }

  @override
  Future<void> setSpeed(double speed) async {
    if (_onSetSpeed != null) {
      await _onSetSpeed!(speed);
    } else {
      await _player.setSpeed(speed);
    }
  }

  PlaybackState _buildPlaybackState({
    bool? playing,
    ProcessingState? processingState,
  }) {
    final effectivePlaying = playing ?? _player.playing;
    final effectiveProcessing = processingState ?? _player.processingState;
    return _buildState(
      playing: effectivePlaying,
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[effectiveProcessing]!,
      position: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
    );
  }

  PlaybackState _buildState({
    required bool playing,
    required AudioProcessingState processingState,
    required Duration position,
    required Duration bufferedPosition,
    required double speed,
  }) {
    return PlaybackState(
      controls: [
        MediaControl.rewind,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.fastForward,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.play,
        MediaAction.pause,
        MediaAction.playPause,
        MediaAction.stop,
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
        MediaAction.fastForward,
        MediaAction.rewind,
        MediaAction.setSpeed,
        MediaAction.skipToNext,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: processingState,
      playing: playing,
      updatePosition: position < Duration.zero ? Duration.zero : position,
      bufferedPosition:
          bufferedPosition < Duration.zero ? Duration.zero : bufferedPosition,
      speed: speed,
      queueIndex: _lastQueueIndex,
    );
  }

  Future<void> dispose() async {
    await _eventSubscription?.cancel();
    await _playerStateSubscription?.cancel();
  }
}

