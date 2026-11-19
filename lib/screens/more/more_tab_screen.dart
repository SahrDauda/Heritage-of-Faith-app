import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/app_notification.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/connectivity/connectivity_service.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/notifications/hof_notification_service.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/services/repositories/mock/mock_repositories.dart';
import '../../core/services/share/app_share.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/hof_logo.dart';
import '../../widgets/dialogs/help_lines_sheet.dart';
import '../first_run/welcome_screen.dart';
import '../notifications/notification_settings_screen.dart';
import '../notifications/notifications_screen.dart';
import 'about_church_screen.dart';
import 'downloads_screen.dart';
import 'give_screen.dart';

class MoreTabScreen extends StatefulWidget {
  final DownloadManager? downloadManager;
  final PlayerController? playerController;
  final MessagesRepository? messagesRepository;
  final LocalStorage? storage;
  final HofNotificationService? notificationService;
  final ValueChanged<AppNotification>? onNotificationSelected;
  final void Function(ThemeMode)? onThemeModeChanged;

  const MoreTabScreen({
    super.key,
    this.downloadManager,
    this.playerController,
    this.messagesRepository,
    this.storage,
    this.notificationService,
    this.onNotificationSelected,
    this.onThemeModeChanged,
  });

  @override
  State<MoreTabScreen> createState() => _MoreTabScreenState();
}

