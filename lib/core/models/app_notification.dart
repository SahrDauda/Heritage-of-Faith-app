enum AppNotificationType {
  serviceReminder,
  liveNow,
  newMessage,
  devotional,
  blogPost,
}

class ScheduledReminder {
  final int id;
  final String key;
  final String title;
  final String body;
  final DateTime triggerAtUtc;
  final String actionType;
  final String? actionTarget;

  const ScheduledReminder({
    required this.id,
    required this.key,
    required this.title,
    required this.body,
    required this.triggerAtUtc,
    required this.actionType,
    this.actionTarget,
  });

  Map<String, dynamic> toChannelMap() => {
        'id': id,
        'title': title,
        'body': body,
        'triggerAtMillis': triggerAtUtc.millisecondsSinceEpoch,
        'payload': '$actionType:${actionTarget ?? ''}',
      };
}

class AppNotification {
  final String id;
  final AppNotificationType type;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool isRead;
  final String actionType;
  final String? actionTarget;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.isRead = false,
    this.actionType = 'none',
    this.actionTarget,
  });

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      type: type,
      title: title,
      body: body,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
      actionType: actionType,
      actionTarget: actionTarget,
    );
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'newMessage';
    final parsedType = AppNotificationType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => AppNotificationType.newMessage,
    );
    return AppNotification(
      id: json['id'] as String? ?? '',
      type: parsedType,
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      createdAt: json['createdAt'] is String
          ? (DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now())
          : DateTime.now(),
      isRead: json['isRead'] as bool? ?? false,
      actionType: json['actionType'] as String? ?? 'none',
      actionTarget: json['actionTarget'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'body': body,
        'createdAt': createdAt.toIso8601String(),
        'isRead': isRead,
        'actionType': actionType,
        if (actionTarget != null) 'actionTarget': actionTarget,
      };
}
