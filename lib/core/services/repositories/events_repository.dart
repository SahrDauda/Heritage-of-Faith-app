import '../../models/event.dart';

abstract class EventsRepository {
  Future<List<Event>> getEvents();
  Future<Event?> getCampMeetingEvent();
}

