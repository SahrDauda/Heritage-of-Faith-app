import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hofapp/core/models/app_settings.dart';
import 'package:hofapp/core/models/message.dart';
import 'package:hofapp/core/services/api/dio_client.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/repositories/audio_index_service.dart';
import 'package:hofapp/core/services/repositories/youtube_messages_repository.dart';
import 'package:hofapp/core/services/storage/local_storage.dart';

class _StubDioClient extends DioClient {
  final Future<dynamic> Function(String uri) onGet;

  _StubDioClient(this.onGet);

  @override
  Future<dynamic> get(
    String uri, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) =>
      onGet(uri);
}

void main() {
  group('Message quality URL & size resolution', () {
    final dualMsg = Message(
      id: 'yt_abc123def45',
      title: 'The Book of Ephesians — Part 1',
      speaker: 'Rev. Peter Alabi',
      date: DateTime(2025, 3, 1),
      seriesId: 'series_ephesians',
      partNumber: 1,
      scriptureRef: 'Ephesians 1:3',
      scriptureTranslation: 'NKJV',
      duration: const Duration(minutes: 62),
      youtubeVideoId: 'abc123def45',
      audioUrl: 'https://cdn.example.com/audio/abc123def45_64k.mp3',
      dataSaverAudioUrl: 'https://cdn.example.com/audio/abc123def45_32k.m4a',
      standardAudioSizeBytes: 14 * 1024 * 1024,
      highAudioSizeBytes: 29 * 1024 * 1024,
      thumbnailUrl: '',
    );

    test('Data Saver chooses compact URL and size, Best Quality chooses high URL and size', () {
      expect(
        dualMsg.resolveAudioUrl(dataSaverEnabled: true, bestQuality: true),
        dualMsg.dataSaverAudioUrl,
      );
      expect(
        dualMsg.resolveAudioSizeBytes(dataSaverEnabled: true, bestQuality: true),
        14 * 1024 * 1024,
      );

      expect(
        dualMsg.resolveAudioUrl(dataSaverEnabled: false, bestQuality: false),
        dualMsg.dataSaverAudioUrl,
      );
      expect(
        dualMsg.resolveAudioUrl(dataSaverEnabled: false, bestQuality: true),
        dualMsg.audioUrl,
      );
      expect(
        dualMsg.resolveAudioSizeBytes(dataSaverEnabled: false, bestQuality: true),
        29 * 1024 * 1024,
      );
      expect(
        dualMsg.resolveAudioCandidates(dataSaverEnabled: false, bestQuality: true),
        [dualMsg.audioUrl, dualMsg.dataSaverAudioUrl],
      );
    });
  });

  group('AudioIndexService cache-first & matching', () {
    test('Fetches remote index, resolves relative URLs, caches in LocalStorage, and hydrates messages', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorage(prefs);

      const indexUrl = 'https://cdn.hofng.org/audio_index.json';
      final manifestPayload = jsonEncode({
        'base_url': 'https://cdn.hofng.org/',
        'items': [
          {
            'youtube_id': 'lb7etMct7PE',
            'title': 'The Book of Ephesians — Part 14',
            'speaker': 'Rev. Peter Alabi',
            'audio_url': 'audio/lb7etMct7PE_64k.mp3',
            'data_saver_url': 'audio/lb7etMct7PE_32k.m4a',
            'standard_bytes': 14500000,
            'high_bytes': 29000000,
            'duration_seconds': 3900,
          },
          {
            'youtube_id': 'extra123456',
            'title': 'Special Midterm Teaching',
            'speaker': 'Pastor Funlola Alabi',
            'audio_url': 'audio/extra123456_64k.mp3',
            'data_saver_url': 'audio/extra123456_32k.m4a',
            'standard_bytes': 12000000,
            'high_bytes': 24000000,
            'duration_seconds': 3100,
            'date': '2026-10-01',
          },
        ],
      });

      final client = _StubDioClient((uri) async {
        expect(uri, indexUrl);
        return manifestPayload;
      });

      final service = AudioIndexService(
        client: client,
        storage: storage,
        indexUrl: indexUrl,
      );

      await service.ensureLoaded();
      expect(service.entryCount, 2);
      expect(storage.getAudioIndexJson(), manifestPayload);

      final rawMsg = Message(
        id: 'yt_lb7etMct7PE',
        title: 'The Book of Ephesians — Part 14',
        speaker: 'Rev. Peter Alabi',
        date: DateTime(2026, 1, 1),
        seriesId: 'series_ephesians',
        partNumber: 14,
        scriptureRef: 'Ephesians 6:10',
        scriptureTranslation: 'NKJV',
        duration: const Duration(minutes: 60),
        youtubeVideoId: 'lb7etMct7PE',
        audioUrl: '',
        standardAudioSizeBytes: 0,
        highAudioSizeBytes: 0,
        thumbnailUrl: '',
      );

      final hydrated = service.applyToMessage(rawMsg);
      expect(hydrated.audioUrl, 'https://cdn.hofng.org/audio/lb7etMct7PE_64k.mp3');
      expect(hydrated.dataSaverAudioUrl, 'https://cdn.hofng.org/audio/lb7etMct7PE_32k.m4a');
      expect(hydrated.standardAudioSizeBytes, 14500000);
      expect(hydrated.highAudioSizeBytes, 29000000);
      expect(hydrated.duration, const Duration(seconds: 3900));

      // Preserves existing Mixlr live audioUrl rather than overwriting it
      final mixlrMsg = rawMsg.copyWith(audioUrl: 'https://listen.mixlr.com/live_stream');
      expect(service.applyToMessage(mixlrMsg).audioUrl, 'https://listen.mixlr.com/live_stream');

      // Surfacing extra catalog entries omits duplicates already present
      final extras = service.extraCatalogMessages([hydrated]);
      expect(extras.length, 1);
      expect(extras.first.youtubeVideoId, 'extra123456');

      // Offline second instance restores seamlessly from LocalStorage cache
      final offlineClient = _StubDioClient((_) async => throw Exception('No network'));
      final offlineService = AudioIndexService(
        client: offlineClient,
        storage: storage,
        indexUrl: indexUrl,
      );
      await offlineService.ensureLoaded();
      expect(offlineService.entryCount, 2);
      expect(
        offlineService.applyToMessage(rawMsg).dataSaverAudioUrl,
        'https://cdn.hofng.org/audio/lb7etMct7PE_32k.m4a',
      );
    });
  });

  group('YouTubeMessagesRepository live playlist + RSS parsing + AudioIndex merge', () {
    test('Parses String playlist HTML returned by DioClient.get and applies audio_index.json', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorage(prefs);

      const playlistHtml = '''
        {"lockupViewModel":{"contentId":"vid12345678","title":{"runs":[{"text":"HOFCHURCHGLOBAL | The Book of Ephesians Part 2"}]},"thumbnailBadgeViewModel":{"text":"1:05:30"}}}
        {"lockupViewModel":{"contentId":"vid00000001","title":{"runs":[{"text":"HOFCHURCHGLOBAL | The Book of Ephesians Part 1"}]},"thumbnailBadgeViewModel":{"text":"58:10"}}}
      ''';
      final manifest = jsonEncode({
        'base_url': 'https://cdn.hofng.org/',
        'items': [
          {
            'youtube_id': 'vid00000001',
            'audio_url': 'audio/ephesians_1_64k.mp3',
            'data_saver_url': 'audio/ephesians_1_32k.m4a',
            'standard_bytes': 13000000,
            'high_bytes': 26000000,
          },
        ],
      });

      final client = _StubDioClient((uri) async {
        if (uri.contains('audio_index.json')) return manifest;
        if (uri.contains('youtube.com/playlist')) return playlistHtml;
        return '';
      });

      final repo = YouTubeMessagesRepository(
        client: client,
        storage: storage,
        audioIndexUrl: 'https://cdn.hofng.org/audio_index.json',
      );

      final items = await repo.getMessagesForSeries('series_ephesians');
      expect(items.length, 2);
      // Sorted by Part number ascending: Part 1 first, Part 2 second
      expect(items.first.youtubeVideoId, 'vid00000001');
      expect(items.first.title, 'The Book of Ephesians Part 1');
      expect(items.first.audioUrl, 'https://cdn.hofng.org/audio/ephesians_1_64k.mp3');
      expect(items.first.dataSaverAudioUrl, 'https://cdn.hofng.org/audio/ephesians_1_32k.m4a');
      expect(items.last.youtubeVideoId, 'vid12345678');
    });

    test('Falls back to XML playlist feed when playlist HTML is empty', () async {
      const rssXml = '''
<feed>
  <entry>
    <yt:videoId>rss12345678</yt:videoId>
    <title>HOFCHURCHGLOBAL | Spirit of Sonship — Part 1</title>
    <published>2026-01-10T10:00:00+00:00</published>
  </entry>
</feed>
''';
      final client = _StubDioClient((uri) async {
        if (uri.contains('youtube.com/playlist')) return '';
        if (uri.contains('feeds/videos.xml')) return rssXml;
        return '';
      });

      final repo = YouTubeMessagesRepository(client: client);
      final items = await repo.getMessagesForSeries('series_followers');
      expect(items.length, 1);
      expect(items.first.youtubeVideoId, 'rss12345678');
      expect(items.first.title, 'Spirit of Sonship — Part 1');
    });

    test('Always ranks newest playable sermon first across YouTube RSS and audio_index.json, skips upcoming placeholders, and persists offline', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorage(prefs);

      const channelRss = '''
<feed>
  <entry>
    <yt:videoId>upcomingLive</yt:videoId>
    <title>HOFCHURCHGLOBAL | DAY 16 EVENING - 40 DOT | 16TH NOVEMBER 2026</title>
    <published>2026-11-16T08:00:00+00:00</published>
  </entry>
  <entry>
    <yt:videoId>latestSermon</yt:videoId>
    <title>HOFCHURCHGLOBAL | DAY 15 - 40 DOT | 15TH NOVEMBER 2026 | REV PETER ALABI</title>
    <published>2026-11-15T11:57:28+00:00</published>
  </entry>
</feed>
''';
      final manifest = jsonEncode({
        'base_url': 'https://cdn.hofng.org/',
        'items': [
          {
            'youtube_id': '',
            'title': 'Relying on the Name of Jesus',
            'speaker': 'Rev. Peter Alabi',
            'audio_url': 'audio/relying_32k.m4a',
            'data_saver_url': 'audio/relying_32k.m4a',
            'standard_bytes': 20957006,
            'high_bytes': 20957006,
            'duration_seconds': 4906,
            'date': '2026-10-05',
          },
          {
            'youtube_id': 'dx6_JIgRVnQ',
            'title': 'The Lordship of the Word In The Things of The Spirit — Part 1',
            'speaker': 'Rev. Peter Alabi',
            'audio_url': 'audio/dx6_JIgRVnQ_32k.m4a',
            'data_saver_url': 'audio/dx6_JIgRVnQ_32k.m4a',
            'standard_bytes': 9144001,
            'high_bytes': 9144001,
            'duration_seconds': 2146,
            'date': '2026-03-21',
          },
        ],
      });

      final client = _StubDioClient((uri) async {
        if (uri.contains('audio_index.json')) return manifest;
        if (uri.contains('feeds/videos.xml')) return channelRss;
        if (uri.contains('watch?v=upcomingLive')) {
          return '"playabilityStatus":{"status":"LIVE_STREAM_OFFLINE","isUpcoming":true}';
        }
        if (uri.contains('watch?v=latestSermon')) {
          return '"playabilityStatus":{"status":"OK"}';
        }
        return '';
      });

      final repo = YouTubeMessagesRepository(
        client: client,
        storage: storage,
        audioIndexUrl: 'https://cdn.hofng.org/audio_index.json',
      );

      final messages = await repo.getMessages();
      expect(
        messages.first.title,
        'DAY 15 - 40 DOT | 15TH NOVEMBER 2026 | REV PETER ALABI',
      );
      expect(messages.first.youtubeVideoId, 'latestSermon');

      final latest = await repo.getLatestMessage();
      expect(latest.youtubeVideoId, 'latestSermon');

      // Ensure March 2026 fallback sermon carries its real historical date, never "today - 7 days".
      final marchMsg = messages.firstWhere((m) => m.youtubeVideoId == 'dx6_JIgRVnQ');
      expect(marchMsg.date.year, 2026);
      expect(marchMsg.date.month, 3);
      expect(marchMsg.date.day, 21);

      // Upcoming scheduled broadcast stays behind playable sermons.
      final upcomingIdx = messages.indexWhere((m) => m.youtubeVideoId == 'upcomingLive');
      expect(upcomingIdx, greaterThan(0));

      // Offline second repo rehydrates cached RSS + audio_index.json from LocalStorage cleanly.
      final offlineRepo = YouTubeMessagesRepository(
        client: _StubDioClient((_) async => throw Exception('Offline')),
        storage: storage,
        audioIndexUrl: 'https://cdn.hofng.org/audio_index.json',
      );
      final offlineLatest = await offlineRepo.getLatestMessage();
      expect(offlineLatest.youtubeVideoId, 'latestSermon');
    });
  });

  group('DownloadManager Data Saver vs Best Quality URL selection', () {
    test('Picks compact Data Saver URL by default and Best Quality URL when configured', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorage(prefs);

      final msg = Message(
        id: 'yt_dl_qual_1',
        title: 'Kingdom Stewardship',
        speaker: 'Rev. Peter Alabi',
        date: DateTime(2026, 2, 1),
        seriesId: 'series_followers',
        partNumber: 1,
        scriptureRef: 'Luke 16:10',
        scriptureTranslation: 'NKJV',
        duration: const Duration(minutes: 55),
        youtubeVideoId: 'dl_qual_1',
        audioUrl: 'https://cdn.hofng.org/audio/high.mp3',
        dataSaverAudioUrl: 'https://cdn.hofng.org/audio/saver.m4a',
        standardAudioSizeBytes: 12 * 1024 * 1024,
        highAudioSizeBytes: 28 * 1024 * 1024,
        thumbnailUrl: '',
      );

      await storage.setDataSaver(true);
      final saverManager = DownloadManager(storage: storage);
      await saverManager.startDownload(msg, immediate: true);
      expect(
        saverManager.getItem(msg.id)?.audioUrl,
        'https://cdn.hofng.org/audio/saver.m4a',
      );
      expect(saverManager.getItem(msg.id)?.totalBytes, 12 * 1024 * 1024);
      saverManager.dispose();

      await storage.setDataSaver(false);
      await storage.setListeningQuality(AudioQualityPreference.bestQuality);
      final highManager = DownloadManager(storage: storage);
      await highManager.startDownload(msg.copyWith(id: 'yt_dl_qual_2'), immediate: true);
      expect(
        highManager.getItem('yt_dl_qual_2')?.audioUrl,
        'https://cdn.hofng.org/audio/high.mp3',
      );
      expect(highManager.getItem('yt_dl_qual_2')?.totalBytes, 28 * 1024 * 1024);
      highManager.dispose();
    });
  });
}
