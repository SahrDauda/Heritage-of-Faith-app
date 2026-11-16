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

class NotificationSettingsSheet extends StatefulWidget {
  final LocalStorage? storage;
  final HofNotificationService? notificationService;
  final ValueChanged<AppNotification>? onNotificationSelected;

  const NotificationSettingsSheet({
    super.key,
    this.storage,
    this.notificationService,
    this.onNotificationSelected,
  });

  static Future<void> show(
    BuildContext context, {
    LocalStorage? storage,
    HofNotificationService? notificationService,
    ValueChanged<AppNotification>? onNotificationSelected,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NotificationSettingsSheet(
        storage: storage,
        notificationService: notificationService,
        onNotificationSelected: onNotificationSelected,
      ),
    );
  }

  @override
  State<NotificationSettingsSheet> createState() =>
      _NotificationSettingsSheetState();
}

class _NotificationSettingsSheetState extends State<NotificationSettingsSheet> {
  late bool _liveServices;
  late bool _newMessages;
  late bool _campMeeting;
  late bool _blogPosts;
  bool _requestingPermission = false;
  bool _showAllUpdates = false;

  @override
  void initState() {
    super.initState();
    _liveServices = widget.storage?.getNotifyLiveServices() ?? true;
    _newMessages = widget.storage?.getNotifyNewMessages() ?? true;
    _campMeeting = widget.storage?.getNotifyCampMeeting() ?? true;
    _blogPosts = widget.storage?.getNotifyBlogPosts() ?? false;
  }

  Future<void> _onToggleChanged({
    required Future<bool>? Function() persist,
    required VoidCallback applyLocal,
  }) async {
    applyLocal();
    await persist();
    await widget.notificationService?.onPreferencesChanged();
  }

  Future<void> _enablePhoneAlerts() async {
    final service = widget.notificationService;
    if (service == null || _requestingPermission) return;
    setState(() => _requestingPermission = true);
    try {
      await widget.storage?.setNotificationPermissionAsked(true);
      await service.requestPermissionAndSync();
    } finally {
      if (mounted) {
        setState(() => _requestingPermission = false);
      }
    }
  }

  Future<void> _openPhoneSettings() async {
    final service = widget.notificationService;
    if (service == null || _requestingPermission) return;
    await widget.storage?.setNotificationPermissionAsked(true);
    await service.openPhoneNotificationSettings();
  }

