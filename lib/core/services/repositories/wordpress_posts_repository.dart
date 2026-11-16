import '../api/dio_client.dart';
import '../../models/post.dart';
import 'mock/mock_data_seed.dart';
import 'posts_repository.dart';

class WordPressPostsRepository implements PostsRepository {
  final DioClient client;
  final String hofUrl;
  final String paaUrl;
  List<Post> _cachedPosts = [];

  WordPressPostsRepository({
    DioClient? client,
    this.hofUrl = 'https://hofng.org/wp-json/wp/v2',
    this.paaUrl = 'https://peterayoalabi.org/wp-json/wp/v2',
  }) : client = client ?? DioClient();

  @override
  Future<Post> getLatestPost() async {
    try {
      final response = await client.get(
        '$hofUrl/posts',
        queryParameters: {
          '_embed': '1',
          'per_page': 1,
        },
      );

      if (response is List && response.isNotEmpty) {
        final post = Post.fromWordPressJson(response.first as Map<String, dynamic>);
        return post;
      }
    } catch (_) {
      // Fallback to cache or seed
      if (_cachedPosts.isNotEmpty) {
        return _cachedPosts.first;
      }
    }
    return MockDataSeed.blogPosts.first;
  }

  @override
  Future<List<Post>> getPosts({int page = 1, int perPage = 10, String? category}) async {
    try {
      if (page == 1) {
        // Fetch featured 40 DOT articles from hofng.org AND articles from peterayoalabi.org
        final results = <Post>[];

        try {
          final resHof = await client.get(
            '$hofUrl/posts',
            queryParameters: {'_embed': '1', 'per_page': 10},
          );
          if (resHof is List) {
            results.addAll(resHof.map((item) => Post.fromWordPressJson(item as Map<String, dynamic>)));
          }
        } catch (_) {}

        try {
          final resPaa = await client.get(
            '$paaUrl/posts',
            queryParameters: {'_embed': '1', 'page': 1, 'per_page': perPage},
          );
          if (resPaa is List) {
            results.addAll(resPaa.map((item) => Post.fromWordPressJson(item as Map<String, dynamic>)));
          }
        } catch (_) {}

        if (results.isNotEmpty) {
          // Deduplicate by ID and slug
          final seen = <String>{};
          final deduped = <Post>[];
          for (final p in results) {
            final key = p.slug.isNotEmpty ? p.slug : p.id;
            if (seen.add(key)) {
              deduped.add(p);
            }
          }
          _cachedPosts = deduped;
          return deduped;
        }
      } else {
        // Fetch subsequent pages from peterayoalabi.org
        final resPaa = await client.get(
          '$paaUrl/posts',
          queryParameters: {'_embed': '1', 'page': page, 'per_page': perPage},
        );
        if (resPaa is List) {
          final more = resPaa.map((item) => Post.fromWordPressJson(item as Map<String, dynamic>)).toList();
          return more;
        }
      }
    } catch (_) {
      if (_cachedPosts.isNotEmpty) {
        return _cachedPosts;
      }
    }
    return MockDataSeed.blogPosts;
  }

  @override
  Future<Post?> getPostById(String id) async {
    try {
      final resHof = await client.get(
        '$hofUrl/posts/$id',
        queryParameters: {'_embed': '1'},
      );
      if (resHof is Map<String, dynamic>) {
        return Post.fromWordPressJson(resHof);
      }
    } catch (_) {}

    try {
      final resPaa = await client.get(
        '$paaUrl/posts/$id',
        queryParameters: {'_embed': '1'},
      );
      if (resPaa is Map<String, dynamic>) {
        return Post.fromWordPressJson(resPaa);
      }
    } catch (_) {}

    try {
      return _cachedPosts.firstWhere((p) => p.id == id);
    } catch (_) {
      return MockDataSeed.blogPosts.cast<Post?>().firstWhere(
            (p) => p?.id == id,
            orElse: () => null,
          );
    }
  }
}

