import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../../core/constants/external_links.dart';
import '../../core/models/message.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/services/repositories/youtube_messages_repository.dart';
import '../../core/services/share/app_share.dart';
import '../../widgets/common/linkable_text.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/dialogs/external_link_sheet.dart';
import '../../widgets/player/in_card_media_player.dart';
import '../../widgets/player/scripture_sheet.dart';
import '../../widgets/player/youtube_sync_helper.dart';
import '../messages/all_series_screen.dart';
import '../messages/series_detail_screen.dart';

class VideoPlayerScreen extends StatefulWidget {
  final Message message;
  final PlayerController playerController;
  final DownloadManager downloadManager;
  final MessagesRepository? messagesRepository;
  final LocalStorage? storage;
  final bool initialAudioMode;
  final Duration? initialPosition;

  const VideoPlayerScreen({
    super.key,
    required this.message,
    required this.playerController,
    required this.downloadManager,
    this.messagesRepository,
    this.storage,
    this.initialAudioMode = false,
    this.initialPosition,
  });

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  final YoutubePlaybackSync _youtubeSync = YoutubePlaybackSync();
  YoutubePlayerController? _youtubeController;
  double _playbackRate = 1.0;
  bool _isInCardAudioMode = false;
  bool _isPlaying = true;
  bool _isMuted = false;
  Duration _position = Duration.zero;
  Duration _duration = const Duration(minutes: 45);
  List<Message> _moreVideos = [];
  bool _isLoadingMore = true;

  void _saveVideoResumePosition(Duration pos) {
    if (pos <= Duration.zero) return;
    final effectiveStorage = widget.storage ?? widget.playerController.storage;
    effectiveStorage?.saveResumePosition(widget.message.id, pos);
  }

  @override
  void initState() {
    super.initState();
    _isInCardAudioMode = widget.initialAudioMode;
    _duration = widget.message.duration.inSeconds > 0
        ? widget.message.duration
        : const Duration(minutes: 45);
    final pc = widget.playerController;
    final isMatchingAudio = pc.currentMessage?.id == widget.message.id;
    final resolvedPos = YoutubePlaybackSync.resolveStartPosition(
      explicit: widget.initialPosition,
      playerController: pc,
      message: widget.message,
      storage: widget.storage,
    );
    _position = resolvedPos;
    if (isMatchingAudio) {
      _playbackRate = pc.speed;
      _isMuted = pc.isMuted;
    }

    pc.addListener(_onPlayerControllerChanged);

    final videoId = widget.message.youtubeVideoId.isNotEmpty
        ? widget.message.youtubeVideoId
        : YoutubePlayer.convertUrlToId(widget.message.audioUrl) ?? '';

    if (_isInCardAudioMode) {
      if (videoId.isNotEmpty) {
        _youtubeSync.queueInitial(
          guardPosition: resolvedPos,
          rate: _playbackRate,
          mute: _isMuted,
        );
        _youtubeController = YoutubePlayerController(
          initialVideoId: videoId,
          flags: YoutubePlayerFlags(
            autoPlay: false,
            hideControls: true,
            mute: _isMuted,
            enableCaption: false,
            startAt: resolvedPos.inSeconds,
            useHybridComposition: true,
          ),
        )..addListener(_onYoutubeTick);
      }
      pc.playMessage(
        widget.message,
        startPosition: resolvedPos > Duration.zero ? resolvedPos : null,
      );
    } else {
      if (pc.isPlaying) {
        unawaited(pc.pause());
      }
      if (videoId.isNotEmpty) {
        _youtubeSync.queueInitial(
          guardPosition: resolvedPos,
          rate: _playbackRate,
          mute: _isMuted,
        );
        _youtubeController = YoutubePlayerController(
          initialVideoId: videoId,
          flags: YoutubePlayerFlags(
            autoPlay: true,
            hideControls: true,
            mute: _isMuted,
            enableCaption: false,
            startAt: resolvedPos.inSeconds,
            useHybridComposition: true,
          ),
        )..addListener(_onYoutubeTick);
      }
    }

    _loadMoreVideos();
  }

