import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart';
import '../../core/constants/app_strings.dart';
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
import '../../widgets/common/hof_logo.dart';
import '../shell/app_shell.dart';

class _OnboardingFeature {
  final IconData icon;
  final String label;

  const _OnboardingFeature(this.icon, this.label);
}

class _OnboardingPillar {
  final int index;
  final String stepCode;
  final String pillarName;
  final String timeRange;
  final int startMs;
  final int endMs;
  final String posterAsset;
  final String? scriptGreeting;
  final String title;
  final String subtitle;
  final String quoteText;
  final String quoteRef;
  final List<_OnboardingFeature> features;
  final String buttonLabel;
  final bool isAmberAccent;
  final bool isFinal;

  const _OnboardingPillar({
    required this.index,
    required this.stepCode,
    required this.pillarName,
    required this.timeRange,
    required this.startMs,
    required this.endMs,
    required this.posterAsset,
    this.scriptGreeting,
    required this.title,
    required this.subtitle,
    required this.quoteText,
    required this.quoteRef,
    required this.features,
    required this.buttonLabel,
    required this.isAmberAccent,
    required this.isFinal,
  });
}

const List<_OnboardingPillar> _kOnboardingPillars = [
  _OnboardingPillar(
    index: 0,
    stepCode: '01 OF 04',
    pillarName: 'THE WORD',
    timeRange: '0:00 – 0:08',
    startMs: 0,
    endMs: 8000,
    posterAsset: 'assets/images/hof_pillar_1_word.jpg',
    scriptGreeting: AppStrings.welcomeScript,
    title: 'Rooted in the Counsel of God',
    subtitle:
        'Listen to audio sermons, watch Sunday and Midweek video broadcasts, and study scripture notes wherever you are.',
    quoteText: '“So mightily grew the word of God and prevailed.”',
    quoteRef: 'ACTS 19:20',
    features: [
      _OnboardingFeature(LucideIcons.headphones, 'Audio & Video Sermons'),
      _OnboardingFeature(LucideIcons.download, 'Offline Audio Downloads'),
      _OnboardingFeature(LucideIcons.bookOpen, 'Scripture References'),
    ],
    buttonLabel: 'Next: Worship',
    isAmberAccent: false,
    isFinal: false,
  ),
  _OnboardingPillar(
    index: 1,
    stepCode: '02 OF 04',
    pillarName: 'WORSHIP',
    timeRange: '0:08 – 0:16',
    startMs: 8000,
    endMs: 16000,
    posterAsset: 'assets/images/hof_pillar_2_worship.jpg',
    title: 'United Together in Spirit & Truth',
    subtitle:
        'Join live services on Sundays and Thursdays with the global church family, or switch to audio-only to save mobile data.',
    quoteText: '“Worship the Lord in the beauty of holiness.”',
    quoteRef: 'PSALM 29:2',
    features: [
      _OnboardingFeature(LucideIcons.radio, 'Live Service Broadcasts'),
      _OnboardingFeature(LucideIcons.audioLines, 'Data-Saver Audio Stream'),
      _OnboardingFeature(LucideIcons.bell, 'Service Reminders'),
    ],
    buttonLabel: 'Next: Discipleship',
    isAmberAccent: true,
    isFinal: false,
  ),
  _OnboardingPillar(
    index: 2,
    stepCode: '03 OF 04',
    pillarName: 'DISCIPLESHIP',
    timeRange: '0:16 – 0:24',
    startMs: 16000,
    endMs: 24000,
    posterAsset: 'assets/images/hof_pillar_3_discipleship.jpg',
    title: 'Raising Stronger Believers Daily',
    subtitle:
        'Grow in grace through pastoral articles, books by Rev. Peter Alabi, and fellowship centres near your neighbourhood.',
    quoteText: '“For the perfecting of the saints, for the edifying of the body.”',
    quoteRef: 'EPHESIANS 4:12',
    features: [
      _OnboardingFeature(LucideIcons.fileText, 'Articles & Devotionals'),
      _OnboardingFeature(LucideIcons.bookMarked, 'Books by Rev. Peter Alabi'),
      _OnboardingFeature(LucideIcons.mapPin, 'Fellowship Centres'),
    ],
    buttonLabel: 'Next: Healing',
    isAmberAccent: false,
    isFinal: false,
  ),
  _OnboardingPillar(
    index: 3,
    stepCode: '04 OF 04',
    pillarName: 'HEALING',
    timeRange: '0:24 – 0:32',
    startMs: 24000,
    endMs: 32900,
    posterAsset: 'assets/images/hof_pillar_4_healing.jpg',
    title: 'Demonstrating God’s Power',
    subtitle:
        'Send prayer requests to pastoral staff, share testimonies of God’s faithfulness, and stay connected to church life.',
    quoteText: '“And the power of the Lord was present to heal them.”',
    quoteRef: 'LUKE 5:17',
    features: [
      _OnboardingFeature(LucideIcons.heartHandshake, 'Pastoral Prayer Requests'),
      _OnboardingFeature(LucideIcons.messageSquareQuote, 'Share Your Testimony'),
      _OnboardingFeature(LucideIcons.heart, 'Give & Connect'),
    ],
    buttonLabel: 'Enter Heritage of Faith',
    isAmberAccent: true,
    isFinal: true,
  ),
];

