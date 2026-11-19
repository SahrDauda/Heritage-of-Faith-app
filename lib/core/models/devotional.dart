import 'package:flutter/foundation.dart';
import '../../core/constants/external_links.dart';
import 'announcement.dart';

/// Visual template layout for a daily devotional, matching HOF Telegram editions.
enum DevotionalTemplateStyle {
  /// Standard sanctuary banner header, matte stone body, and plum church footer.
  regular,

  /// 40 Days of Transformation campaign layout with campaign badge and royal-blue bar.
  fortyDot,
}

/// Scripture reference and verse text displayed at the top of a devotional.
@immutable
class DevotionalPassage {
  final String reference;
  final String text;

  const DevotionalPassage({
    required this.reference,
    this.text = '',
  });
}

/// Domain model for Heritage of Faith daily devotionals (both Regular Daily Word
/// and 40 Days of Transformation seasonal editions).
@immutable
class Devotional {
  final String id;
  final String title;
  final DateTime date;
  final DevotionalTemplateStyle templateStyle;
  final String? seriesLabel;
  final int? dayNumber;
  final List<DevotionalPassage> passages;
  final List<String> paragraphs;
  final String prayer;
  final String? prayerReference;
  final String? footerNote;
  final String sourceUrl;

  const Devotional({
    required this.id,
    required this.title,
    required this.date,
    required this.templateStyle,
    this.seriesLabel,
    this.dayNumber,
    this.passages = const [],
    this.paragraphs = const [],
    this.prayer = '',
    this.prayerReference,
    this.footerNote,
    this.sourceUrl = ExternalLinks.telegram,
  });

  bool get isFortyDot => templateStyle == DevotionalTemplateStyle.fortyDot;

  String get eyebrowLabel {
    if (isFortyDot) {
      return dayNumber != null
          ? '40 DOT • DAY $dayNumber'
          : '40 DAYS OF TRANSFORMATION';
    }
    return seriesLabel?.trim().isNotEmpty == true
        ? seriesLabel!.trim().toUpperCase()
        : 'DAILY DEVOTIONAL';
  }

  /// Uppercase reference summary rendered on the Regular sanctuary banner.
  String get headerScriptureSummary {
    return passages
        .map((p) => p.reference.replaceAll(RegExp(r'\s*\([^)]*\)$'), '').trim().toUpperCase())
        .where((r) => r.isNotEmpty)
        .join(', ');
  }

  /// Builds a rich preview snippet for cards & search results.
  String get previewSnippet {
    if (paragraphs.isNotEmpty) return paragraphs.first;
    if (passages.isNotEmpty && passages.first.text.isNotEmpty) {
      return passages.first.text;
    }
    return prayer;
  }

  /// Bridges back to [Announcement] so [AppShare.shareDevotional] formats
  /// every devotional consistently without duplicating share text builders.
  Announcement toAnnouncement() {
    final fullText = paragraphs.join('\n\n');
    final combinedPrayer = [
      prayer.trim(),
      if (prayerReference != null && prayerReference!.trim().isNotEmpty)
        '(${prayerReference!.trim()})',
    ].where((s) => s.isNotEmpty).join(' ');

    return Announcement(
      id: id,
      eyebrow: eyebrowLabel,
      title: title,
      body: previewSnippet,
      scriptureRef:
          passages.map((p) => p.reference).where((r) => r.isNotEmpty).join(' • '),
      scriptureText:
          passages.map((p) => p.text).where((t) => t.isNotEmpty).join('\n'),
      fullText: fullText,
      prayer: combinedPrayer.isNotEmpty ? combinedPrayer : null,
      footerNote: footerNote,
      sourceUrl: sourceUrl,
      actionType: AnnouncementActionType.devotional,
      actionLabel: 'Read Devotional',
      date: date,
    );
  }

  /// Converts a remote/spotlight [Announcement] into a typed [Devotional].
  factory Devotional.fromAnnouncement(Announcement ann) {
    final probe = [
      ann.id,
      ann.eyebrow ?? '',
      ann.title,
      ann.footerNote ?? '',
    ].join(' ').toLowerCase();

    final is40Dot = probe.contains('40 dot') ||
        probe.contains('40dot') ||
        probe.contains('40 days of transformation');

    final dayMatch = RegExp(
      r'day[_\s-]*(\d+)',
      caseSensitive: false,
    ).firstMatch('${ann.eyebrow ?? ''} ${ann.id}');
    final parsedDay =
        dayMatch != null ? int.tryParse(dayMatch.group(1)!) : null;

    final rawText =
        (ann.fullText != null && ann.fullText!.trim().isNotEmpty)
            ? ann.fullText!.trim()
            : ann.body.trim();
    final splitParagraphs = rawText
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    final passages = <DevotionalPassage>[];
    if ((ann.scriptureRef != null && ann.scriptureRef!.trim().isNotEmpty) ||
        (ann.scriptureText != null && ann.scriptureText!.trim().isNotEmpty)) {
      passages.add(
        DevotionalPassage(
          reference: (ann.scriptureRef ?? '').trim(),
          text: (ann.scriptureText ?? '').trim(),
        ),
      );
    }

    return Devotional(
      id: ann.id,
      title: ann.title,
      date: ann.date,
      templateStyle: is40Dot
          ? DevotionalTemplateStyle.fortyDot
          : DevotionalTemplateStyle.regular,
      seriesLabel: is40Dot ? '40 DAYS OF TRANSFORMATION' : ann.eyebrow,
      dayNumber: parsedDay,
      passages: passages,
      paragraphs: splitParagraphs,
      prayer: (ann.prayer ?? '').trim(),
      footerNote: ann.footerNote,
      sourceUrl:
          (ann.sourceUrl ?? ann.actionUrl ?? ExternalLinks.telegram).trim(),
    );
  }
}
