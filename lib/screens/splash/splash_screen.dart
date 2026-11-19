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
import '../../widgets/common/hof_logo.dart';
import '../first_run/welcome_screen.dart';
import '../shell/app_shell.dart';

class SplashScreen extends StatefulWidget {
  static const String splashVideoAsset = 'assets/videos/hof_splash_logo.mp4';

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
  final VideoPlayerController? preloadedVideoController;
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
    this.preloadedVideoController,
    this.forceOnboarding = false,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fallbackAnimController;
  late final Animation<double> _fallbackFadeAnim;
  late final Animation<double> _fallbackScaleAnim;

  VideoPlayerController? _splashVideoController;
  Timer? _navigationTimer;
  bool _isVideoReady = false;
  bool _hasVideoFailed = false;
  bool _hasNavigated = false;

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  bool get _shouldShowOnboarding {
    if (widget.forceOnboarding) return true;
    if (_isTestEnv) return false;
    final onboarded = widget.storage?.isOnboardingCompleted() ?? false;
    return !onboarded;
  }

  @override
  void initState() {
    super.initState();
    _fallbackAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _fallbackFadeAnim = CurvedAnimation(
      parent: _fallbackAnimController,
      curve: Curves.easeOut,
    );
    _fallbackScaleAnim = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _fallbackAnimController,
        curve: Curves.easeOutCubic,
      ),
    );

    if (_isTestEnv) {
      _fallbackAnimController.forward();
      _navigationTimer = Timer(
        const Duration(milliseconds: 1400),
        _navigateNext,
      );
    } else {
      final preloaded = widget.preloadedVideoController;
      if (preloaded != null && preloaded.value.isInitialized) {
        _splashVideoController = preloaded;
        preloaded.addListener(_onVideoTick);
        _isVideoReady = true;
        unawaited(preloaded.play());
      } else {
        _startSplashVideo();
      }
      // Safety ceiling beyond the 5.53s 1.0x animation so slow decoders never hang.
      _navigationTimer = Timer(
        const Duration(milliseconds: 6400),
        _navigateNext,
      );
    }
  }

  Future<void> _startSplashVideo() async {
    try {
      final controller = widget.preloadedVideoController ??
          VideoPlayerController.asset(
            SplashScreen.splashVideoAsset,
            videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
          );
      _splashVideoController = controller;
      controller.addListener(_onVideoTick);

      if (!controller.value.isInitialized) {
        await controller.initialize();
        await controller.setLooping(false);
        await controller.setVolume(0.0);
      }

      if (!mounted || _hasNavigated) {
        controller.removeListener(_onVideoTick);
        await controller.dispose();
        return;
      }

      setState(() => _isVideoReady = true);
      await controller.play();
    } catch (e) {
      debugPrint('Splash video unavailable, using static logo fallback: $e');
      if (!mounted || _hasNavigated) return;
      setState(() => _hasVideoFailed = true);
      _fallbackAnimController.forward();
      _navigationTimer?.cancel();
      _navigationTimer = Timer(
        const Duration(milliseconds: 1200),
        _navigateNext,
      );
    }
  }

  void _onVideoTick() {
    if (_hasNavigated) return;
    final value = _splashVideoController?.value;
    if (value == null || !value.isInitialized) return;
    final duration = value.duration;
    if (duration > Duration.zero &&
        value.position >= duration - const Duration(milliseconds: 50)) {
      _navigateNext();
    }
  }

  void _navigateNext() {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;
    _navigationTimer?.cancel();

    // Release hardware decoder immediately before WelcomeScreen/AppShell mounts.
    final controller = _splashVideoController;
    _splashVideoController = null;
    if (controller != null) {
      controller.removeListener(_onVideoTick);
      controller.dispose();
    }

    final Widget nextScreen;
    if (_shouldShowOnboarding) {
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
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (context, animation, secondaryAnimation) => nextScreen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _fallbackAnimController.dispose();
    final controller = _splashVideoController;
    _splashVideoController = null;
    controller?.removeListener(_onVideoTick);
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const splashBg = AppColors.splashStudioBg;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: splashBg,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _navigateNext,
        child: Scaffold(
          backgroundColor: splashBg,
          body: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    final controller = _splashVideoController;
    if (_isVideoReady && controller != null) {
      final rawSize = controller.value.size;
      final size = (rawSize.width > 0 && rawSize.height > 0)
          ? rawSize
          : const Size(720, 1280);
      return SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: VideoPlayer(controller),
          ),
        ),
      );
    }

    if (_hasVideoFailed || _isTestEnv) {
      return Center(
        child: FadeTransition(
          opacity: _fallbackFadeAnim,
          child: ScaleTransition(
            scale: _fallbackScaleAnim,
            child: HofLogo(
              width: 170,
              height: 170,
              color: AppColors.lightBrandDark,
              fallbackBuilder: (_) => const SizedBox.shrink(),
            ),
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
