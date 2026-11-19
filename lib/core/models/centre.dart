import 'service_schedule.dart';

enum CentreType {
  megaFactory,
  faithFactory,
  houseChurch,
  noteworthyPlace,
}

class Centre {
  final String id;
  final String name;
  final CentreType type;
  final String address;
  final String city;
  final String state;
  final String country;
  final double latitude;
  final double longitude;
  final List<ServiceSchedule> serviceSchedules;
  final String phone;
  final String contactPerson;
  final List<String> additionalPhones;
  final String email;
  final String directionsNote;
  final String? mapsQuery;

  const Centre({
    required this.id,
    required this.name,
    required this.type,
    required this.address,
    required this.city,
    required this.state,
    this.country = 'Nigeria',
    required this.latitude,
    required this.longitude,
    required this.serviceSchedules,
    required this.phone,
    this.contactPerson = '',
    this.additionalPhones = const [],
    this.email = '',
    this.directionsNote = '',
    this.mapsQuery,
  });

  String get typeLabel {
    switch (type) {
      case CentreType.megaFactory:
        return 'Faith Mega Factory';
      case CentreType.faithFactory:
        return 'Faith Factory';
      case CentreType.houseChurch:
        return 'House Church';
      case CentreType.noteworthyPlace:
        return 'Noteworthy HOF Place';
    }
  }

  String get shortTypeLabel {
    switch (type) {
      case CentreType.megaFactory:
        return 'MEGA FACTORY';
      case CentreType.faithFactory:
        return 'FAITH FACTORY';
      case CentreType.houseChurch:
        return 'HOUSE CHURCH';
      case CentreType.noteworthyPlace:
        return 'HOF PLACE';
    }
  }

  /// All unique verified phone numbers associated with this location.
  List<String> get allPhones {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in [phone, ...additionalPhones]) {
      final clean = raw.trim();
      if (clean.isEmpty) continue;
      final normalized = clean.replaceAll(RegExp(r'\s+'), '');
      if (seen.add(normalized)) {
        result.add(clean);
      }
    }
    return result;
  }

  /// Location subtitle formatted accurately across Nigeria and international regions.
  String get locationSubtitle {
    final parts = <String>[];
    if (city.isNotEmpty) parts.add(city);
    if (state.isNotEmpty && state.toLowerCase() != city.toLowerCase()) {
      parts.add(state);
    }
    if (country.isNotEmpty && country != 'Nigeria') {
      parts.add(country);
    }
    return parts.join(', ');
  }

  /// Turn-by-turn Google Maps directions URL for this venue across every country.
  String get googleMapsDirectionsUrl => googleMapsDirectionsFrom();

  /// Builds a Google Maps turn-by-turn route URL with an optional starting coordinate.
  String googleMapsDirectionsFrom({
    double? originLat,
    double? originLon,
    String travelMode = 'driving',
  }) {
    final q = (mapsQuery != null && mapsQuery!.trim().isNotEmpty)
        ? mapsQuery!.trim()
        : [name, address, city, state, country]
            .where((p) => p.trim().isNotEmpty)
            .join(', ');
    final params = <String>[
      'api=1',
      if (originLat != null && originLon != null) 'origin=$originLat,$originLon',
      'destination=${Uri.encodeComponent(q)}',
      'travelmode=$travelMode',
    ];
    return 'https://www.google.com/maps/dir/?${params.join('&')}';
  }

  /// Turn-by-turn Apple Maps directions URL for this venue.
  String appleMapsDirectionsUrl({
    double? originLat,
    double? originLon,
    String travelMode = 'driving',
  }) {
    final dest = (latitude != 0 || longitude != 0)
        ? '$latitude,$longitude'
        : [name, address, city, state, country]
            .where((p) => p.trim().isNotEmpty)
            .join(', ');
    final dirflg = travelMode == 'walking' ? 'w' : 'd';
    final params = <String>[
      if (originLat != null && originLon != null) 'saddr=$originLat,$originLon',
      'daddr=${Uri.encodeComponent(dest)}',
      'dirflg=$dirflg',
    ];
    return 'https://maps.apple.com/?${params.join('&')}';
  }

  bool matchesSearch(String lowerQuery) {
    if (lowerQuery.isEmpty) return true;
    if (name.toLowerCase().contains(lowerQuery) ||
        address.toLowerCase().contains(lowerQuery) ||
        city.toLowerCase().contains(lowerQuery) ||
        state.toLowerCase().contains(lowerQuery) ||
        country.toLowerCase().contains(lowerQuery) ||
        contactPerson.toLowerCase().contains(lowerQuery) ||
        directionsNote.toLowerCase().contains(lowerQuery) ||
        email.toLowerCase().contains(lowerQuery)) {
      return true;
    }
    return allPhones.any(
      (p) =>
          p.toLowerCase().contains(lowerQuery) ||
          p.replaceAll(' ', '').contains(lowerQuery.replaceAll(' ', '')),
    );
  }

  static CentreType _parseType(String? raw) {
    switch (raw) {
      case 'megaFactory':
        return CentreType.megaFactory;
      case 'houseChurch':
        return CentreType.houseChurch;
      case 'noteworthyPlace':
        return CentreType.noteworthyPlace;
      default:
        return CentreType.faithFactory;
    }
  }

  factory Centre.fromJson(Map<String, dynamic> json) {
    return Centre(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      type: _parseType(json['type'] as String?),
      address: json['address'] as String? ?? '',
      city: json['city'] as String? ?? '',
      state: json['state'] as String? ?? '',
      country: json['country'] as String? ?? 'Nigeria',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      serviceSchedules: (json['serviceSchedules'] as List<dynamic>?)
              ?.map((e) => ServiceSchedule.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          [],
      phone: json['phone'] as String? ?? '',
      contactPerson: json['contactPerson'] as String? ?? '',
      additionalPhones: (json['additionalPhones'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      email: json['email'] as String? ?? '',
      directionsNote: json['directionsNote'] as String? ?? '',
      mapsQuery: json['mapsQuery'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type.name,
      'address': address,
      'city': city,
      'state': state,
      'country': country,
      'latitude': latitude,
      'longitude': longitude,
      'serviceSchedules': serviceSchedules.map((e) => e.toJson()).toList(),
      'phone': phone,
      if (contactPerson.isNotEmpty) 'contactPerson': contactPerson,
      if (additionalPhones.isNotEmpty) 'additionalPhones': additionalPhones,
      if (email.isNotEmpty) 'email': email,
      if (directionsNote.isNotEmpty) 'directionsNote': directionsNote,
      if (mapsQuery != null) 'mapsQuery': mapsQuery,
    };
  }
}
