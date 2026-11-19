import 'dart:convert';
import 'package:dio/dio.dart';
import '../api/dio_client.dart';
import '../../models/live_status.dart';
import 'live_repository.dart';

class RealLiveRepository implements LiveRepository {
  final DioClient client;
  final String mixlrUser;
  final String youtubeChannelId;

  RealLiveRepository({
    DioClient? client,
    this.mixlrUser = 'hofchurchglobal',
    this.youtubeChannelId = 'UCV2xi_w10k6ewdPVxDP6uCQ',
  }) : client = client ?? DioClient();

  @override
  Future<LiveStatus> getLiveStatus() async {
    try {
      // 1. Check Mixlr Live Broadcast state
      final mixlrRes = await client.get('https://api.mixlr.com/users/$mixlrUser');
      Map<String, dynamic> mixlrData = {};
      if (mixlrRes is Map<String, dynamic>) {
        mixlrData = mixlrRes;
      } else if (mixlrRes is String) {
        mixlrData = jsonDecode(mixlrRes) as Map<String, dynamic>;
      }

      final isMixlrLive = mixlrData['is_live'] == true;
      final broadcastIds = mixlrData['broadcast_ids'] as List?;
      final activeBroadcastId = (broadcastIds != null && broadcastIds.isNotEmpty)
          ? broadcastIds.first.toString()
          : null;

      // Extract title if available from current broadcast
      String? mixlrTitle;
      if (mixlrData['current_broadcast'] != null &&
          mixlrData['current_broadcast']['title'] != null) {
        final raw = (mixlrData['current_broadcast']['title'] as String).trim();
        if (raw.isNotEmpty) {
          mixlrTitle = raw;
        }
      }
      String streamTitle = mixlrTitle ?? 'Sunday Celebration Service';

      String? audioStreamUrl;
      if (activeBroadcastId != null) {
        audioStreamUrl = 'https://listen.mixlr.com/$activeBroadcastId';
      }

      // 2. Verify YouTube channel /live broadcast page is genuinely on-air right now.
      // Reject scheduled upcoming streams (`"isUpcoming":true`) and offline pages.
      String? youtubeVideoId;
      bool isYoutubeLive = false;
      try {
        final ytLiveRes = await client.get(
          'https://www.youtube.com/channel/$youtubeChannelId/live',
          options: Options(
            responseType: ResponseType.plain,
            headers: {'Accept': '*/*'},
          ),
        );
        if (ytLiveRes is String) {
          final isOffline = ytLiveRes.contains('LIVE_STREAM_OFFLINE');
          final isUpcoming = ytLiveRes.contains('"isUpcoming":true');
          final hasLiveNow = ytLiveRes.contains('"isLiveNow":true') ||
              (ytLiveRes.contains('"isLive":true') &&
                  !ytLiveRes.contains('"isLive":false'));
          isYoutubeLive = hasLiveNow && !isOffline && !isUpcoming;

          if (isYoutubeLive) {
            final canonicalMatch = RegExp(
              r'<link[^>]+rel="canonical"[^>]+href="https://www\.youtube\.com/watch\?v=([a-zA-Z0-9_-]{11})"',
            ).firstMatch(ytLiveRes);
            final jsonIdMatch = RegExp(
              r'"videoId"\s*:\s*"([a-zA-Z0-9_-]{11})"',
            ).firstMatch(ytLiveRes);
            youtubeVideoId = canonicalMatch?.group(1) ?? jsonIdMatch?.group(1);

            final metaTitleMatch = RegExp(
              r'<meta[^>]+name="title"[^>]+content="([^"]+)"',
            ).firstMatch(ytLiveRes);
            final candidate = metaTitleMatch?.group(1);
            if (candidate != null &&
                candidate.trim().isNotEmpty &&
                mixlrTitle == null) {
              streamTitle = _decodeHtmlEntities(candidate);
            }
          }
        }
      } catch (_) {}

      final isActivelyLive = isMixlrLive || isYoutubeLive;

      // 3. When offline, fall back to latest YouTube channel RSS entry for replay info.
      // Never inject a scheduled RSS title into an active Mixlr audio-only broadcast.
      if (!isActivelyLive && (youtubeVideoId == null || youtubeVideoId.isEmpty)) {
        try {
          final ytRes = await client.get(
            'https://www.youtube.com/feeds/videos.xml?channel_id=$youtubeChannelId',
            options: Options(
              responseType: ResponseType.plain,
              headers: {'Accept': '*/*'},
            ),
          );
          if (ytRes is String) {
            final idMatch = RegExp(r'<yt:videoId>(.*?)</yt:videoId>').firstMatch(ytRes);
            if (idMatch != null && idMatch.group(1) != null && idMatch.group(1)!.isNotEmpty) {
              youtubeVideoId = idMatch.group(1);
            }
            final titleMatch = RegExp(r'<title>(.*?)</title>').allMatches(ytRes).toList();
            if (titleMatch.length > 1 && titleMatch[1].group(1) != null) {
              final candidateTitle = _decodeHtmlEntities(titleMatch[1].group(1)!);
              if (mixlrTitle == null && candidateTitle.isNotEmpty) {
                streamTitle = candidateTitle;
              }
            }
          }
        } catch (_) {}
      }

      if (isActivelyLive) {
        if (isMixlrLive && !isYoutubeLive && mixlrTitle == null) {
          streamTitle = 'Heritage of Faith Live Audio';
        }
        return LiveStatus(
          state: LiveState.liveNow,
          streamTitle: _cleanStreamTitle(streamTitle),
          streamDescription: 'Rev. Peter Alabi • Live Service from HOF Global',
          youtubeVideoId: isYoutubeLive ? youtubeVideoId : null,
          audioStreamUrl: audioStreamUrl ?? 'https://listen.mixlr.com/8ab52fbebd925e2c2e98f8aa6d66028b',
          scheduledStartTime: DateTime.now(),
        );
      } else {
        return LiveStatus(
          state: LiveState.offline,
          streamTitle: _cleanStreamTitle(streamTitle),
          streamDescription: 'Latest Service Replay • Rev. Peter Alabi',
          youtubeVideoId: youtubeVideoId,
          audioStreamUrl: audioStreamUrl ?? 'https://listen.mixlr.com/8ab52fbebd925e2c2e98f8aa6d66028b',
          scheduledStartTime: _getNextServiceTime(),
        );
      }
    } catch (_) {}

    // Fallback when offline / between services
    return LiveStatus(
      state: LiveState.offline,
      streamTitle: 'Sunday Celebration Service',
      streamDescription: 'Sundays 9:00 AM WAT • Wednesdays 6:00 PM WAT',
      youtubeVideoId: null,
      audioStreamUrl: 'https://listen.mixlr.com/8ab52fbebd925e2c2e98f8aa6d66028b',
      scheduledStartTime: _getNextServiceTime(),
    );
  }

  String _decodeHtmlEntities(String text) {
    return text
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .trim();
  }

  String _cleanStreamTitle(String title) {
    return title
        .replaceAll('HOFCHURCHGLOBAL | ', '')
        .replaceAll('HOFCHURCHGLOBAL |', '')
        .trim();
  }

  DateTime _getNextServiceTime() {
    final now = DateTime.now();
    // Default to upcoming Sunday 9 AM
    int daysUntilSunday = (DateTime.sunday - now.weekday) % 7;
    if (daysUntilSunday == 0 && now.hour >= 12) {
      daysUntilSunday = 7;
    }
    return DateTime(now.year, now.month, now.day + daysUntilSunday, 9, 0);
  }
}

