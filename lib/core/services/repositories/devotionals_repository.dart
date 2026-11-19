import '../../models/announcement.dart';
import '../../models/devotional.dart';
import 'announcements_repository.dart';
import 'devotionals_seed.dart';

/// Repository supplying daily devotionals by merging live devotional spotlights
/// from [AnnouncementsRepository] with the offline [DevotionalsSeed] archive.
class DevotionalsRepository {
  final AnnouncementsRepository? announcementsRepository;

  const DevotionalsRepository({this.announcementsRepository});

  Future<List<Devotional>> getDevotionals() async {
    final byId = <String, Devotional>{};

    if (announcementsRepository != null) {
      try {
        final announcements =
            await announcementsRepository!.getActiveAnnouncements();
        for (final ann in announcements) {
          if (ann.actionType == AnnouncementActionType.devotional ||
              ann.hasDevotionalContent) {
            final devotional = Devotional.fromAnnouncement(ann);
            byId[devotional.id] = devotional;
          }
        }
      } catch (_) {
        // Offline / remote error falls back cleanly to verified offline seed.
      }
    }

    for (final seeded in DevotionalsSeed.items) {
      byId.putIfAbsent(seeded.id, () => seeded);
    }

    final result = byId.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return result;
  }

  /// Resolves the best matching archive slice around a single devotional
  /// (useful when opening a devotional from a Home card or notification).
  Future<List<Devotional>> getArchiveIncluding(Devotional primary) async {
    final items = await getDevotionals();
    final idx = items.indexWhere((d) => d.id == primary.id);
    if (idx >= 0) return items;
    final merged = [primary, ...items]
      ..sort((a, b) => b.date.compareTo(a.date));
    return merged;
  }
}
