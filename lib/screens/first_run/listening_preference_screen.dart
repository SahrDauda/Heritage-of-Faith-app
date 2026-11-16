import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/app_settings.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/connectivity/connectivity_service.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/notifications/hof_notification_service.dart';
import '../../core/services/repositories/announcements_repository.dart';
import '../../core/services/repositories/books_repository.dart';
import '../../core/services/repositories/centres_repository.dart';
import '../../core/services/repositories/events_repository.dart';
import '../../core/services/repositories/live_repository.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/services/repositories/mock/mock_repositories.dart';
import '../../core/services/repositories/posts_repository.dart';
import '../../core/services/repositories/real_live_repository.dart';
import '../../core/services/repositories/testimony_repository.dart';
import '../../core/services/repositories/wordpress_posts_repository.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../shell/app_shell.dart';

class ListeningPreferenceScreen extends StatefulWidget {
  final LocalStorage? storage;
  final ConnectivityService connectivityService;
  final PlayerController playerController;
  final DownloadManager downloadManager;
  final MessagesRepository messagesRepository;
  final PostsRepository? postsRepository;
  final AnnouncementsRepository? announcementsRepository;
  final LiveRepository? liveRepository;
  final BooksRepository? booksRepository;
  final CentresRepository? centresRepository;
  final EventsRepository? eventsRepository;
  final TestimonyRepository? testimonyRepository;
  final HofNotificationService? notificationService;
  final void Function(ThemeMode)? onThemeModeChanged;
  final bool isReplay;

  const ListeningPreferenceScreen({
    super.key,
    this.storage,
    required this.connectivityService,
    required this.playerController,
    required this.downloadManager,
    required this.messagesRepository,
    this.postsRepository,
    this.announcementsRepository,
    this.liveRepository,
    this.booksRepository,
    this.centresRepository,
    this.eventsRepository,
    this.testimonyRepository,
    this.notificationService,
    this.onThemeModeChanged,
    this.isReplay = false,
  });

  @override
  State<ListeningPreferenceScreen> createState() => _ListeningPreferenceScreenState();
}

class _ListeningPreferenceScreenState extends State<ListeningPreferenceScreen> {
  AudioQualityPreference _preference = AudioQualityPreference.saveData;
  bool _wifiOnly = true;

  void _finishOnboarding() async {
    await widget.storage?.setListeningQuality(_preference);
    await widget.storage?.setDownloadWifiOnly(_wifiOnly);
    await widget.storage?.setDataSaver(_preference == AudioQualityPreference.saveData);
    await widget.storage?.setOnboardingCompleted(true);

    if (!mounted) return;

    if (widget.isReplay) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => AppShell(
          playerController: widget.playerController,
          connectivityService: widget.connectivityService,
          downloadManager: widget.downloadManager,
          messagesRepository: widget.messagesRepository,
          postsRepository: widget.postsRepository ?? WordPressPostsRepository(),
          announcementsRepository: widget.announcementsRepository ?? MockAnnouncementsRepository(),
          liveRepository: widget.liveRepository ?? RealLiveRepository(),
          booksRepository: widget.booksRepository,
          centresRepository: widget.centresRepository,
          eventsRepository: widget.eventsRepository,
          testimonyRepository: widget.testimonyRepository,
          storage: widget.storage,
          notificationService: widget.notificationService,
          onThemeModeChanged: widget.onThemeModeChanged,
        ),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        leading: IconButton(
          icon: Icon(LucideIcons.chevronLeft, color: colors.textPrimary),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'STEP 3 OF 3',
          style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s24,
                vertical: AppSpacing.s20,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - AppSpacing.s40).clamp(0.0, double.infinity),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Listening & Data Preference',
                          style: AppTypography.titleLarge(color: colors.textPrimary),
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        Text(
                          'Choose how sermons stream and download. You can adjust this anytime in More > Data-saver.',
                          style: AppTypography.bodyMedium(color: colors.textSecondary),
                        ),
                        const SizedBox(height: AppSpacing.s24),

                        // Option 1: Save Data
                        _buildOptionCard(
                          title: 'Save Mobile Data (Recommended)',
                          subtitle: 'Standard audio (~24 MB per message). Uses 50% less data while preserving clear speech fidelity.',
                          selected: _preference == AudioQualityPreference.saveData,
                          onTap: () => setState(() => _preference = AudioQualityPreference.saveData),
                          colors: colors,
                        ),

                        const SizedBox(height: AppSpacing.s12),

                        // Option 2: Best Quality
                        _buildOptionCard(
                          title: 'Best Quality',
                          subtitle: 'High definition audio (~48 MB per message). Recommended if you listen primarily on fast Wi-Fi.',
                          selected: _preference == AudioQualityPreference.bestQuality,
                          onTap: () => setState(() => _preference = AudioQualityPreference.bestQuality),
                          colors: colors,
                        ),

                        const SizedBox(height: AppSpacing.s20),

                        // Wi-Fi Only Downloads Switch
                        Container(
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: AppRadii.borderMd,
                            border: Border.all(color: colors.border, width: 1),
                          ),
                          padding: const EdgeInsets.all(AppSpacing.s16),
                          child: Row(
                            children: [
                              Icon(LucideIcons.wifi, color: colors.brand, size: 20),
                              const SizedBox(width: AppSpacing.s12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Download on Wi-Fi only',
                                      style: AppTypography.titleSmall(color: colors.textPrimary),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Prevent message downloads from using mobile data.',
                                      style: AppTypography.caption(color: colors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              Switch.adaptive(
                                value: _wifiOnly,
                                activeThumbColor: colors.brand,
                                onChanged: (val) => setState(() => _wifiOnly = val),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.s24),

                    ElevatedButton(
                      onPressed: _finishOnboarding,
                      child: Text(
                        widget.isReplay ? 'Save & Return' : 'Continue to App',
                        style: AppTypography.labelLarge(color: AppColors.white),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildOptionCard({
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
    required HOFColors colors,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: selected ? colors.brandTint : colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: selected ? colors.brand : colors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.borderMd,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  selected ? LucideIcons.checkCircle2 : LucideIcons.circle,
                  color: selected ? colors.brand : colors.border,
                  size: 22,
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTypography.titleSmall(
                          color: selected ? colors.brand : colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: AppTypography.caption(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
