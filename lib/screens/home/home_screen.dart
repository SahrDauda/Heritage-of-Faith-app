import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../../core/constants/app_strings.dart';
import '../../core/constants/external_links.dart';
import '../../core/models/announcement.dart';
import '../../core/models/live_status.dart';
import '../../core/models/message.dart';
import '../../core/models/post.dart';
import '../../core/models/series.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/repositories/announcements_repository.dart';
import '../../core/services/repositories/live_repository.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/services/repositories/mock/mock_repositories.dart';
import '../../core/services/repositories/posts_repository.dart';
import '../../core/services/repositories/remote_announcements_repository.dart';
import '../../core/services/repositories/testimony_repository.dart';
import '../../core/services/repositories/youtube_messages_repository.dart';
import '../../core/services/share/app_share.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/brand_icon.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/dialogs/devotional_sheet.dart';
import '../../widgets/dialogs/external_link_sheet.dart';
import '../../widgets/messages/series_poster_card.dart';
import '../../widgets/player/in_card_media_player.dart';
import '../../widgets/player/youtube_sync_helper.dart';
import '../connect/testimony_form_screen.dart';
import '../live/live_service_screen.dart';
import '../messages/all_series_screen.dart';
import '../video/video_player_screen.dart';
import '../messages/message_detail_screen.dart';
import '../messages/series_detail_screen.dart';
import '../more/give_screen.dart';

class HomeScreen extends StatefulWidget {
  final MessagesRepository messagesRepository;
  final PostsRepository postsRepository;
  final AnnouncementsRepository announcementsRepository;
  final LiveRepository liveRepository;
  final PlayerController playerController;
  final DownloadManager downloadManager;
  final LocalStorage? storage;
  final TestimonyRepository? testimonyRepository;
  final VoidCallback? onNavigateToMessages;
  final VoidCallback? onNavigateToRead;
  final VoidCallback? onNavigateToConnect;
  final VoidCallback? onRefreshNotifications;
  final bool isTabActive;

