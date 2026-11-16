import '../../models/message.dart';
import '../../models/series.dart';

abstract class MessagesRepository {
  Future<Message> getLatestMessage();
  Future<List<Series>> getRecentSeries();
  Future<List<Series>> getAllSeries();
  Future<Series?> getSeriesById(String seriesId);
  Future<List<Message>> getMessagesForSeries(String seriesId);
  Future<List<Message>> getMessages({
    String? category, // 'sunday' or 'wednesday'
    String? seriesId,
    int? year,
    String? speaker,
  });
  Future<List<Message>> searchMessages(String query);
}

