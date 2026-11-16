import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/connectivity/connectivity_service.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/notifications/device_notification_bridge.dart';
import '../../core/services/notifications/hof_notification_service.dart';
import '../../core/services/repositories/announcements_repository.dart';
import '../../core/services/repositories/books_repository.dart';
import '../../core/services/repositories/centres_repository.dart';
import '../../core/services/repositories/events_repository.dart';
import '../../core/services/repositories/live_repository.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/services/repositories/posts_repository.dart';
import '../../core/services/repositories/testimony_repository.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import 'listening_preference_screen.dart';

class NotificationExplainerScreen extends StatelessWidget {
  final HofNotificationService? notificationService;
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
  final void Function(ThemeMode)? onThemeModeChanged;
  final bool isReplay;

  const NotificationExplainerScreen({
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

  void _navigateNext(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ListeningPreferenceScreen(
          storage: storage,
          connectivityService: connectivityService,
          playerController: playerController,
          downloadManager: downloadManager,
          messagesRepository: messagesRepository,
          postsRepository: postsRepository,
          announcementsRepository: announcementsRepository,
          liveRepository: liveRepository,
          booksRepository: booksRepository,
          centresRepository: centresRepository,
          eventsRepository: eventsRepository,
          testimonyRepository: testimonyRepository,
          notificationService: notificationService,
          onThemeModeChanged: onThemeModeChanged,
          isReplay: isReplay,
        ),
      ),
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
          'STEP 2 OF 3',
          style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s24,
                vertical: AppSpacing.s24,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - AppSpacing.s48).clamp(0.0, double.infinity),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: colors.brandTint,
                            borderRadius: AppRadii.borderMd,
                          ),
                          child: Icon(LucideIcons.bell, size: 28, color: colors.brand),
                        ),
                        const SizedBox(height: AppSpacing.s24),
                        Text(
                          'Never miss a service or message',
                          style: AppTypography.titleLarge(color: colors.textPrimary),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        Text(
                          'Stay informed when Sunday Celebration Service goes live, when a new teaching series is published, or when Camp Meeting updates are shared.\n\nYou can customize or turn off notifications anytime in Settings.',
                          style: AppTypography.bodyLarge(color: colors.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s24),
                    Column(
                      children: [
                        ElevatedButton(
                          onPressed: () async {
                            await storage?.setNotifyLiveServices(true);
                            await storage?.setNotifyNewMessages(true);
                            await storage?.setNotifyCampMeeting(true);
                            await storage?.setNotificationPermissionAsked(true);
                            if (notificationService != null) {
                              await notificationService!.requestPermissionAndSync();
                            } else {
                              await DeviceNotificationBridge().requestPermission();
                            }
                            if (context.mounted) {
                              _navigateNext(context);
                            }
                          },
                          child: Text(
                            'Turn On Reminders',
                            style: AppTypography.labelLarge(color: AppColors.white),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        Center(
                          child: TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(AppSpacing.minTouchTarget, AppSpacing.minTouchTarget),
                            ),
                            onPressed: () {
                              storage?.setNotifyLiveServices(false);
                              storage?.setNotifyNewMessages(false);
                              _navigateNext(context);
                            },
                            child: Text(
                              'Skip for now',
                              style: AppTypography.labelLarge(color: colors.textSecondary),
                            ),
                          ),
                        ),
                      ],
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
}
