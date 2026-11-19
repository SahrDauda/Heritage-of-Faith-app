import 'dart:io';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../models/centre.dart';
import '../api/dio_client.dart';

enum RouteTravelMode {
  driving,
  walking,
}

class RouteOrigin {
  final String label;
  final double latitude;
  final double longitude;
  final bool isCurrentLocation;

  const RouteOrigin({
    required this.label,
    required this.latitude,
    required this.longitude,
    this.isCurrentLocation = false,
  });
}

class RouteStep {
  final String instruction;
  final String streetName;
  final double distanceMeters;
  final double durationSeconds;

  const RouteStep({
    required this.instruction,
    required this.streetName,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  String get formattedDistance =>
      HofDirectionsService.formatDistance(distanceMeters);
}

class HofRouteResult {
  final List<LatLng> polylinePoints;
  final List<RouteStep> steps;
  final double distanceMeters;
  final double durationSeconds;
  final RouteTravelMode mode;
  final RouteOrigin origin;

  const HofRouteResult({
    required this.polylinePoints,
    required this.steps,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.mode,
    required this.origin,
  });

  String get formattedDistance =>
      HofDirectionsService.formatDistance(distanceMeters);

  String get formattedDuration =>
      HofDirectionsService.formatDuration(durationSeconds);
}

class DirectionsException implements Exception {
  final String code;
  final String message;
  final bool needsSettings;

  const DirectionsException({
    required this.code,
    required this.message,
    this.needsSettings = false,
  });

  @override
  String toString() => message;
}

/// Fetches device GPS coordinates via native channel, resolves starting landmarks
/// via Nominatim, and computes turn-by-turn street routes via OSRM.
class HofDirectionsService {
  static const MethodChannel _channel = MethodChannel('com.hofchurch.app/maps');

  final DioClient _client;

  HofDirectionsService({DioClient? client}) : _client = client ?? DioClient();

  /// Optional test hook to simulate device GPS without platform channels.
  @visibleForTesting
  static Future<RouteOrigin> Function()? testLocationOverride;

  /// Fetches the device's current GPS position via native CoreLocation / LocationManager.
  Future<RouteOrigin> getCurrentDeviceOrigin() async {
    if (testLocationOverride != null) {
      return testLocationOverride!();
    }
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      throw const DirectionsException(
        code: 'TEST_ENV',
        message: 'GPS location is disabled in widget tests.',
      );
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getCurrentLocation',
      );
      final lat = (raw?['latitude'] as num?)?.toDouble();
      final lon = (raw?['longitude'] as num?)?.toDouble();
      if (lat == null || lon == null) {
        throw const DirectionsException(
          code: 'LOCATION_UNAVAILABLE',
          message: 'Could not determine your GPS coordinates.',
        );
      }
      return RouteOrigin(
        label: 'My Current Location',
        latitude: lat,
        longitude: lon,
        isCurrentLocation: true,
      );
    } on PlatformException catch (e) {
      final needsSettings = e.code == 'PERMISSION_DENIED';
      throw DirectionsException(
        code: e.code,
        message: e.message ?? 'Could not access your current location.',
        needsSettings: needsSettings,
      );
    }
  }

  Future<void> openLocationSettings() async {
    try {
      await _channel.invokeMethod<bool>('openLocationSettings');
    } catch (_) {
      // Ignore if running on an unsupported platform.
    }
  }

