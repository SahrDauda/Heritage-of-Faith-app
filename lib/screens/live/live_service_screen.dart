import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../../core/models/live_status.dart';
import '../../core/models/message.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/repositories/live_repository.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/services/share/app_share.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/utils/screen_orientation.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/dialogs/external_link_sheet.dart';
import '../../widgets/player/in_card_media_player.dart';
import '../../widgets/player/youtube_sync_helper.dart';

class LiveServiceScreen extends StatefulWidget {
  final LiveRepository liveRepository;
  final MessagesRepository messagesRepository;
  final PlayerController playerController;
  final DownloadManager downloadManager;
  final LocalStorage? storage;
  final bool initialAudioOnly;

  const LiveServiceScreen({
    super.key,
    required this.liveRepository,
    required this.messagesRepository,
    required this.playerController,
    required this.downloadManager,
    this.storage,
    this.initialAudioOnly = false,
  });

  @override
  State<LiveServiceScreen> createState() => _LiveServiceScreenState();
}

class _LiveServiceScreenState extends State<LiveServiceScreen> {
  LiveStatus _liveStatus = const LiveStatus(state: LiveState.offline);
  bool _isLoading = true;
  bool _notifyLive = true;
  bool _audioOnlyMode = false;
  bool _isPlaying = true;
  bool _isMuted = false;
  double _playbackRate = 1.0;
  Duration _position = Duration.zero;
  Duration _duration = const Duration(hours: 2);
  Timer? _countdownTimer;
  Duration _timeUntilStart = Duration.zero;
  String? _liveAudioMessageId;

  YoutubePlayerController? _youtubeController;
  final YoutubePlaybackSync _youtubeSync = YoutubePlaybackSync();

  @override
  void initState() {
    super.initState();
    unawaited(ScreenOrientation.allowVideoRotation());
    _notifyLive = widget.storage?.getNotifyLiveServices() ?? true;
    _audioOnlyMode = widget.initialAudioOnly;
    widget.playerController.addListener(_onPlayerControllerChanged);
    _loadLiveStatus();
  }

