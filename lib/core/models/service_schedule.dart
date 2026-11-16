class ServiceSchedule {
  final String dayOfWeek; // e.g. "Sunday", "Wednesday"
  final String timeText;  // e.g. "8:00 AM"
  final String title;     // e.g. "First Celebration Service", "Midweek Communion"
  final int hour;
  final int minute;

  const ServiceSchedule({
    required this.dayOfWeek,
    required this.timeText,
    required this.title,
    required this.hour,
    required this.minute,
  });

  factory ServiceSchedule.fromJson(Map<String, dynamic> json) {
    return ServiceSchedule(
      dayOfWeek: json['dayOfWeek'] as String? ?? 'Sunday',
      timeText: json['timeText'] as String? ?? '',
      title: json['title'] as String? ?? 'Service',
      hour: json['hour'] as int? ?? 9,
      minute: json['minute'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'dayOfWeek': dayOfWeek,
      'timeText': timeText,
      'title': title,
      'hour': hour,
      'minute': minute,
    };
  }
}

