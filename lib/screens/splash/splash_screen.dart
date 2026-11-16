import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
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
import '../../core/services/repositories/posts_repository.dart';
import '../../core/services/repositories/testimony_repository.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/hof_logo.dart';
import '../first_run/welcome_screen.dart';
import '../shell/app_shell.dart';

class SplashScreen extends StatefulWidget {
  final PlayerController playerController;
  final ConnectivityService connectivityService;
  final DownloadManager downloadManager;
  final MessagesRepository messagesRepository;
  final PostsRepository postsRepository;
  final AnnouncementsRepository announcementsRepository;
  final LiveRepository liveRepository;
  final BooksRepository? booksRepository;
  final CentresRepository? centresRepository;
  final EventsRepository? eventsRepository;
  final TestimonyRepository? testimonyRepository;
  final LocalStorage? storage;
  final HofNotificationService? notificationService;
  final void Function(ThemeMode)? onThemeModeChanged;
  final bool forceOnboarding;

  const SplashScreen({
    super.key,
    required this.playerController,
    required this.connectivityService,
    required this.downloadManager,
    required this.messagesRepository,
    required this.postsRepository,
    required this.announcementsRepository,
    required this.liveRepository,
    this.booksRepository,
    this.centresRepository,
    this.eventsRepository,
    this.testimonyRepository,
    this.storage,
    this.notificationService,
    this.onThemeModeChanged,
    this.forceOnboarding = false,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<double> _scaleAnim;
  VideoPlayerController? _preloadedVideoController;
  bool _handedOffController = false;

  bool get _isTestEnv => !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  bool get _shouldShowOnboarding {
    if (widget.forceOnboarding) return true;
    if (_isTestEnv) return false;
    final onboarded = widget.storage?.isOnboardingCompleted() ?? false;
    return !onboarded;
  }

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );

    _scaleAnim = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeOutCubic,
      ),
    );

    _animController.forward();
    _prewarmVideoIfFirstRun();
    _scheduleNavigation();
  }

  Future<void> _prewarmVideoIfFirstRun() async {
    if (!_shouldShowOnboarding || _isTestEnv) return;
    try {
      final controller = VideoPlayerController.asset(
        'assets/videos/hof_welcome_reel.mp4',
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      _preloadedVideoController = controller;
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0.0);
    } catch (e) {
      debugPrint('Splash video pre-warm skipped: $e');
    }
  }

  void _scheduleNavigation() {
    Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;

      final Widget nextScreen;
      if (_shouldShowOnboarding) {
        _handedOffController = true;
        nextScreen = WelcomeScreen(
          storage: widget.storage,
          connectivityService: widget.connectivityService,
          playerController: widget.playerController,
          downloadManager: widget.downloadManager,
          messagesRepository: widget.messagesRepository,
          postsRepository: widget.postsRepository,
          announcementsRepository: widget.announcementsRepository,
          liveRepository: widget.liveRepository,
          booksRepository: widget.booksRepository,
          centresRepository: widget.centresRepository,
          eventsRepository: widget.eventsRepository,
          testimonyRepository: widget.testimonyRepository,
          onThemeModeChanged: widget.onThemeModeChanged,
          notificationService: widget.notificationService,
          preloadedVideoController: _preloadedVideoController,
        );
      } else {
        nextScreen = AppShell(
          playerController: widget.playerController,
          connectivityService: widget.connectivityService,
          downloadManager: widget.downloadManager,
          messagesRepository: widget.messagesRepository,
          postsRepository: widget.postsRepository,
          announcementsRepository: widget.announcementsRepository,
          liveRepository: widget.liveRepository,
          booksRepository: widget.booksRepository,
          centresRepository: widget.centresRepository,
          eventsRepository: widget.eventsRepository,
          testimonyRepository: widget.testimonyRepository,
          storage: widget.storage,
          onThemeModeChanged: widget.onThemeModeChanged,
          notificationService: widget.notificationService,
        );
      }

      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (context, animation, secondaryAnimation) => nextScreen,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      );
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    if (!_handedOffController) {
      _preloadedVideoController?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const splashBg = AppColors.lightBrandDark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: splashBg,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: splashBg,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s24,
                  vertical: AppSpacing.s16,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - AppSpacing.s32).clamp(0.0, double.infinity),
                  ),
                  child: Center(
                    child: FadeTransition(
                      opacity: _fadeAnim,
                      child: ScaleTransition(
                        scale: _scaleAnim,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Church Insignia Seal (fixed white on deep church navy)
                            HofLogo(
                              width: 140,
                              height: 140,
                              color: AppColors.white,
                              fallbackBuilder: (_) => Container(
                                width: 140,
                                height: 140,
                                decoration: BoxDecoration(
                                  color: AppColors.white.withValues(alpha: 0.14),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.church,
                                  color: AppColors.white,
                                  size: 64,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.s24),

                            // Apostolic Script Greeting (Strictly max 1 phrase per rules)
                            Text(
                              'Grace and Peace.',
                              textAlign: TextAlign.center,
                              style: AppTypography.scriptMoment(color: AppColors.white),
                            ),
                            const SizedBox(height: AppSpacing.s8),

                            // Church Title
                            Text(
                              'Heritage of Faith Church',
                              textAlign: TextAlign.center,
                              style: AppTypography.titleLarge(color: AppColors.white),
                            ),
                            const SizedBox(height: 4),

                            // Mandate Subtitle
                            Text(
                              'Raising Stronger Believers, Families, Local Churches',
                              textAlign: TextAlign.center,
                              style: AppTypography.caption(color: AppColors.lightBrandTint),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