  @override
  void didUpdateWidget(covariant LiveServiceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playerController != widget.playerController) {
      oldWidget.playerController.removeListener(_onPlayerControllerChanged);
      widget.playerController.addListener(_onPlayerControllerChanged);
    }
  }

  void _disposeYoutubeController() {
    _youtubeController?.removeListener(_onYoutubeTick);
    _youtubeController?.dispose();
    _youtubeController = null;
    _youtubeSync.reset();
  }

  @override
  void dispose() {
    unawaited(ScreenOrientation.lockPortrait());
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    widget.playerController.removeListener(_onPlayerControllerChanged);
    _disposeYoutubeController();
    _countdownTimer?.cancel();
    super.dispose();
  }

  bool _lastAudioBuffering = false;
  String? _lastAudioError;

  void _onPlayerControllerChanged() {
    if (!mounted || !_audioOnlyMode) return;
    final pc = widget.playerController;
    final isOwnActive = pc.currentMessage?.id == _liveAudioMessageId;
    final nextPlaying = isOwnActive && pc.isPlaying;
    final nextBuffering = isOwnActive && pc.isBuffering;
    final nextError = isOwnActive ? pc.playbackErrorMessage : null;
    final nextDur = pc.duration.inSeconds > 0 ? pc.duration : _duration;
    if (nextPlaying != _isPlaying ||
        nextBuffering != _lastAudioBuffering ||
        nextError != _lastAudioError ||
        (pc.position.inSeconds - _position.inSeconds).abs() >= 1 ||
        nextDur.inSeconds != _duration.inSeconds ||
        pc.isMuted != _isMuted ||
        pc.speed != _playbackRate) {
      setState(() {
        _isPlaying = nextPlaying;
        _lastAudioBuffering = nextBuffering;
        _lastAudioError = nextError;
        if (isOwnActive) {
          _position = pc.position;
          _duration = nextDur;
        }
        _isMuted = pc.isMuted;
        _playbackRate = pc.speed;
      });
    }
  }

  void _onYoutubeTick() {
    final ctrl = _youtubeController;
    if (ctrl == null || !mounted) return;
    _youtubeSync.flushIfReady(ctrl);
    if (_audioOnlyMode) return;
    final val = ctrl.value;
    if (!val.isReady) return;
    final playing = val.isPlaying;
    final pos = _youtubeSync.shouldIgnoreStalePosition(val.position)
        ? _position
        : val.position;
    final dur = val.metaData.duration.inSeconds > 0
        ? val.metaData.duration
        : _duration;

    if (playing != _isPlaying ||
        (pos.inSeconds - _position.inSeconds).abs() >= 1 ||
        dur.inSeconds != _duration.inSeconds) {
      setState(() {
        _isPlaying = playing;
        _position = pos;
        _duration = dur;
      });
    }
  }

  bool _isFullscreenExpanded = false;

  void _toggleOrientation() {
    final mediaSize = MediaQuery.sizeOf(context);
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final isFullscreenStage = !_audioOnlyMode &&
        (isLandscape && (mediaSize.height < 560 || _isFullscreenExpanded));
    if (isFullscreenStage) {
      _isFullscreenExpanded = false;
      unawaited(ScreenOrientation.lockPortrait());
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    } else {
      _isFullscreenExpanded = true;
      unawaited(ScreenOrientation.forceLandscape());
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    }
    setState(() {});
  }

  Future<void> _loadLiveStatus() async {
    try {
      final status = await widget.liveRepository.getLiveStatus();
      if (mounted) {
        setState(() {
          _liveStatus = status;
          _isLoading = false;
        });
        final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
        if (status.isLive) {
          if (_audioOnlyMode) {
            _switchToAudio();
          } else if (!isTest && status.youtubeVideoId != null && status.youtubeVideoId!.isNotEmpty) {
            _initYoutubePlayer(status.youtubeVideoId!);
          }
        }
        if (status.isStartingSoon && status.scheduledStartTime != null) {
          _startCountdown(status.scheduledStartTime!);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Message _buildLiveAudioMessage() {
    final videoId = _liveStatus.youtubeVideoId ?? '';
    return Message(
      id: 'live_service_${videoId.isNotEmpty ? videoId : 'mixlr'}',
      title: _liveStatus.streamTitle.isNotEmpty ? _liveStatus.streamTitle : 'Live Service',
      speaker: 'Heritage of Faith Church',
      date: DateTime.now(),
      seriesId: 'live_service',
      partNumber: 1,
      scriptureRef: 'Live Broadcast',
      scriptureTranslation: 'NKJV',
      duration: const Duration(hours: 3),
      youtubeVideoId: videoId,
      audioUrl: _liveStatus.audioStreamUrl ?? 'https://listen.mixlr.com/8ab52fbebd925e2c2e98f8aa6d66028b',
      standardAudioSizeBytes: 25165824,
      highAudioSizeBytes: 50331648,
      thumbnailUrl: videoId.isNotEmpty ? 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg' : '',
      description: _liveStatus.streamDescription,
    );
  }

  Future<void> _switchToAudio() async {
    final pc = widget.playerController;
    _youtubeController?.pause();
    _disposeYoutubeController();
    final msg = _buildLiveAudioMessage();
    _liveAudioMessageId = msg.id;
    if (pc.speed != _playbackRate) {
      unawaited(pc.setSpeed(_playbackRate));
    }
    if (pc.isMuted != _isMuted) {
      unawaited(pc.setMuted(_isMuted));
    }
    setState(() {
      _audioOnlyMode = true;
      _isPlaying = true;
    });
    await pc.playMessage(msg);
  }

  Future<void> _switchToVideo() async {
    final pc = widget.playerController;
    _playbackRate = pc.speed;
    _isMuted = pc.isMuted;
    if (pc.isPlaying) {
      unawaited(pc.pause());
    }
    setState(() {
      _audioOnlyMode = false;
      _isPlaying = true;
    });
    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (_youtubeController == null && !isTest && _liveStatus.youtubeVideoId != null && _liveStatus.youtubeVideoId!.isNotEmpty) {
      _initYoutubePlayer(_liveStatus.youtubeVideoId!);
    } else if (_isPlaying) {
      _youtubeSync.seekAndPlay(
        _youtubeController,
        play: true,
        rate: _playbackRate,
        mute: _isMuted,
      );
    }
  }

  void _toggleAudioMode() {
    if (_audioOnlyMode) {
      _switchToVideo();
    } else {
      _switchToAudio();
    }
  }

  void _togglePlayPause() {
    if (_audioOnlyMode || _youtubeController == null) {
      final pc = widget.playerController;
      if (_isPlaying && pc.isPlaying) {
        setState(() => _isPlaying = false);
        pc.pause();
      } else {
        final msg = _buildLiveAudioMessage();
        _liveAudioMessageId = msg.id;
        setState(() => _isPlaying = true);
        pc.playMessage(msg);
      }
      return;
    }

    final ctrl = _youtubeController!;
    final nextPlaying = ctrl.value.isReady ? !ctrl.value.isPlaying : !_isPlaying;
    if (nextPlaying && widget.playerController.isPlaying) {
      widget.playerController.pause();
    }
    setState(() => _isPlaying = nextPlaying);
    if (nextPlaying) {
      ctrl.play();
    } else {
      ctrl.pause();
    }
  }

  void _seekRelative(int deltaSeconds) {
    final maxSec = _duration.inSeconds > 0 ? _duration.inSeconds : 7200;
    final target = Duration(seconds: (_position.inSeconds + deltaSeconds).clamp(0, maxSec));
    setState(() => _position = target);
    if (_audioOnlyMode || _youtubeController == null) {
      widget.playerController.seek(target);
    } else {
      _youtubeSync.markSeek(target);
      _youtubeController?.seekTo(target);
    }
  }

  void _seekTo(double seconds) {
    final target = Duration(seconds: seconds.round());
    setState(() => _position = target);
    if (_audioOnlyMode || _youtubeController == null) {
      widget.playerController.seek(target);
    } else {
      _youtubeSync.markSeek(target);
      _youtubeController?.seekTo(target);
    }
  }

  void _cyclePlaybackRate() {
    const rates = [1.0, 1.25, 1.5, 2.0];
    final idx = rates.indexOf(_playbackRate);
    final next = rates[(idx + 1) % rates.length];
    setState(() => _playbackRate = next);
    if (_audioOnlyMode || _youtubeController == null) {
      widget.playerController.setSpeed(next);
    } else {
      _youtubeController?.setPlaybackRate(next);
    }
  }

  void _toggleMute() {
    final nextMuted = !_isMuted;
    setState(() => _isMuted = nextMuted);
    if (_audioOnlyMode || _youtubeController == null) {
      widget.playerController.setMuted(nextMuted);
    } else {
      final ctrl = _youtubeController;
      if (ctrl != null) {
        if (nextMuted) {
          ctrl.mute();
        } else {
          ctrl.unMute();
        }
      }
    }
  }

  void _initYoutubePlayer(String videoId) {
    if (widget.playerController.isPlaying) {
      unawaited(widget.playerController.pause());
    }
    _youtubeController?.removeListener(_onYoutubeTick);
    _youtubeController?.dispose();
    _youtubeSync.queueInitial(rate: _playbackRate, mute: _isMuted);
    _youtubeController = YoutubePlayerController(
      initialVideoId: videoId,
      flags: YoutubePlayerFlags(
        autoPlay: true,
        hideControls: true,
        mute: _isMuted,
        enableCaption: false,
        useHybridComposition: true,
      ),
    )..addListener(_onYoutubeTick);
    _isPlaying = true;
  }

  void _startCountdown(DateTime startTime) {
    _countdownTimer?.cancel();
    _updateTimeUntil(startTime);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateTimeUntil(startTime);
    });
  }

  void _updateTimeUntil(DateTime startTime) {
    final diff = startTime.difference(DateTime.now());
    if (diff.isNegative) {
      _countdownTimer?.cancel();
      _loadLiveStatus();
    } else {
      if (mounted) {
        setState(() => _timeUntilStart = diff);
      }
    }
  }

  void _toggleNotificationPreference(bool value) {
    setState(() => _notifyLive = value);
    widget.storage?.setNotifyLiveServices(value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final mediaSize = MediaQuery.sizeOf(context);
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final isFullscreenStage = !_audioOnlyMode &&
        _liveStatus.state == LiveState.liveNow &&
        isLandscape &&
        (mediaSize.height < 560 || _isFullscreenExpanded);
    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    final playerWidget = (!isTest && _youtubeController != null)
        ? YoutubePlayer(
            controller: _youtubeController!,
            showVideoProgressIndicator: false,
          )
        : null;

    if (isFullscreenStage) {
      return PopScope(
        canPop: true,
        onPopInvokedWithResult: (didPop, result) {
          unawaited(ScreenOrientation.lockPortrait());
          unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: _buildLiveNowPlayer(
              context,
              colors,
              playerWidget: playerWidget,
              expandToFill: true,
            ),
          ),
        ),
      );
    }

    return _buildScaffold(context, colors, playerWidget: playerWidget);
  }

  Widget _buildScaffold(
    BuildContext context,
    HOFColors colors, {
    Widget? playerWidget,
  }) {
    final body = _isLoading
        ? const ShimmerLiveService()
        : RefreshIndicator(
            onRefresh: _loadLiveStatus,
            color: colors.brand,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: AppSpacing.s40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStateBanner(context, colors, playerWidget: playerWidget),
                  Padding(
                    padding: AppSpacing.screenPaddingAll,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_liveStatus.state == LiveState.liveNow)
                          _buildLiveNowDetails(context, colors)
                        else if (_liveStatus.state == LiveState.startingSoon)
                          _buildStartingSoonDetails(context, colors)
                        else if (_liveStatus.state == LiveState.ended)
                          _buildEndedDetails(context, colors)
                        else
                          _buildOfflineDetails(context, colors),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        unawaited(ScreenOrientation.lockPortrait());
        unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
      },
      child: Scaffold(
        backgroundColor: colors.bg,
        appBar: AppBar(
          backgroundColor: colors.bg,
          elevation: 0,
          leading: IconButton(
            icon: Icon(LucideIcons.arrowLeft, color: colors.textPrimary),
            tooltip: 'Back',
            onPressed: () {
              unawaited(ScreenOrientation.lockPortrait());
              unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
              Navigator.of(context).pop();
            },
          ),
          title: Text(
            'Live Service',
            style: AppTypography.titleMedium(color: colors.textPrimary),
          ),
          actions: [
            Builder(
              builder: (btnCtx) => IconButton(
                icon: Icon(LucideIcons.share2, color: colors.textSecondary, size: 20),
                tooltip: 'Share Live Stream',
                onPressed: () => AppShare.shareLiveStatus(btnCtx, _liveStatus),
              ),
            ),
            IconButton(
              icon: Icon(
                MediaQuery.of(context).orientation == Orientation.landscape
                    ? LucideIcons.smartphone
                    : LucideIcons.rotateCcw,
                color: colors.textSecondary,
                size: 20,
              ),
              tooltip: 'Rotate Orientation',
              onPressed: _toggleOrientation,
            ),
            IconButton(
              icon: Icon(LucideIcons.refreshCw, color: colors.textSecondary, size: 20),
              tooltip: 'Refresh',
              onPressed: () {
                setState(() => _isLoading = true);
                _loadLiveStatus();
              },
            ),
          ],
        ),
        body: body,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // STATE BANNER
  // ---------------------------------------------------------------------------
  Widget _buildStateBanner(BuildContext context, HOFColors colors, {Widget? playerWidget}) {
    switch (_liveStatus.state) {
      case LiveState.liveNow:
        return _buildLiveNowPlayer(context, colors, playerWidget: playerWidget);

      case LiveState.startingSoon:
        return Container(
          width: double.infinity,
          color: colors.brandTint,
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.brand,
                  borderRadius: AppRadii.borderSm,
                ),
                child: Text(
                  'STARTING SOON',
                  style: AppTypography.labelSmall(color: AppColors.white, weight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              Text(
                _liveStatus.streamTitle,
                textAlign: TextAlign.center,
                style: AppTypography.titleLarge(color: colors.brandDark),
              ),
              const SizedBox(height: AppSpacing.s16),
              // Countdown Display
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildCountdownBox(_timeUntilStart.inHours.toString().padLeft(2, '0'), 'HRS', colors),
                  const SizedBox(width: AppSpacing.s8),
                  Text(':', style: AppTypography.titleLarge(color: colors.brand)),
                  const SizedBox(width: AppSpacing.s8),
                  _buildCountdownBox((_timeUntilStart.inMinutes % 60).toString().padLeft(2, '0'), 'MIN', colors),
                  const SizedBox(width: AppSpacing.s8),
                  Text(':', style: AppTypography.titleLarge(color: colors.brand)),
                  const SizedBox(width: AppSpacing.s8),
                  _buildCountdownBox((_timeUntilStart.inSeconds % 60).toString().padLeft(2, '0'), 'SEC', colors),
                ],
              ),
            ],
          ),
        );

      case LiveState.ended:
        return Container(
          width: double.infinity,
          color: colors.surfaceAlt,
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            children: [
              Icon(LucideIcons.checkCircle2, color: colors.success, size: 40),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'Broadcast Concluded',
                style: AppTypography.titleMedium(color: colors.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                'Today\'s service has ended. The full message will be available in the library shortly.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMedium(color: colors.textSecondary),
              ),
            ],
          ),
        );

      case LiveState.offline:
        return Container(
          width: double.infinity,
          color: colors.surfaceAlt,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s32, horizontal: AppSpacing.s24),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: colors.brandTint,
                  shape: BoxShape.circle,
                ),
                child: Icon(LucideIcons.tv, color: colors.brand, size: 28),
              ),
              const SizedBox(height: AppSpacing.s12),
              Text(
                'Next Live Service',
                style: AppTypography.titleMedium(color: colors.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                'Heritage of Faith Church broadcasts live every Sunday at 9:00 AM (WAT) and Wednesday at 6:00 PM (WAT).',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMedium(color: colors.textSecondary),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildCountdownBox(String val, String label, HOFColors colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderSm,
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Text(val, style: AppTypography.titleMedium(color: colors.brand, weight: FontWeight.w700)),
          Text(label, style: AppTypography.caption(color: colors.textMuted)),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // LIVE NOW PLAYER (Unified VidMate 16:9 In-Card Video & Audio Stage)
  // ---------------------------------------------------------------------------
  Widget _buildLiveNowPlayer(
    BuildContext context,
    HOFColors colors, {
    Widget? playerWidget,
    bool expandToFill = false,
  }) {
    final videoId = _liveStatus.youtubeVideoId ?? '';
    final thumbUrl = videoId.isNotEmpty
        ? 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg'
        : '';
    final pc = widget.playerController;
    final isOwnAudio = pc.currentMessage?.id == _liveAudioMessageId;

    return InCardMediaPlayer(
      youtubeController: _youtubeController,
      youtubePlayerWidget: playerWidget,
      thumbnailUrl: thumbUrl,
      videoBadgeLabel: _liveStatus.isLive ? 'LIVE NOW' : 'LATEST SERVICE',
      audioBadgeLabel: _liveStatus.isLive ? 'LIVE AUDIO STREAM' : 'AUDIO MODE',
      showLiveDot: _liveStatus.isLive,
      isAudioMode: _audioOnlyMode,
      isPlaying: _isPlaying,
      isBuffering: _audioOnlyMode && isOwnAudio && pc.isBuffering,
      errorMessage:
          _audioOnlyMode && isOwnAudio ? pc.playbackErrorMessage : null,
      expandToFill: expandToFill,
      isMuted: _isMuted,
      playbackRate: _playbackRate,
      position: _position,
      duration: _duration,
      fallbackLabel: 'LIVE BROADCAST',
      onTogglePlayPause: _togglePlayPause,
      onSeekRelative: _seekRelative,
      onSeekTo: _seekTo,
      onCyclePlaybackRate: _cyclePlaybackRate,
      onToggleMute: _toggleMute,
      onToggleAudioMode: _toggleAudioMode,
      onMinimize: expandToFill ? _toggleOrientation : null,
      onFullscreen: _toggleOrientation,
    );
  }

  // ---------------------------------------------------------------------------
  // LIVE DETAILS SECTION
  // ---------------------------------------------------------------------------
  Widget _buildLiveNowDetails(BuildContext context, HOFColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _liveStatus.streamTitle,
          style: AppTypography.titleLarge(color: colors.textPrimary),
        ),
        const SizedBox(height: 6),
        Text(
          _liveStatus.streamDescription,
          style: AppTypography.bodyMedium(color: colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.s20),

        // Low Data Toggle
        Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadii.borderMd,
            border: Border.all(color: colors.border),
          ),
          padding: const EdgeInsets.all(AppSpacing.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.gauge, color: colors.brand, size: 20),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Audio-Only Mode (Data Saver)',
                          style: AppTypography.titleSmall(color: colors.textPrimary),
                        ),
                        Text(
                          'Uses up to 90% less data on slow mobile connections.',
                          style: AppTypography.caption(color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _audioOnlyMode,
                    activeTrackColor: colors.brand,
                    onChanged: (val) => val ? _switchToAudio() : _switchToVideo(),
                  ),
                ],
              ),
              if (_audioOnlyMode) ...[
                const SizedBox(height: AppSpacing.s8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: colors.accentFill,
                      foregroundColor: colors.accentDarkText,
                      side: BorderSide.none,
                    ),
                    icon: const Icon(LucideIcons.video, size: 18),
                    label: Text(
                      'Switch to Video',
                      style: AppTypography.labelMedium(color: colors.accentDarkText),
                    ),
                    onPressed: _switchToVideo,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s16),

        // Action Buttons
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            icon: const Icon(LucideIcons.externalLink, size: 18),
            label: const Text('Open in YouTube App'),
            onPressed: () {
              final url = _liveStatus.shareUrl;
              ExternalLinkSheet.show(
                context,
                url: url,
                destinationName: 'HOF YouTube Live Stream',
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        SizedBox(
          width: double.infinity,
          child: Builder(
            builder: (btnCtx) => OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, AppSpacing.minTouchTarget),
                side: BorderSide(color: colors.border),
              ),
              icon: Icon(LucideIcons.share2, size: 18, color: colors.brand),
              label: Text(
                'Share Stream Link',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelLarge(color: colors.brand),
              ),
              onPressed: () => AppShare.shareLiveStatus(btnCtx, _liveStatus),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStartingSoonDetails(BuildContext context, HOFColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Preparing for Service',
          style: AppTypography.titleLarge(color: colors.textPrimary),
        ),
        const SizedBox(height: 6),
        Text(
          'The stream will open a few minutes before the service begins. Make sure your connection is ready.',
          style: AppTypography.bodyMedium(color: colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.s16),
        SizedBox(
          width: double.infinity,
          child: Builder(
            builder: (btnCtx) => OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, AppSpacing.minTouchTarget),
                side: BorderSide(color: colors.border),
              ),
              icon: Icon(LucideIcons.share2, size: 18, color: colors.brand),
              label: Text(
                'Share Broadcast Link',
                style: AppTypography.labelLarge(color: colors.brand),
              ),
              onPressed: () => AppShare.shareLiveStatus(btnCtx, _liveStatus),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s16),
        _buildNotificationCard(context, colors),
      ],
    );
  }

  Widget _buildEndedDetails(BuildContext context, HOFColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Missed the Broadcast?',
          style: AppTypography.titleLarge(color: colors.textPrimary),
        ),
        const SizedBox(height: 6),
        Text(
          'Sermon audio and video are processed and made available for streaming and offline download shortly after broadcast.',
          style: AppTypography.bodyMedium(color: colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.s20),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            icon: const Icon(LucideIcons.headphones, size: 18),
            label: const Text('Browse Messages Library'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }

  Widget _buildOfflineDetails(BuildContext context, HOFColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'HOF Weekly Broadcast Schedule',
          style: AppTypography.titleLarge(color: colors.textPrimary),
        ),
        const SizedBox(height: AppSpacing.s12),

        // Sunday Service Row
        _buildScheduleCard(
          context,
          colors,
          day: 'Sunday',
          time: '9:00 AM (West Africa Time)',
          name: 'Celebration Service',
          description: 'High worship, teaching in the Word, and ministry of the Spirit.',
        ),
        const SizedBox(height: AppSpacing.s12),

        // Wednesday Service Row
        _buildScheduleCard(
          context,
          colors,
          day: 'Wednesday',
          time: '6:00 PM (West Africa Time)',
          name: 'Midweek Teaching Service',
          description: 'In-depth systematic study of the scriptures and prayer.',
        ),
        const SizedBox(height: AppSpacing.s20),

        // Notification Toggle Card
        _buildNotificationCard(context, colors),
      ],
    );
  }

  Widget _buildScheduleCard(
    BuildContext context,
    HOFColors colors, {
    required String day,
    required String time,
    required String name,
    required String description,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border),
      ),
      padding: const EdgeInsets.all(AppSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.brandTint,
                  borderRadius: AppRadii.borderSm,
                ),
                child: Text(
                  day.toUpperCase(),
                  style: AppTypography.caption(color: colors.brand, weight: FontWeight.w700),
                ),
              ),
              Text(
                time,
                style: AppTypography.caption(color: colors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            name,
            style: AppTypography.titleSmall(color: colors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: AppTypography.bodyMedium(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(BuildContext context, HOFColors colors) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border),
      ),
      padding: const EdgeInsets.all(AppSpacing.s16),
      child: Row(
        children: [
          Icon(LucideIcons.bell, color: colors.brand, size: 22),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Notify Me When Live',
                  style: AppTypography.titleSmall(color: colors.textPrimary),
                ),
                Text(
                  'Receive a quiet alert as soon as the service stream begins.',
                  style: AppTypography.caption(color: colors.textSecondary),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: _notifyLive,
            activeTrackColor: colors.brand,
            onChanged: _toggleNotificationPreference,
          ),
        ],
      ),
    );
  }
}
