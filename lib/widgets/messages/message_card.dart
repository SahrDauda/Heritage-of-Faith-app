import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/message.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/repositories/messages_repository.dart';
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
    return displayMode == MessageDisplayMode.audio
        ? _buildAudioCard(context)
        : _buildVideoCard(context);
  }

  Widget _buildAudioCard(BuildContext context) {
    final colors = context.hofColors;
    final isCurrent = playerController.currentMessage?.id == message.id;
    final isPlaying = isCurrent && playerController.isPlaying;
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
          onTap: onTap ??
              () {
                if (message.hasAudio) {
                  playerController.playMessage(message);
                } else if (message.hasVideo) {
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
                }
              },
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s12),
            child: Row(
              children: [
                // Play trigger button (40x40 circle)
                Container(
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
                const SizedBox(width: AppSpacing.s12),
                // Title, speaker, date, scripture
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message.title,
                        style: AppTypography.titleSmall(color: colors.textPrimary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${message.speaker} • $dateFormatted',
                              style: AppTypography.caption(color: colors.textSecondary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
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
                            message.durationFormatted,
                            style: AppTypography.caption(color: colors.textMuted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (message.hasVideo) ...[
                  IconButton(
                    icon: Icon(LucideIcons.playSquare, size: 20, color: colors.brand),
                    tooltip: 'Watch Video',
                    onPressed: () {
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
                    },
                  ),
                ],
                // Download action button
                DownloadButton(
                  message: message,
                  downloadManager: downloadManager,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVideoCard(BuildContext context) {
    final colors = context.hofColors;
    final dateFormatted = DateFormat('MMM d, yyyy').format(message.date);

    final bool hasValidScripture = message.scriptureRef.isNotEmpty &&
        !message.scriptureRef.toLowerCase().contains('scripture focus') &&
        !message.scriptureRef.toLowerCase().contains('broadcast') &&
        !message.scriptureRef.toLowerCase().contains('audio message') &&
        message.scriptureRef.toLowerCase() != 'scripture';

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
                        if (hasValidScripture)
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
                        InkWell(
                          onTap: () {
                            playerController.playMessage(message);
                            FullAudioPlayerSheet.show(
                              context,
                              playerController: playerController,
                              downloadManager: downloadManager,
                              messagesRepository: messagesRepository,
                            );
                          },
                          borderRadius: AppRadii.borderSm,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: colors.surfaceAlt,
                              borderRadius: AppRadii.borderSm,
                              border: Border.all(color: colors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(LucideIcons.headphones, size: 13, color: colors.brand),
                                const SizedBox(width: 4),
                                Text('Listen', style: AppTypography.labelSmall(color: colors.brand)),
                              ],
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () {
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
                          },
                          borderRadius: AppRadii.borderSm,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: colors.brandTint,
                              borderRadius: AppRadii.borderSm,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(LucideIcons.playSquare, size: 13, color: colors.brand),
                                const SizedBox(width: 4),
                                Text('Watch Video', style: AppTypography.labelSmall(color: colors.brand)),
                              ],
                            ),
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