  const HomeScreen({
    super.key,
    required this.messagesRepository,
    required this.postsRepository,
    required this.announcementsRepository,
    required this.liveRepository,
    required this.playerController,
    required this.downloadManager,
    this.storage,
    this.testimonyRepository,
    this.onNavigateToMessages,
    this.onNavigateToRead,
    this.onNavigateToConnect,
    this.onRefreshNotifications,
    this.isTabActive = true,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Message? _latestMessage;
  List<Series> _recentSeries = [];
  Post? _latestPost;
  List<Announcement> _announcements = [];
  int _announcementIndex = 0;
  Set<String> _dismissedAnnouncementIds = {};
  LiveStatus _liveStatus = const LiveStatus(state: LiveState.offline);
  Message? _continueListeningMessage;
  bool _isLoading = true;
  YoutubePlayerController? _liveYoutubeController;
  final YoutubePlaybackSync _heroYoutubeSync = YoutubePlaybackSync();

  // In-card unified Video & Audio HUD state (VidMate-style)
  bool _isHeroPlayerActive = false;
  bool _isInCardAudioMode = false;
  bool _isCardPlaying = false;
  bool _isCardMuted = false;
  double _cardPlaybackRate = 1.0;
  Duration _cardPosition = Duration.zero;
  Duration _cardDuration = const Duration(minutes: 32, seconds: 6);
  bool _ownsSharedAudio = false;
  String? _ownedAudioMessageId;

  @override
  void initState() {
    super.initState();
    _dismissedAnnouncementIds =
        (widget.storage?.getDismissedAnnouncementIds() ?? const []).toSet();
    widget.playerController.addListener(_onSharedPlayerChanged);
    _loadHomeData();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playerController != widget.playerController) {
      oldWidget.playerController.removeListener(_onSharedPlayerChanged);
      widget.playerController.addListener(_onSharedPlayerChanged);
    }
    if (oldWidget.isTabActive && !widget.isTabActive) {
      _pauseHeroVideoOnly();
    }
  }

  @override
  void dispose() {
    widget.playerController.removeListener(_onSharedPlayerChanged);
    _liveYoutubeController?.removeListener(_onLiveVideoTick);
    _liveYoutubeController?.dispose();
    _heroYoutubeSync.reset();
    super.dispose();
  }

  void _pauseHeroVideoOnly() {
    _liveYoutubeController?.pause();
    if (!_isInCardAudioMode && _isCardPlaying && mounted) {
      setState(() => _isCardPlaying = false);
    }
  }

  void _onSharedPlayerChanged() {
    if (!mounted) return;
    final pc = widget.playerController;
    final activeId = pc.currentMessage?.id;

    if (pc.isPlaying) {
      if (_ownsSharedAudio && _isInCardAudioMode && activeId == _ownedAudioMessageId) {
        final nextDur = pc.duration.inSeconds > 0 ? pc.duration : _cardDuration;
        if (!_isCardPlaying ||
            (pc.position.inSeconds - _cardPosition.inSeconds).abs() >= 1 ||
            nextDur.inSeconds != _cardDuration.inSeconds ||
            pc.isMuted != _isCardMuted ||
            pc.speed != _cardPlaybackRate) {
          setState(() {
            _isCardPlaying = true;
            _cardPosition = pc.position;
            _cardDuration = nextDur;
            _isCardMuted = pc.isMuted;
            _cardPlaybackRate = pc.speed;
          });
        }
      } else {
        // Another message started playing (e.g. from Messages or Continue Listening): pause Hero video
        _ownsSharedAudio = false;
        _ownedAudioMessageId = null;
        _liveYoutubeController?.pause();
        if (_isCardPlaying) {
          setState(() => _isCardPlaying = false);
        }
      }
    } else if (_ownsSharedAudio && _isInCardAudioMode && activeId == _ownedAudioMessageId && _isCardPlaying) {
      setState(() => _isCardPlaying = false);
    }
  }

  Message? get _activeHeroAudioMessage {
    if (_liveStatus.state == LiveState.liveNow) {
      final vid = _liveStatus.youtubeVideoId ?? '';
      return Message(
        id: 'live_service_${vid.isNotEmpty ? vid : 'mixlr'}',
        title: _liveStatus.streamTitle.isNotEmpty ? _liveStatus.streamTitle : 'Live Service',
        speaker: 'Heritage of Faith Church',
        date: DateTime.now(),
        seriesId: 'live_service',
        partNumber: 1,
        scriptureRef: 'Live Broadcast',
        scriptureTranslation: 'NKJV',
        duration: const Duration(hours: 3),
        youtubeVideoId: vid,
        audioUrl: _liveStatus.audioStreamUrl ?? '',
        standardAudioSizeBytes: 25165824,
        highAudioSizeBytes: 50331648,
        thumbnailUrl: vid.isNotEmpty ? 'https://i.ytimg.com/vi/$vid/hqdefault.jpg' : '',
        description: _liveStatus.streamDescription,
      );
    }
    return _latestMessage;
  }

  void _ensureLiveYoutubeController(
    String videoId, {
    bool autoPlay = true,
    Duration startAt = Duration.zero,
  }) {
    final isRunningInTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (isRunningInTest || videoId.isEmpty) return;

    final currentId = _liveYoutubeController?.initialVideoId;
    if (_liveYoutubeController == null || currentId != videoId) {
      _liveYoutubeController?.removeListener(_onLiveVideoTick);
      _liveYoutubeController?.dispose();
      _heroYoutubeSync.queueInitial(
        guardPosition: startAt,
        rate: _cardPlaybackRate,
        mute: _isCardMuted,
      );
      _liveYoutubeController = YoutubePlayerController(
        initialVideoId: videoId,
        flags: YoutubePlayerFlags(
          autoPlay: autoPlay,
          hideControls: true,
          mute: _isCardMuted,
          startAt: startAt.inSeconds,
          useHybridComposition: true,
        ),
      )..addListener(_onLiveVideoTick);
    } else {
      _heroYoutubeSync.seekAndPlay(
        _liveYoutubeController,
        seekTo: startAt > Duration.zero ? startAt : null,
        play: autoPlay,
        rate: _cardPlaybackRate,
        mute: _isCardMuted,
      );
    }
  }

  void _startHeroPlaybackInCard(Message msg, {required bool audioMode}) {
    final videoId = msg.youtubeVideoId.isNotEmpty
        ? msg.youtubeVideoId
        : YoutubePlayer.convertUrlToId(msg.audioUrl) ?? '';
    final isLive = _liveStatus.state == LiveState.liveNow;
    final pc = widget.playerController;
    final resumePos = isLive
        ? Duration.zero
        : YoutubePlaybackSync.resolveStartPosition(
            explicit: _cardPosition > Duration.zero ? _cardPosition : null,
            playerController: pc,
            message: msg,
            storage: widget.storage,
          );

    if (audioMode || videoId.isEmpty) {
      _liveYoutubeController?.pause();
      final audioMsg = _activeHeroAudioMessage ?? msg;
      _ownsSharedAudio = true;
      _ownedAudioMessageId = audioMsg.id;
      setState(() {
        _isHeroPlayerActive = true;
        _isInCardAudioMode = true;
        _isCardPlaying = true;
        if (!isLive && resumePos > Duration.zero) {
          _cardPosition = resumePos;
        }
        if (audioMsg.duration.inSeconds > 0) {
          _cardDuration = audioMsg.duration;
        }
      });
      pc.playMessage(
        audioMsg,
        startPosition: !isLive && resumePos > Duration.zero ? resumePos : null,
      );
      return;
    }

    _ownsSharedAudio = false;
    _ownedAudioMessageId = null;
    if (pc.currentMessage?.id == msg.id) {
      _cardPlaybackRate = pc.speed;
      _isCardMuted = pc.isMuted;
    }
    if (pc.isPlaying) {
      unawaited(pc.pause());
    }
    _ensureLiveYoutubeController(
      videoId,
      autoPlay: true,
      startAt: resumePos,
    );

    setState(() {
      _isHeroPlayerActive = true;
      _isInCardAudioMode = false;
      _isCardPlaying = true;
      if (!isLive && resumePos > Duration.zero) {
        _cardPosition = resumePos;
      }
      if (msg.duration.inSeconds > 0) {
        _cardDuration = msg.duration;
      }
    });
  }

  void _onLiveVideoTick() {
    final ctrl = _liveYoutubeController;
    if (ctrl == null || !mounted) return;
    _heroYoutubeSync.flushIfReady(ctrl);
    if (_isInCardAudioMode) return;
    final val = ctrl.value;
    if (!val.isReady) return;

    final playing = val.isPlaying;
    final pos = _heroYoutubeSync.shouldIgnoreStalePosition(val.position)
        ? _cardPosition
        : val.position;
    final dur = val.metaData.duration.inSeconds > 0
        ? val.metaData.duration
        : _cardDuration;

    if (_liveStatus.state != LiveState.liveNow &&
        _latestMessage != null &&
        pos.inSeconds > 0 &&
        pos.inSeconds % 5 == 0) {
      widget.storage?.saveResumePosition(_latestMessage!.id, pos);
    }

    if (playing != _isCardPlaying ||
        (pos.inSeconds - _cardPosition.inSeconds).abs() >= 1 ||
        dur.inSeconds != _cardDuration.inSeconds) {
      setState(() {
        _isCardPlaying = playing;
        _cardPosition = pos;
        _cardDuration = dur;
      });
    }
  }

  void _toggleCardPlayPause() {
    if (_isInCardAudioMode || _liveYoutubeController == null) {
      final audioMsg = _activeHeroAudioMessage;
      final isLive = _liveStatus.state == LiveState.liveNow;
      if (_isInCardAudioMode || (!isLive && audioMsg != null && !audioMsg.hasVideo)) {
        final pc = widget.playerController;
        if (_isCardPlaying && pc.isPlaying) {
          pc.pause();
          setState(() => _isCardPlaying = false);
        } else if (audioMsg != null) {
          _liveYoutubeController?.pause();
          _ownsSharedAudio = true;
          _ownedAudioMessageId = audioMsg.id;
          setState(() => _isCardPlaying = true);
          pc.playMessage(audioMsg);
        }
        return;
      }
    }

    final ctrl = _liveYoutubeController;
    final nextPlaying = ctrl != null && ctrl.value.isReady
        ? !ctrl.value.isPlaying
        : !_isCardPlaying;

    if (nextPlaying && widget.playerController.isPlaying) {
      widget.playerController.pause();
    }
    setState(() => _isCardPlaying = nextPlaying);

    if (ctrl != null) {
      if (nextPlaying) {
        ctrl.play();
      } else {
        ctrl.pause();
      }
    }
  }

  void _seekCardRelative(int deltaSeconds) {
    final targetSec = (_cardPosition.inSeconds + deltaSeconds)
        .clamp(0, _cardDuration.inSeconds > 0 ? _cardDuration.inSeconds : 3600);
    final target = Duration(seconds: targetSec);
    setState(() => _cardPosition = target);
    if (_isInCardAudioMode) {
      widget.playerController.seek(target);
    } else {
      _heroYoutubeSync.markSeek(target);
      _liveYoutubeController?.seekTo(target);
    }
  }

  void _seekCardTo(double seconds) {
    final target = Duration(seconds: seconds.round());
    setState(() => _cardPosition = target);
    if (_isInCardAudioMode) {
      widget.playerController.seek(target);
    } else {
      _heroYoutubeSync.markSeek(target);
      _liveYoutubeController?.seekTo(target);
    }
  }

  void _cycleCardPlaybackRate() {
    const rates = [1.0, 1.25, 1.5, 2.0];
    final idx = rates.indexOf(_cardPlaybackRate);
    final next = rates[(idx + 1) % rates.length];
    setState(() => _cardPlaybackRate = next);
    if (_isInCardAudioMode) {
      widget.playerController.setSpeed(next);
    } else {
      _liveYoutubeController?.setPlaybackRate(next);
    }
  }

  void _toggleCardMute() {
    final nextMuted = !_isCardMuted;
    setState(() => _isCardMuted = nextMuted);
    if (_isInCardAudioMode) {
      widget.playerController.setMuted(nextMuted);
    } else {
      final ctrl = _liveYoutubeController;
      if (ctrl != null) {
        if (nextMuted) {
          ctrl.mute();
        } else {
          ctrl.unMute();
        }
      }
    }
  }

  void _toggleInCardAudioMode() {
    final heroMsg = _activeHeroAudioMessage;
    final pc = widget.playerController;
    final isLive = _liveStatus.state == LiveState.liveNow;
    if (!_isInCardAudioMode) {
      // Video -> True Audio-Only (pauses YouTube WebView to stop video data & allow lock-screen playback)
      final pos = isLive
          ? Duration.zero
          : _heroYoutubeSync.currentPosition(
              _liveYoutubeController,
              fallback: _cardPosition,
            );
      _liveYoutubeController?.pause();
      if (!isLive && _latestMessage != null && pos > Duration.zero) {
        widget.storage?.saveResumePosition(_latestMessage!.id, pos);
      }
      if (pc.speed != _cardPlaybackRate) {
        unawaited(pc.setSpeed(_cardPlaybackRate));
      }
      if (pc.isMuted != _isCardMuted) {
        unawaited(pc.setMuted(_isCardMuted));
      }
      if (heroMsg != null) {
        _ownsSharedAudio = true;
        _ownedAudioMessageId = heroMsg.id;
      }
      setState(() {
        _isInCardAudioMode = true;
        _isCardPlaying = true;
        if (!isLive && pos > Duration.zero) {
          _cardPosition = pos;
        }
      });
      if (heroMsg != null) {
        pc.playMessage(
          heroMsg,
          startPosition: isLive || pos <= Duration.zero ? null : pos,
        );
      }
    } else {
      // Audio -> Video
      final pos = (heroMsg != null &&
              pc.currentMessage?.id == heroMsg.id &&
              pc.position > Duration.zero)
          ? pc.position
          : _cardPosition;
      _ownsSharedAudio = false;
      _ownedAudioMessageId = null;
      _cardPlaybackRate = pc.speed;
      _isCardMuted = pc.isMuted;
      if (pc.isPlaying) {
        unawaited(pc.pause());
      }
      final videoId = heroMsg?.youtubeVideoId ?? '';
      if (videoId.isNotEmpty) {
        _ensureLiveYoutubeController(
          videoId,
          autoPlay: true,
          startAt: isLive ? Duration.zero : pos,
        );
      }
      setState(() {
        _isInCardAudioMode = false;
        _isCardPlaying = true;
        if (!isLive && pos > Duration.zero) {
          _cardPosition = pos;
        }
      });
    }
  }

  Future<void> _loadHomeData({bool forceRefresh = false}) async {
    try {
      final repo = widget.announcementsRepository;
      final Future<List<Announcement>> announcementsFuture =
          (forceRefresh && repo is RemoteAnnouncementsRepository)
              ? repo.refreshAnnouncements()
              : repo.getActiveAnnouncements();

      final msgRepo = widget.messagesRepository;
      if (forceRefresh && msgRepo is YouTubeMessagesRepository) {
        await msgRepo.refreshMessages();
      }

      final latestMsg = await msgRepo.getLatestMessage();
      final series = await widget.messagesRepository.getRecentSeries();
      final post = await widget.postsRepository.getLatestPost();
      final announcements = await announcementsFuture;
      final live = await widget.liveRepository.getLiveStatus();
      final now = DateTime.now();
      final dismissed =
          (widget.storage?.getDismissedAnnouncementIds() ?? const []).toSet();
      final filteredAnnouncements = announcements
          .where((a) => a.isActiveAt(now) && !dismissed.contains(a.id))
          .toList();

      // Check continue listening
      Message? continueMsg;
      final lastId = widget.storage?.getLastPlayedMessageId();
      if (lastId != null) {
        final messages = await widget.messagesRepository.getMessages();
        continueMsg = messages.cast<Message?>().firstWhere(
              (m) => m?.id == lastId,
              orElse: () => null,
            );
      }

      if (live.isLive &&
          live.youtubeVideoId != null &&
          live.youtubeVideoId!.isNotEmpty &&
          widget.isTabActive &&
          !widget.playerController.isPlaying &&
          !_isInCardAudioMode) {
        _ensureLiveYoutubeController(live.youtubeVideoId!, autoPlay: true);
        _isCardPlaying = true;
      }

      if (mounted) {
        setState(() {
          _latestMessage = latestMsg;
          _recentSeries = series;
          _latestPost = post;
          _dismissedAnnouncementIds = dismissed;
          _announcements = filteredAnnouncements;
          if (_announcementIndex >= filteredAnnouncements.length) {
            _announcementIndex = 0;
          }
          _liveStatus = live;
          _continueListeningMessage = continueMsg ?? latestMsg;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<Announcement> get _visibleAnnouncements {
    final active = _announcements
        .where((a) => !_dismissedAnnouncementIds.contains(a.id))
        .toList();
    if (_liveStatus.isLive && active.length > 1) {
      // Hero card already displays the active broadcast, so avoid repeating the
      // generic weekly service reminder right below it.
      final withoutLiveFallback =
          active.where((a) => a.id != 'service_times_live').toList();
      if (withoutLiveFallback.isNotEmpty) {
        return withoutLiveFallback;
      }
    }
    return active;
  }

  Future<void> _dismissAnnouncement(String id) async {
    setState(() {
      _dismissedAnnouncementIds.add(id);
      final remaining = _visibleAnnouncements.length;
      if (remaining == 0 || _announcementIndex >= remaining) {
        _announcementIndex = 0;
      }
    });
    await widget.storage?.dismissAnnouncement(id);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final visibleAnnouncements = _visibleAnnouncements;

    return Scaffold(
      backgroundColor: colors.bg,
      body: RefreshIndicator(
        onRefresh: () async {
          await _loadHomeData(forceRefresh: true);
          widget.onRefreshNotifications?.call();
        },
        color: colors.brand,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: AppSpacing.s40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Pastoral Greeting Header (Fixed — displays immediately)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s16,
                  AppSpacing.s16,
                  AppSpacing.s16,
                  AppSpacing.s12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.homeGreetingScript,
                      style: AppTypography.scriptMoment(color: colors.brand),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Heritage of Faith Church',
                      style: AppTypography.titleLarge(color: colors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Raising Stronger Believers, Families, Local Churches.',
                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),

              // If Loading, show elegant shimmer placeholders
              if (_isLoading) ...[
                // Hero Card Shimmer
                const Padding(
                  padding: AppSpacing.screenPadding,
                  child: ShimmerHeroCard(),
                ),
                const SizedBox(height: AppSpacing.s16),
                // Secondary Strip Shimmer
                const Padding(
                  padding: AppSpacing.screenPadding,
                  child: Shimmer(
                    child: ShimmerBox(width: double.infinity, height: 68),
                  ),
                ),
                const SizedBox(height: AppSpacing.s24),
                // Recent Series Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
                  child: Text(
                    'RECENT TEACHING SERIES',
                    style: AppTypography.labelSmall(color: colors.brand),
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                const ShimmerSeriesShelf(),
                const SizedBox(height: AppSpacing.s20),
                // Blog Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
                  child: Text(
                    'FROM THE BLOG',
                    style: AppTypography.labelSmall(color: colors.brand),
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                const Padding(
                  padding: AppSpacing.screenPadding,
                  child: Shimmer(
                    child: ShimmerBox(width: double.infinity, height: 110),
                  ),
                ),
              ] else ...[
                // 2. Hero Section (Live Now / Latest Message)
                Padding(
                  padding: AppSpacing.screenPadding,
                  child: _buildHeroSection(context, colors),
                ),

                // 3. Continue Listening Card
                if (_continueListeningMessage != null) ...[
                  const SizedBox(height: AppSpacing.s16),
                  Padding(
                    padding: AppSpacing.screenPadding,
                    child: _buildContinueListeningCard(context, colors),
                  ),
                ],

                // 4. Dynamic Church Spotlight / Announcements Strip
                if (visibleAnnouncements.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s16),
                  Padding(
                    padding: AppSpacing.screenPadding,
                    child: _buildAnnouncementCard(
                      context,
                      colors,
                      visibleAnnouncements,
                    ),
                  ),
                ],

                // 5. Recent Series Shelf
                if (_recentSeries.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'RECENT TEACHING SERIES',
                            style: AppTypography.labelSmall(color: colors.brand),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            if (widget.onNavigateToMessages != null) {
                              widget.onNavigateToMessages!();
                            } else {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AllSeriesScreen(
                                    messagesRepository: widget.messagesRepository,
                                    playerController: widget.playerController,
                                    downloadManager: widget.downloadManager,
                                  ),
                                ),
                              );
                            }
                          },
                          child: Text(
                            'See All',
                            style: AppTypography.labelMedium(color: colors.brand),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  SizedBox(
                    height: 245,
                    child: ListView.builder(
                      padding: AppSpacing.screenPadding,
                      scrollDirection: Axis.horizontal,
                      itemCount: _recentSeries.length,
                      itemBuilder: (context, index) {
                        final series = _recentSeries[index];
                        return SeriesPosterCard(
                          series: series,
                          onTap: () {
                            _pauseHeroVideoOnly();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => SeriesDetailScreen(
                                  series: series,
                                  messagesRepository: widget.messagesRepository,
                                  playerController: widget.playerController,
                                  downloadManager: widget.downloadManager,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],

                // 6. Editorial Blog Preview
                if (_latestPost != null) ...[
                  const SizedBox(height: AppSpacing.s20),
                  Padding(
                    padding: AppSpacing.screenPadding,
                    child: _buildEditorialPostPreview(context, colors),
                  ),
                ],
              ],

              // 7. Give Section (Fixed navigation — always visible)
              const SizedBox(height: AppSpacing.s24),
              Padding(
                padding: AppSpacing.screenPadding,
                child: _buildGiveAndSalvationRow(context, colors),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInCardMediaStage(BuildContext context, HOFColors colors) {
    final isLive = _liveStatus.state == LiveState.liveNow;
    return InCardMediaPlayer(
      youtubeController: _liveYoutubeController,
      thumbnailUrl: _latestMessage?.thumbnailUrl ?? '',
      videoBadgeLabel: isLive ? 'LIVE NOW' : 'LATEST MESSAGE',
      audioBadgeLabel: isLive ? 'LIVE NOW • AUDIO' : 'AUDIO MODE',
      showLiveDot: isLive,
      isAudioMode: _isInCardAudioMode,
      isPlaying: _isCardPlaying,
      isMuted: _isCardMuted,
      playbackRate: _cardPlaybackRate,
      position: _cardPosition,
      duration: _cardDuration,
      fallbackLabel: isLive ? 'LIVE BROADCAST' : 'VIDEO MESSAGE',
      onTogglePlayPause: _toggleCardPlayPause,
      onSeekRelative: _seekCardRelative,
      onSeekTo: _seekCardTo,
      onCyclePlaybackRate: _cycleCardPlaybackRate,
      onToggleMute: _toggleCardMute,
      onToggleAudioMode: _toggleInCardAudioMode,
      onFullscreen: () async {
        final activePos = _isInCardAudioMode
            ? widget.playerController.position
            : _heroYoutubeSync.currentPosition(
                _liveYoutubeController,
                fallback: _cardPosition,
              );
        _liveYoutubeController?.pause();
        if (isLive) {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => LiveServiceScreen(
                liveRepository: widget.liveRepository,
                messagesRepository: widget.messagesRepository,
                playerController: widget.playerController,
                downloadManager: widget.downloadManager,
                storage: widget.storage,
                initialAudioOnly: _isInCardAudioMode,
              ),
            ),
          );
        } else if (_latestMessage != null) {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => VideoPlayerScreen(
                message: _latestMessage!,
                playerController: widget.playerController,
                downloadManager: widget.downloadManager,
                messagesRepository: widget.messagesRepository,
                storage: widget.storage,
                initialAudioMode: _isInCardAudioMode,
                initialPosition: activePos > Duration.zero ? activePos : null,
              ),
            ),
          );
          if (!mounted || _latestMessage == null) return;
          final pc = widget.playerController;
          final isAudioOwnedNow =
              pc.currentMessage?.id == _latestMessage!.id && pc.isPlaying;
          final updatedPos = pc.currentMessage?.id == _latestMessage!.id
              ? pc.position
              : (widget.storage?.getResumePosition(_latestMessage!.id) ??
                  _cardPosition);
          setState(() {
            _isInCardAudioMode = isAudioOwnedNow;
            if (isAudioOwnedNow) {
              _ownsSharedAudio = true;
              _ownedAudioMessageId = _latestMessage!.id;
              _isCardPlaying = true;
            }
            if (updatedPos > Duration.zero) {
              _cardPosition = updatedPos;
            }
          });
        }
      },
    );
  }

  // ---------------------------------------------------------------------------
  // HERO SECTION
  // ---------------------------------------------------------------------------
  Widget _buildHeroSection(BuildContext context, HOFColors colors) {
    // If Live Now
    if (_liveStatus.state == LiveState.liveNow) {
      return Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadii.borderLg,
          border: Border.all(color: colors.border, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInCardMediaStage(context, colors),
            // Clean Live title & description below card
            InkWell(
              onTap: () {
                _liveYoutubeController?.pause();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => LiveServiceScreen(
                      liveRepository: widget.liveRepository,
                      messagesRepository: widget.messagesRepository,
                      playerController: widget.playerController,
                      downloadManager: widget.downloadManager,
                      storage: widget.storage,
                      initialAudioOnly: _isInCardAudioMode,
                    ),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _liveStatus.streamTitle,
                            style: AppTypography.titleMedium(color: colors.textPrimary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _liveStatus.streamDescription,
                            style: AppTypography.caption(color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Builder(
                      builder: (btnCtx) => IconButton(
                        tooltip: 'Share Live Stream',
                        constraints: const BoxConstraints(
                          minWidth: AppSpacing.minTouchTarget,
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        icon: Icon(LucideIcons.share2, size: 20, color: colors.brand),
                        onPressed: () => AppShare.shareLiveStatus(btnCtx, _liveStatus),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Normal Hero Message Card (16:9 ratio with direct in-card video & audio playback)
    final msg = _latestMessage;
    if (msg == null) return const SizedBox.shrink();

    final dateFormatted = DateFormat('MMMM d, yyyy').format(msg.date);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderLg,
        border: Border.all(color: colors.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 16:9 Stage: either active in-card VidMate player (video or audio) or poster thumbnail
          if (_isHeroPlayerActive)
            _buildInCardMediaStage(context, colors)
          else
            AspectRatio(
              aspectRatio: 16 / 9,
              child: GestureDetector(
                onTap: () => _startHeroPlaybackInCard(msg, audioMode: false),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    msg.thumbnailUrl.isNotEmpty
                        ? Image.network(
                            msg.thumbnailUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(color: colors.brandTint),
                          )
                        : Container(color: colors.brandTint),
                    Container(color: colors.textPrimary.withValues(alpha: 0.25)),
                    Center(
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                          color: AppColors.lightBrand,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: const Icon(LucideIcons.play, color: AppColors.white, size: 24),
                          tooltip: 'Play Message',
                          onPressed: () => _startHeroPlaybackInCard(msg, audioMode: false),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.lightBrand,
                          borderRadius: AppRadii.borderSm,
                        ),
                        child: Text(
                          'LATEST MESSAGE',
                          style: AppTypography.labelSmall(
                            color: AppColors.white,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.lightTextPrimary.withValues(alpha: 0.85),
                          borderRadius: AppRadii.borderSm,
                        ),
                        child: Text(
                          msg.durationFormatted,
                          style: AppTypography.caption(color: AppColors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                _liveYoutubeController?.pause();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MessageDetailScreen(
                      message: msg,
                      messagesRepository: widget.messagesRepository,
                      playerController: widget.playerController,
                      downloadManager: widget.downloadManager,
                    ),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg.title,
                      style: AppTypography.titleMedium(color: colors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${msg.speaker} • $dateFormatted',
                      style: AppTypography.caption(color: colors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    Wrap(
                      spacing: AppSpacing.s8,
                      runSpacing: AppSpacing.s8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (msg.hasDisplayableScripture)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: colors.brandTint,
                              borderRadius: AppRadii.borderSm,
                            ),
                            child: Text(
                              '${msg.scriptureRef} ${msg.scriptureTranslation}',
                              style: AppTypography.caption(
                                color: colors.brand,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                        Wrap(
                          spacing: AppSpacing.s8,
                          runSpacing: AppSpacing.s8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(110, 38),
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                              ),
                              icon: Icon(
                                _isHeroPlayerActive && _isInCardAudioMode && msg.hasVideo
                                    ? LucideIcons.video
                                    : (_isHeroPlayerActive && _isCardPlaying
                                        ? LucideIcons.pause
                                        : LucideIcons.headphones),
                                size: 16,
                                color: AppColors.white,
                              ),
                              label: Text(
                                _isHeroPlayerActive && _isInCardAudioMode && msg.hasVideo
                                    ? 'Switch Video'
                                    : (_isHeroPlayerActive && _isCardPlaying
                                        ? 'Pause Audio'
                                        : 'Listen Audio'),
                                style: AppTypography.labelSmall(color: AppColors.white),
                              ),
                              onPressed: () {
                                if (_isHeroPlayerActive) {
                                  if (msg.hasVideo) {
                                    _toggleInCardAudioMode();
                                  } else {
                                    _toggleCardPlayPause();
                                  }
                                } else {
                                  _startHeroPlaybackInCard(msg, audioMode: true);
                                }
                              },
                            ),
                            Builder(
                              builder: (btnCtx) => OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(48, 38),
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  side: BorderSide(color: colors.border),
                                ),
                                icon: Icon(LucideIcons.share2, size: 15, color: colors.brand),
                                label: Text(
                                  'Share',
                                  style: AppTypography.labelSmall(color: colors.brand),
                                ),
                                onPressed: () => AppShare.shareMessage(btnCtx, msg),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // CONTINUE LISTENING CARD
  // ---------------------------------------------------------------------------
  Widget _buildContinueListeningCard(BuildContext context, HOFColors colors) {
    final msg = _continueListeningMessage!;
    return ListenableBuilder(
      listenable: widget.playerController,
      builder: (context, _) {
        final isCurrent = widget.playerController.currentMessage?.id == msg.id;
        final isPlaying = isCurrent && widget.playerController.isPlaying;

        return Container(
          decoration: BoxDecoration(
            color: colors.surfaceAlt,
            borderRadius: AppRadii.borderMd,
            border: Border.all(color: colors.border, width: 1),
          ),
          padding: const EdgeInsets.all(AppSpacing.s12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.brandTint,
                  borderRadius: AppRadii.borderSm,
                ),
                child: Icon(LucideIcons.disc, color: colors.brand, size: 20),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CONTINUE LISTENING',
                      style: AppTypography.caption(
                        color: colors.brand,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      msg.title,
                      style: AppTypography.titleSmall(color: colors.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${msg.speaker} • ${msg.durationFormatted}',
                      style: AppTypography.caption(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              Builder(
                builder: (btnCtx) => IconButton(
                  iconSize: 20,
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  icon: Icon(LucideIcons.share2, color: colors.textSecondary),
                  tooltip: msg.hasVideo ? 'Share video link' : 'Share message',
                  onPressed: () => AppShare.shareMessage(btnCtx, msg),
                ),
              ),
              IconButton(
                iconSize: 24,
                icon: Icon(
                  isPlaying ? LucideIcons.pause : LucideIcons.play,
                  color: colors.brand,
                ),
                tooltip: isPlaying ? 'Pause' : 'Resume',
                onPressed: () {
                  _ownsSharedAudio = false;
                  _ownedAudioMessageId = null;
                  _pauseHeroVideoOnly();
                  if (isPlaying) {
                    widget.playerController.pause();
                  } else {
                    widget.playerController.playMessage(msg);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // DYNAMIC CHURCH SPOTLIGHT / ANNOUNCEMENT CARD
  // ---------------------------------------------------------------------------
  IconData _announcementIconData(AnnouncementIcon icon) {
    switch (icon) {
      case AnnouncementIcon.radio:
        return LucideIcons.radio;
      case AnnouncementIcon.headphones:
        return LucideIcons.headphones;
      case AnnouncementIcon.video:
        return LucideIcons.video;
      case AnnouncementIcon.book:
        return LucideIcons.bookOpen;
      case AnnouncementIcon.heart:
        return LucideIcons.heartHandshake;
      case AnnouncementIcon.mapPin:
        return LucideIcons.mapPin;
      case AnnouncementIcon.megaphone:
        return LucideIcons.megaphone;
      case AnnouncementIcon.calendar:
        return LucideIcons.calendar;
    }
  }

  Future<void> _handleAnnouncementAction(
    BuildContext context,
    Announcement ann,
  ) async {
    switch (ann.actionType) {
      case AnnouncementActionType.liveService:
        _pauseHeroVideoOnly();
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => LiveServiceScreen(
              liveRepository: widget.liveRepository,
              messagesRepository: widget.messagesRepository,
              playerController: widget.playerController,
              downloadManager: widget.downloadManager,
              storage: widget.storage,
            ),
          ),
        );
        return;

      case AnnouncementActionType.series:
        _pauseHeroVideoOnly();
        final targetId = ann.resolvedTarget;
        Series? targetSeries;
        if (targetId != null && targetId.isNotEmpty) {
          targetSeries = _recentSeries.cast<Series?>().firstWhere(
                (s) => s?.id == targetId,
                orElse: () => null,
              );
          targetSeries ??=
              await widget.messagesRepository.getSeriesById(targetId);
        }
        if (!context.mounted) return;
        if (targetSeries != null) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SeriesDetailScreen(
                series: targetSeries!,
                messagesRepository: widget.messagesRepository,
                playerController: widget.playerController,
                downloadManager: widget.downloadManager,
              ),
            ),
          );
          return;
        }
        if (widget.onNavigateToMessages != null) {
          widget.onNavigateToMessages!();
        } else {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => AllSeriesScreen(
                messagesRepository: widget.messagesRepository,
                playerController: widget.playerController,
                downloadManager: widget.downloadManager,
              ),
            ),
          );
        }
        return;

      case AnnouncementActionType.messages:
        if (widget.onNavigateToMessages != null) {
          widget.onNavigateToMessages!();
        } else {
          _pauseHeroVideoOnly();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => AllSeriesScreen(
                messagesRepository: widget.messagesRepository,
                playerController: widget.playerController,
                downloadManager: widget.downloadManager,
              ),
            ),
          );
        }
        return;

      case AnnouncementActionType.connect:
        widget.onNavigateToConnect?.call();
        return;

      case AnnouncementActionType.read:
        widget.onNavigateToRead?.call();
        return;

      case AnnouncementActionType.give:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const GiveScreen()),
        );
        return;

      case AnnouncementActionType.testimony:
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => TestimonyFormScreen(
              testimonyRepository:
                  widget.testimonyRepository ?? MockTestimonyRepository(),
            ),
          ),
        );
        return;

      case AnnouncementActionType.externalUrl:
        final url = ann.resolvedTarget;
        if (url != null && url.isNotEmpty) {
          ExternalLinkSheet.show(
            context,
            url: url,
            destinationName: ann.title,
          );
        }
        return;

      case AnnouncementActionType.devotional:
        DevotionalSheet.show(context, ann);
        return;

      case AnnouncementActionType.none:
        return;
    }
  }

  Widget _buildAnnouncementCard(
    BuildContext context,
    HOFColors colors,
    List<Announcement> items,
  ) {
    final safeIndex = _announcementIndex.clamp(0, items.length - 1);
    final ann = items[safeIndex];
    final hasMultiple = items.length > 1;
    final hasAction = ann.actionLabel != null &&
        ann.actionType != AnnouncementActionType.none;

    final Color bgColor;
    final Color borderColor;
    final Color iconTileBg;
    final Color accentColor;
    switch (ann.tone) {
      case AnnouncementTone.warm:
        bgColor = colors.surfaceAlt;
        borderColor = colors.accentText.withValues(alpha: 0.28);
        iconTileBg = colors.surface;
        accentColor = colors.accentText;
        break;
      case AnnouncementTone.neutral:
        bgColor = colors.surface;
        borderColor = colors.border;
        iconTileBg = colors.brandTint;
        accentColor = colors.brand;
        break;
      case AnnouncementTone.brand:
        bgColor = colors.brandTint;
        borderColor = colors.brand.withValues(alpha: 0.3);
        iconTileBg = colors.surface;
        accentColor = colors.brand;
        break;
    }

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: borderColor, width: 1),
      ),
      padding: const EdgeInsets.all(AppSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconTileBg,
                  borderRadius: AppRadii.borderSm,
                ),
                child: Icon(
                  _announcementIconData(ann.icon),
                  color: accentColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (ann.eyebrow != null && ann.eyebrow!.isNotEmpty) ...[
                      Text(
                        ann.eyebrow!,
                        style: AppTypography.caption(
                          color: accentColor,
                          weight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      ann.title,
                      style: AppTypography.titleSmall(color: colors.textPrimary),
                    ),
                    if (ann.scriptureRef != null &&
                        ann.scriptureRef!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        ann.scriptureRef!,
                        style: AppTypography.caption(
                          color: accentColor,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      ann.body,
                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              if (ann.dismissible)
                IconButton(
                  tooltip: 'Dismiss notice',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    LucideIcons.x,
                    size: 18,
                    color: colors.textMuted,
                  ),
                  onPressed: () => _dismissAnnouncement(ann.id),
                ),
            ],
          ),
          if (hasAction || hasMultiple) ...[
            const SizedBox(height: AppSpacing.s8),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (hasAction)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(48, 48),
                        alignment: Alignment.centerLeft,
                      ),
                      onPressed: () => _handleAnnouncementAction(context, ann),
                      icon: Icon(
                        ann.actionType == AnnouncementActionType.externalUrl
                            ? LucideIcons.externalLink
                            : LucideIcons.arrowRight,
                        size: 14,
                        color: accentColor,
                      ),
                      label: Text(
                        ann.actionLabel!,
                        style: AppTypography.labelMedium(color: accentColor),
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Builder(
                        builder: (btnCtx) => IconButton(
                          tooltip: 'Share notice',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            LucideIcons.share2,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                          onPressed: () =>
                              AppShare.shareAnnouncement(btnCtx, ann),
                        ),
                      ),
                      if (hasMultiple) ...[
                        IconButton(
                          tooltip: 'Previous notice',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            LucideIcons.chevronLeft,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                          onPressed: () {
                            setState(() {
                              _announcementIndex =
                                  (safeIndex - 1 + items.length) % items.length;
                            });
                          },
                        ),
                        Text(
                          '${safeIndex + 1} / ${items.length}',
                          style: AppTypography.caption(
                            color: colors.textSecondary,
                            weight: FontWeight.w600,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next notice',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            LucideIcons.chevronRight,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                          onPressed: () {
                            setState(() {
                              _announcementIndex = (safeIndex + 1) % items.length;
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // EDITORIAL BLOG PREVIEW
  // ---------------------------------------------------------------------------
  Widget _buildEditorialPostPreview(BuildContext context, HOFColors colors) {
    final post = _latestPost!;
    final dateFormatted = DateFormat('MMM d, yyyy').format(post.date);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border, width: 1),
      ),
      padding: const EdgeInsets.all(AppSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'FROM THE BLOG',
                  style: AppTypography.labelSmall(color: colors.brand),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Text(
                '${post.readingTimeMinutes} min read',
                style: AppTypography.caption(color: colors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          // Newsreader Editorial Serif Title
          Text(
            post.title,
            style: AppTypography.bodyEditorial(
              color: colors.textPrimary,
              fontSize: 18,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            post.excerpt,
            style: AppTypography.bodyMedium(color: colors.textSecondary),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${post.author} • $dateFormatted',
                style: AppTypography.caption(color: colors.textMuted),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                ),
                onPressed: () {
                  if (widget.onNavigateToRead != null) {
                    widget.onNavigateToRead!();
                  } else {
                    ExternalLinkSheet.show(
                      context,
                      url: ExternalLinks.blog,
                      destinationName: 'Heritage of Faith Blog',
                    );
                  }
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Read Article',
                      style: AppTypography.labelSmall(color: colors.brand),
                    ),
                    const SizedBox(width: 4),
                    Icon(LucideIcons.chevronRight, size: 14, color: colors.brand),
                  ],
                ),
              ),
              Builder(
                builder: (btnCtx) => IconButton(
                  tooltip: 'Share article',
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  icon: Icon(
                    LucideIcons.share2,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                  onPressed: () => AppShare.shareArticle(btnCtx, post),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // GIVE ROW (Give appears once in the Home body)
  // ---------------------------------------------------------------------------
  Widget _buildGiveAndSalvationRow(BuildContext context, HOFColors colors) {
    return Container(
      width: double.infinity,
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
            ExternalLinkSheet.show(
              context,
              url: ExternalLinks.giving,
              destinationName: 'HOF Online Giving',
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colors.brandTint,
                    borderRadius: AppRadii.borderSm,
                  ),
                  child: const BrandIcon(
                    icon: BrandIconType.give,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpacing.s16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Give',
                        style: AppTypography.titleSmall(color: colors.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Partner in the Gospel through our secure giving portal.',
                        style: AppTypography.caption(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.arrowUpRight, size: 18, color: colors.brand),
              ],
            ),
          ),
        ),
      ),
    );
    // [Know Jesus / Salvation Card commented out per user request]
    /*
    return Row(
      children: [
        // Give Card
        Expanded(...),
        // Know Jesus Card
        Expanded(...),
      ],
    );
    */
  }

  // [Salvation dialog commented out per user request]
  /*
  void _showSalvationDialog(BuildContext context, HOFColors colors) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => Container(
        ...
      ),
    );
  }
  */
}
