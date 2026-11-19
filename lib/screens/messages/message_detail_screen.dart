import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/message.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/dialogs/external_link_sheet.dart';
import '../../widgets/common/linkable_text.dart';
import '../../widgets/messages/download_button.dart';
import '../../widgets/messages/message_card.dart';
import '../../widgets/player/full_audio_player_sheet.dart';
import '../../widgets/player/scripture_sheet.dart';
import '../video/video_player_screen.dart';

class MessageDetailScreen extends StatefulWidget {
  final Message message;
  final MessagesRepository messagesRepository;
  final PlayerController playerController;
  final DownloadManager downloadManager;

  const MessageDetailScreen({
    super.key,
    required this.message,
    required this.messagesRepository,
    required this.playerController,
    required this.downloadManager,
  });

  @override
  State<MessageDetailScreen> createState() => _MessageDetailScreenState();
}

class _MessageDetailScreenState extends State<MessageDetailScreen> {
  List<Message> _nextInSeries = [];
  bool _isSaved = false;

  @override
  void initState() {
    super.initState();
    _loadNextInSeries();
  }

  Future<void> _loadNextInSeries() async {
    final list = await widget.messagesRepository.getMessagesForSeries(widget.message.seriesId);
    if (mounted) {
      final filtered = AudioPlayability.filterPlayable(
        list.where((m) => m.id != widget.message.id),
        repository: widget.messagesRepository,
        playerController: widget.playerController,
        downloadManager: widget.downloadManager,
      ).take(3).toList();
      setState(() {
        _nextInSeries = filtered;
      });
    }
  }