class WelcomeScreen extends StatefulWidget {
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
  final HofNotificationService? notificationService;
  final VideoPlayerController? preloadedVideoController;
  final bool isReplay;

  const WelcomeScreen({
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
    this.onThemeModeChanged,
    this.notificationService,
    this.preloadedVideoController,
    this.isReplay = false,
  });

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with WidgetsBindingObserver {
  static const String videoAssetPath = 'assets/videos/hof_welcome_reel.mp4';

  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _isMuted = true;
  bool _isPlaying = true;
  int _currentPillarIndex = 0;
  double _chapterProgress = 0.35;

  bool get _isTestEnv => !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  _OnboardingPillar get _activePillar => _kOnboardingPillars[_currentPillarIndex];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupVideo();
  }

  Future<void> _setupVideo() async {
    if (_isTestEnv) return;

    final controller = widget.preloadedVideoController ??
        VideoPlayerController.asset(
          videoAssetPath,
          videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
        );

    _videoController = controller;
    controller.addListener(_onVideoTick);

    try {
      if (!controller.value.isInitialized) {
        await controller.initialize();
      }
      if (!mounted) return;
      await controller.setLooping(true);
      await controller.setVolume(_isMuted ? 0.0 : 1.0);
      await controller.play();
      if (mounted) {
        setState(() {
          _isVideoInitialized = true;
          _isPlaying = controller.value.isPlaying;
        });
      }
    } catch (e) {
      debugPrint('Welcome video initialization fallback to poster: $e');
    }
  }

