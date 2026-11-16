class Book {
  final String id;
  final String title;
  final String author;
  final String description;
  final String coverUrl;
  final String priceNote; // e.g. "Price set on the store"
  final String storeUrl;

  const Book({
    required this.id,
    required this.title,
    required this.author,
    required this.description,
    required this.coverUrl,
    this.priceNote = 'Price set on the store',
    required this.storeUrl,
  });

  factory Book.fromJson(Map<String, dynamic> json) {
    return Book(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      author: json['author'] as String? ?? 'Pastor Peter Ayo-Alabi',
      description: json['description'] as String? ?? '',
      coverUrl: json['coverUrl'] as String? ?? '',
      priceNote: json['priceNote'] as String? ?? 'Price set on the store',
      storeUrl: json['storeUrl'] as String? ?? 'https://peterayoalabi.org',
    );
  }

  factory Book.fromWooCommerceJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final title = _decodeHtmlEntities(json['name'] as String? ?? '');
    final permalink = json['permalink'] as String? ?? 'https://peterayoalabi.org';

    // Description from short_description or description
    String rawDesc = (json['short_description'] as String? ?? '').isNotEmpty
        ? (json['short_description'] as String)
        : (json['description'] as String? ?? '');
    final description = _stripHtml(rawDesc);

    // Image URL
    String coverUrl = '';
    final images = json['images'] as List<dynamic>?;
    if (images != null && images.isNotEmpty) {
      final firstImage = images.first as Map<String, dynamic>;
      coverUrl = firstImage['src'] as String? ?? '';
    }

    // Price formatting
    String priceNote = 'Available on Store';
    final prices = json['prices'] as Map<String, dynamic>?;
    if (prices != null && prices['price'] != null) {
      final rawPrice = double.tryParse(prices['price'].toString()) ?? 0.0;
      final minorUnit = prices['currency_minor_unit'] as int? ?? 2;
      final prefix = prices['currency_prefix'] as String? ?? '₦';
      final divisor = minorUnit == 2 ? 100.0 : 1.0;
      final amount = rawPrice / divisor;
      if (amount > 0) {
        priceNote = '$prefix${amount.toStringAsFixed(0)}';
      }
    }

    return Book(
      id: id,
      title: title,
      author: 'Pastor Peter Ayo-Alabi',
      description: description,
      coverUrl: coverUrl,
      priceNote: priceNote,
      storeUrl: permalink,
    );
  }

  static String _stripHtml(String html) {
    return _decodeHtmlEntities(html.replaceAll(RegExp(r'<[^>]*>'), ' ').trim());
  }

  static String _decodeHtmlEntities(String text) {
    return text
        .replaceAll('&#8217;', "'")
        .replaceAll('&#8216;', "'")
        .replaceAll('&#8220;', '"')
        .replaceAll('&#8221;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#038;', '&')
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'author': author,
      'description': description,
      'coverUrl': coverUrl,
      'priceNote': priceNote,
      'storeUrl': storeUrl,
    };
  }
}

