class Post {
  final String id;
  final String title;
  final String slug;
  final String excerpt;
  final String contentHtml;
  final DateTime date;
  final String author;
  final int readingTimeMinutes;
  final String featuredImageUrl;
  final List<String> categories;

  const Post({
    required this.id,
    required this.title,
    required this.slug,
    required this.excerpt,
    required this.contentHtml,
    required this.date,
    required this.author,
    required this.readingTimeMinutes,
    required this.featuredImageUrl,
    required this.categories,
  });

  factory Post.fromWordPressJson(Map<String, dynamic> json) {
    // Standard WordPress REST API post schema
    final id = json['id']?.toString() ?? '';
    final title = (json['title'] is Map ? json['title']['rendered'] : json['title']) as String? ?? '';
    final slug = json['slug'] as String? ?? '';
    final excerpt = (json['excerpt'] is Map ? json['excerpt']['rendered'] : json['excerpt']) as String? ?? '';
    final content = (json['content'] is Map ? json['content']['rendered'] : json['content']) as String? ?? '';
    final dateStr = json['date'] as String?;
    final date = dateStr != null ? DateTime.tryParse(dateStr) ?? DateTime.now() : DateTime.now();

    // Featured media extract or fallback
    String featuredUrl = '';
    if (json['_embedded'] != null && json['_embedded']['wp:featuredmedia'] != null) {
      final mediaList = json['_embedded']['wp:featuredmedia'] as List;
      if (mediaList.isNotEmpty && mediaList.first['source_url'] != null) {
        featuredUrl = mediaList.first['source_url'] as String;
      }
    }

    return Post(
      id: id,
      title: _stripHtml(title),
      slug: slug,
      excerpt: _stripHtml(excerpt),
      contentHtml: content,
      date: date,
      author: 'Heritage of Faith Editorial',
      readingTimeMinutes: 4,
      featuredImageUrl: featuredUrl,
      categories: const ['Faith & Doctrine'],
    );
  }

  static String _stripHtml(String html) {
    var text = html
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#8216;', "'")
        .replaceAll('&#8217;', "'")
        .replaceAll('&#8220;', '"')
        .replaceAll('&#8221;', '"')
        .replaceAll('&#039;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&#8211;', '–')
        .replaceAll('&#8212;', '—');
    return text.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  factory Post.fromJson(Map<String, dynamic> json) {
    final dateStr = json['date'] as String?;
    return Post(
      id: json['id']?.toString() ?? '',
      title: json['title'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      excerpt: json['excerpt'] as String? ?? '',
      contentHtml: json['contentHtml'] as String? ?? '',
      date: dateStr != null
          ? (DateTime.tryParse(dateStr) ?? DateTime.now())
          : DateTime.now(),
      author: json['author'] as String? ?? 'Heritage of Faith Editorial',
      readingTimeMinutes: json['readingTimeMinutes'] as int? ?? 4,
      featuredImageUrl: json['featuredImageUrl'] as String? ?? '',
      categories: (json['categories'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const ['Faith & Doctrine'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'slug': slug,
      'excerpt': excerpt,
      'contentHtml': contentHtml,
      'date': date.toIso8601String(),
      'author': author,
      'readingTimeMinutes': readingTimeMinutes,
      'featuredImageUrl': featuredImageUrl,
      'categories': categories,
    };
  }
}

