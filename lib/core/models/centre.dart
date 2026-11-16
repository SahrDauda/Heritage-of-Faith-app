import 'service_schedule.dart';

enum CentreType {
  megaFactory,
  faithFactory,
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
  });

  String get typeLabel =>
      type == CentreType.megaFactory ? 'Faith Mega Factory' : 'Faith Factory';

  factory Centre.fromJson(Map<String, dynamic> json) {
    return Centre(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      type: json['type'] == 'megaFactory'
          ? CentreType.megaFactory
          : CentreType.faithFactory,
      address: json['address'] as String? ?? '',
      city: json['city'] as String? ?? '',
      state: json['state'] as String? ?? '',
      country: json['country'] as String? ?? 'Nigeria',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      serviceSchedules: (json['serviceSchedules'] as List<dynamic>?)
              ?.map((e) => ServiceSchedule.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      phone: json['phone'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type == CentreType.megaFactory ? 'megaFactory' : 'faithFactory',
      'address': address,
      'city': city,
      'state': state,
      'country': country,
      'latitude': latitude,
      'longitude': longitude,
      'serviceSchedules': serviceSchedules.map((e) => e.toJson()).toList(),
      'phone': phone,
    };
  }
}

