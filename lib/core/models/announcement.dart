enum AnnouncementIcon {
  calendar,
  radio,
  headphones,
  video,
  book,
  heart,
  mapPin,
  megaphone,
}

enum AnnouncementActionType {
  externalUrl,
  liveService,
  series,
  messages,
  connect,
  read,
  give,
  testimony,
  devotional,
  none,
}

enum AnnouncementTone {
  brand,
  warm,
  neutral,
}

/// Flexible church spotlight/announcement item supporting remote JSON feeds,
/// Telegram devotionals, active time windows, dismissal, styling tones, and
/// in-app or external CTAs.
class Announcement {
  final String id;
  final String title;
  final String body;
  final String? eyebrow;
  final AnnouncementIcon icon;
  final String? actionLabel;
  final AnnouncementActionType actionType;
  final String? actionUrl;
  final String? actionTarget;
  final String? scriptureRef;
  final String? scriptureText;
  final String? fullText;
  final String? prayer;
  final String? footerNote;
  final String? imageUrl;
  final String? sourceUrl;
  final AnnouncementTone tone;
  final bool isCampMeeting;
  final bool dismissible;
  final int priority;
  final DateTime date;
  final DateTime? startsAt;
  final DateTime? expiresAt;

  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    this.eyebrow,
    this.icon = AnnouncementIcon.calendar,
    this.actionLabel,
    this.actionType = AnnouncementActionType.externalUrl,
    this.actionUrl,
    this.actionTarget,
    this.scriptureRef,
    this.scriptureText,
    this.fullText,
    this.prayer,
    this.footerNote,
    this.imageUrl,
    this.sourceUrl,
    this.tone = AnnouncementTone.brand,
    this.isCampMeeting = false,
    this.dismissible = false,
    this.priority = 0,
    required this.date,
    this.startsAt,
    this.expiresAt,
  });

  /// Target string for both in-app routes (e.g. series ID) and external URLs.
  String? get resolvedTarget =>
      (actionTarget != null && actionTarget!.trim().isNotEmpty)
          ? actionTarget!.trim()
          : (actionUrl != null && actionUrl!.trim().isNotEmpty
              ? actionUrl!.trim()
              : null);

  /// Whether this item carries expandable devotional content (text or image).
  bool get hasDevotionalContent =>
      (fullText != null && fullText!.trim().isNotEmpty) ||
      (imageUrl != null && imageUrl!.trim().isNotEmpty);

  /// Whether this announcement is currently within its scheduled window.
  bool isActiveAt(DateTime now) {
    if (startsAt != null && now.isBefore(startsAt!)) {
      return false;
    }
    if (expiresAt != null && !now.isBefore(expiresAt!)) {
      return false;
    }
    return true;
  }

  /// Parses an announcement from camelCase or snake_case JSON.
  factory Announcement.fromJson(Map<String, dynamic> json) {
    String? pickString(List<String> keys) {
      for (final key in keys) {
        final raw = json[key];
        if (raw is String && raw.trim().isNotEmpty) {
          return raw.trim();
        }
      }
      return null;
    }

    bool? pickBool(List<String> keys) {
      for (final key in keys) {
        final raw = json[key];
        if (raw is bool) return raw;
        if (raw is String) {
          final lower = raw.trim().toLowerCase();
          if (lower == 'true' || lower == '1') return true;
          if (lower == 'false' || lower == '0') return false;
        }
      }
      return null;
    }

    int? pickInt(List<String> keys) {
      for (final key in keys) {
        final raw = json[key];
        if (raw is int) return raw;
        if (raw is num) return raw.round();
        if (raw is String) {
          final parsed = int.tryParse(raw.trim());
          if (parsed != null) return parsed;
        }
      }
      return null;
    }

    DateTime? pickDate(List<String> keys) {
      final raw = pickString(keys);
      if (raw == null) return null;
      return DateTime.tryParse(raw);
    }

    final rawActionUrl = pickString(['actionUrl', 'action_url', 'url']);
    final rawActionTarget = pickString(['actionTarget', 'action_target', 'target']);
    final rawActionLabel = pickString(['actionLabel', 'action_label']);
    final rawFullText = pickString(['fullText', 'full_text', 'devotional_text']);
    final rawImageUrl = pickString(['imageUrl', 'image_url', 'poster_url']);
    final rawType = pickString(['actionType', 'action_type']);
    final parsedType = _parseActionType(
      rawType,
      hasUrl: rawActionUrl != null,
      hasLabel: rawActionLabel != null,
      hasDevotional: rawFullText != null || rawImageUrl != null,
    );

    final isCamp = pickBool(['isCampMeeting', 'is_camp_meeting']) ?? false;
    final parsedIcon = _parseIcon(
      pickString(['icon']),
      fallbackAction: parsedType,
      isCampMeeting: isCamp,
    );

    return Announcement(
      id: pickString(['id']) ?? '',
      title: pickString(['title']) ?? '',
      body: pickString(['body', 'summary', 'excerpt', 'message', 'description']) ?? '',
      eyebrow: pickString(['eyebrow', 'category', 'tag']),
      icon: parsedIcon,
      actionLabel: rawActionLabel,
      actionType: parsedType,
      actionUrl: rawActionUrl,
      actionTarget: rawActionTarget,
      scriptureRef: pickString(['scriptureRef', 'scripture_ref']),
      scriptureText: pickString(['scriptureText', 'scripture_text']),
      fullText: rawFullText,
      prayer: pickString(['prayer']),
      footerNote: pickString(['footerNote', 'footer_note']),
      imageUrl: rawImageUrl,
      sourceUrl: pickString(['sourceUrl', 'source_url', 'telegramUrl', 'telegram_url']),
      tone: _parseTone(pickString(['tone', 'style'])),
      isCampMeeting: isCamp,
      dismissible: pickBool(['dismissible']) ?? false,
      priority: pickInt(['priority']) ?? 0,
      date: pickDate(['date', 'published_at', 'created_at']) ?? DateTime.now(),
      startsAt: pickDate(['startsAt', 'starts_at']),
      expiresAt: pickDate(['expiresAt', 'expires_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'body': body,
      if (eyebrow != null) 'eyebrow': eyebrow,
      'icon': icon.name,
      if (actionLabel != null) 'actionLabel': actionLabel,
      'actionType': actionType.name,
      if (actionUrl != null) 'actionUrl': actionUrl,
      if (actionTarget != null) 'actionTarget': actionTarget,
      if (scriptureRef != null) 'scriptureRef': scriptureRef,
      if (scriptureText != null) 'scriptureText': scriptureText,
      if (fullText != null) 'fullText': fullText,
      if (prayer != null) 'prayer': prayer,
      if (footerNote != null) 'footerNote': footerNote,
      if (imageUrl != null) 'imageUrl': imageUrl,
      if (sourceUrl != null) 'sourceUrl': sourceUrl,
      'tone': tone.name,
      'isCampMeeting': isCampMeeting,
      'dismissible': dismissible,
      'priority': priority,
      'date': date.toIso8601String(),
      if (startsAt != null) 'startsAt': startsAt!.toIso8601String(),
      if (expiresAt != null) 'expiresAt': expiresAt!.toIso8601String(),
    };
  }

  static String _normalizeToken(String raw) =>
      raw.trim().toLowerCase().replaceAll(RegExp(r'[-_\s]'), '');

  static AnnouncementIcon _parseIcon(
    String? raw, {
    required AnnouncementActionType fallbackAction,
    required bool isCampMeeting,
  }) {
    if (raw != null) {
      switch (_normalizeToken(raw)) {
        case 'radio':
        case 'live':
          return AnnouncementIcon.radio;
        case 'headphones':
        case 'audio':
          return AnnouncementIcon.headphones;
        case 'video':
        case 'tv':
          return AnnouncementIcon.video;
        case 'book':
        case 'bible':
        case 'scripture':
        case 'devotional':
          return AnnouncementIcon.book;
        case 'heart':
        case 'testimony':
        case 'give':
          return AnnouncementIcon.heart;
        case 'mappin':
        case 'location':
        case 'centre':
        case 'center':
          return AnnouncementIcon.mapPin;
        case 'megaphone':
        case 'notice':
        case 'update':
          return AnnouncementIcon.megaphone;
        case 'calendar':
        case 'event':
          return AnnouncementIcon.calendar;
      }
    }
    if (isCampMeeting) return AnnouncementIcon.calendar;
    switch (fallbackAction) {
      case AnnouncementActionType.liveService:
        return AnnouncementIcon.radio;
      case AnnouncementActionType.series:
      case AnnouncementActionType.messages:
        return AnnouncementIcon.headphones;
      case AnnouncementActionType.read:
      case AnnouncementActionType.devotional:
        return AnnouncementIcon.book;
      case AnnouncementActionType.connect:
        return AnnouncementIcon.mapPin;
      case AnnouncementActionType.give:
      case AnnouncementActionType.testimony:
        return AnnouncementIcon.heart;
      case AnnouncementActionType.externalUrl:
        return AnnouncementIcon.megaphone;
      case AnnouncementActionType.none:
        return AnnouncementIcon.calendar;
    }
  }

  static AnnouncementActionType _parseActionType(
    String? raw, {
    required bool hasUrl,
    required bool hasLabel,
    required bool hasDevotional,
  }) {
    if (raw != null) {
      switch (_normalizeToken(raw)) {
        case 'externalurl':
        case 'external':
        case 'url':
        case 'link':
          return AnnouncementActionType.externalUrl;
        case 'liveservice':
        case 'live':
          return AnnouncementActionType.liveService;
        case 'series':
          return AnnouncementActionType.series;
        case 'messages':
        case 'sermons':
          return AnnouncementActionType.messages;
        case 'connect':
        case 'centres':
        case 'events':
          return AnnouncementActionType.connect;
        case 'read':
        case 'blog':
        case 'books':
          return AnnouncementActionType.read;
        case 'give':
        case 'giving':
          return AnnouncementActionType.give;
        case 'testimony':
        case 'testimonies':
          return AnnouncementActionType.testimony;
        case 'devotional':
        case 'devotionals':
          return AnnouncementActionType.devotional;
        case 'none':
          return AnnouncementActionType.none;
      }
    }
    if (hasDevotional) return AnnouncementActionType.devotional;
    if (hasUrl) return AnnouncementActionType.externalUrl;
    if (!hasLabel) return AnnouncementActionType.none;
    return AnnouncementActionType.externalUrl;
  }

  static AnnouncementTone _parseTone(String? raw) {
    if (raw == null) return AnnouncementTone.brand;
    switch (_normalizeToken(raw)) {
      case 'warm':
      case 'amber':
      case 'accent':
        return AnnouncementTone.warm;
      case 'neutral':
      case 'surface':
        return AnnouncementTone.neutral;
      case 'brand':
      default:
        return AnnouncementTone.brand;
    }
  }
}