class _MoreTabScreenState extends State<MoreTabScreen> {
  late ThemeMode _themeMode;
  late bool _dataSaver;
  late bool _wifiOnly;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.storage?.getThemeMode() ?? ThemeMode.system;
    _dataSaver = widget.storage?.getDataSaver() ?? false;
    _wifiOnly = widget.storage?.getDownloadWifiOnly() ?? true;
  }

  void _changeTheme(ThemeMode mode) {
    setState(() => _themeMode = mode);
    widget.storage?.setThemeMode(mode);
    widget.onThemeModeChanged?.call(mode);
  }

  void _toggleDataSaver(bool val) {
    setState(() => _dataSaver = val);
    widget.storage?.setDataSaver(val);
  }

  void _toggleWifiOnly(bool val) {
    setState(() => _wifiOnly = val);
    widget.storage?.setDownloadWifiOnly(val);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      body: ListView(
        padding: AppSpacing.screenPaddingAll,
        children: [
          const SizedBox(height: AppSpacing.s8),

          // Church Brand Card
          Container(
            padding: const EdgeInsets.all(AppSpacing.s20),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: AppRadii.borderLg,
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                HofLogo(
                  height: 48,
                  fallbackBuilder: (_) => Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: colors.brandTint,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(LucideIcons.church, color: colors.brand, size: 24),
                  ),
                ),
                const SizedBox(width: AppSpacing.s16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Heritage of Faith Church',
                        style: AppTypography.titleMedium(color: colors.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Raising Stronger Believers, Families, Local Churches',
                        style: AppTypography.caption(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s24),

          // --- WORSHIP & GIVING ---
          Text(
            'MINISTRY & GIVING',
            style: AppTypography.labelSmall(color: colors.textMuted, weight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.s8),
          _buildActionCard(
            context,
            colors,
            icon: LucideIcons.heartHandshake,
            iconColor: colors.accentFill,
            title: 'Give & Partner',
            subtitle: 'Tithes, offerings & Camp Meeting partnership',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const GiveScreen()),
              );
            },
          ),
          // [Know Jesus / Salvation commented out per user request]
          /*
          _buildActionCard(
            context,
            colors,
            icon: LucideIcons.sparkles,
            iconColor: colors.brand,
            title: 'Know Jesus / Salvation',
            subtitle: 'Discover peace with God and the gift of eternal life',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SalvationScreen()),
              );
            },
          ),
          */
          const SizedBox(height: AppSpacing.s20),

          // --- MEDIA & OFFLINE ---
          Text(
            'MEDIA & OFFLINE STORAGE',
            style: AppTypography.labelSmall(color: colors.textMuted, weight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.s8),
          if (widget.downloadManager != null && widget.playerController != null)
            _buildActionCard(
              context,
              colors,
              icon: LucideIcons.downloadCloud,
              iconColor: colors.brand,
              title: 'Offline Audio Downloads',
              subtitle: widget.downloadManager!.completedDownloads.isEmpty
                  ? 'No downloaded sermons'
                  : '${widget.downloadManager!.completedDownloads.length} downloaded (${widget.downloadManager!.totalStorageUsedFormatted})',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DownloadsScreen(
                      downloadManager: widget.downloadManager!,
                      playerController: widget.playerController!,
                      messagesRepository: widget.messagesRepository,
                      storage: widget.storage,
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: AppSpacing.s20),

          // --- ABOUT & COMMUNITY ---
          Text(
            'ABOUT & COMMUNITY',
            style: AppTypography.labelSmall(color: colors.textMuted, weight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.s8),
          _buildActionCard(
            context,
            colors,
            icon: LucideIcons.info,
            iconColor: colors.brand,
            title: 'About HOF Church',
            subtitle: 'Vision, Rev. Peter Ayo-Alabi & Statement of Faith',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AboutChurchScreen()),
              );
            },
          ),
          _buildActionCard(
            context,
            colors,
            icon: LucideIcons.playSquare,
            iconColor: colors.brand,
            title: 'Welcome Tour & Ministry Reel',
            subtitle: 'Watch the HOF welcome montage & review setup preferences',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => WelcomeScreen(
                    storage: widget.storage,
                    connectivityService: ConnectivityService(),
                    playerController: widget.playerController ?? PlayerController(storage: widget.storage),
                    downloadManager: widget.downloadManager ?? DownloadManager(storage: widget.storage),
                    messagesRepository: widget.messagesRepository ?? MockMessagesRepository(),
                    onThemeModeChanged: widget.onThemeModeChanged,
                    isReplay: true,
                  ),
                ),
              );
            },
          ),
          _buildActionCard(
            context,
            colors,
            icon: LucideIcons.phoneCall,
            iconColor: colors.success,
            title: 'Pastoral Care & Prayer Help-Lines',
            subtitle: 'Reach a pastor or HOF office (+234 903 333 8714 & 4 lines)',
            onTap: () {
              HelpLinesSheet.show(context);
            },
          ),
          Builder(
            builder: (btnCtx) => _buildActionCard(
              context,
              colors,
              icon: LucideIcons.share2,
              iconColor: colors.brand,
              title: 'Share HOF Church & YouTube',
              subtitle: 'Share official YouTube channel and ministry website',
              onTap: () => AppShare.shareChurch(btnCtx),
            ),
          ),
          const SizedBox(height: AppSpacing.s20),

          // --- APP PREFERENCES ---
          Text(
            'APP SETTINGS',
            style: AppTypography.labelSmall(color: colors.textMuted, weight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.s8),
          Container(
            padding: const EdgeInsets.all(AppSpacing.s16),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Theme Appearance',
                  style: AppTypography.titleSmall(color: colors.textPrimary),
                ),
                const SizedBox(height: AppSpacing.s8),
                Row(
                  children: [
                    _buildThemeChip('System', ThemeMode.system, colors),
                    const SizedBox(width: AppSpacing.s8),
                    _buildThemeChip('Light', ThemeMode.light, colors),
                    const SizedBox(width: AppSpacing.s8),
                    _buildThemeChip('Dark', ThemeMode.dark, colors),
                  ],
                ),
                const Divider(height: AppSpacing.s24),
                // Data Saver
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Data Saver Mode',
                            style: AppTypography.bodyMedium(color: colors.textPrimary),
                          ),
                          Text(
                            'Prefers lower-bitrate audio to save mobile data.',
                            style: AppTypography.caption(color: colors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: _dataSaver,
                      activeTrackColor: colors.brand,
                      onChanged: _toggleDataSaver,
                    ),
                  ],
                ),
                const Divider(height: AppSpacing.s24),
                // Wi-Fi Only Downloads
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Download on Wi-Fi Only',
                            style: AppTypography.bodyMedium(color: colors.textPrimary),
                          ),
                          Text(
                            'Requires active Wi-Fi connection to download audio.',
                            style: AppTypography.caption(color: colors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: _wifiOnly,
                      activeTrackColor: colors.brand,
                      onChanged: _toggleWifiOnly,
                    ),
                  ],
                ),
                const Divider(height: AppSpacing.s24),
                // Notification Settings (shows active preferences & opens screen)
                _buildNotificationSettingsRow(context, colors),
                if (widget.notificationService != null) ...[
                  const Divider(height: AppSpacing.s24),
                  _buildNotificationsInboxRow(
                    context,
                    colors,
                    widget.notificationService!,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s32),

          // Footer
          Center(
            child: Column(
              children: [
                Text(
                  'Heritage of Faith Church',
                  style: AppTypography.caption(color: colors.textMuted, weight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'Version 1.0.0 (Build 1)',
                  style: AppTypography.caption(color: colors.textMuted),
                ),
                const SizedBox(height: AppSpacing.s16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationSettingsRow(BuildContext context, HOFColors colors) {
    final service = widget.notificationService;
    void openSettings() {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => NotificationSettingsScreen(
                storage: widget.storage,
                notificationService: service,
                onNotificationSelected: widget.onNotificationSelected,
                showInboxLink: service != null,
              ),
            ),
          )
          .then((_) {
            if (mounted) setState(() {});
          });
    }

    if (service == null) {
      return _buildSettingsLinkRow(
        colors: colors,
        title: 'Notification Settings',
        subtitle: HofNotificationService.formatPreferencesSummary(
          widget.storage,
        ),
        onTap: openSettings,
      );
    }

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) => _buildSettingsLinkRow(
        colors: colors,
        title: 'Notification Settings',
        subtitle: HofNotificationService.formatPreferencesSummary(
          widget.storage,
          service: service,
        ),
        onTap: openSettings,
      ),
    );
  }

  Widget _buildNotificationsInboxRow(
    BuildContext context,
    HOFColors colors,
    HofNotificationService service,
  ) {
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final unread = service.unreadCount;
        final total = service.notifications.length;
        final subtitle = unread > 0
            ? '$unread unread update${unread == 1 ? '' : 's'}'
            : (total > 0
                ? '$total notification${total == 1 ? '' : 's'}'
                : 'View messages & service reminders');

        return _buildSettingsLinkRow(
          colors: colors,
          title: 'Notifications',
          subtitle: subtitle,
          badgeCount: unread,
          onTap: () {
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
        );
      },
    );
  }

  Widget _buildSettingsLinkRow({
    required HOFColors colors,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    int badgeCount = 0,
  }) {
    return InkWell(
      borderRadius: AppRadii.borderSm,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppSpacing.minTouchTarget,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.bodyMedium(
                        color: colors.textPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.caption(color: colors.textMuted),
                    ),
                  ],
                ),
              ),
              if (badgeCount > 0) ...[
                const SizedBox(width: AppSpacing.s8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s8,
                    vertical: AppSpacing.s2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.error,
                    borderRadius: AppRadii.borderFull,
                  ),
                  child: Text(
                    badgeCount > 9 ? '9+' : '$badgeCount',
                    style: AppTypography.labelSmall(
                      color: AppColors.white,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: AppSpacing.s4),
              Icon(LucideIcons.chevronRight, size: 18, color: colors.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeChip(String label, ThemeMode mode, HOFColors colors) {
    final isSelected = _themeMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () => _changeTheme(mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? colors.brand : colors.surfaceAlt,
            borderRadius: AppRadii.borderSm,
            border: Border.all(
              color: isSelected ? colors.brand : colors.border,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppTypography.labelMedium(
              color: isSelected ? AppColors.white : colors.textSecondary,
              weight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionCard(
    BuildContext context,
    HOFColors colors, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.s8),
      decoration: BoxDecoration(
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border),
      ),
      child: Material(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.surfaceAlt,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          title: Text(title, style: AppTypography.titleSmall(color: colors.textPrimary)),
          subtitle: Text(subtitle, style: AppTypography.caption(color: colors.textSecondary)),
          trailing: Icon(LucideIcons.chevronRight, size: 18, color: colors.textMuted),
          onTap: onTap,
        ),
      ),
    );
  }
}
