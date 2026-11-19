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
import '../../screens/video/video_player_screen.dart';
import '../player/full_audio_player_sheet.dart';
import 'download_button.dart';

enum MessageDisplayMode {
  audio,
  video,
}

class MessageCard extends StatelessWidget {
  final Message message;
  final MessageDisplayMode displayMode;
  final PlayerController playerController;
  final DownloadManager downloadManager;
  final MessagesRepository? messagesRepository;
  final VoidCallback? onTap;

  const MessageCard({
    super.key,
    required this.message,
    required this.displayMode,
    required this.playerController,
    required this.downloadManager,
    this.messagesRepository,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: playerController,
      builder: (context, _) {
        if (displayMode == MessageDisplayMode.audio &&
            !AudioPlayability.isPlayable(
              message,
              repository: messagesRepository,
              playerController: playerController,
              downloadManager: downloadManager,
            )) {
          return const SizedBox.shrink();
        }
        return displayMode == MessageDisplayMode.audio
            ? _buildAudioCard(context)
            : _buildVideoCard(context);
      },
    );
  }

  void _openAudioSheet(BuildContext context) {
    FullAudioPlayerSheet.show(
      context,
      playerController: playerController,
      downloadManager: downloadManager,
      messagesRepository: messagesRepository,
      storage: playerController.storage,
    );
  }

  void _handleAudioCardTap(BuildContext context) {
    if (message.hasAudio) {
      final isCurrent = playerController.currentMessage?.id == message.id;
      if (isCurrent && playerController.isPlaying) {
        _openAudioSheet(context);
      } else {
        playerController.playMessage(message);
      }
    } else if (message.hasVideo) {
      _openVideoPlayer(context);
    }
  }

