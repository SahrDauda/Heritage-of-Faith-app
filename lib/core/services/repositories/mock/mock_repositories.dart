import '../../../models/announcement.dart';
import '../../../models/book.dart';
import '../../../models/centre.dart';
import '../../../models/event.dart';
import '../../../models/live_status.dart';
import '../../../models/message.dart';
import '../../../models/post.dart';
import '../../../models/series.dart';
import '../announcements_repository.dart';
import '../books_repository.dart';
import '../centres_repository.dart';
import '../events_repository.dart';
import '../live_repository.dart';
import '../messages_repository.dart';
import '../posts_repository.dart';
import '../testimony_repository.dart';
import 'mock_data_seed.dart';

class MockMessagesRepository implements MessagesRepository {
  @override
  Future<Message> getLatestMessage() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return MockDataSeed.messagesList.first;
  }

  @override
  Future<List<Series>> getRecentSeries() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return MockDataSeed.seriesList;
  }

  @override
  Future<List<Series>> getAllSeries() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return MockDataSeed.seriesList;
  }

  @override
  Future<Series?> getSeriesById(String seriesId) async {
    await Future.delayed(const Duration(milliseconds: 100));
    try {
      return MockDataSeed.seriesList.firstWhere((s) => s.id == seriesId);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Message>> getMessagesForSeries(String seriesId) async {
    await Future.delayed(const Duration(milliseconds: 150));
    return MockDataSeed.messagesList.where((m) => m.seriesId == seriesId).toList();
  }

  @override
  Future<List<Message>> getMessages({
    String? category,
    String? seriesId,
    int? year,
    String? speaker,
  }) async {
    await Future.delayed(const Duration(milliseconds: 150));
    var result = List<Message>.from(MockDataSeed.messagesList);
    if (seriesId != null) {
      result = result.where((m) => m.seriesId == seriesId).toList();
    }
    if (speaker != null) {
      result = result.where((m) => m.speaker.toLowerCase().contains(speaker.toLowerCase())).toList();
    }
    return result;
  }

  @override
  Future<List<Message>> searchMessages(String query) async {
    await Future.delayed(const Duration(milliseconds: 200));
    if (query.trim().isEmpty) return [];
    final lower = query.toLowerCase();
    return MockDataSeed.messagesList.where((m) {
      return m.title.toLowerCase().contains(lower) ||
          m.speaker.toLowerCase().contains(lower) ||
          m.scriptureRef.toLowerCase().contains(lower);
    }).toList();
  }
}

class MockPostsRepository implements PostsRepository {
  @override
  Future<Post> getLatestPost() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return MockDataSeed.blogPosts.first;
  }

  @override
  Future<List<Post>> getPosts({int page = 1, int perPage = 10, String? category}) async {
    await Future.delayed(const Duration(milliseconds: 150));
    if (category != null && category.isNotEmpty) {
      return MockDataSeed.blogPosts.where((p) => p.categories.contains(category)).toList();
    }
    return MockDataSeed.blogPosts;
  }

  @override
  Future<Post?> getPostById(String id) async {
    await Future.delayed(const Duration(milliseconds: 100));
    try {
      return MockDataSeed.blogPosts.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }
}

class MockBooksRepository implements BooksRepository {
  @override
  Future<List<Book>> getBooks() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return MockDataSeed.booksList;
  }

  @override
  Future<Book?> getBookById(String id) async {
    await Future.delayed(const Duration(milliseconds: 100));
    try {
      return MockDataSeed.booksList.firstWhere((b) => b.id == id);
    } catch (_) {
      return null;
    }
  }
}

class MockCentresRepository implements CentresRepository {
  @override
  Future<List<Centre>> getCentres() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return MockDataSeed.centresList;
  }

  @override
  Future<Centre?> getCentreById(String id) async {
    await Future.delayed(const Duration(milliseconds: 100));
    try {
      return MockDataSeed.centresList.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Centre>> searchCentres(String query) async {
    await Future.delayed(const Duration(milliseconds: 150));
    if (query.trim().isEmpty) return MockDataSeed.centresList;
    final lower = query.toLowerCase();
    return MockDataSeed.centresList.where((c) {
      return c.name.toLowerCase().contains(lower) ||
          c.city.toLowerCase().contains(lower) ||
          c.address.toLowerCase().contains(lower);
    }).toList();
  }
}

class MockEventsRepository implements EventsRepository {
  @override
  Future<List<Event>> getEvents() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return MockDataSeed.eventsList;
  }

  @override
  Future<Event?> getCampMeetingEvent() async {
    await Future.delayed(const Duration(milliseconds: 100));
    try {
      return MockDataSeed.eventsList.firstWhere((e) => e.isCampMeeting);
    } catch (_) {
      return null;
    }
  }
}

class MockAnnouncementsRepository implements AnnouncementsRepository {
  @override
  Future<List<Announcement>> getActiveAnnouncements() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return MockDataSeed.announcementsList;
  }
}

class MockLiveRepository implements LiveRepository {
  @override
  Future<LiveStatus> getLiveStatus() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return MockDataSeed.liveStatus;
  }
}

class MockTestimonyRepository implements TestimonyRepository {
  @override
  Future<bool> submitTestimony(TestimonySubmission submission) async {
    await Future.delayed(const Duration(milliseconds: 400));
    if (submission.testimonyText.trim().isEmpty) {
      throw Exception('Testimony text cannot be empty');
    }
    return true;
  }
}