  @override
  void didUpdateWidget(covariant VideoPlayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playerController != widget.playerController) {
      oldWidget.playerController.removeListener(_onPlayerControllerChanged);
      widget.playerController.addListener(_onPlayerControllerChanged);
    }
  }

  void _onPlayerControllerChanged() {
    if (!mounted || !_isInCardAudioMode) return;
    final pc = widget.playerController;
    final isOwn = pc.currentMessage?.id == widget.message.id;
    final nextPlaying = isOwn && pc.isPlaying;
    final nextDur = pc.duration.inSeconds > 0 ? pc.duration : _duration;
    if (nextPlaying != _isPlaying ||
        (pc.position.inSeconds - _position.inSeconds).abs() >= 1 ||
        nextDur.inSeconds != _duration.inSeconds ||
        pc.isMuted != _isMuted ||
        pc.speed != _playbackRate) {
      setState(() {
        _isPlaying = nextPlaying;
        if (isOwn) {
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
    if (_isInCardAudioMode) return;
    final val = ctrl.value;
    if (!val.isReady) return;
    final playing = val.isPlaying;
    final pos = _youtubeSync.shouldIgnoreStalePosition(val.position)
        ? _position
        : val.position;
    final dur = val.metaData.duration.inSeconds > 0
        ? val.metaData.duration
        : _duration;

    if (pos.inSeconds > 0 && pos.inSeconds % 5 == 0) {
      _saveVideoResumePosition(pos);
    }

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

  void _togglePlayPause() {
    if (_isInCardAudioMode || _youtubeController == null) {
      final pc = widget.playerController;
      if (_isPlaying && pc.isPlaying) {
        setState(() => _isPlaying = false);
        pc.pause();
      } else {
        setState(() => _isPlaying = true);
        pc.playMessage(widget.message);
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
    final maxSec = _duration.inSeconds > 0 ? _duration.inSeconds : 3600;
    final target = Duration(seconds: (_position.inSeconds + deltaSeconds).clamp(0, maxSec));
    setState(() => _position = target);
    if (_isInCardAudioMode || _youtubeController == null) {
      widget.playerController.seek(target);
    } else {
      _youtubeSync.markSeek(target);
      _youtubeController?.seekTo(target);
    }
  }

  void _seekTo(double seconds) {
    final target = Duration(seconds: seconds.round());
    setState(() => _position = target);
    if (_isInCardAudioMode || _youtubeController == null) {
      widget.playerController.seek(target);
    } else {
      _youtubeSync.markSeek(target);
      _youtubeController?.seekTo(target);
    }
  }

  void _toggleMute() {
    final nextMuted = !_isMuted;
    setState(() => _isMuted = nextMuted);
    if (_isInCardAudioMode || _youtubeController == null) {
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

  Future<void> _loadMoreVideos() async {
    try {
      final repo = widget.messagesRepository ?? YouTubeMessagesRepository();
      List<Message> list = [];
      if (widget.message.seriesId.isNotEmpty) {
        final seriesMsgs = await repo.getMessagesForSeries(widget.message.seriesId);
        list = seriesMsgs
            .where((m) => m.id != widget.message.id && (m.hasVideo || m.youtubeVideoId.isNotEmpty))
            .toList();
      }
      if (list.isEmpty) {
        final all = await repo.getMessages();
        list = all
            .where((m) => m.id != widget.message.id && (m.hasVideo || m.youtubeVideoId.isNotEmpty))
            .take(10)
            .toList();
      }
      if (mounted) {
        setState(() {
          _moreVideos = list;
          _isLoadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  String _cleanDescription(String text) {
    return text
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .trim();
  }

  @override
  void dispose() {
    if (!_isInCardAudioMode) {
      _saveVideoResumePosition(
        _youtubeSync.currentPosition(_youtubeController, fallback: _position),
      );
    }
    widget.playerController.removeListener(_onPlayerControllerChanged);
    _youtubeController?.removeListener(_onYoutubeTick);
    _youtubeController?.dispose();
    _youtubeSync.reset();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    super.dispose();
  }

  void _cyclePlaybackRate() {
    const rates = [1.0, 1.25, 1.5, 2.0];
    final currentIdx = rates.indexOf(_playbackRate);
    final nextRate = rates[(currentIdx + 1) % rates.length];
    setState(() => _playbackRate = nextRate);
    if (_isInCardAudioMode || _youtubeController == null) {
      widget.playerController.setSpeed(nextRate);
    } else {
      _youtubeController?.setPlaybackRate(nextRate);
    }
  }

  Future<void> _switchToAudioMode() async {
    final pc = widget.playerController;
    final nextAudio = !_isInCardAudioMode;
    if (nextAudio) {
      final pos = _youtubeSync.currentPosition(
        _youtubeController,
        fallback: _position,
      );
      _youtubeController?.pause();
      _saveVideoResumePosition(pos);
      if (pc.speed != _playbackRate) {
        unawaited(pc.setSpeed(_playbackRate));
      }
      if (pc.isMuted != _isMuted) {
        unawaited(pc.setMuted(_isMuted));
      }
      setState(() {
        _isInCardAudioMode = true;
        _isPlaying = true;
        if (pos > Duration.zero) {
          _position = pos;
        }
      });
      await pc.playMessage(
        widget.message,
        startPosition: pos > Duration.zero ? pos : null,
      );
    } else {
      final pos = (pc.currentMessage?.id == widget.message.id &&
              pc.position > Duration.zero)
          ? pc.position
          : _position;
      _playbackRate = pc.speed;
      _isMuted = pc.isMuted;
      if (pc.isPlaying) {
        unawaited(pc.pause());
      }
      setState(() {
        _isInCardAudioMode = false;
        _isPlaying = true;
        if (pos > Duration.zero) {
          _position = pos;
        }
      });
      _youtubeSync.seekAndPlay(
        _youtubeController,
        seekTo: pos,
        play: true,
        rate: _playbackRate,
        mute: _isMuted,
      );
    }
  }

  Future<void> _goToAllVideos() async {
    final repo = widget.messagesRepository ?? YouTubeMessagesRepository();
    if (widget.message.seriesId.isNotEmpty) {
      final series = await repo.getSeriesById(widget.message.seriesId);
      if (series != null && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SeriesDetailScreen(
              series: series,
              messagesRepository: repo,
              playerController: widget.playerController,
              downloadManager: widget.downloadManager,
            ),
          ),
        );
        return;
      }
    }
    if (mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AllSeriesScreen(
            messagesRepository: repo,
            playerController: widget.playerController,
            downloadManager: widget.downloadManager,
          ),
        ),
      );
    }
  }

  AppBar _buildAppBar(HOFColors colors) {
    return AppBar(
      backgroundColor: colors.bg,
      elevation: 0,
      leading: IconButton(
        icon: Icon(LucideIcons.arrowLeft, color: colors.textPrimary),
        tooltip: 'Back',
        onPressed: () {
          SystemChrome.setPreferredOrientations([
            DeviceOrientation.portraitUp,
            DeviceOrientation.portraitDown,
          ]);
          Navigator.of(context).pop();
        },
      ),
      title: Text(
        'Video Message',
        style: AppTypography.titleMedium(color: colors.textPrimary),
      ),
      actions: [
        Builder(
          builder: (btnCtx) => IconButton(
            icon: Icon(LucideIcons.share2, color: colors.textPrimary),
            tooltip: 'Share Video',
            onPressed: () => AppShare.shareMessage(btnCtx, widget.message),
          ),
        ),
        IconButton(
          icon: Icon(LucideIcons.externalLink, color: colors.brand),
          tooltip: 'Open in YouTube',
          onPressed: () {
            final ytUrl = widget.message.youtubeWatchUrl.isNotEmpty
                ? widget.message.youtubeWatchUrl
                : ExternalLinks.youtube;
            ExternalLinkSheet.show(
              context,
              url: ytUrl,
              destinationName: 'YouTube',
            );
          },
        ),
      ],
    );
  }

  Widget _buildMetadata(HOFColors colors) {
    return Padding(
      padding: AppSpacing.screenPaddingAll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.message.title,
            style: AppTypography.titleLarge(color: colors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            '${widget.message.speaker} • ${widget.message.dateFormatted}',
            style: AppTypography.bodyMedium(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              Builder(
                builder: (btnCtx) => OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, AppSpacing.minTouchTarget),
                    side: BorderSide(color: colors.border),
                  ),
                  icon: Icon(LucideIcons.share2, size: 16, color: colors.brand),
                  label: Text(
                    widget.message.hasVideo ? 'Share Video' : 'Share Message',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelMedium(color: colors.brand),
                  ),
                  onPressed: () => AppShare.shareMessage(btnCtx, widget.message),
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, AppSpacing.minTouchTarget),
                  side: BorderSide(color: colors.border),
                ),
                icon: Icon(LucideIcons.externalLink, size: 16, color: colors.brand),
                label: Text(
                  'Open on YouTube',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelMedium(color: colors.brand),
                ),
                onPressed: () {
                  final ytUrl = widget.message.youtubeWatchUrl.isNotEmpty
                      ? widget.message.youtubeWatchUrl
                      : ExternalLinks.youtube;
                  ExternalLinkSheet.show(
                    context,
                    url: ytUrl,
                    destinationName: 'YouTube',
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s16),

          // Scripture Reference Card (only shown if a valid dynamic scripture reference exists)
          if (widget.message.hasDisplayableScripture) ...[
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border, width: 1),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: AppRadii.borderMd,
                  onTap: () {
                    ScriptureSheet.show(context, widget.message);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.s12),
                    child: Row(
                      children: [
                        Icon(LucideIcons.bookOpen, size: 20, color: colors.brand),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SCRIPTURE FOCUS',
                                style: AppTypography.caption(color: colors.brand, weight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${widget.message.scriptureRef} (${widget.message.scriptureTranslation})',
                                style: AppTypography.titleSmall(color: colors.textPrimary),
                              ),
                            ],
                          ),
                        ),
                        Icon(LucideIcons.chevronRight, size: 16, color: colors.textMuted),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s20),
          ],

          // Description with clickable links & selectable text
          Text(
            'ABOUT THIS MESSAGE',
            style: AppTypography.labelSmall(color: colors.brand),
          ),
          const SizedBox(height: AppSpacing.s8),
          LinkableText(
            text: _cleanDescription(widget.message.description),
            style: AppTypography.bodyLarge(color: colors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.s24),
          const Divider(),
          const SizedBox(height: AppSpacing.s16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'MORE VIDEOS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              InkWell(
                onTap: _goToAllVideos,
                borderRadius: AppRadii.borderSm,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'See All',
                        style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
                      ),
                      const SizedBox(width: 2),
                      Icon(LucideIcons.chevronRight, size: 14, color: colors.brand),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s12),
          if (_isLoadingMore)
            Shimmer(
              child: Column(
                children: const [
                  ShimmerMessageTile(),
                  ShimmerMessageTile(),
                  ShimmerMessageTile(),
                ],
              ),
            )
          else if (_moreVideos.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s16),
              child: Center(
                child: Text(
                  'No additional videos in this series.',
                  style: AppTypography.caption(color: colors.textMuted),
                ),
              ),
            )
          else ...[
            ..._moreVideos.map((m) => _buildCompactVideoRow(m, colors)),
          ],
        ],
      ),
    );
  }

  Widget _buildCompactVideoRow(Message m, HOFColors colors) {
    final dateFormatted = DateFormat('MMM d, yyyy').format(m.date);
    final hasValidScripture = m.hasDisplayableScripture;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.s8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.borderMd,
          onTap: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => VideoPlayerScreen(
                  message: m,
                  playerController: widget.playerController,
                  downloadManager: widget.downloadManager,
                  messagesRepository: widget.messagesRepository,
                  storage: widget.storage,
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Small 16:9 Thumbnail (112 x 63)
                ClipRRect(
                  borderRadius: AppRadii.borderSm,
                  child: SizedBox(
                    width: 112,
                    height: 63,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        m.thumbnailUrl.isNotEmpty
                            ? Image.network(
                                m.thumbnailUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(color: colors.brandTint),
                              )
                            : Container(color: colors.brandTint),
                        Center(
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: colors.brand.withValues(alpha: 0.85),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(LucideIcons.play, color: AppColors.white, size: 13),
                          ),
                        ),
                        Positioned(
                          bottom: 3,
                          right: 3,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppColors.lightTextPrimary.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              m.durationFormatted,
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                // Text details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        m.title,
                        style: AppTypography.labelMedium(color: colors.textPrimary),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${m.speaker} • $dateFormatted',
                        style: AppTypography.caption(color: colors.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (hasValidScripture) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: colors.brandTint,
                            borderRadius: AppRadii.borderSm,
                          ),
                          child: Text(
                            '${m.scriptureRef} ${m.scriptureTranslation}',
                            style: AppTypography.caption(color: colors.brand).copyWith(fontSize: 10),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Builder(
                  builder: (btnCtx) => IconButton(
                    icon: Icon(LucideIcons.share2, size: 18, color: colors.textSecondary),
                    tooltip: 'Share Video',
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: () => AppShare.shareMessage(btnCtx, m),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMediaCardWithHud(Widget? videoChild) {
    return InCardMediaPlayer(
      youtubeController: _youtubeController,
      youtubePlayerWidget: videoChild,
      thumbnailUrl: widget.message.thumbnailUrl,
      videoBadgeLabel: 'VIDEO',
      audioBadgeLabel: 'AUDIO MODE',
      showLiveDot: false,
      isAudioMode: _isInCardAudioMode,
      isPlaying: _isPlaying,
      isMuted: _isMuted,
      playbackRate: _playbackRate,
      position: _position,
      duration: _duration,
      fallbackLabel: 'VIDEO MESSAGE',
      onTogglePlayPause: _togglePlayPause,
      onSeekRelative: _seekRelative,
      onSeekTo: _seekTo,
      onCyclePlaybackRate: _cyclePlaybackRate,
      onToggleMute: _toggleMute,
      onToggleAudioMode: _switchToAudioMode,
      onMinimize: () {
        if (_youtubeController != null && _youtubeController!.value.isFullScreen) {
          _youtubeController!.toggleFullScreenMode();
        } else {
          Navigator.of(context).maybePop();
        }
      },
      onFullscreen: () => _youtubeController?.toggleFullScreenMode(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

    // Unit test environment or missing YouTube video ID fallback with VidMate-style HUD
    if (isTest || _youtubeController == null) {
      return PopScope(
        canPop: true,
        onPopInvokedWithResult: (didPop, result) {
          SystemChrome.setPreferredOrientations([
            DeviceOrientation.portraitUp,
            DeviceOrientation.portraitDown,
          ]);
        },
        child: Scaffold(
          backgroundColor: colors.bg,
          appBar: _buildAppBar(colors),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildMediaCardWithHud(Container(color: Colors.black)),
                _buildMetadata(colors),
              ],
            ),
          ),
        ),
      );
    }

    return YoutubePlayerBuilder(
      onExitFullScreen: () {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      },
      player: YoutubePlayer(
        controller: _youtubeController!,
        showVideoProgressIndicator: false,
      ),
      builder: (context, player) {
        return PopScope(
          canPop: true,
          onPopInvokedWithResult: (didPop, result) {
            SystemChrome.setPreferredOrientations([
              DeviceOrientation.portraitUp,
              DeviceOrientation.portraitDown,
            ]);
          },
          child: Scaffold(
            backgroundColor: colors.bg,
            appBar: _buildAppBar(colors),
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildMediaCardWithHud(player),
                  _buildMetadata(colors),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
