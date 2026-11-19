import 'dart:convert';
import 'package:dio/dio.dart';
import '../../constants/external_links.dart';
import '../api/dio_client.dart';
import '../storage/local_storage.dart';
import '../../models/message.dart';
import '../../models/series.dart';
import 'audio_index_service.dart';
import 'messages_repository.dart';
import 'youtube_catalog_seed.dart';

class YouTubeMessagesRepository implements MessagesRepository {
  final DioClient client;
  final String channelId;
  final LocalStorage? storage;
  late final AudioIndexService audioIndexService;
  List<Message> _cachedMessages = [];
  final Map<String, List<Message>> _cachedSeriesMessages = {};
  DateTime? _lastChannelFetchAt;
  bool _diskCacheHydrated = false;
  final Set<String> _upcomingVideoIds = {};
  final Set<String> _unplayableAudioVideoIds = {};

  /// Checks YouTube watch HTML to distinguish genuinely playable VOD sermons
  /// from upcoming, offline, live-only, private, or unplayable broadcasts.
  static bool isUnplayableAudioWatchHtml(String body) {
    if (body.isEmpty) return false;
    final isUpcoming = body.contains('"isUpcoming":true') ||
        body.contains('"status":"LIVE_STREAM_OFFLINE"');
    final isRestrictedOrBroken = body.contains('"status":"UNPLAYABLE"') ||
        body.contains('"status":"ERROR"') ||
        body.contains('"status":"LOGIN_REQUIRED"');
    final isLiveOnlyStream = body.contains('"liveStreamabilityRenderer"') ||
        body.contains('"isLive":true') ||
        body.contains('"isLiveNow":true');
    final missingVodAdaptiveFormats =
        body.contains('"streamingData"') && !body.contains('"adaptiveFormats"');
    return isUpcoming ||
        isRestrictedOrBroken ||
        isLiveOnlyStream ||
        missingVodAdaptiveFormats;
  }

  @override
  bool isAudioPlayable(Message message) {
    if (!message.hasAudio) return false;
    if (message.hasDirectAudio) return true;
    final vid = message.youtubeVideoId.trim();
    if (vid.isEmpty) return false;
    return !_upcomingVideoIds.contains(vid) &&
        !_unplayableAudioVideoIds.contains(vid);
  }
  final Set<String> _playableCheckedIds = {};
  static const Duration _channelCacheTtl = Duration(minutes: 5);

  static const String hofMixlrAudioStreamUrl = 'https://listen.mixlr.com/8ab52fbebd925e2c2e98f8aa6d66028b';
  static const String hofMixlrChannelUrl = 'https://hofchurchglobal.mixlr.com';

  /// Resolves the canonical YouTube playlist ID for [seriesId], if known.
  static String? playlistIdForSeries(String seriesId) {
    final mapped = seriesPlaylistIds[seriesId];
    if (mapped != null && mapped.isNotEmpty) return mapped;
    if (seriesId.startsWith('series_PL') && seriesId.length > 7) {
      return seriesId.substring(7);
    }
    return null;
  }

  /// Canonical YouTube playlist URL for [seriesId], falling back to the HOF channel.
  static String playlistUrlForSeries(String seriesId) {
    final playlistId = playlistIdForSeries(seriesId);
    if (playlistId != null && playlistId.isNotEmpty) {
      return 'https://www.youtube.com/playlist?list=$playlistId';
    }
    return ExternalLinks.youtube;
  }

  static Map<String, String> get seriesPlaylistIds =>
      YouTubeCatalogSeed.seriesPlaylistIds;

  static List<Series> get officialSeriesList =>
      YouTubeCatalogSeed.officialSeriesList;

  static Map<String, List<Map<String, String>>> get authenticSeriesData =>
      YouTubeCatalogSeed.authenticSeriesData;

  YouTubeMessagesRepository({
    DioClient? client,
    this.channelId = 'UCV2xi_w10k6ewdPVxDP6uCQ',
    this.storage,
    AudioIndexService? audioIndexService,
    String? audioIndexUrl,
  }) : client = client ?? DioClient() {
    this.audioIndexService = audioIndexService ??
        AudioIndexService(
          client: this.client,
          storage: storage,
          indexUrl: audioIndexUrl,
        );
  }

