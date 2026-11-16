import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../../constants/external_links.dart';
import '../../models/announcement.dart';
import '../../models/book.dart';
import '../../models/centre.dart';
import '../../models/event.dart';
import '../../models/live_status.dart';
import '../../models/message.dart';
import '../../models/post.dart';
import '../../models/series.dart';
import '../repositories/youtube_messages_repository.dart';

/// Signature for intercepting share dispatches in unit/widget tests.
typedef ShareDispatchHandler = Future<void> Function(
  String text, {
  String? subject,
  Rect? sharePositionOrigin,
});

/// Centralized sharing service that builds consistent, preview-friendly
/// share payloads (including YouTube video/playlist links, Google Maps links,
/// bookstore URLs, blog articles, devotionals, and event links) and dispatches
/// them safely across Android, iOS, and iPadOS.
abstract class AppShare {
  /// Optional override used by tests to inspect share payloads without hitting
  /// the platform share sheet channel.
  @visibleForTesting
  static ShareDispatchHandler? testShareOverride;

  /// Formats a [Message] for sharing, prioritizing its YouTube video link.
  static String buildMessageShareText(Message message) {
    final buf = StringBuffer();
    if (message.speaker.trim().isNotEmpty) {
      buf.writeln('"${message.title}" — ${message.speaker.trim()}');
    } else {
      buf.writeln('"${message.title}"');
    }
    if (message.hasDisplayableScripture) {
      buf.writeln(
        'Scripture: ${message.scriptureRef.trim()} ${message.scriptureTranslation.trim()}'.trim(),
      );
    }

    final ytUrl = message.youtubeWatchUrl;
    if (ytUrl.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('Watch on YouTube:')
        ..writeln(ytUrl);
    } else {
      buf
        ..writeln()
        ..writeln('Listen:')
        ..writeln(message.shareUrl);
    }

    buf
      ..writeln()
      ..write('Heritage of Faith Church');
    return buf.toString().trim();
  }

  /// Formats a [Series] for sharing with its YouTube playlist URL.
  static String buildSeriesShareText(Series series) {
    final playlistUrl = YouTubeMessagesRepository.playlistUrlForSeries(series.id);
    final buf = StringBuffer()
      ..writeln('${series.title} (${series.year} • ${series.messageCount} Parts)');
    if (series.description.trim().isNotEmpty) {
      buf.writeln(series.description.trim());
    }
    buf
      ..writeln()
      ..writeln('Watch series on YouTube:')
      ..writeln(playlistUrl)
      ..writeln()
      ..write('Heritage of Faith Church');
    return buf.toString().trim();
  }

  /// Formats a [LiveStatus] broadcast for sharing with its live YouTube link.
  static String buildLiveShareText(LiveStatus status) {
    final buf = StringBuffer();
    final title = status.streamTitle.trim().isNotEmpty
        ? status.streamTitle.trim()
        : 'Heritage of Faith Church — Live Service';
    buf.writeln(title);

    if (status.streamDescription.trim().isNotEmpty) {
      buf.writeln(status.streamDescription.trim());
    } else if (!status.isLive) {
      buf.writeln(
        'Broadcasts live every Sunday at 9:00 AM (WAT) and Wednesday at 6:00 PM (WAT).',
      );
    }

    buf
      ..writeln()
      ..writeln(status.isLive ? 'Watch Live on YouTube:' : 'Watch on YouTube:')
      ..writeln(status.shareUrl);

    if (status.audioStreamUrl != null && status.audioStreamUrl!.trim().isNotEmpty) {
      buf
        ..writeln()
        ..writeln('Live Audio Stream:')
        ..writeln(status.audioStreamUrl!.trim());
    }

    buf
      ..writeln()
      ..write('Heritage of Faith Church');
    return buf.toString().trim();
  }

