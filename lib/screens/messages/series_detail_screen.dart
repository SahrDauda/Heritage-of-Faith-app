import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/message.dart';
import '../../core/models/series.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/brand_icon.dart';
import '../../widgets/common/linkable_text.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/messages/message_card.dart';
import '../video/video_player_screen.dart';

class SeriesDetailScreen extends StatefulWidget {
  final Series series;
  final MessagesRepository messagesRepository;
  final PlayerController playerController;
  final DownloadManager downloadManager;

  const SeriesDetailScreen({
    super.key,
    required this.series,
    required this.messagesRepository,
    required this.playerController,
    required this.downloadManager,
  });

  @override
  State<SeriesDetailScreen> createState() => _SeriesDetailScreenState();
}

class _SeriesDetailScreenState extends State<SeriesDetailScreen> {
  List<Message> _messages = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  int _displayedPartsCount = 8;
  MessageDisplayMode _displayMode = MessageDisplayMode.video;
  bool _isPartOneFirst = true;

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  Future<void> _loadMessages() async {
    try {
      final msgs = await widget.messagesRepository.getMessagesForSeries(widget.series.id);
      if (mounted) {
        setState(() {
          _messages = msgs;
          _applySort();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _applySort() {
    if (_isPartOneFirst) {
      _messages.sort((a, b) => a.partNumber.compareTo(b.partNumber));
    } else {
      _messages.sort((a, b) => b.partNumber.compareTo(a.partNumber));
    }
  }

  void _toggleSortOrder() {
    setState(() {
      _isPartOneFirst = !_isPartOneFirst;
      _applySort();
    });
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() => _isLoadingMore = true);
    await Future.delayed(const Duration(milliseconds: 600));
    if (mounted) {
      setState(() {
        _displayedPartsCount += 6;
        _isLoadingMore = false;
      });
    }
  }

  bool _isMessageAudioPlayable(Message m) => AudioPlayability.isPlayable(
        m,
        repository: widget.messagesRepository,
        playerController: widget.playerController,
        downloadManager: widget.downloadManager,
      );

  List<Message> get _visibleMessages {
    if (_displayMode == MessageDisplayMode.video) {
      return _messages.where((m) => m.hasVideo).toList();
    }
    return _messages.where(_isMessageAudioPlayable).toList();
  }

  List<Message> get _paginatedMessages =>
      _visibleMessages.length <= _displayedPartsCount
          ? _visibleMessages
          : _visibleMessages.sublist(0, _displayedPartsCount);

  bool get _hasMore => _visibleMessages.length > _displayedPartsCount;

  void _playFromPartOne() {
    final source = _displayMode == MessageDisplayMode.audio
        ? _visibleMessages
        : (_visibleMessages.isNotEmpty ? _visibleMessages : _messages);
    if (source.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _displayMode == MessageDisplayMode.audio
                ? 'No playable audio messages are available in this series yet.'
                : 'No messages available in this series yet.',
            style: AppTypography.bodyMedium(color: AppColors.white),
          ),
          backgroundColor: AppColors.lightBrandDark,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    // Sort by part number ascending
    final sorted = List<Message>.from(source)
      ..sort((a, b) => a.partNumber.compareTo(b.partNumber));
    final first = sorted.first;

    if (_isMessageAudioPlayable(first)) {
      widget.playerController.playMessage(first);
      // Enqueue remaining playable audio parts
      for (int i = 1; i < sorted.length; i++) {
        if (_isMessageAudioPlayable(sorted[i])) {
          widget.playerController.addToQueue(sorted[i]);
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Playing from Part 1. Remaining parts queued.', style: AppTypography.bodyMedium(color: AppColors.white)),
          backgroundColor: widget.playerController.currentMessage != null ? Theme.of(context).colorScheme.primary : AppColors.lightBrandDark,
          duration: const Duration(seconds: 2),
        ),
      );
    } else if (first.hasVideo) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VideoPlayerScreen(
            message: first,
            playerController: widget.playerController,
            downloadManager: widget.downloadManager,
            messagesRepository: widget.messagesRepository,
          ),
        ),
      );
    }
  }

  void _downloadAll() {
    final downloadable = _messages.where(_isMessageAudioPlayable).toList();
    if (downloadable.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'No downloadable audio parts are available in this series yet.',
            style: AppTypography.bodyMedium(color: AppColors.white),
          ),
          backgroundColor: AppColors.lightBrandDark,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    for (final msg in downloadable) {
      widget.downloadManager.startDownload(msg);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Downloading all ${widget.series.title} audio parts...', style: AppTypography.bodyMedium(color: AppColors.white)),
        backgroundColor: AppColors.lightBrandDark,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.series.title, style: AppTypography.titleMedium(color: colors.textPrimary)),
        leading: IconButton(
          icon: Icon(LucideIcons.chevronLeft, color: colors.textPrimary),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Builder(
            builder: (btnCtx) => IconButton(
              icon: Icon(LucideIcons.share2, color: colors.textSecondary),
              tooltip: 'Share Series',
              onPressed: () => AppShare.shareSeries(btnCtx, widget.series),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: NotificationListener<ScrollNotification>(
        onNotification: (ScrollNotification scrollInfo) {
          if (scrollInfo.metrics.pixels >= scrollInfo.metrics.maxScrollExtent - 250 &&
              !_isLoadingMore &&
              _hasMore) {
            _loadMore();
          }
          return false;
        },
        child: SingleChildScrollView(
        padding: AppSpacing.screenPaddingAll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Series Artwork Header (3:4 ratio centered — displays immediately)
            Center(
              child: Container(
                width: 160,
                height: 213,
                decoration: BoxDecoration(
                  color: colors.brandTint,
                  borderRadius: AppRadii.borderLg,
                  border: Border.all(color: colors.border, width: 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: widget.series.artworkUrl.isNotEmpty
                    ? Image.network(
                        widget.series.artworkUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Center(
                          child: BrandIcon(
                            icon: BrandIconType.messages,
                            size: 48,
                            color: colors.brand,
                          ),
                        ),
                      )
                    : Center(
                        child: BrandIcon(
                          icon: BrandIconType.messages,
                          size: 48,
                          color: colors.brand,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            Text(
              widget.series.title,
              style: AppTypography.titleLarge(color: colors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              _isLoading
                  ? '${widget.series.year} • ${widget.series.messageCount} Parts'
                  : '${widget.series.year} • ${widget.series.messageCount} Parts • ${_messages.length} Available',
              style: AppTypography.caption(color: colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.s12),
            LinkableText(
              text: widget.series.description,
              style: AppTypography.bodyMedium(color: colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.s20),
            // Actions: "Play from Part 1" and "Download All" (Fixed buttons)
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _messages.isNotEmpty ? _playFromPartOne : null,
                    icon: const Icon(LucideIcons.play, size: 18, color: AppColors.white),
                    label: Text('Play from Part 1', style: AppTypography.labelLarge(color: AppColors.white)),
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _messages.isNotEmpty ? _downloadAll : null,
                    icon: Icon(LucideIcons.downloadCloud, size: 18, color: colors.brand),
                    label: Text('Download All', style: AppTypography.labelLarge(color: colors.brand)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s24),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                Text(
                  _displayMode == MessageDisplayMode.video
                      ? 'VIDEOS IN THIS SERIES'
                      : 'MESSAGES IN THIS SERIES',
                  style: AppTypography.labelSmall(color: colors.brand),
                ),
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Material(
                      color: colors.surfaceAlt,
                      borderRadius: AppRadii.borderSm,
                      child: InkWell(
                        borderRadius: AppRadii.borderSm,
                        onTap: _toggleSortOrder,
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            borderRadius: AppRadii.borderSm,
                            border: Border.all(color: colors.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _isPartOneFirst ? LucideIcons.arrowDown : LucideIcons.arrowUp,
                                size: 14,
                                color: colors.brand,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _isPartOneFirst ? 'Part 1 First' : 'Latest First',
                                style: AppTypography.caption(
                                  color: colors.textPrimary,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Container(
                      height: 34,
                      decoration: BoxDecoration(
                        color: colors.surfaceAlt,
                        borderRadius: AppRadii.borderSm,
                        border: Border.all(color: colors.border),
                      ),
                      padding: const EdgeInsets.all(2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildModeButton(
                            label: 'Videos',
                            icon: LucideIcons.playSquare,
                            isSelected: _displayMode == MessageDisplayMode.video,
                            onTap: () => setState(() => _displayMode = MessageDisplayMode.video),
                            colors: colors,
                          ),
                          _buildModeButton(
                            label: 'Audio',
                            icon: LucideIcons.headphones,
                            isSelected: _displayMode == MessageDisplayMode.audio,
                            onTap: () => setState(() => _displayMode = MessageDisplayMode.audio),
                            colors: colors,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            if (_isLoading)
              Shimmer(
                child: Column(
                  children: [
                    _displayMode == MessageDisplayMode.video
                        ? const ShimmerVideoCard()
                        : const ShimmerMessageTile(),
                    _displayMode == MessageDisplayMode.video
                        ? const ShimmerVideoCard()
                        : const ShimmerMessageTile(),
                    _displayMode == MessageDisplayMode.video
                        ? const ShimmerVideoCard()
                        : const ShimmerMessageTile(),
                  ],
                ),
              ) else if (_visibleMessages.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s32),
                child: Center(
                  child: Column(
                    children: [
                      Text(
                        _displayMode == MessageDisplayMode.audio
                            ? 'No playable audio messages in this series yet.'
                            : 'No messages available in this series yet.',
                        style: AppTypography.bodyMedium(color: colors.textMuted),
                        textAlign: TextAlign.center,
                      ),
                      if (_displayMode == MessageDisplayMode.audio &&
                          _messages.any((m) => m.hasVideo)) ...[
                        const SizedBox(height: AppSpacing.s12),
                        OutlinedButton(
                          onPressed: () =>
                              setState(() => _displayMode = MessageDisplayMode.video),
                          child: const Text('Switch to Video'),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else ...[
              ..._paginatedMessages.map((m) {
                return MessageCard(
                  message: m,
                  displayMode: _displayMode,
                  playerController: widget.playerController,
                  downloadManager: widget.downloadManager,
                  messagesRepository: widget.messagesRepository,
                );
              }),
              if (_isLoadingMore)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s12),
                  child: Shimmer(
                    child: Column(
                      children: [
                        _displayMode == MessageDisplayMode.video
                            ? const ShimmerVideoCard()
                            : const ShimmerMessageTile(),
                        _displayMode == MessageDisplayMode.video
                            ? const ShimmerVideoCard()
                            : const ShimmerMessageTile(),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    ),
  );
}

  Widget _buildModeButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required HOFColors colors,
  }) {
    return Material(
      color: isSelected ? colors.brand : Colors.transparent,
      borderRadius: AppRadii.borderSm,
      child: InkWell(
        borderRadius: AppRadii.borderSm,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: isSelected ? AppColors.white : colors.textSecondary,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: AppTypography.caption(
                  color: isSelected ? AppColors.white : colors.textSecondary,
                  weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