  Widget _buildAudioCard(BuildContext context) {
    final colors = context.hofColors;
    final isCurrent = playerController.currentMessage?.id == message.id;
    final isPlaying = isCurrent && playerController.isPlaying;
    final isBuffering = isCurrent && playerController.isBuffering;
    final errorMsg = isCurrent ? playerController.playbackErrorMessage : null;
    final dateFormatted = DateFormat('MMM d, yyyy').format(message.date);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.s8),
      decoration: BoxDecoration(
        color: isCurrent ? colors.brandTint : colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: isCurrent ? colors.brand : colors.border,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.borderMd,
          onTap: onTap ?? () => _handleAudioCardTap(context),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Play / Pause trigger button (48dp target, 40dp visual circle)
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        if (!message.hasAudio) {
                          if (message.hasVideo) _openVideoPlayer(context);
                          return;
                        }
                        if (isCurrent) {
                          playerController.togglePlayPause();
                        } else {
                          playerController.playMessage(message);
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: isCurrent ? AppColors.lightBrand : colors.surfaceAlt,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isPlaying ? LucideIcons.pause : LucideIcons.play,
                            size: 18,
                            color: isCurrent ? AppColors.white : colors.brand,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    // Title and speaker
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            message.title,
                            style: AppTypography.titleSmall(color: colors.textPrimary),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${message.speaker} • $dateFormatted',
                            style: AppTypography.caption(color: colors.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    // Download action button
                    DownloadButton(
                      message: message,
                      downloadManager: downloadManager,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s8),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (message.hasDisplayableScripture)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: colors.surfaceAlt,
                          borderRadius: AppRadii.borderSm,
                        ),
                        child: Text(
                          '${message.scriptureRef} ${message.scriptureTranslation}',
                          style: AppTypography.caption(
                            color: colors.textSecondary,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ),
                    Text(
                      isBuffering
                          ? 'Loading audio...'
                          : message.durationFormatted,
                      style: AppTypography.caption(
                        color: isBuffering ? colors.brand : colors.textMuted,
                        weight: isBuffering ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                    if (isCurrent)
                      _buildActionPill(
                        colors: colors,
                        icon: LucideIcons.slidersHorizontal,
                        label: 'Controls',
                        tooltip: 'Open audio player controls',
                        backgroundColor: colors.surface,
                        borderColor: colors.brand,
                        onTap: () => _openAudioSheet(context),
                      ),
                    if (message.hasVideo)
                      _buildActionPill(
                        colors: colors,
                        icon: LucideIcons.playSquare,
                        label: 'Watch Video',
                        tooltip: 'Watch Video',
                        backgroundColor: colors.brandTint,
                        onTap: () => _openVideoPlayer(context),
                      ),
                    Builder(
                      builder: (btnCtx) => _buildActionPill(
                        colors: colors,
                        icon: LucideIcons.share2,
                        label: 'Share',
                        tooltip: message.hasVideo ? 'Share video link' : 'Share message',
                        backgroundColor: colors.surfaceAlt,
                        borderColor: colors.border,
                        onTap: () => AppShare.shareMessage(btnCtx, message),
                      ),
                    ),
                  ],
                ),
                if (errorMsg != null && errorMsg.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    errorMsg,
                    style: AppTypography.caption(color: colors.error),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openVideoPlayer(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoPlayerScreen(
          message: message,
          playerController: playerController,
          downloadManager: downloadManager,
          messagesRepository: messagesRepository,
          storage: playerController.storage,
        ),
      ),
    );
  }

  Widget _buildActionPill({
    required HOFColors colors,
    required IconData icon,
    required String label,
    required Color backgroundColor,
    required VoidCallback onTap,
    Color? borderColor,
    String? tooltip,
  }) {
    final pill = Material(
      color: backgroundColor,
      borderRadius: AppRadii.borderSm,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.borderSm,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: AppRadii.borderSm,
            border: borderColor != null ? Border.all(color: borderColor) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: colors.brand),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSmall(color: colors.brand),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (tooltip == null) return pill;
    return Tooltip(message: tooltip, child: pill);
  }

  Widget _buildVideoCard(BuildContext context) {
    final colors = context.hofColors;
    final dateFormatted = DateFormat('MMM d, yyyy').format(message.date);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.s16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.borderMd,
          onTap: onTap ??
              () {
                if (message.hasVideo) {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => VideoPlayerScreen(
                        message: message,
                        playerController: playerController,
                        downloadManager: downloadManager,
                        messagesRepository: messagesRepository,
                      ),
                    ),
                  );
                } else if (message.hasAudio) {
                  playerController.playMessage(message);
                }
              },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 16:9 Video Thumbnail
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.md - 1)),
                      child: message.thumbnailUrl.isNotEmpty
                          ? Image.network(
                              message.thumbnailUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(color: colors.brandTint),
                            )
                          : Container(color: colors.brandTint),
                    ),
                    // Play Overlay
                    Center(
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.lightBrand.withValues(alpha: 0.9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(LucideIcons.play, color: AppColors.white, size: 24),
                      ),
                    ),
                    // Video duration badge
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.lightTextPrimary.withValues(alpha: 0.8),
                          borderRadius: AppRadii.borderSm,
                        ),
                        child: Text(
                          message.durationFormatted,
                          style: AppTypography.caption(color: AppColors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.s12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message.title,
                      style: AppTypography.titleSmall(color: colors.textPrimary),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${message.speaker} • $dateFormatted',
                      style: AppTypography.caption(color: colors.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (message.hasDisplayableScripture)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: colors.brandTint,
                              borderRadius: AppRadii.borderSm,
                            ),
                            child: Text(
                              '${message.scriptureRef} ${message.scriptureTranslation}',
                              style: AppTypography.caption(color: colors.brand),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        if (AudioPlayability.isPlayable(
                          message,
                          repository: messagesRepository,
                          playerController: playerController,
                          downloadManager: downloadManager,
                        ))
                          _buildActionPill(
                            colors: colors,
                            icon: LucideIcons.headphones,
                            label: (playerController.currentMessage?.id ==
                                        message.id &&
                                    playerController.isPlaying)
                                ? 'Listening'
                                : 'Listen',
                            backgroundColor: colors.surfaceAlt,
                            borderColor: (playerController.currentMessage?.id ==
                                    message.id)
                                ? colors.brand
                                : colors.border,
                            onTap: () {
                              final isCurrent =
                                  playerController.currentMessage?.id ==
                                      message.id;
                              if (!isCurrent || !playerController.isPlaying) {
                                playerController.playMessage(message);
                              }
                              _openAudioSheet(context);
                            },
                          ),
                        _buildActionPill(
                          colors: colors,
                          icon: LucideIcons.playSquare,
                          label: 'Watch Video',
                          backgroundColor: colors.brandTint,
                          onTap: () => _openVideoPlayer(context),
                        ),
                        Builder(
                          builder: (btnCtx) => _buildActionPill(
                            colors: colors,
                            icon: LucideIcons.share2,
                            label: 'Share',
                            tooltip: message.hasVideo ? 'Share video link' : 'Share message',
                            backgroundColor: colors.surfaceAlt,
                            borderColor: colors.border,
                            onTap: () => AppShare.shareMessage(btnCtx, message),
                          ),
                        ),
                      ],
                    ),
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
