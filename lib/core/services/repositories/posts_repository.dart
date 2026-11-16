import '../../models/post.dart';

abstract class PostsRepository {
  Future<Post> getLatestPost();
  Future<List<Post>> getPosts({int page = 1, int perPage = 10, String? category});
  Future<Post?> getPostById(String id);
}

