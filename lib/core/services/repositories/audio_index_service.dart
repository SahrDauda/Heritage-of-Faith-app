import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../constants/app_endpoints.dart';
import '../../models/message.dart';
import '../api/dio_client.dart';
import '../storage/local_storage.dart';

/// Represents a single entry in the portable `audio_index.json` catalog.
class AudioIndexEntry {
  final String youtubeId;
  final String title;
  final String audioUrl;
  final String dataSaverAudioUrl;
  final int standardBytes;
  final int highBytes;
  final int durationSeconds;
  final String speaker;
  final String seriesId;
  final DateTime? date;
  final String scriptureRef;
  final String thumbnailUrl;

  const AudioIndexEntry({
    required this.youtubeId,
    this.title = '',
    required this.audioUrl,
    this.dataSaverAudioUrl = '',
    this.standardBytes = 0,
    this.highBytes = 0,
    this.durationSeconds = 0,
    this.speaker = '',
    this.seriesId = '',
    this.date,
    this.scriptureRef = '',
    this.thumbnailUrl = '',
  });

  factory AudioIndexEntry.fromJson(
    Map<String, dynamic> json, {
    Uri? baseUri,
  }) {
    String resolveUrl(String raw) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return '';
      if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        return trimmed;
      }
      if (baseUri != null) {
        return baseUri.resolve(trimmed).toString();
      }
      return trimmed;
    }

    int parseInt(List<String> keys) {
      for (final k in keys) {
        final v = json[k];
        if (v is int && v > 0) return v;
        if (v is num && v > 0) return v.round();
        if (v is String) {
          final parsed = int.tryParse(v.trim());
          if (parsed != null && parsed > 0) return parsed;
        }
      }
      return 0;
    }

    String pickStr(List<String> keys) {
      for (final k in keys) {
        final v = json[k];
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
      return '';
    }

    final rawPrimary = pickStr(['audio_url', 'audioUrl', 'high_url', 'standard_url']);
    final rawSaver = pickStr([
      'data_saver_url',
      'dataSaverAudioUrl',
      'low_url',
      'mobile_url',
    ]);

    final resolvedPrimary = resolveUrl(rawPrimary);
    final resolvedSaver = resolveUrl(rawSaver);
    final primary = resolvedPrimary.isNotEmpty ? resolvedPrimary : resolvedSaver;

    final standardBytes = parseInt([
      'standard_bytes',
      'data_saver_bytes',
      'standardAudioSizeBytes',
      'bytes',
    ]);
    final highBytes = parseInt([
      'high_bytes',
      'highAudioSizeBytes',
      'bytes',
    ]);

    final rawDate = pickStr(['date', 'published_at']);
    final parsedDate = rawDate.isNotEmpty ? DateTime.tryParse(rawDate) : null;

    return AudioIndexEntry(
      youtubeId: pickStr(['youtube_id', 'youtubeVideoId', 'video_id']),
      title: pickStr(['title']),
      audioUrl: primary,
      dataSaverAudioUrl: resolvedSaver,
      standardBytes: standardBytes > 0 ? standardBytes : highBytes,
      highBytes: highBytes > 0 ? highBytes : standardBytes,
      durationSeconds: parseInt(['duration_seconds', 'durationSeconds']),
      speaker: pickStr(['speaker']),
      seriesId: pickStr(['series_id', 'seriesId']),
      date: parsedDate,
      scriptureRef: pickStr(['scripture_ref', 'scriptureRef']),
      thumbnailUrl: resolveUrl(pickStr(['thumbnail_url', 'thumbnailUrl'])),
    );
  }
}

/// Fetches, caches, and merges direct audio URLs from `audio_index.json`
/// onto HOF sermon messages without coupling the app to a specific bucket host.
class AudioIndexService {
  final DioClient client;
  final LocalStorage? storage;
  final String indexUrl;
  final Duration cacheTtl;

  final Map<String, AudioIndexEntry> _byYoutubeId = {};
  final Map<String, AudioIndexEntry> _byNormalizedTitle = {};
  final List<AudioIndexEntry> _allEntries = [];
  DateTime? _lastFetchAt;
  bool _cacheHydrated = false;
  Future<void>? _inflightRefresh;

  AudioIndexService({
    required this.client,
    this.storage,
    String? indexUrl,
    this.cacheTtl = const Duration(minutes: 5),
  }) : indexUrl = indexUrl ?? AppEndpoints.audioIndexUrl;

  bool get hasEntries => _allEntries.isNotEmpty;
  int get entryCount => _allEntries.length;

