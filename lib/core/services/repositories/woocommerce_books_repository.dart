import 'dart:convert';
import '../api/dio_client.dart';
import '../storage/local_storage.dart';
import '../../models/book.dart';
import 'books_repository.dart';
import 'mock/mock_data_seed.dart';

class WooCommerceBooksRepository implements BooksRepository {
  final DioClient client;
  final LocalStorage? storage;
  final String baseUrl;
  List<Book> _cachedBooks = [];
  bool _cacheHydrated = false;

  WooCommerceBooksRepository({
    DioClient? client,
    this.storage,
    this.baseUrl = 'https://peterayoalabi.org/wp-json/wc/store/v1',
  }) : client = client ?? DioClient();

  void _hydrateFromStorageIfNeeded() {
    if (_cacheHydrated) return;
    _cacheHydrated = true;
    final raw = storage?.getCachedBooksJson();
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final restored = decoded
            .whereType<Map>()
            .map((e) => Book.fromJson(Map<String, dynamic>.from(e)))
            .where((b) => b.title.isNotEmpty)
            .toList();
        if (restored.isNotEmpty && _cachedBooks.isEmpty) {
          _cachedBooks = restored;
        }
      }
    } catch (_) {}
  }

  void _persistBooks(List<Book> books) {
    if (storage == null || books.isEmpty) return;
    try {
      storage!.setCachedBooksJson(
        jsonEncode(books.map((b) => b.toJson()).toList()),
      );
    } catch (_) {}
  }

  @override
  Future<List<Book>> getBooks() async {
    _hydrateFromStorageIfNeeded();
    try {
      final response = await client.get(
        '$baseUrl/products',
        queryParameters: {'per_page': 100},
      );

      if (response is List) {
        final books = response
            .map((item) => Book.fromWooCommerceJson(item as Map<String, dynamic>))
            .where((b) => b.title.isNotEmpty)
            .toList();
        if (books.isNotEmpty) {
          _cachedBooks = books;
          _persistBooks(books);
          return books;
        }
      }
    } catch (_) {}
    if (_cachedBooks.isNotEmpty) {
      return _cachedBooks;
    }
    return MockDataSeed.booksList;
  }

  @override
  Future<Book?> getBookById(String id) async {
    try {
      final response = await client.get('$baseUrl/products/$id');
      if (response is Map<String, dynamic>) {
        return Book.fromWooCommerceJson(response);
      }
    } catch (_) {
      try {
        return _cachedBooks.firstWhere((b) => b.id == id);
      } catch (_) {
        return MockDataSeed.booksList.cast<Book?>().firstWhere(
              (b) => b?.id == id,
              orElse: () => null,
            );
      }
    }
    return null;
  }
}

