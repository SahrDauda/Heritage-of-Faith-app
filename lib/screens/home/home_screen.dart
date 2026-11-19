import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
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
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../widgets/dialogs/external_link_sheet.dart';
import '../../widgets/home/home_announcement_card.dart';
import '../../widgets/home/home_continue_listening_card.dart';
import '../../widgets/home/home_editorial_post_card.dart';
import '../../widgets/home/home_greeting_and_shimmer.dart';
import '../../widgets/home/home_hero_card.dart';
import '../../widgets/home/home_recent_series_shelf.dart';
import '../../widgets/player/full_audio_player_sheet.dart';
import '../../widgets/player/in_card_media_player.dart';
import '../../widgets/player/youtube_sync_helper.dart';
import '../connect/testimony_form_screen.dart';
import '../live/live_service_screen.dart';
import '../messages/all_series_screen.dart';
import '../messages/message_detail_screen.dart';
import '../messages/series_detail_screen.dart';
import '../more/give_screen.dart';
import '../read/devotional_reader_screen.dart';
import '../video/video_player_screen.dart';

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

  bool _isHeroPlayerActive = false;
  bool _isInCardAudioMode = false;
  bool _isCardPlaying = false;
  bool _isCardMuted = false;
  double _cardPlaybackRate = 1.0;
  Duration _cardPosition = Duration.zero;
  Duration _cardDuration = const Duration(minutes: 32, seconds: 6);
  bool _ownsSharedAudio = false;
  String? _ownedAudioMessageId;
  bool _lastSharedBuffering = false;
  String? _lastSharedError;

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
    if (!_isInCardAudioMode &&
        _latestMessage != null &&
        _liveStatus.state != LiveState.liveNow) {
      final pos = _heroYoutubeSync.currentPosition(
        _liveYoutubeController,
        fallback: _cardPosition,
      );
      widget.playerController.syncExternalPosition(_latestMessage!.id, pos);
    }
    widget.playerController.removeListener(_onSharedPlayerChanged);
    _disposeLiveYoutubeController();
    super.dispose();
  }

  void _disposeLiveYoutubeController() {
    _liveYoutubeController?.removeListener(_onLiveVideoTick);
    _liveYoutubeController?.dispose();
    _liveYoutubeController = null;
    _heroYoutubeSync.reset();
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
      if (_ownsSharedAudio &&
          _isInCardAudioMode &&
          activeId == _ownedAudioMessageId) {
        final nextDur = pc.duration.inSeconds > 0 ? pc.duration : _cardDuration;
        if (!_isCardPlaying ||
            pc.isBuffering != _lastSharedBuffering ||
            pc.playbackErrorMessage != _lastSharedError ||
            (pc.position.inSeconds - _cardPosition.inSeconds).abs() >= 1 ||
            nextDur.inSeconds != _cardDuration.inSeconds ||
            pc.isMuted != _isCardMuted ||
            pc.speed != _cardPlaybackRate) {
          setState(() {
            _isCardPlaying = true;
            _lastSharedBuffering = pc.isBuffering;
            _lastSharedError = pc.playbackErrorMessage;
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
    } else if (_ownsSharedAudio &&
        _isInCardAudioMode &&
        activeId == _ownedAudioMessageId &&
        (_isCardPlaying ||
            pc.isBuffering != _lastSharedBuffering ||
            pc.playbackErrorMessage != _lastSharedError)) {
      setState(() {
        _isCardPlaying = false;
        _lastSharedBuffering = pc.isBuffering;
        _lastSharedError = pc.playbackErrorMessage;
      });
    }
  }

  Message? get _activeHeroAudioMessage {
    if (_liveStatus.state == LiveState.liveNow) {
      final vid = _liveStatus.youtubeVideoId ?? '';
      return Message(
        id: 'live_service_${vid.isNotEmpty ? vid : 'mixlr'}',
        title: _liveStatus.streamTitle.isNotEmpty
            ? _liveStatus.streamTitle
            : 'Live Service',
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
        thumbnailUrl:
            vid.isNotEmpty ? 'https://i.ytimg.com/vi/$vid/hqdefault.jpg' : '',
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
    final isRunningInTest =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (isRunningInTest || videoId.isEmpty) return;

    final currentId = _liveYoutubeController?.initialVideoId;
    if (_liveYoutubeController == null || currentId != videoId) {
      _disposeLiveYoutubeController();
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
      _disposeLiveYoutubeController();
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
      if (_isInCardAudioMode ||
          (!isLive && audioMsg != null && !audioMsg.hasVideo)) {
        final pc = widget.playerController;
        if (_isCardPlaying && pc.isPlaying) {
          pc.pause();
          setState(() => _isCardPlaying = false);
        } else if (audioMsg != null) {
          _disposeLiveYoutubeController();
          _ownsSharedAudio = true;
          _ownedAudioMessageId = audioMsg.id;
          setState(() => _isCardPlaying = true);
          pc.playMessage(
            audioMsg,
            startPosition:
                !isLive && _cardPosition > Duration.zero ? _cardPosition : null,
          );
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
      final pos = isLive
          ? Duration.zero
          : _heroYoutubeSync.currentPosition(
              _liveYoutubeController,
              fallback: _cardPosition,
            );
      _liveYoutubeController?.pause();
      _disposeLiveYoutubeController();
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

      Message? continueMsg;
      final lastId = widget.storage?.getLastPlayedMessageId();
      if (lastId != null) {
        final messages = await widget.messagesRepository.getMessages();
        final candidate = messages.cast<Message?>().firstWhere(
              (m) => m?.id == lastId,
              orElse: () => null,
            );
        if (candidate != null &&
            AudioPlayability.isPlayable(
              candidate,
              repository: widget.messagesRepository,
              playerController: widget.playerController,
              downloadManager: widget.downloadManager,
            )) {
          continueMsg = candidate;
        }
      }
      final fallbackAudioLatest = AudioPlayability.isPlayable(
        latestMsg,
        repository: widget.messagesRepository,
        playerController: widget.playerController,
        downloadManager: widget.downloadManager,
      )
          ? latestMsg
          : null;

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
          _continueListeningMessage = continueMsg ?? fallbackAudioLatest;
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

  Future<void> _openLiveServiceScreen() async {
    _liveYoutubeController?.pause();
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
  }

  Future<void> _openFullscreenHero() async {
    final isLive = _liveStatus.state == LiveState.liveNow;
    final activePos = _isInCardAudioMode
        ? widget.playerController.position
        : _heroYoutubeSync.currentPosition(
            _liveYoutubeController,
            fallback: _cardPosition,
          );
    _liveYoutubeController?.pause();
    if (isLive) {
      await _openLiveServiceScreen();
      return;
    }
    if (_latestMessage == null) return;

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

  Future<void> _handleAnnouncementAction(
    BuildContext context,
    Announcement ann,
  ) async {
    switch (ann.actionType) {
      case AnnouncementActionType.liveService:
        _pauseHeroVideoOnly();
        if (!mounted) return;
        await _openLiveServiceScreen();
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
        _openSeriesLibrary();
        return;

      case AnnouncementActionType.messages:
        _openSeriesLibrary();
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
        _pauseHeroVideoOnly();
        DevotionalReaderScreen.openAnnouncement(
          context,
          ann,
          announcementsRepository: widget.announcementsRepository,
          storage: widget.storage,
        );
        return;

      case AnnouncementActionType.none:
        return;
    }
  }

  void _openSeriesLibrary() {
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
  }

  Widget _buildInCardMediaStage(BuildContext context, HOFColors colors) {
    final isLive = _liveStatus.state == LiveState.liveNow;
    final pc = widget.playerController;
    final activeAudioMsg = _activeHeroAudioMessage;
    final isOwnAudio =
        activeAudioMsg != null && pc.currentMessage?.id == activeAudioMsg.id;

    return InCardMediaPlayer(
      youtubeController: _liveYoutubeController,
      thumbnailUrl: _latestMessage?.thumbnailUrl ?? '',
      videoBadgeLabel: isLive ? 'LIVE NOW' : 'LATEST MESSAGE',
      audioBadgeLabel: isLive ? 'LIVE NOW • AUDIO' : 'AUDIO MODE',
      showLiveDot: isLive,
      isAudioMode: _isInCardAudioMode,
      isPlaying: _isCardPlaying,
      isBuffering: _isInCardAudioMode && isOwnAudio && pc.isBuffering,
      errorMessage:
          _isInCardAudioMode && isOwnAudio ? pc.playbackErrorMessage : null,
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
      onFullscreen: _openFullscreenHero,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final visibleAnnouncements = _visibleAnnouncements;

    return Scaffold(
      backgroundColor: colors.bg,
      body: RefreshIndicator(
        onRefresh: () async {
          widget.playerController.clearUnplayableAudioIds();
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
              const HomeGreetingHeader(),
              if (_isLoading)
                const HomeLoadingPlaceholders()
              else ...[
                Padding(
                  padding: AppSpacing.screenPadding,
                  child: HomeHeroCard(
                    liveStatus: _liveStatus,
                    latestMessage: _latestMessage,
                    playerController: widget.playerController,
                    isHeroPlayerActive: _isHeroPlayerActive,
                    isInCardAudioMode: _isInCardAudioMode,
                    isCardPlaying: _isCardPlaying,
                    canListenAudio: _latestMessage != null &&
                        AudioPlayability.isPlayable(
                          _latestMessage!,
                          repository: widget.messagesRepository,
                          playerController: widget.playerController,
                          downloadManager: widget.downloadManager,
                        ),
                    mediaStageBuilder: _buildInCardMediaStage,
                    onOpenLiveScreen: _openLiveServiceScreen,
                    onOpenMessageDetail: () {
                      final msg = _latestMessage;
                      if (msg == null) return;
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
                    onPlayHeroVideo: () {
                      final msg = _latestMessage;
                      if (msg != null) {
                        _startHeroPlaybackInCard(msg, audioMode: false);
                      }
                    },
                    onAudioPrimaryTap: () {
                      final msg = _latestMessage;
                      if (msg == null) return;
                      if (_isHeroPlayerActive && _isInCardAudioMode) {
                        _toggleCardPlayPause();
                      } else {
                        _startHeroPlaybackInCard(msg, audioMode: true);
                      }
                    },
                  ),
                ),
                if (_continueListeningMessage != null) ...[
                  const SizedBox(height: AppSpacing.s16),
                  Padding(
                    padding: AppSpacing.screenPadding,
                    child: HomeContinueListeningCard(
                      fallbackMessage: _continueListeningMessage!,
                      playerController: widget.playerController,
                      onTogglePlayPause: (msg) {
                        _ownsSharedAudio = false;
                        _ownedAudioMessageId = null;
                        _pauseHeroVideoOnly();
                        final pc = widget.playerController;
                        if (pc.currentMessage?.id == msg.id && pc.isPlaying) {
                          pc.pause();
                        } else {
                          pc.playMessage(msg);
                        }
                      },
                      onOpenFullPlayer: (msg) {
                        FullAudioPlayerSheet.show(
                          context,
                          playerController: widget.playerController,
                          storage: widget.storage,
                          downloadManager: widget.downloadManager,
                          messagesRepository: widget.messagesRepository,
                        );
                      },
                    ),
                  ),
                ],
                if (visibleAnnouncements.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s16),
                  Padding(
                    padding: AppSpacing.screenPadding,
                    child: HomeAnnouncementCard(
                      items: visibleAnnouncements,
                      currentIndex: _announcementIndex,
                      onIndexChanged: (next) =>
                          setState(() => _announcementIndex = next),
                      onAction: (ann) => _handleAnnouncementAction(context, ann),
                      onDismiss: _dismissAnnouncement,
                    ),
                  ),
                ],
                if (_recentSeries.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s24),
                  HomeRecentSeriesShelf(
                    seriesList: _recentSeries,
                    onSeeAll: _openSeriesLibrary,
                    onOpenSeries: (series) {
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
                  ),
                ],
                if (_latestPost != null) ...[
                  const SizedBox(height: AppSpacing.s20),
                  Padding(
                    padding: AppSpacing.screenPadding,
                    child: HomeEditorialPostCard(
                      post: _latestPost!,
                      onNavigateToRead: widget.onNavigateToRead,
                    ),
                  ),
                ],
              ],
              const SizedBox(height: AppSpacing.s24),
              const Padding(
                padding: AppSpacing.screenPadding,
                child: HomeGiveCard(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
