import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Bottom sheet allowing listeners to choose which church updates they want to receive.
class NotificationSettingsSheet extends StatefulWidget {
  final LocalStorage? storage;

  const NotificationSettingsSheet({
    super.key,
    this.storage,
  });

  static Future<void> show(
    BuildContext context, {
    LocalStorage? storage,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => NotificationSettingsSheet(storage: storage),
    );
  }

  @override
  State<NotificationSettingsSheet> createState() => _NotificationSettingsSheetState();
}

class _NotificationSettingsSheetState extends State<NotificationSettingsSheet> {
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

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Material(
      color: colors.surface,
      borderRadius: AppRadii.sheetTop,
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.border, width: 1)),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s20,
          AppSpacing.s12,
          AppSpacing.s20,
          AppSpacing.s24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: AppRadii.borderFull,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.brandTint,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(LucideIcons.bell, size: 20, color: colors.brand),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Notification Preferences',
                        style: AppTypography.titleMedium(color: colors.textPrimary),
                      ),
                      Text(
                        'Choose what church reminders you want to see.',
                        style: AppTypography.caption(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(LucideIcons.x, color: colors.textSecondary),
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            _buildToggleRow(
              colors,
              title: 'Live Services',
              subtitle: 'Sunday Celebration and Wednesday Midweek broadcasts.',
              value: _liveServices,
              onChanged: (val) {
                setState(() => _liveServices = val);
                widget.storage?.setNotifyLiveServices(val);
              },
            ),
            const Divider(),
            _buildToggleRow(
              colors,
              title: 'New Messages & Series',
              subtitle: 'Alerts when a newly preached message is uploaded.',
              value: _newMessages,
              onChanged: (val) {
                setState(() => _newMessages = val);
                widget.storage?.setNotifyNewMessages(val);
              },
            ),
            const Divider(),
            _buildToggleRow(
              colors,
              title: 'Camp Meeting & Events',
              subtitle: 'Annual convocation schedules and registration updates.',
              value: _campMeeting,
              onChanged: (val) {
                setState(() => _campMeeting = val);
                widget.storage?.setNotifyCampMeeting(val);
              },
            ),
            const Divider(),
            _buildToggleRow(
              colors,
              title: 'Devotional Blog Articles',
              subtitle: 'Pastoral articles and study notes from HOF.',
              value: _blogPosts,
              onChanged: (val) {
                setState(() => _blogPosts = val);
                widget.storage?.setNotifyBlogPosts(val);
              },
            ),
            const SizedBox(height: AppSpacing.s16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Done',
                  style: AppTypography.labelLarge(color: AppColors.white),
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildToggleRow(
    HOFColors colors, {
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      activeTrackColor: colors.brand,
      value: value,
      onChanged: onChanged,
      title: Text(title, style: AppTypography.titleSmall(color: colors.textPrimary)),
      subtitle: Text(subtitle, style: AppTypography.caption(color: colors.textSecondary)),
    );
  }
}
