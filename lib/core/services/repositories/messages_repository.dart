import '../../models/message.dart';
import '../../models/series.dart';

export '../audio/audio_playability.dart';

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

  /// Whether [message] has an available, playable audio source right now.
  bool isAudioPlayable(Message message);
}