  String _responseAsText(dynamic raw) {
    if (raw == null) return '';
    if (raw is String) return raw;
    return raw.toString();
  }

  void _hydrateCachedMessagesIfNeeded() {
    if (_diskCacheHydrated) return;
    _diskCacheHydrated = true;
    final raw = storage?.getCachedMessagesJson();
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final hydrated = decoded
            .whereType<Map>()
            .map((m) => Message.fromJson(Map<String, dynamic>.from(m)))
            .where((m) => m.id.isNotEmpty && m.title.isNotEmpty)
            .toList();
        if (hydrated.isNotEmpty && _cachedMessages.isEmpty) {
          _cachedMessages = hydrated;
        }
      }
    } catch (_) {}
  }

  void _persistCachedMessages(List<Message> messages) {
    if (storage == null || messages.isEmpty) return;
    try {
      storage!.setCachedMessagesJson(
        jsonEncode(messages.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }

  /// Checks whether the newest YouTube RSS candidate videos are scheduled
  /// upcoming placeholders (`isUpcoming: true` / `LIVE_STREAM_OFFLINE`) so
  /// they don't displace the latest completed sermon before broadcast starts.
  Future<void> _detectUpcomingStreams(
    List<Message> candidates, {
    bool forceRecheck = false,
    int maxChecks = 15,
  }) async {
    final toCheck = candidates
        .where(
          (m) =>
              m.youtubeVideoId.isNotEmpty &&
              !m.hasDirectAudio &&
              (forceRecheck ||
                  !_playableCheckedIds.contains(m.youtubeVideoId) ||
                  _upcomingVideoIds.contains(m.youtubeVideoId) ||
                  _unplayableAudioVideoIds.contains(m.youtubeVideoId)),
        )
        .take(maxChecks)
        .toList();
    if (toCheck.isEmpty) return;

    const batchSize = 6;
    for (var i = 0; i < toCheck.length; i += batchSize) {
      final chunk = toCheck.skip(i).take(batchSize).toList();
      await Future.wait(
        chunk.map((m) async {
          final vid = m.youtubeVideoId;
          try {
            final raw = await client.get(
              'https://www.youtube.com/watch?v=$vid',
              options: Options(
                responseType: ResponseType.plain,
                headers: {'Accept': '*/*'},
              ),
            );
            final body = _responseAsText(raw);
            _playableCheckedIds.add(vid);
            if (body.isEmpty) return;
            final isUpcoming = body.contains('"isUpcoming":true') ||
                body.contains('"status":"LIVE_STREAM_OFFLINE"');
            if (isUpcoming) {
              _upcomingVideoIds.add(vid);
            } else {
              _upcomingVideoIds.remove(vid);
            }
            if (isUpcoming || isUnplayableAudioWatchHtml(body)) {
              _unplayableAudioVideoIds.add(vid);
            } else {
              _unplayableAudioVideoIds.remove(vid);
            }
          } catch (_) {
            // Offline or timeout: keep assumed playable.
          }
        }),
      );
    }
  }

  /// Refreshes channel RSS and audio manifest caches on pull-to-refresh.
  Future<List<Message>> refreshMessages() => _fetchMessages(forceRefresh: true);

  @override
  Future<Message> getLatestMessage() async {
    final messages = await getMessages();
    if (messages.isNotEmpty) {
      return messages.firstWhere(
        (m) => !_upcomingVideoIds.contains(m.youtubeVideoId),
        orElse: () => messages.first,
      );
    }
    await audioIndexService.ensureLoaded();
    return audioIndexService.applyToMessage(
      Message(
        id: 'yt_AfTKL4u7JzU',
        title: 'DAY 12 EVENING — 40 DOT',
        speaker: 'Rev. Peter Alabi',
        date: DateTime(2026, 11, 12),
        seriesId: 'series_40_dot',
        partNumber: 12,
        scriptureRef: 'Romans 8',
        scriptureTranslation: 'NKJV',
        duration: const Duration(minutes: 75),
        youtubeVideoId: 'AfTKL4u7JzU',
        audioUrl: '',
        standardAudioSizeBytes: 0,
        highAudioSizeBytes: 0,
        thumbnailUrl: 'https://i2.ytimg.com/vi/AfTKL4u7JzU/hqdefault.jpg',
        description:
            '40 Days of Transformation: intensive prayer and revelatory apostolic teaching with Rev. Peter Alabi.',
      ),
      preferManifestDate: true,
    );
  }

  @override
  Future<List<Series>> getRecentSeries() async => officialSeriesList.take(4).toList();

  @override
  Future<List<Series>> getAllSeries() async => officialSeriesList;

  @override
  Future<Series?> getSeriesById(String seriesId) async {
    try {
      final pid = seriesPlaylistIds[seriesId] ?? seriesId.replaceFirst('series_', '');
      return officialSeriesList.firstWhere(
        (s) =>
            s.id == seriesId ||
            s.id == 'series_$pid' ||
            seriesPlaylistIds[s.id] == pid ||
            s.id.replaceFirst('series_', '') == pid,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Message>> getMessagesForSeries(String seriesId) async {
    await audioIndexService.ensureLoaded();
    if (_cachedSeriesMessages.containsKey(seriesId)) {
      return audioIndexService.applyToMessages(_cachedSeriesMessages[seriesId]!);
    }

    final playlistId = seriesPlaylistIds[seriesId] ?? seriesId.replaceFirst('series_', '');
    if (playlistId.isNotEmpty) {
      // 1. Try parsing full live YouTube playlist page
      try {
        final rawData = await client.get(
          'https://www.youtube.com/playlist?list=$playlistId',
          options: Options(
            responseType: ResponseType.plain,
            headers: {
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
              'Accept-Language': 'en-US,en;q=0.9',
            },
          ),
        );
        final resStr = _responseAsText(rawData);
        if (resStr.isNotEmpty) {
          final chunks = resStr.split('"lockupViewModel":');
          final parsed = <Message>[];
          for (final c in chunks.skip(1)) {
            final vm = RegExp(r'"(?:contentId|videoId)":\s*"([a-zA-Z0-9_-]{11})"').firstMatch(c);
            if (vm == null) continue;
            final vid = vm.group(1)!;

            final tm = RegExp(r'"title":\s*\{\s*(?:"content"|"runs":\[\{"text"):\s*"([^"]+)"').firstMatch(c) ??
                RegExp(r'"accessibilityContext":\s*\{\s*"label":\s*"([^"]+)"').firstMatch(c);
            final rawTitle = tm?.group(1) ?? 'Message';
            final cleanTitle = _cleanTitle(rawTitle);

            final dm = RegExp(r'"thumbnailBadgeViewModel":\s*\{.*?"text":\s*"([0-9:]+)"').firstMatch(c);
            final durStr = dm?.group(1) ?? '1:00:00';

            final partMatch = RegExp(r'\b(?:Part|Day|Lesson|Session)\s*(\d+)\b', caseSensitive: false).firstMatch(cleanTitle);
            final parsedPart = partMatch != null ? int.parse(partMatch.group(1)!) : parsed.length + 1;

            parsed.add(Message(
              id: 'yt_$vid',
              title: cleanTitle,
              speaker: cleanTitle.toUpperCase().contains('FUNLOLA ALABI') ? 'Pastor Funlola Alabi' : 'Rev. Peter Alabi',
              date: DateTime.now().subtract(Duration(days: parsed.length * 7)),
              seriesId: seriesId,
              partNumber: parsedPart,
              scriptureRef: _extractScripture(cleanTitle),
              scriptureTranslation: 'NKJV',
              duration: _parseDurationString(durStr),
              youtubeVideoId: vid,
              audioUrl: '',
              standardAudioSizeBytes: 0,
              highAudioSizeBytes: 0,
              thumbnailUrl: 'https://i2.ytimg.com/vi/$vid/hqdefault.jpg',
              description: '$cleanTitle. Heritage of Faith Church Global broadcast with ${cleanTitle.toUpperCase().contains("FUNLOLA ALABI") ? "Pastor Funlola Alabi" : "Rev. Peter Alabi"}.',
            ));
          }

          if (parsed.isNotEmpty) {
            // Sort ascending by part number so Part 1 is ALWAYS first!
            parsed.sort((a, b) => a.partNumber.compareTo(b.partNumber));
            final hydratedSeries =
                audioIndexService.applyToMessages(parsed, preferManifestDate: true);
            await _detectUpcomingStreams(hydratedSeries, maxChecks: 40);
            _cachedSeriesMessages[seriesId] = hydratedSeries;
            return hydratedSeries;
          }
        }
      } catch (_) {}

      // 2. Try XML playlist feed fallback
      try {
        final rawXml = await client.get(
          'https://www.youtube.com/feeds/videos.xml?playlist_id=$playlistId',
          options: Options(
            responseType: ResponseType.plain,
            headers: {'Accept': '*/*'},
          ),
        );
        final xmlStr = _responseAsText(rawXml);
        if (xmlStr.isNotEmpty) {
          final messages = _parseYouTubeRss(xmlStr, defaultSeriesId: seriesId);
          if (messages.isNotEmpty) {
            final hydratedRssSeries =
                audioIndexService.applyToMessages(messages);
            await _detectUpcomingStreams(hydratedRssSeries, maxChecks: 40);
            _cachedSeriesMessages[seriesId] = hydratedRssSeries;
            return hydratedRssSeries;
          }
        }
      } catch (_) {}
    }

    final fallback = audioIndexService.applyToMessages(
      _getFallbackSeriesMessages(seriesId),
      preferManifestDate: true,
    );
    await _detectUpcomingStreams(fallback, maxChecks: 40);
    _cachedSeriesMessages[seriesId] = fallback;
    return fallback;
  }

  List<Message> _mergeCatalogWithFallback(List<Message> primary) {
    final merged = <Message>[];
    final seenKeys = <String>{};

    void addUnique(Message msg) {
      final key = msg.youtubeVideoId.isNotEmpty ? msg.youtubeVideoId : msg.id;
      if (seenKeys.add(key)) {
        merged.add(msg);
      }
    }

    final hydratedPrimary = audioIndexService.applyToMessages(primary);
    for (final m in hydratedPrimary) {
      addUnique(m);
    }
    final hydratedFallback = audioIndexService.applyToMessages(
      _getAllFallbackMessages(),
      preferManifestDate: true,
    );
    for (final m in hydratedFallback) {
      addUnique(m);
    }
    for (final m in audioIndexService.extraCatalogMessages(merged)) {
      addUnique(m);
    }

    final hydrated = audioIndexService.applyToMessages(merged);
    hydrated.sort((a, b) {
      final aUpcoming = _upcomingVideoIds.contains(a.youtubeVideoId);
      final bUpcoming = _upcomingVideoIds.contains(b.youtubeVideoId);
      if (aUpcoming != bUpcoming) {
        return aUpcoming ? 1 : -1;
      }
      final sameDay = a.date.year == b.date.year &&
          a.date.month == b.date.month &&
          a.date.day == b.date.day;
      if (sameDay && a.hasDirectAudio != b.hasDirectAudio) {
        return a.hasDirectAudio ? -1 : 1;
      }
      return b.date.compareTo(a.date);
    });
    return hydrated;
  }

  @override
  Future<List<Message>> getMessages({
    String? category,
    String? seriesId,
    int? year,
    String? speaker,
  }) =>
      _fetchMessages(
        category: category,
        seriesId: seriesId,
        year: year,
        speaker: speaker,
      );

  Future<List<Message>> _fetchMessages({
    String? category,
    String? seriesId,
    int? year,
    String? speaker,
    bool forceRefresh = false,
  }) async {
    if (seriesId != null && category == null && year == null && speaker == null) {
      return getMessagesForSeries(seriesId);
    }

    await audioIndexService.ensureLoaded(forceRefresh: forceRefresh);
    _hydrateCachedMessagesIfNeeded();

    final isStale = _lastChannelFetchAt == null ||
        DateTime.now().difference(_lastChannelFetchAt!) >= _channelCacheTtl;

    if (!forceRefresh && !isStale && _cachedMessages.isNotEmpty) {
      final merged = _mergeCatalogWithFallback(_cachedMessages);
      return _filter(merged, category, seriesId, year, speaker);
    }

    try {
      final rawXml = await client.get(
        'https://www.youtube.com/feeds/videos.xml?channel_id=$channelId',
        options: Options(
          responseType: ResponseType.plain,
          headers: {'Accept': '*/*'},
        ),
      );
      final xmlStr = _responseAsText(rawXml);
      if (xmlStr.isNotEmpty) {
        final messages = _parseYouTubeRss(xmlStr);
        if (messages.isNotEmpty) {
          final sortedRss = List<Message>.from(messages)
            ..sort((a, b) => b.date.compareTo(a.date));
          await _detectUpcomingStreams(
            audioIndexService.applyToMessages(sortedRss),
            forceRecheck: forceRefresh,
          );
          _cachedMessages = sortedRss;
          _lastChannelFetchAt = DateTime.now();
          final cacheable = sortedRss
              .where((m) => !_upcomingVideoIds.contains(m.youtubeVideoId))
              .toList();
          _persistCachedMessages(cacheable.isNotEmpty ? cacheable : sortedRss);
          final merged = _mergeCatalogWithFallback(sortedRss);
          return _filter(merged, category, seriesId, year, speaker);
        }
      }
    } catch (_) {}

    final merged = _mergeCatalogWithFallback(_cachedMessages);
    return _filter(merged, category, seriesId, year, speaker);
  }

  DateTime _fallbackDateForSeriesItem(Series series, int index) {
    if (series.id == 'series_40_dot' || series.id == 'series_PLdqEAf5FSWQw') {
      return DateTime(2026, 11, 1).add(Duration(days: index));
    }
    return DateTime(series.year, 1, 1).add(Duration(days: index * 7));
  }

  List<Message> _getFallbackSeriesMessages(String seriesId) {
    final pid = seriesPlaylistIds[seriesId] ?? seriesId.replaceFirst('series_', '');
    final series = officialSeriesList.firstWhere(
      (s) =>
          s.id == seriesId ||
          s.id == 'series_$pid' ||
          seriesPlaylistIds[s.id] == pid ||
          s.id.replaceFirst('series_', '') == pid,
      orElse: () => Series(
        id: seriesId,
        title: 'Sermon Series',
        description: 'Heritage of Faith Church Global teaching series with Rev. Peter Alabi.',
        artworkUrl: 'https://images.unsplash.com/photo-1507692049790-de58290a4334?w=600&auto=format&fit=crop',
        year: DateTime.now().year,
        messageCount: 4,
        category: 'sunday',
      ),
    );

    List<Map<String, String>>? vids = authenticSeriesData[seriesId];
    if (vids == null) {
      if (authenticSeriesData.containsKey('series_$pid')) {
        vids = authenticSeriesData['series_$pid'];
      } else {
        for (final entry in seriesPlaylistIds.entries) {
          if (entry.value == pid && authenticSeriesData.containsKey(entry.key)) {
            vids = authenticSeriesData[entry.key];
            break;
          }
        }
      }
    }
    if (vids != null && vids.isNotEmpty) {
      final activeVids = vids;
      final list = List.generate(
        activeVids.length,
        (i) {
          final v = activeVids[i];
          final vidId = v['id']!;
          final title = v['title']!;
          final partMatch = RegExp(r'\b(?:Part|Day|Lesson|Session)\s*(\d+)\b', caseSensitive: false).firstMatch(title);
          final parsedPart = partMatch != null ? int.parse(partMatch.group(1)!) : i + 1;
          return Message(
            id: 'yt_$vidId',
            title: title,
            speaker: v['speaker'] ?? (title.toUpperCase().contains('FUNLOLA ALABI') ? 'Pastor Funlola Alabi' : 'Rev. Peter Alabi'),
            date: _fallbackDateForSeriesItem(series, i),
            seriesId: seriesId,
            partNumber: parsedPart,
            scriptureRef: v['scripture'] ?? _extractScripture(title),
            scriptureTranslation: 'NKJV',
            duration: const Duration(minutes: 60),
            youtubeVideoId: vidId,
            audioUrl: '',
            standardAudioSizeBytes: 0,
            highAudioSizeBytes: 0,
            thumbnailUrl: 'https://i2.ytimg.com/vi/$vidId/hqdefault.jpg',
            description: '$title with ${v['speaker'] ?? "Rev. Peter Alabi"}. Heritage of Faith Church Global broadcast.',
          );
        },
      );
      list.sort((a, b) => a.partNumber.compareTo(b.partNumber));
      return list;
    }

    final count = series.messageCount > 0 ? series.messageCount : 4;
    return List.generate(
      count,
      (i) => Message(
        id: '${series.id}_part_${i + 1}',
        title: '${series.title} — Part ${i + 1}',
        speaker: 'Rev. Peter Alabi',
        date: _fallbackDateForSeriesItem(series, i),
        seriesId: series.id,
        partNumber: i + 1,
        scriptureRef: _extractScripture(series.title),
        scriptureTranslation: 'NKJV',
        duration: const Duration(minutes: 60),
        youtubeVideoId: '1Jy5IFFSwqY',
        audioUrl: '',
        standardAudioSizeBytes: 0,
        highAudioSizeBytes: 0,
        thumbnailUrl: series.artworkUrl.isNotEmpty
            ? series.artworkUrl
            : 'https://images.unsplash.com/photo-1507692049790-de58290a4334?w=600&auto=format&fit=crop',
        description: series.description,
      ),
    );
  }

  static final RegExp _scriptureRegex = RegExp(
    r'\b(?:Genesis|Exodus|Leviticus|Numbers|Deuteronomy|Joshua|Judges|Ruth|1\s*Samuel|2\s*Samuel|1\s*Kings|2\s*Kings|1\s*Chronicles|2\s*Chronicles|Ezra|Nehemiah|Esther|Job|Psalms?|Proverbs|Ecclesiastes|Song of Solomon|Isaiah|Jeremiah|Lamentations|Ezekiel|Daniel|Hosea|Joel|Amos|Obadiah|Jonah|Micah|Nahum|Habakkuk|Zephaniah|Haggai|Zechariah|Malachi|Matthew|Mark|Luke|John|Acts|Romans|1\s*Corinthians|2\s*Corinthians|Galatians|Ephesians|Philippians|Colossians|1\s*Thessalonians|2\s*Thessalonians|1\s*Timothy|2\s*Timothy|Titus|Philemon|Hebrews|James|1\s*Peter|2\s*Peter|1\s*John|2\s*John|3\s*John|Jude|Revelation)\s+\d+(?::\d+(?:[–-]\d+)?)?',
    caseSensitive: false,
  );

  String _extractScripture(String text) {
    final m = _scriptureRegex.firstMatch(text);
    return m != null ? m.group(0)! : '';
  }

  Duration _parseDurationString(String s) {
    try {
      final parts = s.split(':').map((p) => int.tryParse(p) ?? 0).toList();
      if (parts.length == 3) {
        return Duration(hours: parts[0], minutes: parts[1], seconds: parts[2]);
      } else if (parts.length == 2) {
        return Duration(minutes: parts[0], seconds: parts[1]);
      }
    } catch (_) {}
    return const Duration(minutes: 60);
  }

  List<Message> _getAllFallbackMessages() {
    return [
      ..._getFallbackSeriesMessages('series_40_dot'),
      ..._getFallbackSeriesMessages('series_ephesians'),
      ..._getFallbackSeriesMessages('series_spirit_things'),
      ..._getFallbackSeriesMessages('series_word_fest_2026'),
      ..._getFallbackSeriesMessages('series_grace_radiance'),
      ..._getFallbackSeriesMessages('series_righteousness'),
      ..._getFallbackSeriesMessages('series_shepherd'),
      ..._getFallbackSeriesMessages('series_followers'),
    ];
  }

  @override
  Future<List<Message>> searchMessages(String query) async {
    final all = await getMessages();
    final q = query.toLowerCase().trim();
    return all.where((m) => m.title.toLowerCase().contains(q) || m.speaker.toLowerCase().contains(q)).toList();
  }

  List<Message> _parseYouTubeRss(String xml, {String? defaultSeriesId}) {
    final List<Message> results = [];
    final entryRegex = RegExp(r'<entry>([\s\S]*?)<\/entry>');
    final matches = entryRegex.allMatches(xml);

    int part = 1;
    for (final match in matches) {
      final entry = match.group(1);
      if (entry == null) continue;

      final idMatch = RegExp(r'<yt:videoId>(.*?)<\/yt:videoId>').firstMatch(entry);
      final titleMatch = RegExp(r'<title>(.*?)<\/title>').firstMatch(entry);
      final publishedMatch = RegExp(r'<published>(.*?)<\/published>').firstMatch(entry);
      final descMatch = RegExp(r'<media:description>([\s\S]*?)<\/media:description>').firstMatch(entry);
      final thumbMatch = RegExp(r'<media:thumbnail url="(.*?)"').firstMatch(entry);

      if (idMatch != null && titleMatch != null) {
        final videoId = idMatch.group(1) ?? '';
        final rawTitle = titleMatch.group(1) ?? '';
        final cleanTitle = _cleanTitle(rawTitle);
        final publishedStr = publishedMatch?.group(1);
        final date = publishedStr != null ? DateTime.tryParse(publishedStr) ?? DateTime.now() : DateTime.now();
        final thumb = thumbMatch?.group(1) ?? 'https://i2.ytimg.com/vi/$videoId/hqdefault.jpg';
        final desc = descMatch?.group(1) ?? 'Heritage of Faith Church Global broadcast.';

        String determinedSeriesId = defaultSeriesId ?? 'series_40_dot';
        if (defaultSeriesId == null) {
          if (rawTitle.toUpperCase().contains('EPHESIANS')) {
            determinedSeriesId = 'series_ephesians';
          } else if (rawTitle.toUpperCase().contains('SPIRIT')) {
            determinedSeriesId = 'series_spirit_things';
          } else if (rawTitle.toUpperCase().contains('CAMP MEETING') || rawTitle.toUpperCase().contains('HCM')) {
            determinedSeriesId = 'series_hcm_2025';
          } else if (rawTitle.toUpperCase().contains('WORD FESTIVAL')) {
            determinedSeriesId = 'series_word_fest_2026';
          }
        }

        String speaker = 'Rev. Peter Alabi';
        if (rawTitle.toUpperCase().contains('FUNLOLA ALABI')) {
          speaker = 'Pastor Funlola Alabi';
        }

        final partMatch = RegExp(r'\b(?:Part|Day|Lesson|Session)\s*(\d+)\b', caseSensitive: false).firstMatch(cleanTitle);
        final parsedPart = partMatch != null ? int.parse(partMatch.group(1)!) : part++;

        results.add(
          Message(
            id: 'yt_$videoId',
            title: cleanTitle,
            speaker: speaker,
            date: date,
            seriesId: determinedSeriesId,
            partNumber: parsedPart,
            scriptureRef: _extractScripture(cleanTitle),
            scriptureTranslation: 'NKJV',
            duration: const Duration(minutes: 60),
            youtubeVideoId: videoId,
            audioUrl: '',
            standardAudioSizeBytes: 0,
            highAudioSizeBytes: 0,
            thumbnailUrl: thumb,
            description: desc.length > 250 ? '${desc.substring(0, 250)}...' : desc,
          ),
        );
      }
    }
    if (defaultSeriesId != null && results.isNotEmpty) {
      results.sort((a, b) => a.partNumber.compareTo(b.partNumber));
    }
    return results;
  }

  String _cleanTitle(String raw) {
    return raw
        .replaceAll('HOFCHURCHGLOBAL | ', '')
        .replaceAll('HOFCHURCHGLOBAL |', '')
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&#39;', "'")
        .trim();
  }

  List<Message> _filter(List<Message> list, String? category, String? seriesId, int? year, String? speaker) {
    return list.where((m) {
      if (seriesId != null && m.seriesId != seriesId) return false;
      if (year != null && m.date.year != year) return false;
      if (speaker != null && !m.speaker.toLowerCase().contains(speaker.toLowerCase())) return false;
      return true;
    }).toList();
  }
}
