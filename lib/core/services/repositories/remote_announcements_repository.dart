import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../constants/app_endpoints.dart';
import '../../constants/external_links.dart';
import '../../models/announcement.dart';
import '../api/dio_client.dart';
import '../storage/local_storage.dart';
import 'announcements_repository.dart';

/// Cache-first repository for Home spotlights & Telegram devotionals backed by
/// a portable remote JSON feed (`announcements.json`), with schedule-aware
/// devotional & service fallbacks when offline or between remote syncs.
class RemoteAnnouncementsRepository implements AnnouncementsRepository {
  final DioClient client;
  final String announcementsUrl;
  final LocalStorage? storage;
  final Duration cacheTtl;
  final DateTime Function() _nowProvider;

  bool _cacheHydrated = false;
  DateTime? _lastFetchAt;
  List<Announcement> _remoteItems = [];
  bool _includeDefaults = false;

  RemoteAnnouncementsRepository({
    DioClient? client,
    this.announcementsUrl = AppEndpoints.announcementsUrl,
    this.storage,
    this.cacheTtl = const Duration(minutes: 5),
    DateTime Function()? nowProvider,
  })  : client = client ?? DioClient(),
        _nowProvider = nowProvider ?? DateTime.now;

  @override
  Future<List<Announcement>> getActiveAnnouncements() =>
      _resolveAnnouncements(forceRefresh: false);

  /// Bypasses the short in-memory TTL (used by pull-to-refresh).
  Future<List<Announcement>> refreshAnnouncements() =>
      _resolveAnnouncements(forceRefresh: true);

  Future<List<Announcement>> _resolveAnnouncements({
    required bool forceRefresh,
  }) async {
    final now = _nowProvider();
    _hydrateFromStorageIfNeeded();

    final isStale = _lastFetchAt == null ||
        now.difference(_lastFetchAt!) >= cacheTtl;
    if (forceRefresh || isStale) {
      await _fetchRemoteAnnouncements(now);
    }

    final activeRemote = _remoteItems.where((a) => a.isActiveAt(now)).toList()
      ..sort(_compareAnnouncements);

    if (activeRemote.isEmpty) {
      return buildDynamicFallbacks(now: now);
    }

    if (!_includeDefaults) {
      return activeRemote;
    }

    final seenIds = activeRemote.map((a) => a.id).toSet();
    final fallbacks = buildDynamicFallbacks(now: now)
        .where((item) => !seenIds.contains(item.id))
        .toList();
    return [...activeRemote, ...fallbacks];
  }

  void _hydrateFromStorageIfNeeded() {
    if (_cacheHydrated) return;
    _cacheHydrated = true;
    final cached = storage?.getAnnouncementsJson();
    if (cached != null && cached.trim().isNotEmpty) {
      _parseAndStore(cached, persist: false);
    }
  }

  Future<void> _fetchRemoteAnnouncements(DateTime now) async {
    if (announcementsUrl.trim().isEmpty) return;
    try {
      final raw = await client.get(
        announcementsUrl,
        options: Options(responseType: ResponseType.plain),
      );
      if (raw == null) return;
      final jsonStr = raw is String ? raw : jsonEncode(raw);
      if (jsonStr.trim().isEmpty) return;
      if (_parseAndStore(jsonStr, persist: true)) {
        _lastFetchAt = now;
      }
    } catch (e) {
      debugPrint('RemoteAnnouncementsRepository refresh skipped: $e');
    }
  }

  bool _parseAndStore(String rawJson, {required bool persist}) {
    try {
      final decoded = jsonDecode(rawJson);
      List<dynamic>? rawList;
      bool includeDefaults = false;

      if (decoded is Map) {
        final map = Map<String, dynamic>.from(decoded);
        includeDefaults = map['include_defaults'] == true ||
            map['includeDefaults'] == true;
        final candidate =
            map['announcements'] ?? map['items'] ?? map['entries'];
        if (candidate is List) {
          rawList = candidate;
        }
      } else if (decoded is List) {
        rawList = decoded;
      }

      if (rawList == null) return false;

      final parsed = <Announcement>[];
      for (final rawItem in rawList) {
        if (rawItem is! Map) continue;
        final ann = Announcement.fromJson(Map<String, dynamic>.from(rawItem));
        if (ann.title.isEmpty || ann.body.isEmpty) continue;
        parsed.add(ann);
      }

      _remoteItems = parsed;
      _includeDefaults = includeDefaults;
      if (persist && storage != null) {
        storage!.setAnnouncementsJson(rawJson);
      }
      return true;
    } catch (e) {
      debugPrint('Failed to parse announcements JSON: $e');
      return false;
    }
  }

