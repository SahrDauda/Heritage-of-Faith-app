class Event {
  final String id;
  final String title;
  final String subtitle;
  final DateTime startDate;
  final DateTime endDate;
  final String venue;
  final bool isCampMeeting;
  final String registrationUrl;
  final String description;

  const Event({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.startDate,
    required this.endDate,
    required this.venue,
    this.isCampMeeting = false,
    required this.registrationUrl,
    this.description = '',
  });

  factory Event.fromJson(Map<String, dynamic> json) {
    return Event(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      startDate: json['startDate'] != null
          ? DateTime.parse(json['startDate'] as String)
          : DateTime.now(),
      endDate: json['endDate'] != null
          ? DateTime.parse(json['endDate'] as String)
          : DateTime.now().add(const Duration(days: 3)),
      venue: json['venue'] as String? ?? '',
      isCampMeeting: json['isCampMeeting'] as bool? ?? false,
      registrationUrl: json['registrationUrl'] as String? ?? '',
      description: json['description'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'venue': venue,
      'isCampMeeting': isCampMeeting,
      'registrationUrl': registrationUrl,
      'description': description,
    };
  }
}