  void _playVideo() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoPlayerScreen(
          message: widget.message,
          playerController: widget.playerController,
          downloadManager: widget.downloadManager,
          messagesRepository: widget.messagesRepository,
        ),
      ),
    );
  }

  void _playAudio() {
    widget.playerController.playMessage(widget.message);
    FullAudioPlayerSheet.show(
      context,
      playerController: widget.playerController,
      downloadManager: widget.downloadManager,
      messagesRepository: widget.messagesRepository,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final dateFormatted = DateFormat('EEEE, MMMM d, yyyy').format(widget.message.date);

    return Scaffold(
      appBar: AppBar(
        title: Text('Message Details', style: AppTypography.titleMedium(color: colors.textPrimary)),
        leading: IconButton(
          icon: Icon(LucideIcons.chevronLeft, color: colors.textPrimary),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isSaved ? LucideIcons.bookmarkCheck : LucideIcons.bookmark,
              color: _isSaved ? colors.brand : colors.textSecondary,
            ),
            tooltip: _isSaved ? 'Saved to bookmarks' : 'Save message',
            onPressed: () {
              setState(() => _isSaved = !_isSaved);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(_isSaved ? 'Saved to bookmarks' : 'Removed from bookmarks', style: AppTypography.bodyMedium(color: AppColors.white)),
                  backgroundColor: colors.brandDark,
                  duration: const Duration(seconds: 1),
                ),
              );
            },
          ),
          Builder(
            builder: (btnCtx) => IconButton(
              icon: Icon(LucideIcons.share2, color: colors.textSecondary),
              tooltip: 'Share',
              onPressed: () => AppShare.shareMessage(btnCtx, widget.message),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SelectionArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 16:9 Artwork/Video Preview Banner (Tapping plays video if video message, or playable audio)
            GestureDetector(
              onTap: widget.message.hasVideo
                  ? _playVideo
                  : (AudioPlayability.isPlayable(
                      widget.message,
                      repository: widget.messagesRepository,
                      playerController: widget.playerController,
                      downloadManager: widget.downloadManager,
                    )
                      ? _playAudio
                      : null),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.message.thumbnailUrl.isNotEmpty
                        ? Image.network(
                            widget.message.thumbnailUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(color: colors.brandTint),
                          )
                        : Container(color: colors.brandTint),
                    Container(color: colors.textPrimary.withValues(alpha: 0.3)),
                    Center(
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: colors.brand,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: const Icon(LucideIcons.play, color: AppColors.white, size: 28),
                          tooltip: widget.message.hasVideo ? 'Watch Video' : 'Play Audio',
                          onPressed: widget.message.hasVideo
                              ? _playVideo
                              : (AudioPlayability.isPlayable(
                                  widget.message,
                                  repository: widget.messagesRepository,
                                  playerController: widget.playerController,
                                  downloadManager: widget.downloadManager,
                                )
                                  ? _playAudio
                                  : null),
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
                          widget.message.durationFormatted,
                          style: AppTypography.caption(color: AppColors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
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
                    '${widget.message.speaker} • $dateFormatted',
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                  ),
                  if (widget.message.hasDisplayableScripture) ...[
                    const SizedBox(height: AppSpacing.s12),
                    // Scripture Chip (tappable to view Scripture Sheet)
                    InkWell(
                      borderRadius: AppRadii.borderSm,
                      onTap: () => ScriptureSheet.show(context, widget.message),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: colors.brandTint,
                          borderRadius: AppRadii.borderSm,
                          border: Border.all(color: colors.brand.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(LucideIcons.bookOpen, size: 16, color: colors.brand),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                '${widget.message.scriptureRef} ${widget.message.scriptureTranslation}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelMedium(color: colors.brand),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(LucideIcons.chevronRight, size: 14, color: colors.brand),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s16),
                  ListenableBuilder(
                    listenable: widget.playerController,
                    builder: (context, _) {
                      final canListenAudio = AudioPlayability.isPlayable(
                        widget.message,
                        repository: widget.messagesRepository,
                        playerController: widget.playerController,
                        downloadManager: widget.downloadManager,
                      );
                      if (widget.message.hasVideo) {
                        return Wrap(
                          spacing: AppSpacing.s8,
                          runSpacing: AppSpacing.s8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(48, AppSpacing.minTouchTarget),
                              ),
                              onPressed: _playVideo,
                              icon: const Icon(LucideIcons.playSquare, size: 18, color: AppColors.white),
                              label: Text(
                                'Watch Video',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelLarge(color: AppColors.white),
                              ),
                            ),
                            if (canListenAudio) ...[
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(48, AppSpacing.minTouchTarget),
                                ),
                                onPressed: _playAudio,
                                icon: Icon(LucideIcons.headphones, size: 18, color: colors.brand),
                                label: Text(
                                  'Listen Audio',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelLarge(color: colors.brand),
                                ),
                              ),
                              DownloadButton(
                                message: widget.message,
                                downloadManager: widget.downloadManager,
                              ),
                            ],
                          ],
                        );
                      }
                      if (canListenAudio) {
                        return Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _playAudio,
                                icon: const Icon(LucideIcons.headphones, size: 18, color: AppColors.white),
                                label: Text('Listen Audio', style: AppTypography.labelLarge(color: AppColors.white)),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.s12),
                            DownloadButton(
                              message: widget.message,
                              downloadManager: widget.downloadManager,
                            ),
                          ],
                        );
                      }
                      return Text(
                        'Audio is not available for this message yet.',
                        style: AppTypography.bodyMedium(color: colors.textMuted),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  // Dedicated Mixlr Stream Channel Link per pastoral staff request
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 42),
                      ),
                      onPressed: () {
                        ExternalLinkSheet.show(
                          context,
                          url: 'https://hofchurchglobal.mixlr.com',
                          destinationName: 'HOF Mixlr Audio Channel',
                        );
                      },
                      icon: Icon(LucideIcons.radio, size: 16, color: colors.brand),
                      label: Text(
                        'Listen on HOF Mixlr Channel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelMedium(color: colors.brand),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  SizedBox(
                    width: double.infinity,
                    child: Builder(
                      builder: (btnCtx) => OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                        ),
                        onPressed: () => AppShare.shareMessage(btnCtx, widget.message),
                        icon: Icon(LucideIcons.share2, size: 16, color: colors.brand),
                        label: Text(
                          widget.message.hasVideo ? 'Share Video' : 'Share Message',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelMedium(color: colors.brand),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s20),
                  Text(
                    'MESSAGE SUMMARY',
                    style: AppTypography.labelSmall(color: colors.brand),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  LinkableText(
                    text: widget.message.description.isNotEmpty
                        ? widget.message.description
                        : 'Part of the vital teaching ministry at Heritage of Faith Church. Grounded in apostolic scripture and practical spiritual growth.',
                    style: AppTypography.bodyLarge(color: colors.textPrimary),
                  ),
                  const SizedBox(height: AppSpacing.s24),
                  if (_nextInSeries.isNotEmpty) ...[
                    Text(
                      'NEXT IN THIS SERIES',
                      style: AppTypography.labelSmall(color: colors.brand),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    ..._nextInSeries.map((m) {
                      return MessageCard(
                        message: m,
                        displayMode: MessageDisplayMode.audio,
                        playerController: widget.playerController,
                        downloadManager: widget.downloadManager,
                        messagesRepository: widget.messagesRepository,
                        onTap: () {
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                              builder: (_) => MessageDetailScreen(
                                message: m,
                                messagesRepository: widget.messagesRepository,
                                playerController: widget.playerController,
                                downloadManager: widget.downloadManager,
                              ),
                            ),
                          );
                        },
                      );
                    }),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
}
