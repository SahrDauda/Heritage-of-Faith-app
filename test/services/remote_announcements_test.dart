import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/constants/external_links.dart';
import 'package:hofapp/core/models/announcement.dart';
import 'package:hofapp/core/services/api/dio_client.dart';
import 'package:hofapp/core/services/repositories/remote_announcements_repository.dart';
import 'package:hofapp/core/services/storage/local_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubDioClient extends DioClient {
  final Future<dynamic> Function(String uri) onGet;
  int requests = 0;

  _StubDioClient(this.onGet);

  @override
  Future<dynamic> get(
    String uri, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    requests++;
    return onGet(uri);
  }
}

void main() {
  group('Announcement model & RemoteAnnouncementsRepository', () {
    test('Announcement.fromJson parses snake_case devotional fields and time windows', () {
      final ann = Announcement.fromJson({
        'id': 'tg_devotional_42',
        'eyebrow': '40 DOT DEVOTIONAL • DAY 17',
        'title': 'Walk in Victory',
        'body': 'Christ has disarmed principalities and powers.',
        'scripture_ref': 'Colossians 2:15',
        'scripture_text': 'Having disarmed principalities...',
        'full_text': 'Paragraph 1\n\nParagraph 2',
        'prayer': 'Lord, strengthen our understanding.',
        'image_url': 'https://cdn.example.com/day17.jpg',
        'source_url': 'https://t.me/hofchurchng/42',
        'action_label': 'Read Devotional',
        'action_type': 'devotional',
        'tone': 'warm',
        'priority': 110,
        'dismissible': true,
        'starts_at': '2026-11-17T00:00:00Z',
        'expires_at': '2026-11-18T00:00:00Z',
      });

      expect(ann.id, 'tg_devotional_42');
      expect(ann.icon, AnnouncementIcon.book);
      expect(ann.actionType, AnnouncementActionType.devotional);
      expect(ann.tone, AnnouncementTone.warm);
      expect(ann.hasDevotionalContent, isTrue);
      expect(ann.sourceUrl, 'https://t.me/hofchurchng/42');
      expect(ann.dismissible, isTrue);
      expect(ann.isActiveAt(DateTime.utc(2026, 11, 16, 23, 59)), isFalse);
      expect(ann.isActiveAt(DateTime.utc(2026, 11, 17, 12, 0)), isTrue);
      expect(ann.isActiveAt(DateTime.utc(2026, 11, 18, 0, 0)), isFalse);
    });

    test('fetches remote feed, caches in LocalStorage, and falls back when offline or expired', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorage(prefs);

      DateTime fakeNow = DateTime.utc(2026, 11, 17, 8, 0);
      final remoteJson = jsonEncode({
        'include_defaults': false,
        'announcements': [
          {
            'id': 'tg_day_17',
            'eyebrow': '40 DOT DEVOTIONAL • DAY 17',
            'title': 'Day 17 From Telegram',
            'body': 'Synced directly from @hofchurchng.',
            'full_text': 'Full devotional body.',
            'action_label': 'Read Devotional',
            'action_type': 'devotional',
            'priority': 120,
            'expires_at': '2026-11-18T00:00:00Z',
          },
          {
            'id': 'expired_event',
            'title': 'Old Event',
            'body': 'Should be filtered out.',
            'expires_at': '2026-11-16T00:00:00Z',
            'priority': 200,
          },
        ],
      });

      final repo = RemoteAnnouncementsRepository(
        client: _StubDioClient((_) async => remoteJson),
        storage: storage,
        nowProvider: () => fakeNow,
      );

      final loaded = await repo.getActiveAnnouncements();
      expect(loaded.length, 1);
      expect(loaded.first.id, 'tg_day_17');
      expect(storage.getAnnouncementsJson(), remoteJson);

      // Offline second repo reads cached active remote devotional immediately.
      final offlineRepo = RemoteAnnouncementsRepository(
        client: _StubDioClient((_) async => throw Exception('Offline')),
        storage: storage,
        nowProvider: () => fakeNow,
      );
      final cachedResult = await offlineRepo.getActiveAnnouncements();
      expect(cachedResult.length, 1);
      expect(cachedResult.first.id, 'tg_day_17');

      // Once remote devotional expires, repository promotes dynamic fallback seamlessly.
      fakeNow = DateTime.utc(2026, 11, 18, 9, 0);
      final expiredResult = await offlineRepo.getActiveAnnouncements();
      expect(expiredResult.first.id, 'devotional_40dot_day_18');
      expect(expiredResult.first.actionUrl, ExternalLinks.telegram);
    });

    test('buildDynamicFallbacks adapts to Day 16, midweek Wednesday, and post-40DOT Sunday', () {
      final day16 = RemoteAnnouncementsRepository.buildDynamicFallbacks(
        now: DateTime(2026, 11, 16, 10, 0),
      );
      expect(day16.first.id, 'devotional_40dot_day_16');
      expect(day16.first.actionType, AnnouncementActionType.devotional);
      expect(day16.first.title, 'Fully Persuaded — Salvation 1');

      final wednesday = RemoteAnnouncementsRepository.buildDynamicFallbacks(
        now: DateTime(2026, 11, 18, 10, 0),
      );
      expect(wednesday.first.id, 'devotional_40dot_day_18');
      expect(
        wednesday.any((a) => a.title == 'Wednesday Midweek Service Tonight'),
        isTrue,
      );

      final postCampaignSunday = RemoteAnnouncementsRepository.buildDynamicFallbacks(
        now: DateTime(2026, 12, 20, 8, 0),
      );
      expect(postCampaignSunday.first.id, 'devotional_telegram_channel');
      expect(
        postCampaignSunday.any((a) => a.title == 'Sunday Celebration Service Today'),
        isTrue,
      );
    });
  });
}
