import 'message.dart';

enum SleepTimerOption {
  off,
  fifteenMinutes,
  thirtyMinutes,
  fortyFiveMinutes,
  endOfMessage,
}

class PlaybackState {
  final Message? currentMessage;
  final Duration position;
  final Duration duration;
  final Duration bufferedPosition;
  final bool isPlaying;
  final bool isBuffering;
  final double speed;
  final SleepTimerOption sleepTimer;
  final List<Message> queue;

  const PlaybackState({
    this.currentMessage,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.bufferedPosition = Duration.zero,
    this.isPlaying = false,
    this.isBuffering = false,
    this.speed = 1.0,
    this.sleepTimer = SleepTimerOption.off,
    this.queue = const [],
  });

  bool get hasMedia => currentMessage != null;

  double get progress =>
      duration.inMilliseconds > 0 ? position.inMilliseconds / duration.inMilliseconds : 0.0;

  PlaybackState copyWith({
    Message? currentMessage,
    Duration? position,
    Duration? duration,
    Duration? bufferedPosition,
    bool? isPlaying,
    bool? isBuffering,
    double? speed,
    SleepTimerOption? sleepTimer,
    List<Message>? queue,
  }) {
    return PlaybackState(
      currentMessage: currentMessage ?? this.currentMessage,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      speed: speed ?? this.speed,
      sleepTimer: sleepTimer ?? this.sleepTimer,
      queue: queue ?? this.queue,
    );
  }
}