  IconData _iconForType(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.liveNow:
        return LucideIcons.radio;
      case AppNotificationType.serviceReminder:
        return LucideIcons.clock;
      case AppNotificationType.newMessage:
        return LucideIcons.headphones;
      case AppNotificationType.devotional:
      case AppNotificationType.blogPost:
        return LucideIcons.bookOpen;
    }
  }

  Widget _buildReminderCard(
    BuildContext context,
    HofNotificationService service,
    HOFColors colors,
  ) {
    final nextRem = service.nextScheduledReminder;
    final nextScheduleText = nextRem != null
        ? 'Next: ${nextRem.title} (${DateFormat('EEE, h:mm a').format(nextRem.triggerAtUtc.toLocal())})'
        : 'All 30-min reminders paused.';

    final bool granted = service.osPermissionGranted;
    final bool deniedByOs = service.isPermissionDeniedByOs;

    final String heading = granted
        ? 'NEXT PHONE REMINDER'
        : (deniedByOs
            ? 'TURN ON IN PHONE SETTINGS'
            : 'RECEIVE NOTIFICATIONS?');
    final String body = granted
        ? nextScheduleText
        : (deniedByOs
            ? 'Allow Heritage of Faith in your phone Settings.'
            : 'Allow Heritage of Faith to send notifications.');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s8,
      ),
      decoration: BoxDecoration(
        color: granted ? colors.surfaceAlt : colors.brandTint,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: granted
              ? colors.border
              : colors.brand.withValues(alpha: 0.3),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                heading,
                style: AppTypography.labelSmall(
                  color: colors.brand,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.s2),
              Text(
                body,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyMedium(
                  color: colors.textPrimary,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          );

          final actionWidget = granted
              ? Text(
                  'Phone on',
                  style: AppTypography.labelSmall(
                    color: colors.success,
                    weight: FontWeight.w600,
                  ),
                )
              : ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                    minWidth: AppSpacing.minTouchTarget,
                  ),
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s8,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: const Size(
                        AppSpacing.minTouchTarget,
                        AppSpacing.minTouchTarget,
                      ),
                    ),
                    onPressed: _requestingPermission
                        ? null
                        : (deniedByOs ? _openPhoneSettings : _enablePhoneAlerts),
                    child: Text(
                      _requestingPermission
                          ? 'Asking...'
                          : (deniedByOs ? 'Phone Settings' : 'Allow'),
                      style: AppTypography.labelLarge(
                        color: colors.brand,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                );

          if (constraints.maxWidth < 300) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                textBlock,
                const SizedBox(height: AppSpacing.s4),
                actionWidget,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: textBlock),
              const SizedBox(width: AppSpacing.s8),
              actionWidget,
            ],
          );
        },
      ),
    );
  }

  Widget _buildRecentNotifications(
    BuildContext context,
    HofNotificationService service,
    HOFColors colors,
  ) {
    final all = service.notifications.take(10).toList();
    if (all.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.s4),
        child: Text(
          'No recent updates yet.',
          style: AppTypography.caption(color: colors.textMuted),
        ),
      );
    }

    final visible = _showAllUpdates ? all : all.take(1).toList();
    final remaining = all.length - visible.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.s8),
        for (int i = 0; i < visible.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.s8),
          _NotificationRow(
            item: visible[i],
            icon: _iconForType(visible[i].type),
            colors: colors,
            onTap: () {
              service.markRead(visible[i].id);
              Navigator.of(context).pop();
              widget.onNotificationSelected?.call(visible[i]);
            },
          ),
        ],
        if (all.length > 1)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(
                  AppSpacing.minTouchTarget,
                  AppSpacing.minTouchTarget,
                ),
              ),
              onPressed: () =>
                  setState(() => _showAllUpdates = !_showAllUpdates),
              child: Text(
                _showAllUpdates
                    ? 'Show fewer updates'
                    : 'View $remaining more update${remaining == 1 ? '' : 's'}',
                style: AppTypography.labelMedium(color: colors.brand),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildToggle({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required HOFColors colors,
  }) {
    return SwitchListTile.adaptive(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: EdgeInsets.zero,
      activeTrackColor: colors.brand,
      activeThumbColor: AppColors.white,
      title: Text(
        title,
        style: AppTypography.titleSmall(color: colors.textPrimary),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.bodyMedium(color: colors.textSecondary),
      ),
      value: value,
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final maxHeight = MediaQuery.of(context).size.height * 0.94;
    final service = widget.notificationService;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.sheetTop,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: AppSpacing.s8),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: colors.border,
              borderRadius: AppRadii.borderFull,
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s20,
                AppSpacing.s8,
                AppSpacing.s20,
                AppSpacing.s4,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (service != null)
                    ListenableBuilder(
                      listenable: service,
                      builder: (context, _) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: AppSpacing.s8,
                                runSpacing: AppSpacing.s4,
                                children: [
                                  Text(
                                    'Notifications',
                                    style: AppTypography.titleMedium(
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                  if (service.unreadCount > 0)
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.s8,
                                        ),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        minimumSize: const Size(
                                          AppSpacing.minTouchTarget,
                                          AppSpacing.minTouchTarget,
                                        ),
                                      ),
                                      onPressed: service.markAllRead,
                                      child: Text(
                                        'Mark all read',
                                        style: AppTypography.labelLarge(
                                          color: colors.brand,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.s4),
                            _buildReminderCard(context, service, colors),
                            _buildRecentNotifications(context, service, colors),
                            const SizedBox(height: AppSpacing.s8),
                            Divider(height: 1, color: colors.border),
                            const SizedBox(height: AppSpacing.s8),
                          ],
                        );
                      },
                    ),
                  Text(
                    'Notification Preferences',
                    style: AppTypography.titleMedium(color: colors.textPrimary),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  _buildToggle(
                    title: 'Live Services',
                    subtitle:
                        'Alert when live & 30 mins before Sunday (9 AM) and Wednesday (6 PM) WAT',
                    value: _liveServices,
                    colors: colors,
                    onChanged: (val) {
                      _onToggleChanged(
                        applyLocal: () => setState(() => _liveServices = val),
                        persist: () =>
                            widget.storage?.setNotifyLiveServices(val),
                      );
                    },
                  ),
                  _buildToggle(
                    title: 'New Messages & Series',
                    subtitle: 'Notify when Pastor Peter posts a new message',
                    value: _newMessages,
                    colors: colors,
                    onChanged: (val) {
                      _onToggleChanged(
                        applyLocal: () => setState(() => _newMessages = val),
                        persist: () =>
                            widget.storage?.setNotifyNewMessages(val),
                      );
                    },
                  ),
                  _buildToggle(
                    title: 'Camp Meeting & Events',
                    subtitle:
                        '40 DOT sessions (30 mins before) & camp meeting alerts',
                    value: _campMeeting,
                    colors: colors,
                    onChanged: (val) {
                      _onToggleChanged(
                        applyLocal: () => setState(() => _campMeeting = val),
                        persist: () =>
                            widget.storage?.setNotifyCampMeeting(val),
                      );
                    },
                  ),
                  _buildToggle(
                    title: 'Devotional Blog Articles',
                    subtitle: 'Daily devotionals and weekly written teachings',
                    value: _blogPosts,
                    colors: colors,
                    onChanged: (val) {
                      _onToggleChanged(
                        applyLocal: () => setState(() => _blogPosts = val),
                        persist: () => widget.storage?.setNotifyBlogPosts(val),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s20,
              AppSpacing.s4,
              AppSpacing.s20,
              AppSpacing.s12,
            ),
            child: SizedBox(
              width: double.infinity,
              height: AppSpacing.minTouchTarget,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.brand,
                  foregroundColor: AppColors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadii.borderBtn,
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Done',
                  style: AppTypography.labelLarge(color: AppColors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  final AppNotification item;
  final IconData icon;
  final HOFColors colors;
  final VoidCallback onTap;

  const _NotificationRow({
    required this.item,
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: item.isRead ? colors.surface : colors.brandTint,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderMd,
        side: BorderSide(
          color: item.isRead
              ? colors.border
              : colors.brand.withValues(alpha: 0.3),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s12,
            vertical: AppSpacing.s8,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: item.isRead ? colors.textSecondary : colors.brand,
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.titleSmall(
                              color: colors.textPrimary,
                              weight:
                                  item.isRead ? FontWeight.w500 : FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s8),
                        Text(
                          DateFormat('h:mm a').format(item.createdAt),
                          style: AppTypography.caption(color: colors.textMuted),
                        ),
                        if (!item.isRead) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: colors.brand,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.body,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
