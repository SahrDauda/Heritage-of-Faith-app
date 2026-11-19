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
import 'notifications_screen.dart';

class _PreferenceOption {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _PreferenceOption({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
}

/// Dedicated Notification Settings screen displaying phone notification status,
/// topic toggles, and a live summary of active notification preferences.
class NotificationSettingsScreen extends StatefulWidget {
  final LocalStorage? storage;
  final HofNotificationService? notificationService;
  final ValueChanged<AppNotification>? onNotificationSelected;
  final bool showInboxLink;

  const NotificationSettingsScreen({
    super.key,
    this.storage,
    this.notificationService,
    this.onNotificationSelected,
    this.showInboxLink = false,
  });

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  late bool _liveServices;
  late bool _newMessages;
  late bool _campMeeting;
  late bool _blogPosts;

  @override
  void initState() {
    super.initState();
    _liveServices = widget.storage?.getNotifyLiveServices() ?? true;
    _newMessages = widget.storage?.getNotifyNewMessages() ?? true;
    _campMeeting = widget.storage?.getNotifyCampMeeting() ?? true;
    _blogPosts = widget.storage?.getNotifyBlogPosts() ?? false;
  }

  Future<void> _updatePreference({
    required VoidCallback applyLocal,
    required Future<bool>? Function() persist,
  }) async {
    applyLocal();
    await persist();
    await widget.notificationService?.onPreferencesChanged();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final service = widget.notificationService;

    final options = [
      _PreferenceOption(
        title: 'Live Services',
        subtitle:
            'Alert when live & 30 mins before Sunday (9 AM) and Wednesday (6 PM) WAT',
        value: _liveServices,
        onChanged: (val) => _updatePreference(
          applyLocal: () => setState(() => _liveServices = val),
          persist: () => widget.storage?.setNotifyLiveServices(val),
        ),
      ),
      _PreferenceOption(
        title: 'New Messages & Series',
        subtitle: 'Notify when Pastor Peter posts a new message',
        value: _newMessages,
        onChanged: (val) => _updatePreference(
          applyLocal: () => setState(() => _newMessages = val),
          persist: () => widget.storage?.setNotifyNewMessages(val),
        ),
      ),
      _PreferenceOption(
        title: 'Camp Meeting & Events',
        subtitle: '40 DOT sessions (30 mins before) & camp meeting alerts',
        value: _campMeeting,
        onChanged: (val) => _updatePreference(
          applyLocal: () => setState(() => _campMeeting = val),
          persist: () => widget.storage?.setNotifyCampMeeting(val),
        ),
      ),
      _PreferenceOption(
        title: 'Devotional Blog Articles',
        subtitle: 'Daily devotionals and weekly written teachings',
        value: _blogPosts,
        onChanged: (val) => _updatePreference(
          applyLocal: () => setState(() => _blogPosts = val),
          persist: () => widget.storage?.setNotifyBlogPosts(val),
        ),
      ),
    ];

    final enabledCount = options.where((o) => o.value).length;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(LucideIcons.chevronLeft, color: colors.textPrimary),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Notification Settings',
          style: AppTypography.titleMedium(
            color: colors.textPrimary,
            weight: FontWeight.w700,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: colors.border, height: 1),
        ),
      ),
      body: ListView(
        padding: AppSpacing.screenPaddingAll,
        children: [
          if (service != null) ...[
            Text(
              'PHONE ALERTS',
              style: AppTypography.labelSmall(
                color: colors.textMuted,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            ListenableBuilder(
              listenable: service,
              builder: (context, _) => NotificationPermissionCard(
                service: service,
                storage: widget.storage,
                showWhenGranted: true,
              ),
            ),
            const SizedBox(height: AppSpacing.s24),
          ],

          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s4,
            children: [
              Text(
                'NOTIFICATION PREFERENCES',
                style: AppTypography.labelSmall(
                  color: colors.textMuted,
                  weight: FontWeight.w700,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s8,
                  vertical: AppSpacing.s2,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceAlt,
                  borderRadius: AppRadii.borderSm,
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  '$enabledCount of ${options.length} on',
                  style: AppTypography.labelSmall(
                    color: enabledCount > 0 ? colors.brand : colors.textMuted,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),

          Material(
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.borderMd,
              side: BorderSide(color: colors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (int i = 0; i < options.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: colors.border),
                  SwitchListTile.adaptive(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s16,
                      vertical: AppSpacing.s4,
                    ),
                    activeTrackColor: colors.brandDark,
                    activeThumbColor: AppColors.white,
                    title: Text(
                      options[i].title,
                      style: AppTypography.titleSmall(color: colors.textPrimary),
                    ),
                    subtitle: Text(
                      options[i].subtitle,
                      style: AppTypography.bodyMedium(
                        color: colors.textSecondary,
                      ),
                    ),
                    value: options[i].value,
                    onChanged: options[i].onChanged,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s24),

          Text(
            'CURRENT SUMMARY',
            style: AppTypography.labelSmall(
              color: colors.textMuted,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Container(
            padding: const EdgeInsets.all(AppSpacing.s16),
            decoration: BoxDecoration(
              color: colors.surfaceAlt,
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Active Preferences',
                  style: AppTypography.labelMedium(
                    color: colors.textSecondary,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                if (service != null)
                  ListenableBuilder(
                    listenable: service,
                    builder: (context, _) => Text(
                      _currentSummaryText(service),
                      style: AppTypography.bodyMedium(
                        color: colors.textPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                  )
                else
                  Text(
                    _currentSummaryText(null),
                    style: AppTypography.bodyMedium(
                      color: colors.textPrimary,
                      weight: FontWeight.w600,
                    ),
                  ),
                if (service != null) ...[
                  const SizedBox(height: AppSpacing.s12),
                  Divider(height: 1, color: colors.border),
                  const SizedBox(height: AppSpacing.s12),
                  ListenableBuilder(
                    listenable: service,
                    builder: (context, _) {
                      final nextRem = service.nextScheduledReminder;
                      final scheduleText = nextRem != null
                          ? '${nextRem.title} • ${DateFormat('EEE, MMM d · h:mm a').format(nextRem.triggerAtUtc.toLocal())}'
                          : 'All 30-min service reminders paused.';
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Next 30-Min Reminder',
                            style: AppTypography.labelMedium(
                              color: colors.textSecondary,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            scheduleText,
                            style: AppTypography.bodyMedium(
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
          ),

          if (widget.showInboxLink && service != null) ...[
            const SizedBox(height: AppSpacing.s16),
            SizedBox(
              width: double.infinity,
              height: AppSpacing.minTouchTarget,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => NotificationsScreen(
                        notificationService: service,
                        storage: widget.storage,
                        onNotificationSelected: widget.onNotificationSelected,
                      ),
                    ),
                  );
                },
                child: const Text('View Notifications'),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.s24),
        ],
      ),
    );
  }

  String _currentSummaryText(HofNotificationService? service) {
    final enabled = <String>[
      if (_liveServices) 'Live Services',
      if (_newMessages) 'Messages',
      if (_campMeeting) '40 DOT & Events',
      if (_blogPosts) 'Blog',
    ];
    final categories =
        enabled.isEmpty ? 'All alerts paused' : enabled.join(', ');
    if (service == null) return categories;
    final phoneStatus = service.osPermissionGranted ? 'Phone on' : 'Phone off';
    return '$phoneStatus • $categories';
  }
}
