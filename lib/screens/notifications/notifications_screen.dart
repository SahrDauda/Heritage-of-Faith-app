import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/app_notification.dart';
import '../../core/services/notifications/hof_notification_service.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/notifications/notification_permission_card.dart';
import 'notification_settings_screen.dart';

/// Full-screen notifications inbox displaying verified live alerts,
/// new messages, church updates, and scheduled 30-minute reminders.
class NotificationsScreen extends StatefulWidget {
  final HofNotificationService notificationService;
  final LocalStorage? storage;
  final ValueChanged<AppNotification>? onNotificationSelected;

  const NotificationsScreen({
    super.key,
    required this.notificationService,
    this.storage,
    this.onNotificationSelected,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _unreadOnly = false;

  void _openSettings() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => NotificationSettingsScreen(
              storage: widget.storage,
              notificationService: widget.notificationService,
              onNotificationSelected: widget.onNotificationSelected,
            ),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  _NotificationStyle _styleForType(AppNotificationType type, HOFColors colors) {
    switch (type) {
      case AppNotificationType.liveNow:
        return _NotificationStyle(
          icon: LucideIcons.radio,
          label: 'LIVE NOW',
          accent: colors.error,
          iconBg: colors.error.withValues(alpha: 0.12),
        );
      case AppNotificationType.serviceReminder:
        return _NotificationStyle(
          icon: LucideIcons.clock,
          label: '30-MIN REMINDER',
          accent: colors.accentText,
          iconBg: colors.accentFill.withValues(alpha: 0.16),
        );
      case AppNotificationType.newMessage:
        return _NotificationStyle(
          icon: LucideIcons.headphones,
          label: 'NEW MESSAGE',
          accent: colors.brand,
          iconBg: colors.brandTint,
        );
      case AppNotificationType.devotional:
        return _NotificationStyle(
          icon: LucideIcons.bookOpen,
          label: 'CHURCH UPDATE',
          accent: colors.textSecondary,
          iconBg: colors.surfaceAlt,
        );
      case AppNotificationType.blogPost:
        return _NotificationStyle(
          icon: LucideIcons.bookOpen,
          label: 'ARTICLE',
          accent: colors.textSecondary,
          iconBg: colors.surfaceAlt,
        );
    }
  }

  String _dateGroupLabel(DateTime createdAt, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final itemDay = DateTime(createdAt.year, createdAt.month, createdAt.day);
    final diff = today.difference(itemDay).inDays;
    if (diff <= 0) return 'TODAY';
    if (diff == 1) return 'YESTERDAY';
    return 'EARLIER';
  }

  String _formatTimestamp(DateTime createdAt, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final itemDay = DateTime(createdAt.year, createdAt.month, createdAt.day);
    if (today.difference(itemDay).inDays <= 0) {
      return DateFormat('h:mm a').format(createdAt);
    }
    return DateFormat('MMM d · h:mm a').format(createdAt);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final service = widget.notificationService;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(LucideIcons.chevronLeft, color: colors.textPrimary),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: ListenableBuilder(
          listenable: service,
          builder: (context, _) {
            final unread = service.unreadCount;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    'Notifications',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleMedium(
                      color: colors.textPrimary,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                if (unread > 0) ...[
                  const SizedBox(width: AppSpacing.s8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s8,
                      vertical: AppSpacing.s2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.brandTint,
                      borderRadius: AppRadii.borderSm,
                    ),
                    child: Text(
                      '$unread',
                      style: AppTypography.labelSmall(
                        color: colors.brand,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        actions: [
          IconButton(
            icon: Icon(LucideIcons.settings, size: 20, color: colors.textPrimary),
            tooltip: 'Notification Settings',
            onPressed: _openSettings,
          ),
          const SizedBox(width: AppSpacing.s4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: colors.border, height: 1),
        ),
      ),
      body: ListenableBuilder(
        listenable: service,
        builder: (context, _) {
          final all = service.notifications;
          final unreadCount = service.unreadCount;
          final visible =
              _unreadOnly ? all.where((n) => !n.isRead).toList() : all;
          final now = DateTime.now();

          final grouped = <String, List<AppNotification>>{};
          for (final item in visible) {
            final group = _dateGroupLabel(item.createdAt, now);
            grouped.putIfAbsent(group, () => []).add(item);
          }

          return RefreshIndicator(
            color: colors.brand,
            onRefresh: () => service.checkForUpdates(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: AppSpacing.screenPaddingAll,
              children: [
                if (!service.osPermissionGranted) ...[
                  NotificationPermissionCard(
                    service: service,
                    storage: widget.storage,
                    showWhenGranted: false,
                  ),
                  const SizedBox(height: AppSpacing.s16),
                ],

                if (all.isNotEmpty) ...[
                  _buildFilterToolbar(
                    colors: colors,
                    totalCount: all.length,
                    unreadCount: unreadCount,
                    service: service,
                  ),
                  const SizedBox(height: AppSpacing.s16),
                ],

                if (visible.isEmpty)
                  _buildEmptyState(
                    context,
                    colors: colors,
                    hasAnyNotifications: all.isNotEmpty,
                    service: service,
                  )
                else
                  for (final entry in grouped.entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(
                        left: AppSpacing.s4,
                        bottom: AppSpacing.s8,
                      ),
                      child: Text(
                        entry.key,
                        style: AppTypography.labelSmall(
                          color: colors.textMuted,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Material(
                      color: colors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.borderMd,
                        side: BorderSide(color: colors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (int i = 0; i < entry.value.length; i++) ...[
                            if (i > 0) Divider(height: 1, color: colors.border),
                            _buildDismissibleItem(
                              context,
                              item: entry.value[i],
                              colors: colors,
                              now: now,
                              service: service,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s20),
                  ],
                const SizedBox(height: AppSpacing.s16),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterToolbar({
    required HOFColors colors,
    required int totalCount,
    required int unreadCount,
    required HofNotificationService service,
  }) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.s8,
      runSpacing: AppSpacing.s8,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Container(
            decoration: BoxDecoration(
              color: colors.surfaceAlt,
              borderRadius: AppRadii.borderBtn,
              border: Border.all(color: colors.border),
            ),
            padding: const EdgeInsets.all(3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _FilterPill(
                  label: 'All ($totalCount)',
                  selected: !_unreadOnly,
                  colors: colors,
                  onTap: () => setState(() => _unreadOnly = false),
                ),
                _FilterPill(
                  label: 'Unread ($unreadCount)',
                  selected: _unreadOnly,
                  colors: colors,
                  onTap: () => setState(() => _unreadOnly = true),
                ),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: AppSpacing.s4,
          runSpacing: AppSpacing.s4,
          children: [
            if (unreadCount > 0)
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(
                    AppSpacing.minTouchTarget,
                    AppSpacing.minTouchTarget,
                  ),
                ),
                onPressed: service.markAllRead,
                child: Text(
                  'Mark all read',
                  style: AppTypography.labelLarge(color: colors.brand),
                ),
              ),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(
                  AppSpacing.minTouchTarget,
                  AppSpacing.minTouchTarget,
                ),
              ),
              onPressed: service.clearAllNotifications,
              child: Text(
                'Clear',
                style: AppTypography.labelLarge(color: colors.textSecondary),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDismissibleItem(
    BuildContext context, {
    required AppNotification item,
    required HOFColors colors,
    required DateTime now,
    required HofNotificationService service,
  }) {
    final style = _styleForType(item.type, colors);
    return Dismissible(
      key: ValueKey('notif_${item.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => service.removeNotification(item.id),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
        color: colors.surfaceAlt,
        child: Icon(
          LucideIcons.trash2,
          size: 18,
          color: colors.textSecondary,
        ),
      ),
      child: _NotificationFeedRow(
        item: item,
        style: style,
        timestamp: _formatTimestamp(item.createdAt, now),
        colors: colors,
        onTap: () {
          service.markRead(item.id);
          if (widget.onNotificationSelected != null) {
            Navigator.of(context).pop();
            widget.onNotificationSelected!(item);
          }
        },
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context, {
    required HOFColors colors,
    required bool hasAnyNotifications,
    required HofNotificationService service,
  }) {
    final nextRem = service.nextScheduledReminder;
    final nextReminderText = !hasAnyNotifications && nextRem != null
        ? 'Next reminder: ${nextRem.title} (${DateFormat('EEE, h:mm a').format(nextRem.triggerAtUtc.toLocal())})'
        : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s24),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: colors.brandTint,
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.bell, size: 24, color: colors.brand),
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(
            hasAnyNotifications ? 'You are all caught up' : 'No notifications yet',
            textAlign: TextAlign.center,
            style: AppTypography.titleMedium(color: colors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            hasAnyNotifications
                ? 'All recent messages and reminders have been read.'
                : 'Live broadcasts, new messages, and 30-minute service reminders will appear here.',
            textAlign: TextAlign.center,
            style: AppTypography.bodyMedium(color: colors.textSecondary),
          ),
          if (nextReminderText != null) ...[
            const SizedBox(height: AppSpacing.s12),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s12,
                vertical: AppSpacing.s8,
              ),
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: AppRadii.borderSm,
              ),
              child: Text(
                nextReminderText,
                textAlign: TextAlign.center,
                style: AppTypography.caption(
                  color: colors.textSecondary,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.s16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              if (hasAnyNotifications)
                OutlinedButton(
                  onPressed: () => setState(() => _unreadOnly = false),
                  child: const Text('Show All'),
                )
              else
                OutlinedButton(
                  onPressed: () => service.checkForUpdates(),
                  child: const Text('Check for Updates'),
                ),
              TextButton(
                onPressed: _openSettings,
                child: const Text('Notification Settings'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NotificationStyle {
  final IconData icon;
  final String label;
  final Color accent;
  final Color iconBg;

  const _NotificationStyle({
    required this.icon,
    required this.label,
    required this.accent,
    required this.iconBg,
  });
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final HOFColors colors;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? colors.surface : Colors.transparent,
      borderRadius: AppRadii.borderMd,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget - 6,
            minWidth: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s12,
              vertical: AppSpacing.s8,
            ),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelMedium(
                  color: selected ? colors.textPrimary : colors.textSecondary,
                  weight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationFeedRow extends StatelessWidget {
  final AppNotification item;
  final _NotificationStyle style;
  final String timestamp;
  final HOFColors colors;
  final VoidCallback onTap;

  const _NotificationFeedRow({
    required this.item,
    required this.style,
    required this.timestamp,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: item.isRead
          ? colors.surface
          : colors.brandTint.withValues(alpha: 0.55),
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
            vertical: AppSpacing.s12,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: item.isRead ? colors.surfaceAlt : style.iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    style.icon,
                    size: 18,
                    color: item.isRead ? colors.textSecondary : style.accent,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.s8,
                      runSpacing: AppSpacing.s2,
                      children: [
                        Text(
                          style.label,
                          style: AppTypography.labelSmall(
                            color: item.isRead
                                ? colors.textMuted
                                : style.accent,
                            weight: FontWeight.w700,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                timestamp,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption(
                                  color: colors.textMuted,
                                ),
                              ),
                            ),
                            if (!item.isRead) ...[
                              const SizedBox(width: 6),
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: colors.brand,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      item.title,
                      style: AppTypography.titleSmall(
                        color: colors.textPrimary,
                        weight: item.isRead ? FontWeight.w600 : FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    Text(
                      item.body,
                      style: AppTypography.bodyMedium(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (item.actionType != 'none') ...[
                const SizedBox(width: AppSpacing.s8),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s12),
                  child: Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
