import '../constants/external_links.dart';

class Message {
  final String id;
  final String title;
  final String speaker;
  final DateTime date;
  final String seriesId;
  final int partNumber;
  final String scriptureRef;
  final String scriptureTranslation;
  final Duration duration;
  final String youtubeVideoId;
  final String audioUrl;
  final String dataSaverAudioUrl;
  final int standardAudioSizeBytes; // e.g. ~14-24 MB
  final int highAudioSizeBytes;     // e.g. ~29-48 MB
  final String thumbnailUrl;
  final String description;

  const Message({
    required this.id,
    required this.title,
    required this.speaker,
    required this.date,
    required this.seriesId,
    required this.partNumber,
    required this.scriptureRef,
    required this.scriptureTranslation,
    required this.duration,
    required this.youtubeVideoId,
    required this.audioUrl,
    this.dataSaverAudioUrl = '',
    required this.standardAudioSizeBytes,
    required this.highAudioSizeBytes,
    required this.thumbnailUrl,
    this.description = '',
  });

  String get standardSizeFormatted {
    final mb = (standardAudioSizeBytes / (1024 * 1024)).toStringAsFixed(0);
    return '$mb MB';
  }

  String get durationFormatted {
    final minutes = duration.inMinutes;
    return '$minutes min';
  }

  bool get hasVideo => youtubeVideoId.trim().isNotEmpty;

  static bool hasValidAudioUri(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final lower = trimmed.toLowerCase();
    if (lower == 'null' || lower == 'none' || lower == 'undefined') {
      return false;
    }
    if (trimmed.contains('://')) {
      final parsed = Uri.tryParse(trimmed);
      return parsed != null && parsed.hasAuthority && parsed.host.isNotEmpty;
    }
    return true;
  }

  bool get hasDirectAudio =>
      hasValidAudioUri(audioUrl) || hasValidAudioUri(dataSaverAudioUrl);
  bool get hasAudio => hasDirectAudio || youtubeVideoId.trim().isNotEmpty;

  /// True when [scriptureRef] holds an actual verse reference rather than a generic tag.
  bool get hasDisplayableScripture {
    final trimmed = scriptureRef.trim().toLowerCase();
    return trimmed.isNotEmpty &&
        !trimmed.contains('scripture focus') &&
        !trimmed.contains('broadcast') &&
        !trimmed.contains('audio message') &&
        trimmed != 'scripture';
  }

  /// Canonical YouTube watch URL when this message has an associated video ID.
  String get youtubeWatchUrl {
    final vid = youtubeVideoId.trim();
    if (vid.isEmpty) return '';
    if (vid.startsWith('http://') || vid.startsWith('https://')) {
      return vid;
    }
    return 'https://www.youtube.com/watch?v=$vid';
  }

  /// Best external link to share for this message (YouTube video first, then audio).
  String get shareUrl {
    if (youtubeWatchUrl.isNotEmpty) return youtubeWatchUrl;
    if (audioUrl.trim().isNotEmpty) return audioUrl.trim();
    if (dataSaverAudioUrl.trim().isNotEmpty) return dataSaverAudioUrl.trim();
    return ExternalLinks.youtube;
  }

  /// Selects the best direct audio URL given the listener's data/quality settings.
  String resolveAudioUrl({bool dataSaverEnabled = false, bool bestQuality = false}) {
    final candidates = resolveAudioCandidates(
      dataSaverEnabled: dataSaverEnabled,
      bestQuality: bestQuality,
    );
    return candidates.isNotEmpty ? candidates.first : '';
  }

  /// Returns non-empty direct audio URLs ordered by preference for resilient fallback.
  List<String> resolveAudioCandidates({
    bool dataSaverEnabled = false,
    bool bestQuality = false,
  }) {
    final preferDataSaver = dataSaverEnabled || !bestQuality;
    final ordered = preferDataSaver
        ? <String>[dataSaverAudioUrl, audioUrl]
        : <String>[audioUrl, dataSaverAudioUrl];
    final result = <String>[];
    for (final url in ordered) {
      if (url.isNotEmpty && !result.contains(url)) {
        result.add(url);
      }
    }
    return result;
  }