  /// Loads cached manifest immediately and refreshes in foreground/background when needed.
  Future<void> ensureLoaded({bool forceRefresh = false}) async {
    _hydrateFromStorageIfNeeded();

    if (indexUrl.trim().isEmpty) return;

    final isStale = _lastFetchAt == null ||
        DateTime.now().difference(_lastFetchAt!) >= cacheTtl;
    if (!forceRefresh && !isStale && _allEntries.isNotEmpty) {
      return;
    }

    _inflightRefresh ??= _fetchRemoteIndex().whenComplete(() {
      _inflightRefresh = null;
    });
    await _inflightRefresh;
  }

  void _hydrateFromStorageIfNeeded() {
    if (_cacheHydrated) return;
    _cacheHydrated = true;
    final cached = storage?.getAudioIndexJson();
    if (cached != null && cached.trim().isNotEmpty) {
      _parseAndStore(cached, persist: false);
    }
  }

  Future<void> _fetchRemoteIndex() async {
    try {
      final raw = await client.get(
        indexUrl,
        options: Options(responseType: ResponseType.plain),
      );
      if (raw == null) return;
      final jsonStr = raw is String ? raw : jsonEncode(raw);
      if (jsonStr.trim().isEmpty) return;
      final count = _parseAndStore(jsonStr, persist: true);
      if (count >= 0) {
        _lastFetchAt = DateTime.now();
      }
    } catch (e) {
      debugPrint('AudioIndexService refresh skipped: $e');
    }
  }

  int _parseAndStore(String rawJson, {required bool persist}) {
    try {
      final decoded = jsonDecode(rawJson);
      Uri? baseUri;
      if (indexUrl.isNotEmpty) {
        baseUri = Uri.tryParse(indexUrl);
      }

      List<dynamic> rawItems = const [];
      if (decoded is Map<String, dynamic>) {
        final explicitBase = decoded['base_url'] as String? ?? decoded['baseUrl'] as String?;
        if (explicitBase != null && explicitBase.trim().isNotEmpty) {
          final normalizedBase = explicitBase.trim().endsWith('/')
              ? explicitBase.trim()
              : '${explicitBase.trim()}/';
          baseUri = Uri.tryParse(normalizedBase) ?? baseUri;
        }
        final candidateList = decoded['items'] ?? decoded['entries'] ?? decoded['messages'];
        if (candidateList is List) {
          rawItems = candidateList;
        } else {
          // Support map-of-youtubeId -> entry object shape
          final mapEntries = <Map<String, dynamic>>[];
          for (final entry in decoded.entries) {
            if (entry.value is Map<String, dynamic>) {
              final valueMap = Map<String, dynamic>.from(entry.value as Map<String, dynamic>);
              valueMap.putIfAbsent('youtube_id', () => entry.key);
              mapEntries.add(valueMap);
            }
          }
          rawItems = mapEntries;
        }
      } else if (decoded is List) {
        rawItems = decoded;
      }

      final parsed = <AudioIndexEntry>[];
      final byId = <String, AudioIndexEntry>{};
      final byTitle = <String, AudioIndexEntry>{};

      for (final rawItem in rawItems) {
        if (rawItem is! Map) continue;
        final map = Map<String, dynamic>.from(rawItem);
        final entry = AudioIndexEntry.fromJson(map, baseUri: baseUri);
        if (entry.audioUrl.isEmpty && entry.dataSaverAudioUrl.isEmpty) continue;
        parsed.add(entry);
        if (entry.youtubeId.isNotEmpty) {
          byId[entry.youtubeId] = entry;
        }
        final normTitle = normalizeKey(entry.title);
        if (normTitle.isNotEmpty) {
          byTitle[normTitle] = entry;
        }
      }

      _allEntries
        ..clear()
        ..addAll(parsed);
      _byYoutubeId
        ..clear()
        ..addAll(byId);
      _byNormalizedTitle
        ..clear()
        ..addAll(byTitle);

      if (persist && storage != null) {
        storage!.setAudioIndexJson(rawJson);
      }
      return parsed.length;
    } catch (e) {
      debugPrint('Failed to parse audio_index.json: $e');
      return -1;
    }
  }

  /// Looks up a catalog entry for a [Message] by YouTube ID first, then normalized title.
  AudioIndexEntry? findForMessage(Message message) {
    _hydrateFromStorageIfNeeded();
    if (message.youtubeVideoId.isNotEmpty) {
      final exact = _byYoutubeId[message.youtubeVideoId];
      if (exact != null) return exact;
    }
    final norm = normalizeKey(message.title);
    if (norm.isNotEmpty) {
      return _byNormalizedTitle[norm];
    }
    return null;
  }