  /// Searches starting landmarks/addresses using OpenStreetMap Nominatim.
  Future<List<RouteOrigin>> geocodeOriginQuery(
    String query, {
    Centre? nearCentre,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final countryCode = _countryIsoCode(nearCentre?.country);
    final biasedQuery = (nearCentre != null &&
            nearCentre.city.isNotEmpty &&
            !trimmed.contains(','))
        ? '$trimmed, ${nearCentre.city}, ${nearCentre.country}'
        : trimmed;

    final primary = await _queryNominatim(biasedQuery, countryCode: countryCode);
    if (primary.isNotEmpty || biasedQuery == trimmed) {
      return primary;
    }
    return _queryNominatim(trimmed, countryCode: countryCode);
  }

  Future<List<RouteOrigin>> _queryNominatim(
    String q, {
    String? countryCode,
  }) async {
    final params = <String, dynamic>{
      'q': q,
      'format': 'jsonv2',
      'limit': '5',
      'countrycodes': ?countryCode,
    };
    final data = await _client.get(
      'https://nominatim.openstreetmap.org/search',
      queryParameters: params,
      options: Options(
        headers: const {'User-Agent': 'HOFChurchApp/1.0 (https://hofng.org)'},
      ),
    );
    if (data is! List) return const [];
    final results = <RouteOrigin>[];
    for (final raw in data) {
      if (raw is! Map) continue;
      final lat = double.tryParse(raw['lat']?.toString() ?? '');
      final lon = double.tryParse(raw['lon']?.toString() ?? '');
      final display = (raw['display_name']?.toString() ?? '').trim();
      if (lat == null || lon == null || display.isEmpty) continue;
      final shortParts = display.split(',').map((s) => s.trim()).take(3).join(', ');
      results.add(
        RouteOrigin(
          label: shortParts.isNotEmpty ? shortParts : display,
          latitude: lat,
          longitude: lon,
        ),
      );
    }
    return results;
  }

  /// Fetches a turn-by-turn street route from [origin] to [destination] via OSRM.
  Future<HofRouteResult> fetchRoute({
    required RouteOrigin origin,
    required Centre destination,
    RouteTravelMode mode = RouteTravelMode.driving,
  }) async {
    if (destination.latitude == 0 && destination.longitude == 0) {
      throw const DirectionsException(
        code: 'NO_DESTINATION_COORDS',
        message: 'Destination coordinates are not available for this venue.',
      );
    }

    final profile = mode == RouteTravelMode.walking ? 'foot' : 'driving';
    final url =
        'https://router.project-osrm.org/route/v1/$profile/'
        '${origin.longitude},${origin.latitude};'
        '${destination.longitude},${destination.latitude}';

    final data = await _client.get(
      url,
      queryParameters: const {
        'overview': 'full',
        'geometries': 'geojson',
        'steps': 'true',
      },
      options: Options(
        headers: const {'User-Agent': 'HOFChurchApp/1.0 (https://hofng.org)'},
      ),
    );

    if (data is! Map) {
      throw const DirectionsException(
        code: 'INVALID_RESPONSE',
        message: 'Unexpected response from routing service.',
      );
    }

    final parsed = parseOsrmResponse(
      Map<String, dynamic>.from(data),
      origin: origin,
      destinationName: destination.name,
      mode: mode,
    );
    if (parsed == null) {
      throw const DirectionsException(
        code: 'NO_ROUTE',
        message: 'No road route could be calculated between these locations.',
      );
    }
    return parsed;
  }

  /// Parses an OSRM GeoJSON route payload into [HofRouteResult].
  @visibleForTesting
  static HofRouteResult? parseOsrmResponse(
    Map<String, dynamic> data, {
    required RouteOrigin origin,
    required String destinationName,
    required RouteTravelMode mode,
  }) {
    if (data['code'] != 'Ok') return null;
    final routes = data['routes'];
    if (routes is! List || routes.isEmpty) return null;
    final primary = routes.first;
    if (primary is! Map) return null;

    final totalDistance = (primary['distance'] as num?)?.toDouble() ?? 0.0;
    final totalDuration = (primary['duration'] as num?)?.toDouble() ?? 0.0;

    final points = <LatLng>[];
    final geometry = primary['geometry'];
    if (geometry is Map && geometry['coordinates'] is List) {
      for (final pair in geometry['coordinates'] as List) {
        if (pair is List && pair.length >= 2) {
          final lon = (pair[0] as num?)?.toDouble();
          final lat = (pair[1] as num?)?.toDouble();
          if (lat != null && lon != null) {
            points.add(LatLng(lat, lon));
          }
        }
      }
    }

    final steps = <RouteStep>[];
    final legs = primary['legs'];
    if (legs is List) {
      for (final leg in legs) {
        if (leg is! Map || leg['steps'] is! List) continue;
        for (final rawStep in leg['steps'] as List) {
          if (rawStep is! Map) continue;
          final stepMap = Map<String, dynamic>.from(rawStep);
          final instruction = formatStepInstruction(stepMap, destinationName);
          final street = (stepMap['name'] as String? ?? '').trim();
          final dist = (stepMap['distance'] as num?)?.toDouble() ?? 0.0;
          final dur = (stepMap['duration'] as num?)?.toDouble() ?? 0.0;
          steps.add(
            RouteStep(
              instruction: instruction,
              streetName: street,
              distanceMeters: dist,
              durationSeconds: dur,
            ),
          );
        }
      }
    }

    return HofRouteResult(
      polylinePoints: points,
      steps: steps,
      distanceMeters: totalDistance,
      durationSeconds: totalDuration,
      mode: mode,
      origin: origin,
    );
  }

  /// Converts an OSRM step maneuver object into clear human-readable English.
  @visibleForTesting
  static String formatStepInstruction(
    Map<String, dynamic> step,
    String destinationName,
  ) {
    final maneuver = step['maneuver'] is Map
        ? Map<String, dynamic>.from(step['maneuver'] as Map)
        : const <String, dynamic>{};
    final type = (maneuver['type'] as String? ?? 'continue').toLowerCase();
    final modifier = (maneuver['modifier'] as String? ?? '').toLowerCase();
    final road = (step['name'] as String? ?? '').trim();
    final onRoad = road.isNotEmpty ? ' onto $road' : '';
    final alongRoad = road.isNotEmpty ? ' along $road' : '';

    switch (type) {
      case 'depart':
        return modifier.isNotEmpty
            ? 'Head $modifier$alongRoad'
            : 'Start$alongRoad';
      case 'arrive':
        return 'Arrive at $destinationName';
      case 'roundabout':
      case 'rotary':
        final exit = maneuver['exit'];
        final exitLabel = exit != null ? 'take exit $exit' : 'continue';
        return 'At the roundabout, $exitLabel$onRoad';
      case 'merge':
        return modifier.isNotEmpty
            ? 'Merge $modifier$onRoad'
            : 'Merge$onRoad';
      case 'fork':
        return modifier.isNotEmpty
            ? 'Keep $modifier at the fork$onRoad'
            : 'Keep on course at the fork$onRoad';
      case 'end of road':
        return modifier.isNotEmpty
            ? 'At the end of the road, turn $modifier$onRoad'
            : 'Continue at the end of the road$onRoad';
      case 'new name':
        return road.isNotEmpty ? 'Continue onto $road' : 'Continue straight';
      case 'turn':
      case 'continue':
      default:
        if (modifier == 'straight' || modifier.isEmpty) {
          return road.isNotEmpty ? 'Continue on $road' : 'Continue straight';
        }
        return 'Turn $modifier$onRoad';
    }
  }

  /// Suggested landmark search strings tailored to each centre's region.
  static List<String> suggestedOriginQueries(Centre centre) {
    final cityLower = centre.city.toLowerCase();
    final countryLower = centre.country.toLowerCase();

    if (countryLower == 'uk' || cityLower.contains('glasgow')) {
      return const ['Glasgow Central Station', 'Buchanan Bus Station'];
    }
    if (cityLower.contains('london') || countryLower == 'united kingdom') {
      return const ['King\'s Cross Station', 'Stratford, London'];
    }
    if (countryLower == 'canada') {
      return const ['Square One, Mississauga', 'Pearson Airport, Toronto'];
    }
    if (countryLower == 'netherlands') {
      return const ['Station Roosendaal', 'Breda Centraal'];
    }
    if (cityLower.contains('ibadan')) {
      return const ['Iwo Road, Ibadan', 'Challenge, Ibadan', 'Ring Road, Ibadan'];
    }
    if (cityLower.contains('osogbo')) {
      return const ['Olaiya Junction, Osogbo', 'Oke-Fia, Osogbo'];
    }
    if (cityLower.contains('ife')) {
      return const ['Mayfair, Ile-Ife', 'OAU Campus Gate, Ile-Ife'];
    }
    if (cityLower.contains('lekki') || cityLower.contains('ajiran')) {
      return const ['Victoria Island, Lagos', 'Lekki Phase 1, Lagos', 'Ajah, Lagos'];
    }
    return const [
      'Oshodi, Lagos',
      'Berger, Lagos',
      'Ikeja Along, Lagos',
      'Victoria Island, Lagos',
      'Yaba, Lagos',
    ];
  }

  /// Computes geodesic straight-line distance in meters between two coordinates.
  static double haversineDistanceMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusM = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusM * c;
  }

  static String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    final km = meters / 1000.0;
    return km >= 10 ? '${km.toStringAsFixed(0)} km' : '${km.toStringAsFixed(1)} km';
  }

  static String formatDuration(double seconds) {
    final totalMin = (seconds / 60.0).round().clamp(1, 9999);
    if (totalMin < 60) {
      return '$totalMin min';
    }
    final hours = totalMin ~/ 60;
    final mins = totalMin % 60;
    return mins == 0 ? '${hours}h' : '${hours}h ${mins}m';
  }

  static String? _countryIsoCode(String? country) {
    final lower = (country ?? '').trim().toLowerCase();
    if (lower == 'nigeria') return 'ng';
    if (lower == 'uk' || lower == 'united kingdom') return 'gb';
    if (lower == 'canada') return 'ca';
    if (lower == 'netherlands') return 'nl';
    return null;
  }
}
