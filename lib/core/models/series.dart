class Series {
  final String id;
  final String title;
  final String description;
  final String artworkUrl;
  final int year;
  final int messageCount;
  final String category; // 'sunday' or 'wednesday'

  const Series({
    required this.id,
    required this.title,
    required this.description,
    required this.artworkUrl,
    required this.year,
    required this.messageCount,
    required this.category,
  });

  factory Series.fromJson(Map<String, dynamic> json) {
    return Series(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      artworkUrl: json['artworkUrl'] as String? ?? '',
      year: json['year'] as int? ?? 2025,
      messageCount: json['messageCount'] as int? ?? 0,
      category: json['category'] as String? ?? 'sunday',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'artworkUrl': artworkUrl,
      'year': year,
      'messageCount': messageCount,
      'category': category,
    };
  }
}