  /// Selects the expected byte size matching the active data-saver / quality mode.
  int resolveAudioSizeBytes({bool dataSaverEnabled = false, bool bestQuality = false}) {
    final preferDataSaver = dataSaverEnabled || !bestQuality;
    if (preferDataSaver && standardAudioSizeBytes > 0) {
      return standardAudioSizeBytes;
    }
    if (highAudioSizeBytes > 0) {
      return highAudioSizeBytes;
    }
    return standardAudioSizeBytes;
  }

  Message copyWith({
    String? id,
    String? title,
    String? speaker,
    DateTime? date,
    String? seriesId,
    int? partNumber,
    String? scriptureRef,
    String? scriptureTranslation,
    Duration? duration,
    String? youtubeVideoId,
    String? audioUrl,
    String? dataSaverAudioUrl,
    int? standardAudioSizeBytes,
    int? highAudioSizeBytes,
    String? thumbnailUrl,
    String? description,
  }) {
    return Message(
      id: id ?? this.id,
      title: title ?? this.title,
      speaker: speaker ?? this.speaker,
      date: date ?? this.date,
      seriesId: seriesId ?? this.seriesId,
      partNumber: partNumber ?? this.partNumber,
      scriptureRef: scriptureRef ?? this.scriptureRef,
      scriptureTranslation: scriptureTranslation ?? this.scriptureTranslation,
      duration: duration ?? this.duration,
      youtubeVideoId: youtubeVideoId ?? this.youtubeVideoId,
      audioUrl: audioUrl ?? this.audioUrl,
      dataSaverAudioUrl: dataSaverAudioUrl ?? this.dataSaverAudioUrl,
      standardAudioSizeBytes: standardAudioSizeBytes ?? this.standardAudioSizeBytes,
      highAudioSizeBytes: highAudioSizeBytes ?? this.highAudioSizeBytes,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      description: description ?? this.description,
    );
  }

  String get dateFormatted {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  factory Message.fromJson(Map<String, dynamic> json) {
    final parsedDate = json['date'] is String
        ? DateTime.tryParse(json['date'] as String)
        : null;
    return Message(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      speaker: json['speaker'] as String? ?? 'Rev. Peter Alabi',
      date: parsedDate ?? DateTime.fromMillisecondsSinceEpoch(0),
      seriesId: json['seriesId'] as String? ?? '',
      partNumber: json['partNumber'] as int? ?? 1,
      scriptureRef: json['scriptureRef'] as String? ?? '',
      scriptureTranslation: json['scriptureTranslation'] as String? ?? 'NKJV',
      duration: Duration(seconds: json['durationSeconds'] as int? ?? 3600),
      youtubeVideoId: json['youtubeVideoId'] as String? ?? '',
      audioUrl: json['audioUrl'] as String? ?? '',
      dataSaverAudioUrl: json['dataSaverAudioUrl'] as String? ?? '',
      standardAudioSizeBytes: json['standardAudioSizeBytes'] as int? ?? 25165824, // 24 MB default
      highAudioSizeBytes: json['highAudioSizeBytes'] as int? ?? 50331648,     // 48 MB default
      thumbnailUrl: json['thumbnailUrl'] as String? ?? '',
      description: json['description'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'speaker': speaker,
      'date': date.toIso8601String(),
      'seriesId': seriesId,
      'partNumber': partNumber,
      'scriptureRef': scriptureRef,
      'scriptureTranslation': scriptureTranslation,
      'durationSeconds': duration.inSeconds,
      'youtubeVideoId': youtubeVideoId,
      'audioUrl': audioUrl,
      'dataSaverAudioUrl': dataSaverAudioUrl,
      'standardAudioSizeBytes': standardAudioSizeBytes,
      'highAudioSizeBytes': highAudioSizeBytes,
      'thumbnailUrl': thumbnailUrl,
      'description': description,
    };
  }
}