  /// Formats a [Centre] with address, contacts, service times, and Google Maps link.
  static String buildCentreShareText(Centre centre) {
    final scheduleSummary = centre.serviceSchedules
        .map((s) => '• ${s.dayOfWeek} ${s.timeText}: ${s.title}')
        .join('\n');
    final phones = centre.allPhones.join(', ');

    final buf = StringBuffer()
      ..writeln('${centre.name} (${centre.typeLabel})')
      ..writeln('${centre.address}, ${centre.locationSubtitle}');

    if (centre.directionsNote.trim().isNotEmpty) {
      buf
        ..writeln()
        ..writeln('Directions: ${centre.directionsNote.trim()}');
    }
    if (centre.contactPerson.trim().isNotEmpty) {
      buf.writeln('Contact: ${centre.contactPerson.trim()}');
    }
    if (phones.isNotEmpty) {
      buf.writeln('Phone: $phones');
    }
    if (centre.email.trim().isNotEmpty) {
      buf.writeln('Email: ${centre.email.trim()}');
    }
    if (scheduleSummary.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('Service Times:')
        ..writeln(scheduleSummary);
    }

    buf
      ..writeln()
      ..writeln('Open in Google Maps:')
      ..writeln(centre.googleMapsDirectionsUrl)
      ..writeln()
      ..write('Heritage of Faith Church');
    return buf.toString().trim();
  }

  /// Formats an [Event] for sharing with dates, venue, and registration link.
  static String buildEventShareText(Event event) {
    final startStr = DateFormat('MMMM d, yyyy').format(event.startDate);
    final endStr = DateFormat('MMMM d, yyyy').format(event.endDate);
    final regUrl = event.registrationUrl.trim().isNotEmpty
        ? event.registrationUrl.trim()
        : ExternalLinks.website;

    final buf = StringBuffer()
      ..writeln(event.title);
    if (event.subtitle.trim().isNotEmpty) {
      buf.writeln(event.subtitle.trim());
    }
    buf
      ..writeln()
      ..writeln('Date: $startStr – $endStr')
      ..writeln('Venue: ${event.venue}')
      ..writeln()
      ..writeln('Register:')
      ..writeln(regUrl)
      ..writeln()
      ..write('Heritage of Faith Church');
    return buf.toString().trim();
  }

  /// Formats a [Book] for sharing with its official bookstore link.
  static String buildBookShareText(Book book) {
    final url = book.storeUrl.trim().isNotEmpty
        ? book.storeUrl.trim()
        : ExternalLinks.bookstore;
    return 'Discover "${book.title}" by ${book.author}:\n$url\n\nHeritage of Faith Church';
  }

  /// Formats a blog [Post] for sharing with its direct website URL.
  static String buildArticleShareText(Post post) {
    final url = post.slug.trim().isNotEmpty
        ? 'https://hofng.org/${post.slug.trim()}/'
        : ExternalLinks.blog;
    return 'Read "${post.title}" by ${post.author} on the Heritage of Faith Church Blog:\n$url';
  }

  /// Formats a devotional [Announcement] with scripture, prayer, and Telegram URL.
  static String buildDevotionalShareText(Announcement devotional) {
    final buf = StringBuffer()..writeln(devotional.title);
    if (devotional.scriptureRef != null &&
        devotional.scriptureRef!.trim().isNotEmpty) {
      buf.writeln(devotional.scriptureRef!.trim());
    }
    if (devotional.scriptureText != null &&
        devotional.scriptureText!.trim().isNotEmpty) {
      buf.writeln(devotional.scriptureText!.trim());
    }
    final text = (devotional.fullText ?? devotional.body).trim();
    if (text.isNotEmpty) {
      buf
        ..writeln()
        ..writeln(text);
    }
    if (devotional.prayer != null && devotional.prayer!.trim().isNotEmpty) {
      buf
        ..writeln()
        ..writeln('PRAYER')
        ..writeln(devotional.prayer!.trim());
    }
    final link = (devotional.sourceUrl ?? devotional.actionUrl ?? '').trim();
    buf
      ..writeln()
      ..write(link.isNotEmpty ? link : ExternalLinks.telegram);
    return buf.toString().trim();
  }

  /// Formats a church spotlight [Announcement] for sharing with the right link.
  static String buildAnnouncementShareText(Announcement announcement) {
    if (announcement.hasDevotionalContent ||
        announcement.actionType == AnnouncementActionType.devotional) {
      return buildDevotionalShareText(announcement);
    }

    final buf = StringBuffer()
      ..writeln(announcement.title)
      ..writeln(announcement.body.trim());

    String link = '';
    if (announcement.actionType == AnnouncementActionType.series &&
        announcement.resolvedTarget != null) {
      link = YouTubeMessagesRepository.playlistUrlForSeries(
        announcement.resolvedTarget!,
      );
    } else if (announcement.actionType == AnnouncementActionType.liveService) {
      link = ExternalLinks.youtube;
    } else if (announcement.sourceUrl != null &&
        announcement.sourceUrl!.trim().isNotEmpty) {
      link = announcement.sourceUrl!.trim();
    } else if (announcement.actionUrl != null &&
        announcement.actionUrl!.trim().isNotEmpty) {
      link = announcement.actionUrl!.trim();
    } else {
      link = ExternalLinks.website;
    }

    buf
      ..writeln()
      ..writeln(link)
      ..writeln()
      ..write('Heritage of Faith Church');
    return buf.toString().trim();
  }

