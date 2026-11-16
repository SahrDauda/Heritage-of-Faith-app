import '../constants/external_links.dart';

enum LiveState {
  offline,
  startingSoon,
  liveNow,
  ended,
}

class LiveStatus {
  final LiveState state;
  final String streamTitle;
  final String streamDescription;
  final String? youtubeVideoId;
  final String? audioStreamUrl;
  final DateTime? scheduledStartTime;

  const LiveStatus({
    required this.state,
    this.streamTitle = '',
    this.streamDescription = '',
    this.youtubeVideoId,
    this.audioStreamUrl,
    this.scheduledStartTime,
  });

  bool get isLive => state == LiveState.liveNow;
  bool get isStartingSoon => state == LiveState.startingSoon;

  /// Canonical YouTube watch URL when the broadcast exposes a video ID.
  String get youtubeWatchUrl {
    final vid = (youtubeVideoId ?? '').trim();
    if (vid.isEmpty) return '';
    if (vid.startsWith('http://') || vid.startsWith('https://')) {
      return vid;
    }
    return 'https://www.youtube.com/watch?v=$vid';
  }

  /// Best external YouTube URL to share for this live service state.
  String get shareUrl {
    if (youtubeWatchUrl.isNotEmpty) return youtubeWatchUrl;
    return ExternalLinks.youtube;
  }

  factory LiveStatus.fromJson(Map<String, dynamic> json) {
    LiveState state = LiveState.offline;
    final stateStr = json['state'] as String?;
    if (stateStr == 'liveNow') state = LiveState.liveNow;
    if (stateStr == 'startingSoon') state = LiveState.startingSoon;
    if (stateStr == 'ended') state = LiveState.ended;

    return LiveStatus(
      state: state,
      streamTitle: json['streamTitle'] as String? ?? '',
      streamDescription: json['streamDescription'] as String? ?? '',
      youtubeVideoId: json['youtubeVideoId'] as String?,
      audioStreamUrl: json['audioStreamUrl'] as String?,
      scheduledStartTime: json['scheduledStartTime'] != null
          ? DateTime.tryParse(json['scheduledStartTime'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'state': state.name,
      'streamTitle': streamTitle,
      'streamDescription': streamDescription,
      'youtubeVideoId': youtubeVideoId,
      'audioStreamUrl': audioStreamUrl,
      'scheduledStartTime': scheduledStartTime?.toIso8601String(),
    };
  }
}

