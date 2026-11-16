import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../../core/models/message.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/storage/local_storage.dart';

/// Coordinates seek/play/rate/mute state for a [YoutubePlayerController] so
/// Audio <-> Video transitions keep the exact playback timestamp even before
/// `value.isReady` becomes true, and filters stale pre-seek position ticks.
class YoutubePlaybackSync {
  Duration? _pendingSeek;
  bool _pendingPlay = false;
  double? _pendingRate;
  bool? _pendingMute;
  Duration? _guardedTarget;
  DateTime? _guardUntil;

  /// Resolves the best starting position when entering or toggling Video mode.
  static Duration resolveStartPosition({
    Duration? explicit,
    required PlayerController playerController,
    required Message message,
    LocalStorage? storage,
  }) {
    if (explicit != null && explicit > Duration.zero) {
      return explicit;
    }
    if (playerController.currentMessage?.id == message.id &&
        playerController.position > Duration.zero) {
      return playerController.position;
    }
    final effectiveStorage = storage ?? playerController.storage;
    final saved = effectiveStorage?.getResumePosition(message.id) ?? Duration.zero;
    return saved > Duration.zero ? saved : Duration.zero;
  }

  /// Records a manual seek target so stale pre-seek ticks don't overwrite UI state.
  void markSeek(Duration target) {
    if (target > Duration.zero) {
      _guardedTarget = target;
      _guardUntil = DateTime.now().add(const Duration(seconds: 3));
    }
  }

  /// Registers initial player expectations when a controller is newly constructed
  /// with `flags.startAt`.
  void queueInitial({
    Duration? guardPosition,
    double? rate,
    bool? mute,
  }) {
    reset();
    if (guardPosition != null && guardPosition > Duration.zero) {
      _guardedTarget = guardPosition;
      _guardUntil = DateTime.now().add(const Duration(seconds: 3));
    }
    if (rate != null && rate != 1.0) {
      _pendingRate = rate;
    }
    if (mute == true) {
      _pendingMute = true;
    }
  }

  /// Applies or queues seek, play, playback rate, and mute state cleanly.
  void seekAndPlay(
    YoutubePlayerController? controller, {
    Duration? seekTo,
    bool play = true,
    double? rate,
    bool? mute,
  }) {
    if (seekTo != null && seekTo > Duration.zero) {
      markSeek(seekTo);
    }

    if (controller != null && controller.value.isReady) {
      if (mute != null) {
        if (mute) {
          controller.mute();
        } else {
          controller.unMute();
        }
      }
      if (rate != null) {
        controller.setPlaybackRate(rate);
      }
      if (seekTo != null && seekTo > Duration.zero) {
        controller.seekTo(seekTo);
      }
      if (play) {
        controller.play();
      }
      _pendingSeek = null;
      _pendingPlay = false;
      _pendingRate = null;
      _pendingMute = null;
      return;
    }

    if (seekTo != null && seekTo > Duration.zero) {
      _pendingSeek = seekTo;
    }
    if (play) _pendingPlay = true;
    if (rate != null) _pendingRate = rate;
    if (mute != null) _pendingMute = mute;
  }

  /// Flushes any queued actions once [controller.value.isReady] becomes true.
  void flushIfReady(YoutubePlayerController controller) {
    if (!controller.value.isReady) return;
    if (_pendingMute != null) {
      if (_pendingMute!) {
        controller.mute();
      } else {
        controller.unMute();
      }
      _pendingMute = null;
    }
    if (_pendingRate != null) {
      controller.setPlaybackRate(_pendingRate!);
      _pendingRate = null;
    }
    if (_pendingSeek != null) {
      controller.seekTo(_pendingSeek!);
      _pendingSeek = null;
    }
    if (_pendingPlay) {
      controller.play();
      _pendingPlay = false;
    }
  }

  /// Returns true while waiting for a freshly requested seek target so stale
  /// pre-seek position ticks (e.g., `0:00`) do not pull the UI backward.
  bool shouldIgnoreStalePosition(Duration reported) {
    final target = _guardedTarget;
    final until = _guardUntil;
    if (target == null || until == null) return false;
    if (DateTime.now().isAfter(until)) {
      _guardedTarget = null;
      _guardUntil = null;
      return false;
    }
    if ((reported - target).abs() <= const Duration(seconds: 2)) {
      _guardedTarget = null;
      _guardUntil = null;
      return false;
    }
    return true;
  }

  /// Returns the most accurate current video position across ready, pending, and
  /// guarded seek states.
  Duration currentPosition(
    YoutubePlayerController? controller, {
    required Duration fallback,
  }) {
    if (_pendingSeek != null && _pendingSeek! > Duration.zero) {
      return _pendingSeek!;
    }
    if (_guardedTarget != null &&
        _guardUntil != null &&
        DateTime.now().isBefore(_guardUntil!)) {
      return _guardedTarget!;
    }
    if (controller != null && controller.value.isReady) {
      final reported = controller.value.position;
      if (reported > Duration.zero) {
        return reported;
      }
    }
    return fallback;
  }

  void reset() {
    _pendingSeek = null;
    _pendingPlay = false;
    _pendingRate = null;
    _pendingMute = null;
    _guardedTarget = null;
    _guardUntil = null;
  }
}
