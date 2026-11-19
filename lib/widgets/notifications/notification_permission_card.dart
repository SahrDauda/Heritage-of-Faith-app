import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/services/notifications/hof_notification_service.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Displays the device notification permission state and next 30-min reminder,
/// prompting the user cleanly to allow alerts or open Phone Settings when off.
class NotificationPermissionCard extends StatefulWidget {
  final HofNotificationService service;
  final LocalStorage? storage;
  final bool showWhenGranted;

  const NotificationPermissionCard({
    super.key,
    required this.service,
    this.storage,
    this.showWhenGranted = true,
  });

  @override
  State<NotificationPermissionCard> createState() =>
      _NotificationPermissionCardState();
}

class _NotificationPermissionCardState
    extends State<NotificationPermissionCard> {
  bool _requesting = false;

  Future<void> _allow() async {
    if (_requesting) return;
    setState(() => _requesting = true);
    try {
      await widget.storage?.setNotificationPermissionAsked(true);
      await widget.service.requestPermissionAndSync();
    } finally {
      if (mounted) {
        setState(() => _requesting = false);
      }
    }
  }

  Future<void> _openSettings() async {
    if (_requesting) return;
    await widget.storage?.setNotificationPermissionAsked(true);
    await widget.service.openPhoneNotificationSettings();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final service = widget.service;
    final granted = service.osPermissionGranted;
    final deniedByOs = service.isPermissionDeniedByOs;

    if (granted && !widget.showWhenGranted) {
      return const SizedBox.shrink();
    }

    final nextRem = service.nextScheduledReminder;
    final nextScheduleText = nextRem != null
        ? 'Next: ${nextRem.title} (${DateFormat('EEE, h:mm a').format(nextRem.triggerAtUtc.toLocal())})'
        : 'All 30-min reminders paused.';

    final String heading = granted
        ? 'PHONE ALERTS ON'
        : (deniedByOs ? 'TURN ON IN PHONE SETTINGS' : 'RECEIVE NOTIFICATIONS?');
    final String body = granted
        ? nextScheduleText
        : (deniedByOs
            ? 'Allow Heritage of Faith in your phone Settings.'
            : 'Allow Heritage of Faith to send notifications.');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: granted ? colors.surfaceAlt : colors.brandTint,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: granted ? colors.border : colors.brand.withValues(alpha: 0.35),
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
                  color: granted ? colors.success : colors.brand,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                body,
                style: AppTypography.bodyMedium(
                  color: colors.textPrimary,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          );

          final Widget actionWidget = granted
              ? TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(
                      AppSpacing.minTouchTarget,
                      AppSpacing.minTouchTarget,
                    ),
                  ),
                  onPressed: _openSettings,
                  child: Text(
                    'Phone Settings',
                    style: AppTypography.labelMedium(
                      color: colors.brand,
                      weight: FontWeight.w700,
                    ),
                  ),
                )
              : ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                    minWidth: AppSpacing.minTouchTarget,
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.brandDark,
                      foregroundColor: AppColors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.borderBtn,
                      ),
                    ),
                    onPressed: _requesting
                        ? null
                        : (deniedByOs ? _openSettings : _allow),
                    child: Text(
                      _requesting
                          ? 'Asking...'
                          : (deniedByOs ? 'Phone Settings' : 'Allow'),
                      style: AppTypography.labelLarge(color: AppColors.white),
                    ),
                  ),
                );

          if (constraints.maxWidth < 290) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                textBlock,
                const SizedBox(height: AppSpacing.s8),
                actionWidget,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: textBlock),
              const SizedBox(width: AppSpacing.s12),
              actionWidget,
            ],
          );
        },
      ),
    );
  }
}