  /// Formats a message scripture focus quote and includes its YouTube link if present.
  static String buildScriptureShareText(Message message, String verseText) {
    final fullRef =
        '${message.scriptureRef.trim()} ${message.scriptureTranslation.trim()}'
            .trim();
    final buf = StringBuffer()..writeln('“$verseText” — $fullRef');
    if (message.youtubeWatchUrl.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('From "${message.title}":')
        ..writeln(message.youtubeWatchUrl);
    }
    buf
      ..writeln()
      ..write('Heritage of Faith app');
    return buf.toString().trim();
  }

  /// Formats general Heritage of Faith Church channel & website links.
  static String buildChurchShareText() {
    return '''
Heritage of Faith Church — Raising Stronger Believers, Families, Local Churches

Watch Sermons on YouTube:
${ExternalLinks.youtube}

Website:
${ExternalLinks.website}
'''
        .trim();
  }

  static Future<void> shareMessage(BuildContext? context, Message message) {
    return shareText(
      context,
      buildMessageShareText(message),
      subject: message.title,
    );
  }

  static Future<void> shareSeries(BuildContext? context, Series series) {
    return shareText(
      context,
      buildSeriesShareText(series),
      subject: series.title,
    );
  }

  static Future<void> shareLiveStatus(
    BuildContext? context,
    LiveStatus status,
  ) {
    return shareText(
      context,
      buildLiveShareText(status),
      subject: status.streamTitle.isNotEmpty
          ? status.streamTitle
          : 'Heritage of Faith Church Live',
    );
  }

  static Future<void> shareCentre(BuildContext? context, Centre centre) {
    return shareText(
      context,
      buildCentreShareText(centre),
      subject: centre.name,
    );
  }

  static Future<void> shareEvent(BuildContext? context, Event event) {
    return shareText(
      context,
      buildEventShareText(event),
      subject: event.title,
    );
  }

  static Future<void> shareBook(BuildContext? context, Book book) {
    return shareText(
      context,
      buildBookShareText(book),
      subject: book.title,
    );
  }

  static Future<void> shareArticle(BuildContext? context, Post post) {
    return shareText(
      context,
      buildArticleShareText(post),
      subject: post.title,
    );
  }

  static Future<void> shareDevotional(
    BuildContext? context,
    Announcement devotional,
  ) {
    return shareText(
      context,
      buildDevotionalShareText(devotional),
      subject: devotional.title,
    );
  }

  static Future<void> shareAnnouncement(
    BuildContext? context,
    Announcement announcement,
  ) {
    return shareText(
      context,
      buildAnnouncementShareText(announcement),
      subject: announcement.title,
    );
  }

  static Future<void> shareScripture(
    BuildContext? context,
    Message message,
    String verseText,
  ) {
    return shareText(
      context,
      buildScriptureShareText(message, verseText),
      subject:
          '${message.scriptureRef} ${message.scriptureTranslation}'.trim(),
    );
  }

  static Future<void> shareChurch(BuildContext? context) {
    return shareText(
      context,
      buildChurchShareText(),
      subject: 'Heritage of Faith Church',
    );
  }

  /// Dispatches the OS share sheet with a valid iPad popover anchor, falling
  /// back to copying to clipboard if native sharing fails.
  static Future<void> shareText(
    BuildContext? context,
    String text, {
    String? subject,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final origin = _resolveOrigin(context);
    try {
      if (testShareOverride != null) {
        await testShareOverride!(
          trimmed,
          subject: subject,
          sharePositionOrigin: origin,
        );
        return;
      }
      await Share.share(
        trimmed,
        subject: subject,
        sharePositionOrigin: origin,
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: trimmed));
      if (context != null && context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Share link copied to clipboard.'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  static Rect? _resolveOrigin(BuildContext? context) {
    if (context == null) return null;
    try {
      final renderObject = context.findRenderObject();
      if (renderObject is RenderBox &&
          renderObject.hasSize &&
          renderObject.size.width > 0 &&
          renderObject.size.height > 0) {
        final topLeft = renderObject.localToGlobal(Offset.zero);
        return topLeft & renderObject.size;
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
