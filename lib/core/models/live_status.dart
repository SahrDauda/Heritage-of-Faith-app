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

