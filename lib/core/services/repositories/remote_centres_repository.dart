import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../models/centre.dart';
import '../api/dio_client.dart';
import '../storage/local_storage.dart';
import 'centres_repository.dart';
import 'mock/mock_data_seed.dart';

/// Cache-first repository for HOF Faith Factories, House Churches, Help-Lines,
/// and Noteworthy Places, syncing official updates from `https://hofng.org/contact-us/`.
class RemoteCentresRepository implements CentresRepository {
  static const String defaultContactUrl = 'https://hofng.org/contact-us/';

  final DioClient client;
  final String contactUrl;
  final LocalStorage? storage;
  final Duration cacheTtl;

  bool _cacheHydrated = false;
  DateTime? _lastFetchAt;
  List<Centre> _centres = List<Centre>.from(MockDataSeed.centresList);

  RemoteCentresRepository({
    DioClient? client,
    this.contactUrl = defaultContactUrl,
    this.storage,
    this.cacheTtl = const Duration(hours: 6),
  }) : client = client ?? DioClient();

  void _hydrateCacheOnce() {
    if (_cacheHydrated || storage == null) return;
    _cacheHydrated = true;
    final raw = storage!.getCachedCentresJson();
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final parsed = decoded
            .whereType<Map>()
            .map((e) => Centre.fromJson(Map<String, dynamic>.from(e)))
            .where((c) => c.id.isNotEmpty && c.name.isNotEmpty)
            .toList();
        if (parsed.isNotEmpty) {
          _centres = parsed;
        }
      }
    } catch (_) {}
  }

  Future<void> _refreshIfNeeded() async {
    final now = DateTime.now();
    if (_lastFetchAt != null && now.difference(_lastFetchAt!) < cacheTtl) {
      return;
    }
    try {
      final data = await client.get(
        contactUrl,
        options: Options(responseType: ResponseType.plain),
      );
      if (data is String && data.isNotEmpty) {
        final merged = mergeLiveContactUpdates(data, MockDataSeed.centresList);
        _centres = merged;
        _lastFetchAt = now;
        await storage?.setCachedCentresJson(
          jsonEncode(merged.map((c) => c.toJson()).toList()),
        );
      }
    } catch (e) {
      debugPrint('RemoteCentresRepository refresh skipped: $e');
    }
  }

  /// Extracts updated official phone numbers from `https://hofng.org/contact-us/` HTML
  /// when present, while preserving verified landmark directions and help-lines.
  static List<Centre> mergeLiveContactUpdates(
    String rawHtml,
    List<Centre> base,
  ) {
    final text = rawHtml
        .replaceAll(RegExp(r'<script[^>]*>.*?</script>', dotAll: true), ' ')
        .replaceAll(RegExp(r'<style[^>]*>.*?</style>', dotAll: true), ' ')
        .replaceAll(RegExp(r'<[^>]+>'), '\n')
        .replaceAll('&amp;', '&')
        .replaceAll('&#8211;', '–')
        .replaceAll('&#8217;', '’');

    final normalized = text.replaceAll(RegExp(r'\s+'), ' ');

    final sectionMatchers = <String, RegExp>{
      'centre_lagos_hq': RegExp(
        r'Faith Factory,\s*Lagos.*?(?:Contact Number:\s*([\+\d\s\-]{8,22}))',
        caseSensitive: false,
      ),
      'centre_ile_ife': RegExp(
        r'ChristTribe,\s*Ile-Ife.*?(?:Contact Number:\s*([\+\d\s\-]{8,22}))',
        caseSensitive: false,
      ),
      'centre_osogbo': RegExp(
        r'Faith Factory,\s*Osogbo.*?(?:Contact Number:\s*([\+\d\s\-]{8,22}))',
        caseSensitive: false,
      ),
      'centre_ibadan': RegExp(
        r'Faith Factory,\s*Ibadan.*?(?:Contact Number:\s*([\+\d\s\-]{8,22}))',
        caseSensitive: false,
      ),
      'centre_lekki': RegExp(
        r'Lekki\s+Service Day:.*?(?:Contact Number:\s*([\+\d\s\-]{8,22}))',
        caseSensitive: false,
      ),
      'centre_toronto': RegExp(
        r'Toronto House Church.*?(?:Contact Number:\s*([\+\d\s\-]{8,22}))',
        caseSensitive: false,
      ),
      'centre_netherlands': RegExp(
        r'Netherlands House Church.*?(?:Contact Number:\s*([\+\d\s\-]{8,22}))',
        caseSensitive: false,
      ),
    };

    return base.map((c) {
      final rx = sectionMatchers[c.id];
      if (rx == null) return c;
      final match = rx.firstMatch(normalized);
      final rawPhone = match?.group(1)?.trim();
      if (rawPhone == null || rawPhone.isEmpty) return c;
      final formatted = rawPhone.contains('-') || rawPhone.startsWith('+')
          ? rawPhone
          : rawPhone;
      if (formatted == c.phone) return c;
      return Centre(
        id: c.id,
        name: c.name,
        type: c.type,
        address: c.address,
        city: c.city,
        state: c.state,
        country: c.country,
        latitude: c.latitude,
        longitude: c.longitude,
        serviceSchedules: c.serviceSchedules,
        phone: formatted,
        contactPerson: c.contactPerson,
        additionalPhones: c.additionalPhones,
        email: c.email,
        directionsNote: c.directionsNote,
        mapsQuery: c.mapsQuery,
      );
    }).toList();
  }

  @override
  Future<List<Centre>> getCentres() async {
    _hydrateCacheOnce();
    await _refreshIfNeeded();
    return List.unmodifiable(_centres);
  }

  @override
  Future<Centre?> getCentreById(String id) async {
    final all = await getCentres();
    return all.where((c) => c.id == id).firstOrNull;
  }

  @override
  Future<List<Centre>> searchCentres(String query) async {
    final all = await getCentres();
    final lower = query.trim().toLowerCase();
    if (lower.isEmpty) return all;
    return all.where((c) => c.matchesSearch(lower)).toList();
  }
}
