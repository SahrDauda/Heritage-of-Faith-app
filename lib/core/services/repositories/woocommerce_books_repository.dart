import '../api/dio_client.dart';
import '../../models/book.dart';
import 'books_repository.dart';
import 'mock/mock_data_seed.dart';

class WooCommerceBooksRepository implements BooksRepository {
  final DioClient client;
  final String baseUrl;
  List<Book> _cachedBooks = [];

  WooCommerceBooksRepository({
    DioClient? client,
    this.baseUrl = 'https://peterayoalabi.org/wp-json/wc/store/v1',
  }) : client = client ?? DioClient();

  @override
  Future<List<Book>> getBooks() async {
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
          return books;
        }
      }
    } catch (_) {
      if (_cachedBooks.isNotEmpty) {
        return _cachedBooks;
      }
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