  /// Enriches a single [Message] with matching direct audio URLs, byte sizes,
  /// and optionally updates fallback dates with authoritative manifest dates.
  Message applyToMessage(Message message, {bool preferManifestDate = false}) {
    final entry = findForMessage(message);
    if (entry == null) return message;

    // Never clobber an explicit live audio URL (like Mixlr)
    final mergedAudioUrl =
        message.audioUrl.isNotEmpty ? message.audioUrl : entry.audioUrl;
    final mergedSaverUrl = message.dataSaverAudioUrl.isNotEmpty
        ? message.dataSaverAudioUrl
        : entry.dataSaverAudioUrl;
    final mergedStandardBytes = message.standardAudioSizeBytes > 0
        ? message.standardAudioSizeBytes
        : entry.standardBytes;
    final mergedHighBytes = message.highAudioSizeBytes > 0
        ? message.highAudioSizeBytes
        : entry.highBytes;
    final mergedDuration = (entry.durationSeconds > 0 &&
            (message.duration == Duration.zero ||
                message.duration == const Duration(minutes: 60)))
        ? Duration(seconds: entry.durationSeconds)
        : message.duration;
    final mergedDate = (preferManifestDate && entry.date != null)
        ? entry.date!
        : message.date;

    return message.copyWith(
      date: mergedDate,
      audioUrl: mergedAudioUrl,
      dataSaverAudioUrl: mergedSaverUrl,
      standardAudioSizeBytes: mergedStandardBytes,
      highAudioSizeBytes: mergedHighBytes,
      duration: mergedDuration,
    );
  }

  /// Enriches every [Message] in [messages] uniformly.
  List<Message> applyToMessages(
    List<Message> messages, {
    bool preferManifestDate = false,
  }) {
    _hydrateFromStorageIfNeeded();
    if (_allEntries.isEmpty) return messages;
    return messages
        .map((m) => applyToMessage(m, preferManifestDate: preferManifestDate))
        .toList();
  }

  /// Converts manifest entries that are not yet in [existingMessages] into
  /// browseable [Message] items (e.g., Telegram-only sermons with title/date metadata).
  List<Message> extraCatalogMessages(Iterable<Message> existingMessages) {
    _hydrateFromStorageIfNeeded();
    if (_allEntries.isEmpty) return const [];
    final existingIds = existingMessages
        .map((m) => m.youtubeVideoId)
        .where((id) => id.isNotEmpty)
        .toSet();
    final existingTitles = existingMessages
        .map((m) => normalizeKey(m.title))
        .where((t) => t.isNotEmpty)
        .toSet();

    final extras = <Message>[];
    for (int i = 0; i < _allEntries.length; i++) {
      final e = _allEntries[i];
      if (e.title.isEmpty) continue;
      if (e.youtubeId.isNotEmpty && existingIds.contains(e.youtubeId)) continue;
      final normTitle = normalizeKey(e.title);
      if (normTitle.isNotEmpty && existingTitles.contains(normTitle)) continue;

      final stableId = e.youtubeId.isNotEmpty
          ? 'yt_${e.youtubeId}'
          : 'idx_${normTitle.replaceAll(' ', '_')}_$i';
      extras.add(Message(
        id: stableId,
        title: e.title,
        speaker: e.speaker.isNotEmpty ? e.speaker : 'Rev. Peter Alabi',
        date: e.date ?? DateTime.now(),
        seriesId: e.seriesId.isNotEmpty ? e.seriesId : 'series_archive',
        partNumber: 1,
        scriptureRef: e.scriptureRef,
        scriptureTranslation: 'NKJV',
        duration: Duration(
          seconds: e.durationSeconds > 0 ? e.durationSeconds : 3600,
        ),
        youtubeVideoId: e.youtubeId,
        audioUrl: e.audioUrl,
        dataSaverAudioUrl: e.dataSaverAudioUrl,
        standardAudioSizeBytes: e.standardBytes,
        highAudioSizeBytes: e.highBytes,
        thumbnailUrl: e.thumbnailUrl.isNotEmpty
            ? e.thumbnailUrl
            : (e.youtubeId.isNotEmpty
                ? 'https://i2.ytimg.com/vi/${e.youtubeId}/hqdefault.jpg'
                : ''),
        description: '${e.title} — Heritage of Faith Church Global audio archive.',
      ));
    }
    return extras;
  }

  /// Normalizes sermon titles for resilient matching between Telegram MP3s and YouTube titles.
  static String normalizeKey(String raw) {
    return raw
        .toLowerCase()
        .replaceAll('hofchurchglobal', ' ')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
  }
}

