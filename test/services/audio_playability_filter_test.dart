import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/models/message.dart';
import 'package:hofapp/core/models/series.dart';
import 'package:hofapp/core/services/api/dio_client.dart';
import 'package:hofapp/core/services/audio/audio_playability.dart';
import 'package:hofapp/core/services/audio/player_controller.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/services/repositories/youtube_messages_repository.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/messages/message_detail_screen.dart';
import 'package:hofapp/screens/messages/messages_tab_screen.dart';
import 'package:hofapp/screens/messages/series_detail_screen.dart';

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

class _CustomAudioFilterRepo extends MockMessagesRepository {
  final List<Message> customMessages;
  final Set<String> unplayableIds;

  _CustomAudioFilterRepo({
    required this.customMessages,
    this.unplayableIds = const {},
  });

  @override
  Future<Message> getLatestMessage() async => customMessages.first;

  @override
  Future<List<Message>> getMessages({
    String? category,
    String? seriesId,
    int? year,
    String? speaker,
  }) async {
    return customMessages.where((m) {
      if (seriesId != null && m.seriesId != seriesId) return false;
      if (year != null && m.date.year != year) return false;
      if (speaker != null &&
          !m.speaker.toLowerCase().contains(speaker.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<List<Message>> getMessagesForSeries(String seriesId) async =>
      customMessages.where((m) => m.seriesId == seriesId).toList();

  @override
  Future<List<Message>> searchMessages(String query) async {
    final lower = query.trim().toLowerCase();
    return customMessages
        .where((m) => m.title.toLowerCase().contains(lower))
        .toList();
  }

  @override
  bool isAudioPlayable(Message message) =>
      message.hasAudio && !unplayableIds.contains(message.id);
}

Message _msg({
  required String id,
  required String title,
  String seriesId = 'series_test',
  int partNumber = 1,
  String youtubeVideoId = '',
  String audioUrl = '',
  String dataSaverAudioUrl = '',
}) {
  return Message(
    id: id,
    title: title,
    speaker: 'Rev. Peter Alabi',
    date: DateTime(2026, 11, partNumber.clamp(1, 28)),
    seriesId: seriesId,
    partNumber: partNumber,
    scriptureRef: 'Romans 8:1',
    scriptureTranslation: 'NKJV',
    duration: const Duration(minutes: 45),
    youtubeVideoId: youtubeVideoId,
    audioUrl: audioUrl,
    dataSaverAudioUrl: dataSaverAudioUrl,
    standardAudioSizeBytes: audioUrl.isNotEmpty ? 12000000 : 0,
    highAudioSizeBytes: audioUrl.isNotEmpty ? 24000000 : 0,
    thumbnailUrl: '',
  );
}

void main() {
  group('Message audio URI validation', () {
    test('Rejects blank, placeholder, and malformed audio URIs when no YouTube ID', () {
      expect(_msg(id: 'm1', title: 'Blank', audioUrl: '   ').hasAudio, isFalse);
      expect(_msg(id: 'm2', title: 'NullStr', audioUrl: 'null').hasAudio, isFalse);
      expect(_msg(id: 'm3', title: 'BadScheme', audioUrl: 'https://').hasAudio, isFalse);
      expect(
        _msg(
          id: 'm4',
          title: 'ValidDirect',
          audioUrl: 'https://cdn.hofng.org/audio/sermon.m4a',
        ).hasAudio,
        isTrue,
      );
      expect(
        _msg(id: 'm5', title: 'ValidYouTube', youtubeVideoId: 'rV3e_t_EOIw').hasAudio,
        isTrue,
      );
    });
  });

  group('YouTube watch HTML and PlayerController playability', () {
    test('Detects upcoming, live-only, broken, and missing-VOD watch pages', () {
      expect(
        YouTubeMessagesRepository.isUnplayableAudioWatchHtml(
          '{"playabilityStatus":{"status":"LIVE_STREAM_OFFLINE","isUpcoming":true}}',
        ),
        isTrue,
      );
      expect(
        YouTubeMessagesRepository.isUnplayableAudioWatchHtml(
          '{"playabilityStatus":{"status":"OK","liveStreamability":{"liveStreamabilityRenderer":{"videoId":"1HVgzoGFcHI"}}}}',
        ),
        isTrue,
      );
      expect(
        YouTubeMessagesRepository.isUnplayableAudioWatchHtml(
          '{"playabilityStatus":{"status":"UNPLAYABLE"}}',
        ),
        isTrue,
      );
      expect(
        YouTubeMessagesRepository.isUnplayableAudioWatchHtml(
          '{"playabilityStatus":{"status":"OK"},"streamingData":{"hlsManifestUrl":"https://manifest"}}',
        ),
        isTrue,
      );
      expect(
        YouTubeMessagesRepository.isUnplayableAudioWatchHtml(
          '{"playabilityStatus":{"status":"OK"},"streamingData":{"adaptiveFormats":[{"mimeType":"audio/mp4"}]}}',
        ),
        isFalse,
      );
      expect(
        YouTubeMessagesRepository.isUnplayableAudioWatchHtml(
          '{"playabilityStatus":{"status":"OK"}}',
        ),
        isFalse,
      );
    });

    test('YouTubeMessagesRepository marks live/upcoming/unplayable videos as unplayable in Audios', () async {
      const rssXml = '''<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns:yt="http://www.youtube.com/xml/schemas/2015" xmlns="http://www.w3.org/2005/Atom">
  <entry>
    <yt:videoId>liveOnly111</yt:videoId>
    <title>DAY 17 EVENING - 40 DOT | Rev. Peter Alabi</title>
    <published>2026-11-17T17:30:00+00:00</published>
  </entry>
  <entry>
    <yt:videoId>vodGood222</yt:videoId>
    <title>DAY 16 EVENING - 40 DOT | Rev. Peter Alabi</title>
    <published>2026-11-16T17:30:00+00:00</published>
  </entry>
</feed>''';

      final repo = YouTubeMessagesRepository(
        client: _StubDioClient((uri) async {
          if (uri.contains('feeds/videos.xml')) return rssXml;
          if (uri.contains('watch?v=liveOnly111')) {
            return '{"playabilityStatus":{"status":"OK","liveStreamabilityRenderer":{"videoId":"liveOnly111"}}}';
          }
          if (uri.contains('watch?v=vodGood222')) {
            return '{"playabilityStatus":{"status":"OK"},"streamingData":{"adaptiveFormats":[{}]}}';
          }
          return '';
        }),
      );

      final messages = await repo.getMessages();
      final liveMsg = messages.firstWhere((m) => m.youtubeVideoId == 'liveOnly111');
      final vodMsg = messages.firstWhere((m) => m.youtubeVideoId == 'vodGood222');

      expect(repo.isAudioPlayable(liveMsg), isFalse);
      expect(repo.isAudioPlayable(vodMsg), isTrue);

      // Direct audio overrides a YouTube-only block once audio_index adds it
      final upgraded = liveMsg.copyWith(
        audioUrl: 'https://cdn.hofng.org/audio/liveOnly111_32k.m4a',
      );
      expect(repo.isAudioPlayable(upgraded), isTrue);
    });

    test('PlayerController marks unplayable tracks, prunes queue, and honors offline downloads', () async {
      final pc = PlayerController();
      final dm = DownloadManager();

      final playable1 = _msg(
        id: 'p1',
        title: 'Playable Part 1',
        audioUrl: 'https://example.com/p1.mp3',
      );
      final playable2 = _msg(
        id: 'p2',
        title: 'Playable Part 2',
        youtubeVideoId: 'ytGood',
      );
      final brokenYt = _msg(
        id: 'b1',
        title: 'Broken Stream',
        youtubeVideoId: 'ytBad',
      );
      final noAudio = _msg(id: 'n1', title: 'No Media');

      pc.playMessage(playable1);
      pc.addToQueue(brokenYt);
      pc.addToQueue(playable2);
      pc.addToQueue(noAudio);

      expect(pc.queue.map((m) => m.id), ['b1', 'p2']);

      pc.markMessageAudioUnplayable(brokenYt);
      expect(pc.isMessageMarkedUnplayable(brokenYt), isTrue);
      expect(pc.queue.map((m) => m.id), ['p2']);

      // Same video ID WITH direct audio is NOT blocked
      final brokenWithDirect = brokenYt.copyWith(
        audioUrl: 'https://example.com/recovered.m4a',
      );
      expect(pc.isMessageMarkedUnplayable(brokenWithDirect), isFalse);

      // Downloaded message remains playable even if remote URL was previously marked
      await dm.startDownload(playable1, immediate: true);
      pc.markMessageAudioUnplayable(playable1);
      expect(
        AudioPlayability.isPlayable(
          playable1,
          playerController: pc,
          downloadManager: dm,
        ),
        isTrue,
      );

      pc.clearUnplayableAudioIds();
      expect(pc.isMessageMarkedUnplayable(brokenYt), isFalse);

      pc.dispose();
      dm.dispose();
    });
  });

  group('UI Audios filtering & playback screens', () {
    testWidgets('MessagesTabScreen Audios hides missing/unplayable audio, keeps Video tab intact, and fits 320x640 @ 1.3x', (tester) async {
      final playableAudio = _msg(
        id: 'aud_ok',
        title: 'Faith That Works',
        partNumber: 1,
        audioUrl: 'https://example.com/faith.mp3',
      );
      final missingAudio = _msg(
        id: 'no_media',
        title: 'Empty Draft Sermon',
        partNumber: 2,
      );
      final unplayableVideo = _msg(
        id: 'vid_only_live',
        title: 'Scheduled Livestream Sermon',
        partNumber: 3,
        youtubeVideoId: 'upcoming999',
      );

      final repo = _CustomAudioFilterRepo(
        customMessages: [playableAudio, missingAudio, unplayableVideo],
        unplayableIds: const {'vid_only_live'},
      );
      final pc = PlayerController();
      final dm = DownloadManager();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: MessagesTabScreen(
              messagesRepository: repo,
              playerController: pc,
              downloadManager: dm,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default tab is Audios: only playableAudio appears
      expect(find.text('Faith That Works'), findsOneWidget);
      expect(find.text('Empty Draft Sermon'), findsNothing);
      expect(find.text('Scheduled Livestream Sermon'), findsNothing);

      // Runtime failure collapses card in Audios too
      pc.markMessageAudioUnplayable(playableAudio);
      await tester.pumpAndSettle();
      expect(find.text('Faith That Works'), findsNothing);

      // Reset runtime block, then search in Audios still hides unplayable items
      pc.clearUnplayableAudioIds();
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Sermon');
      await tester.pumpAndSettle();
      expect(find.text('Empty Draft Sermon'), findsNothing);
      expect(find.text('Scheduled Livestream Sermon'), findsNothing);

      // Clear search, switch to Video: Scheduled Livestream Sermon IS shown in Video without Listen pill
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Video'));
      await tester.pumpAndSettle();
      expect(find.text('Scheduled Livestream Sermon'), findsOneWidget);
      expect(find.text('Faith That Works'), findsNothing);
      expect(find.text('Empty Draft Sermon'), findsNothing);
      expect(find.text('Listen'), findsNothing);
      expect(tester.takeException(), isNull);

      pc.dispose();
      dm.dispose();
    });

    testWidgets('SeriesDetailScreen Audio filters unplayable parts, queues only playable parts, and offers Switch to Video when empty', (tester) async {
      final part1Broken = _msg(
        id: 'p1_broken',
        title: 'Series Part 1 Unplayable Video',
        partNumber: 1,
        youtubeVideoId: 'up1',
      );
      final part2Playable = _msg(
        id: 'p2_ok',
        title: 'Series Part 2 Playable Audio',
        partNumber: 2,
        audioUrl: 'https://example.com/part2.mp3',
      );
      final part3Playable = _msg(
        id: 'p3_ok',
        title: 'Series Part 3 Playable Audio',
        partNumber: 3,
        audioUrl: 'https://example.com/part3.mp3',
      );

      final repo = _CustomAudioFilterRepo(
        customMessages: [part1Broken, part2Playable, part3Playable],
        unplayableIds: const {'p1_broken'},
      );
      final pc = PlayerController();
      final dm = DownloadManager();

      const series = Series(
        id: 'series_test',
        title: 'Grace Studies',
        description: 'Testing audio playability in series.',
        artworkUrl: '',
        year: 2026,
        messageCount: 3,
        category: 'sunday',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: SeriesDetailScreen(
            series: series,
            messagesRepository: repo,
            playerController: pc,
            downloadManager: dm,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Audio toggle
      await tester.tap(find.text('Audio'));
      await tester.pumpAndSettle();

      expect(find.text('Series Part 1 Unplayable Video'), findsNothing);
      expect(find.text('Series Part 2 Playable Audio'), findsOneWidget);
      expect(find.text('Series Part 3 Playable Audio'), findsOneWidget);

      // Play from Part 1 plays the first playable audio part and queues only playable audio
      await tester.tap(find.text('Play from Part 1'));
      await tester.pumpAndSettle();
      expect(pc.currentMessage?.id, 'p2_ok');
      expect(pc.queue.map((m) => m.id), ['p3_ok']);

      // Mark remaining audios unplayable at runtime -> switching Series Audio shows Switch to Video
      pc.markMessageAudioUnplayable(part2Playable);
      pc.markMessageAudioUnplayable(part3Playable);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Videos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Audio'));
      await tester.pumpAndSettle();
      expect(find.text('No playable audio messages in this series yet.'), findsOneWidget);
      expect(find.text('Switch to Video'), findsOneWidget);

      pc.dispose();
      dm.dispose();
    });

    testWidgets('MessageDetailScreen hides Listen Audio button when audio is unplayable for a video message', (tester) async {
      final videoOnly = _msg(
        id: 'vid_only_1',
        title: 'Live Broadcast Only',
        youtubeVideoId: 'liveVid',
      );
      final repo = _CustomAudioFilterRepo(
        customMessages: [videoOnly],
        unplayableIds: const {'vid_only_1'},
      );
      final pc = PlayerController();
      final dm = DownloadManager();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MessageDetailScreen(
            message: videoOnly,
            messagesRepository: repo,
            playerController: pc,
            downloadManager: dm,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Watch Video'), findsOneWidget);
      expect(find.text('Listen Audio'), findsNothing);

      pc.dispose();
      dm.dispose();
    });

    testWidgets('MessagesTabScreen Audio section switches between All and Downloaded cleanly in dark mode at 320x640 @ 1.3x', (tester) async {
      final onlineOnly = _msg(
        id: 'aud_online',
        title: 'Online Only Sermon',
        partNumber: 1,
        audioUrl: 'https://example.com/online.mp3',
      );
      final inCatalogDownloaded = _msg(
        id: 'aud_dl',
        title: 'Downloaded In Catalog',
        partNumber: 2,
        audioUrl: 'https://example.com/dl.mp3',
      );
      final archivedOfflineDownload = _msg(
        id: 'aud_archive_dl',
        title: 'Offline Archive Download',
        partNumber: 3,
        audioUrl: 'https://example.com/archive.mp3',
      );

      final repo = _CustomAudioFilterRepo(
        customMessages: [onlineOnly, inCatalogDownloaded],
      );
      final pc = PlayerController();
      final dm = DownloadManager();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: MessagesTabScreen(
              messagesRepository: repo,
              playerController: pc,
              downloadManager: dm,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ALL AUDIO MESSAGES'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Downloaded'), findsOneWidget);
      expect(find.text('Online Only Sermon'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -160));
      await tester.pumpAndSettle();
      expect(find.text('Downloaded In Catalog'), findsOneWidget);

      // Empty state when nothing is downloaded yet
      await tester.ensureVisible(find.text('Downloaded'));
      await tester.tap(find.text('Downloaded'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Browse All Audio'));
      expect(find.text('No downloaded audio yet'), findsOneWidget);
      expect(find.text('Browse All Audio'), findsOneWidget);
      expect(find.text('Online Only Sermon'), findsNothing);

      // Browse All Audio returns to All
      await tester.tap(find.text('Browse All Audio'));
      await tester.pumpAndSettle();
      expect(find.text('Online Only Sermon'), findsOneWidget);

      // Complete two downloads (one in catalog, one archived/offline-only)
      await dm.startDownload(inCatalogDownloaded, immediate: true);
      await dm.startDownload(archivedOfflineDownload, immediate: true);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Downloaded'));
      await tester.tap(find.text('Downloaded'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -160));
      await tester.pumpAndSettle();
      expect(find.text('Downloaded In Catalog'), findsOneWidget);
      expect(find.text('Offline Archive Download'), findsOneWidget);
      expect(find.text('Online Only Sermon'), findsNothing);

      // Search stays scoped to downloaded audio when Downloaded is selected
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 320));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Online');
      await tester.pumpAndSettle();
      expect(find.text('Online Only Sermon'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Archive');
      await tester.pumpAndSettle();
      expect(find.text('Offline Archive Download'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();

      // Deleting a download updates Downloaded view live
      dm.deleteDownload(inCatalogDownloaded.id);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Offline Archive Download'));
      expect(find.text('Downloaded In Catalog'), findsNothing);
      expect(find.text('Offline Archive Download'), findsOneWidget);

      // Switching to Video hides All/Downloaded pills cleanly
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 320));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Video'));
      await tester.pumpAndSettle();
      expect(find.text('All'), findsNothing);
      expect(find.text('Downloaded'), findsNothing);
      expect(tester.takeException(), isNull);

      pc.dispose();
      dm.dispose();
    });
  });
}