  void _onVideoTick() {
    final controller = _videoController;
    if (controller == null || !mounted || !controller.value.isInitialized) return;

    final positionMs = controller.value.position.inMilliseconds;
    final playing = controller.value.isPlaying;

    int nextIndex = 0;
    for (int i = _kOnboardingPillars.length - 1; i >= 0; i--) {
      if (positionMs >= _kOnboardingPillars[i].startMs) {
        nextIndex = i;
        break;
      }
    }

    final pillar = _kOnboardingPillars[nextIndex];
    final spanMs = (pillar.endMs - pillar.startMs).clamp(1, 60000);
    final nextChapterProgress = ((positionMs - pillar.startMs) / spanMs).clamp(0.0, 1.0);

    if (nextIndex != _currentPillarIndex ||
        (nextChapterProgress - _chapterProgress).abs() > 0.02 ||
        playing != _isPlaying) {
      setState(() {
        _currentPillarIndex = nextIndex;
        _chapterProgress = nextChapterProgress;
        _isPlaying = playing;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      controller.pause();
    } else if (state == AppLifecycleState.resumed && _isPlaying) {
      controller.play();
    }
  }

  Future<void> _selectPillar(int index) async {
    final clamped = index.clamp(0, _kOnboardingPillars.length - 1);
    final targetPillar = _kOnboardingPillars[clamped];
    setState(() {
      _currentPillarIndex = clamped;
      _chapterProgress = 0.25;
    });

    final controller = _videoController;
    if (controller != null && controller.value.isInitialized) {
      await controller.seekTo(Duration(milliseconds: targetPillar.startMs));
    }
  }

  Future<void> _toggleMute() async {
    final nextMuted = !_isMuted;
    setState(() => _isMuted = nextMuted);
    final controller = _videoController;
    if (controller != null && controller.value.isInitialized) {
      await controller.setVolume(nextMuted ? 0.0 : 1.0);
    }
  }

  Future<void> _togglePlayPause() async {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) {
      setState(() => _isPlaying = !_isPlaying);
      return;
    }
    if (controller.value.isPlaying) {
      await controller.pause();
      setState(() => _isPlaying = false);
    } else {
      await controller.play();
      setState(() => _isPlaying = true);
    }
  }

  Future<void> _finishOnboarding() async {
    await _videoController?.pause();
    await widget.storage?.setOnboardingCompleted(true);
    if (!mounted) return;

    if (widget.isReplay) {
      Navigator.of(context).pop();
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

  Future<void> _handlePrimaryAction() async {
    if (_activePillar.isFinal) {
      await _finishOnboarding();
    } else {
      await _selectPillar(_currentPillarIndex + 1);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _videoController?.removeListener(_onVideoTick);
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final pillar = _activePillar;
    final accentColor = pillar.isAmberAccent ? colors.accentText : colors.brand;
    final accentFillBg = pillar.isAmberAccent ? colors.accentFill : colors.brand;
    final accentBadgeBg = pillar.isAmberAccent ? colors.surfaceAlt : colors.brandTint;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s16,
                vertical: AppSpacing.s12,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - AppSpacing.s24).clamp(0.0, double.infinity),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Top Brand Header + Skip Action
                        Row(
                          children: [
                            const HofLogo(height: 28),
                            const SizedBox(width: AppSpacing.s8),
                            Expanded(
                              child: Text(
                                "God's Heritage of Faith",
                                style: AppTypography.titleSmall(
                                  color: colors.textPrimary,
                                  weight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: AppRadii.borderSm,
                                onTap: _finishOnboarding,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: AppSpacing.minTouchTarget,
                                    minWidth: AppSpacing.minTouchTarget,
                                  ),
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.s12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.surfaceAlt,
                                        borderRadius: AppRadii.borderSm,
                                        border: Border.all(color: colors.border),
                                      ),
                                      child: Text(
                                        widget.isReplay ? 'Close' : 'Skip',
                                        style: AppTypography.labelMedium(
                                          color: colors.textSecondary,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: AppSpacing.s8),

                        // 2. 4-Segment Story Progress Bar
                        Row(
                          children: List.generate(_kOnboardingPillars.length, (idx) {
                            final double fillFraction;
                            if (idx < _currentPillarIndex) {
                              fillFraction = 1.0;
                            } else if (idx == _currentPillarIndex) {
                              fillFraction = _chapterProgress.clamp(0.15, 1.0);
                            } else {
                              fillFraction = 0.0;
                            }

                            final barColor = idx == _currentPillarIndex && pillar.isAmberAccent
                                ? colors.accentFill
                                : colors.brand;

                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: idx < _kOnboardingPillars.length - 1 ? 6.0 : 0.0,
                                ),
                                child: ClipRRect(
                                  borderRadius: AppRadii.borderFull,
                                  child: LinearProgressIndicator(
                                    value: fillFraction,
                                    minHeight: 4,
                                    backgroundColor: colors.border,
                                    valueColor: AlwaysStoppedAnimation<Color>(barColor),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),

                        const SizedBox(height: AppSpacing.s12),

                        // 3. Unified 16:9 Cinema Stage + 4-Pillar Interactive Chapter Strip
                        Container(
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: AppRadii.borderLg,
                            border: Border.all(color: colors.border, width: 1),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AspectRatio(
                                aspectRatio: 16 / 9,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    // Authentic Pillar Frame Poster
                                    Image.asset(
                                      pillar.posterAsset,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Image.asset(
                                        'assets/images/hof_welcome_poster.jpg',
                                        fit: BoxFit.cover,
                                      ),
                                    ),

                                    // Live Hardware-Decoded Video Layer
                                    if (_isVideoInitialized && _videoController != null)
                                      VideoPlayer(_videoController!),

                                    // Top-Left Live Chapter Timestamp Pill
                                    Positioned(
                                      left: AppSpacing.s8,
                                      top: AppSpacing.s8,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.s8,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.darkBg.withValues(alpha: 0.86),
                                          borderRadius: AppRadii.borderSm,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 6,
                                              height: 6,
                                              decoration: BoxDecoration(
                                                color: pillar.isAmberAccent
                                                    ? colors.accentFill
                                                    : colors.success,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              '${pillar.pillarName} • ${pillar.timeRange}',
                                              style: AppTypography.caption(
                                                color: AppColors.white,
                                                weight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),

                                    // Top-Right Sound Toggle Pill (48dp touch target)
                                    Positioned(
                                      right: AppSpacing.s4,
                                      top: 0,
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          borderRadius: AppRadii.borderSm,
                                          onTap: _toggleMute,
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              minHeight: AppSpacing.minTouchTarget,
                                              minWidth: AppSpacing.minTouchTarget,
                                            ),
                                            child: Center(
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: AppSpacing.s8,
                                                  vertical: 5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.darkBg.withValues(alpha: 0.86),
                                                  borderRadius: AppRadii.borderSm,
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      _isMuted
                                                          ? LucideIcons.volumeX
                                                          : LucideIcons.volume2,
                                                      size: 14,
                                                      color: AppColors.white,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Text(
                                                      _isMuted ? 'Tap for sound' : 'Sound on',
                                                      style: AppTypography.caption(
                                                        color: AppColors.white,
                                                        weight: FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Bottom-Right Play/Pause Circle Button (48dp touch target)
                                    Positioned(
                                      right: AppSpacing.s4,
                                      bottom: AppSpacing.s4,
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          borderRadius: AppRadii.borderFull,
                                          onTap: _togglePlayPause,
                                          child: SizedBox(
                                            width: AppSpacing.minTouchTarget,
                                            height: AppSpacing.minTouchTarget,
                                            child: Center(
                                              child: Container(
                                                width: 30,
                                                height: 30,
                                                decoration: BoxDecoration(
                                                  color: AppColors.darkBg.withValues(alpha: 0.86),
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Icon(
                                                  _isPlaying
                                                      ? LucideIcons.pause
                                                      : LucideIcons.play,
                                                  size: 14,
                                                  color: AppColors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // 4-Pillar Interactive Chapter Selector Strip
                              Container(
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  border: Border(
                                    top: BorderSide(color: colors.border, width: 1),
                                  ),
                                ),
                                child: Row(
                                  children: List.generate(_kOnboardingPillars.length, (idx) {
                                    final item = _kOnboardingPillars[idx];
                                    final isSelected = idx == _currentPillarIndex;
                                    final activeBg = item.isAmberAccent
                                        ? colors.accentFill
                                        : colors.brand;
                                    final activeText = item.isAmberAccent
                                        ? colors.accentDarkText
                                        : AppColors.white;

                                    return Expanded(
                                      child: Material(
                                        color: isSelected ? activeBg : colors.surface,
                                        child: InkWell(
                                          onTap: () => _selectPillar(idx),
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              minHeight: AppSpacing.minTouchTarget,
                                            ),
                                            child: Center(
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                                child: Text(
                                                  item.pillarName,
                                                  textAlign: TextAlign.center,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: AppTypography.caption(
                                                    color: isSelected
                                                        ? activeText
                                                        : colors.textSecondary,
                                                    weight: isSelected
                                                        ? FontWeight.w700
                                                        : FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: AppSpacing.s16),

                        // 4. Pillar Eyebrow Badge + Optional Script Greeting (Screen 1 only)
                        Wrap(
                          spacing: AppSpacing.s8,
                          runSpacing: AppSpacing.s4,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.s8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: accentBadgeBg,
                                borderRadius: AppRadii.borderSm,
                              ),
                              child: Text(
                                'PILLAR ${pillar.stepCode} • ${pillar.pillarName}',
                                style: AppTypography.labelSmall(
                                  color: accentColor,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (pillar.scriptGreeting != null)
                              Text(
                                pillar.scriptGreeting!,
                                style: AppTypography.scriptMoment(color: colors.accentText)
                                    .copyWith(fontSize: 22),
                              ),
                          ],
                        ),

                        const SizedBox(height: AppSpacing.s8),

                        // 5. Editorial Serif Title
                        Text(
                          pillar.title,
                          style: AppTypography.bodyEditorial(
                            color: colors.textPrimary,
                            fontSize: 24,
                            weight: FontWeight.w700,
                          ).copyWith(height: 1.25),
                        ),

                        const SizedBox(height: AppSpacing.s8),

                        // 6. Warm Pastoral Body Copy
                        Text(
                          pillar.subtitle,
                          style: AppTypography.bodyMedium(color: colors.textSecondary),
                        ),

                        const SizedBox(height: AppSpacing.s12),

                        // 7. Feature Highlights Card
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.s12),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: AppRadii.borderMd,
                            border: Border.all(color: colors.border),
                          ),
                          child: Column(
                            children: List.generate(pillar.features.length, (fIdx) {
                              final feat = pillar.features[fIdx];
                              return Padding(
                                padding: EdgeInsets.only(
                                  bottom: fIdx < pillar.features.length - 1 ? AppSpacing.s8 : 0,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 26,
                                      height: 26,
                                      decoration: BoxDecoration(
                                        color: accentBadgeBg,
                                        borderRadius: AppRadii.borderSm,
                                      ),
                                      child: Icon(
                                        feat.icon,
                                        size: 14,
                                        color: accentColor,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.s12),
                                    Expanded(
                                      child: Text(
                                        feat.label,
                                        style: AppTypography.bodyMedium(
                                          color: colors.textPrimary,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      LucideIcons.check,
                                      size: 14,
                                      color: accentColor,
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ),
                        ),

                        const SizedBox(height: AppSpacing.s12),

                        // 8. Scripture Anchor Quote
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                width: 3,
                                decoration: BoxDecoration(
                                  color: accentFillBg,
                                  borderRadius: AppRadii.borderFull,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.s8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      pillar.quoteText,
                                      style: AppTypography.bodyScripture(
                                        color: colors.textPrimary,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      pillar.quoteRef,
                                      style: AppTypography.caption(
                                        color: colors.textMuted,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.s16),

                    // 9. Bottom Navigation Action Row
                    Row(
                      children: [
                        if (_currentPillarIndex > 0) ...[
                          Material(
                            color: colors.surface,
                            borderRadius: AppRadii.borderMd,
                            child: InkWell(
                              borderRadius: AppRadii.borderMd,
                              onTap: () => _selectPillar(_currentPillarIndex - 1),
                              child: Container(
                                width: AppSpacing.minTouchTarget,
                                height: AppSpacing.minTouchTarget,
                                decoration: BoxDecoration(
                                  borderRadius: AppRadii.borderMd,
                                  border: Border.all(color: colors.border),
                                ),
                                child: Icon(
                                  LucideIcons.arrowLeft,
                                  size: 18,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.s12),
                        ],
                        Expanded(
                          child: SizedBox(
                            height: AppSpacing.minTouchTarget,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: pillar.isFinal
                                    ? colors.accentFill
                                    : colors.brand,
                                foregroundColor: pillar.isFinal
                                    ? colors.accentDarkText
                                    : AppColors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadii.borderMd,
                                ),
                                elevation: 0,
                              ),
                              onPressed: _handlePrimaryAction,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      pillar.buttonLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.labelLarge(
                                        color: pillar.isFinal
                                            ? colors.accentDarkText
                                            : AppColors.white,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.s8),
                                  Icon(
                                    pillar.isFinal
                                        ? LucideIcons.arrowUpRight
                                        : LucideIcons.arrowRight,
                                    size: 16,
                                    color: pillar.isFinal
                                        ? colors.accentDarkText
                                        : AppColors.white,
                                  ),
                                ],
                              ),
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