  static int _compareAnnouncements(Announcement a, Announcement b) {
    final byPriority = b.priority.compareTo(a.priority);
    if (byPriority != 0) return byPriority;
    return b.date.compareTo(a.date);
  }

  /// Builds dynamic, date-aware Telegram devotional & church spotlight cards
  /// when no remote `announcements.json` override is active or reachable.
  static List<Announcement> buildDynamicFallbacks({DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final fortyDotStart = DateTime(2026, 11, 1);
    final fortyDotEnd = DateTime(2026, 12, 10);

    final Announcement devotionalSpotlight;
    if (!today.isBefore(fortyDotStart) && !today.isAfter(fortyDotEnd)) {
      final dayNumber = today.difference(fortyDotStart).inDays + 1;
      if (dayNumber == 16) {
        devotionalSpotlight = Announcement(
          id: 'devotional_40dot_day_16',
          eyebrow: '40 DOT DEVOTIONAL • DAY 16',
          title: 'Fully Persuaded — Salvation 1',
          scriptureRef: '1 Timothy 2:4 KJV',
          scriptureText:
              '"Who will have all men to be saved, and to come unto the knowledge of the truth."',
          body:
              'God has always been about salvation. The salvation of man was God’s original plan from the beginning — not an afterthought.',
          fullText:
              "God has always been about salvation. The Greek word translated as saved in the text above is Sōzō, which means to save, deliver, or make whole. The salvation of man was God's original plan from the beginning. It was not an afterthought or a response to anyone's prayer. Romans 10:1\n\n"
              "In Genesis 1:26–27, we see God's intention to make man in His image and likeness. This speaks of more than physical structure or anatomy; it points to God's intention for man to share in His divine nature, as we see in 2 Peter 1:3–4. God had always planned for all men to be saved. Salvation was not necessitated by the fall of Adam. Rather, Adam missed God's original plan for man.\n\n"
              "In 1 Corinthians 15:45, we see the contrast between the first Adam and the last Adam, who is Jesus. The first Adam became a living soul, while the last Adam became a life-giving Spirit. Through the first Adam, man received natural life, but through Jesus, man received eternal life, the very essence of God.\n\n"
              "It was through the first Adam that sin entered the world, bringing separation between man and God. This sin is not merely about sinful acts; it is a nature that every man is born with. Jesus came to die for us, to save us from the nature of sin and bring us into fellowship with God. [See, 2 Corinthians 5:17–21, Romans 5:12–15].\n\n"
              "The gift of salvation is God's original plan for man. It is not a restoration of what Adam lost; it is the fulfilment of God's eternal purpose to give man eternal life and come into fellowship with God. Ephesians 2:6–8\n\n"
              "Beloved, Never treat your salvation as an ordinary happening. God had you in mind from the beginning of the world, and through Jesus Christ, He has brought you into His original purpose. You should come into a place of strong persuasion concerning the salvation of your soul. Constantly acknowledge that You are saved and sin no longer has dominion over you, you are not separated from God but You are now one with God eternally. HALLELUJAH",
          prayer:
              'Pray that you are filled with the spirit of wisdom and revelation in the knowledge of him: The eyes of your understanding being enlightened; that ye may know what is the hope of his calling, and what the riches of the glory of his inheritance in the saints. Ephesians 1:16–19',
          footerNote:
              '1st Nov – 10th Dec 2026 • Faith Factory 2, LTV 8 Compound, Agidingbi, Ikeja • Morning 6 AM • Afternoon 12 PM • Evening 6 PM',
          sourceUrl: ExternalLinks.telegram,
          icon: AnnouncementIcon.book,
          actionLabel: 'Read Devotional',
          actionType: AnnouncementActionType.devotional,
          tone: AnnouncementTone.brand,
          priority: 100,
          date: current,
        );
      } else {
        devotionalSpotlight = Announcement(
          id: 'devotional_40dot_day_$dayNumber',
          eyebrow: '40 DOT DEVOTIONAL • DAY $dayNumber',
          title: 'Today’s 40 Days of Transformation Devotional',
          body:
              'Read today’s Day $dayNumber devotional on the official Heritage of Faith Telegram channel, or join Faith Factory 2 prayer sessions at 6 AM, 12 PM & 6 PM.',
          sourceUrl: ExternalLinks.telegram,
          icon: AnnouncementIcon.book,
          actionLabel: 'Read on Telegram',
          actionType: AnnouncementActionType.externalUrl,
          actionUrl: ExternalLinks.telegram,
          tone: AnnouncementTone.brand,
          priority: 100,
          date: current,
        );
      }
    } else {
      devotionalSpotlight = Announcement(
        id: 'devotional_telegram_channel',
        eyebrow: 'DEVOTIONALS • TELEGRAM',
        title: 'Daily Devotionals & Word on Telegram',
        body:
            'Read daily devotionals, scripture notes, and sermon audio updates shared on the official Heritage of Faith Telegram channel.',
        sourceUrl: ExternalLinks.telegram,
        icon: AnnouncementIcon.book,
        actionLabel: 'Open Telegram',
        actionType: AnnouncementActionType.externalUrl,
        actionUrl: ExternalLinks.telegram,
        tone: AnnouncementTone.brand,
        priority: 100,
        date: current,
      );
    }

    final isSunday = current.weekday == DateTime.sunday;
    final isWednesday = current.weekday == DateTime.wednesday;
    final String serviceEyebrow;
    final String serviceTitle;
    final String serviceBody;
    if (isSunday) {
      serviceEyebrow = 'SUNDAY SERVICE';
      serviceTitle = 'Sunday Celebration Service Today';
      serviceBody =
          'Join Heritage of Faith Church live at 9:00 AM (WAT) for worship and the Word, or switch to audio-only to save data.';
    } else if (isWednesday) {
      serviceEyebrow = 'MIDWEEK SERVICE';
      serviceTitle = 'Wednesday Midweek Service Tonight';
      serviceBody =
          'Gather with Heritage of Faith Church at 6:00 PM (WAT) for the Word and prayer, online or at a Faith Factory.';
    } else {
      serviceEyebrow = 'WEEKLY SERVICES';
      serviceTitle = 'Join Live Worship & Prayer';
      serviceBody =
          'Services broadcast every Sunday at 9:00 AM (WAT) and Wednesday at 6:00 PM (WAT), online or at any Faith Factory.';
    }

    return [
      devotionalSpotlight,
      Announcement(
        id: 'series_spotlight_40dot',
        eyebrow: 'FEATURED SERIES',
        title: '40 Days of Transformation (40 DOT)',
        body:
            'An intensive journey in the Word, prayer, and spiritual renewal with Rev. Peter Alabi.',
        icon: AnnouncementIcon.headphones,
        actionLabel: 'Listen to Series',
        actionType: AnnouncementActionType.series,
        actionTarget: 'series_PLdqEAf5FSWQw',
        tone: AnnouncementTone.warm,
        priority: 85,
        date: current.subtract(const Duration(days: 1)),
      ),
      Announcement(
        id: 'service_times_live',
        eyebrow: serviceEyebrow,
        title: serviceTitle,
        body: serviceBody,
        icon: AnnouncementIcon.radio,
        actionLabel: 'Live & Service Times',
        actionType: AnnouncementActionType.liveService,
        tone: AnnouncementTone.neutral,
        priority: 80,
        date: current.subtract(const Duration(days: 2)),
      ),
      Announcement(
        id: 'share_testimony_home',
        eyebrow: 'CHURCH FAMILY',
        title: 'Share What God Has Done',
        body:
            'Encourage believers worldwide with an answered prayer, healing, or word received from a service.',
        icon: AnnouncementIcon.heart,
        actionLabel: 'Share Testimony',
        actionType: AnnouncementActionType.testimony,
        tone: AnnouncementTone.neutral,
        dismissible: true,
        priority: 70,
        date: current.subtract(const Duration(days: 3)),
      ),
    ];
  }
}
