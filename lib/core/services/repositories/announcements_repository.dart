import '../../models/announcement.dart';

abstract class AnnouncementsRepository {
  Future<List<Announcement>> getActiveAnnouncements();
}

