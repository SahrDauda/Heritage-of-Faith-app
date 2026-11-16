enum SavedItemType {
  message,
  post,
  book,
}

class SavedItem {
  final String id;
  final SavedItemType type;
  final String itemId;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final DateTime savedAt;

  const SavedItem({
    required this.id,
    required this.type,
    required this.itemId,
    required this.title,
    required this.subtitle,
    this.artworkUrl,
    required this.savedAt,
  });

  factory SavedItem.fromJson(Map<String, dynamic> json) {
    SavedItemType type = SavedItemType.message;
    final typeStr = json['type'] as String?;
    if (typeStr == 'post') type = SavedItemType.post;
    if (typeStr == 'book') type = SavedItemType.book;

    return SavedItem(
      id: json['id'] as String? ?? '',
      type: type,
      itemId: json['itemId'] as String? ?? '',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      artworkUrl: json['artworkUrl'] as String?,
      savedAt: json['savedAt'] != null
          ? DateTime.parse(json['savedAt'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'itemId': itemId,
      'title': title,
      'subtitle': subtitle,
      'artworkUrl': artworkUrl,
      'savedAt': savedAt.toIso8601String(),
    };
  }
}

