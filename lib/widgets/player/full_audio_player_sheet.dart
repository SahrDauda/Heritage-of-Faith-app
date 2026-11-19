import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/playback_state.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/services/share/app_share.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../screens/video/video_player_screen.dart';
import '../common/brand_icon.dart';
import 'quality_sheet.dart';
import 'queue_sheet.dart';
import 'scripture_sheet.dart';
import 'sleep_timer_sheet.dart';
import 'speed_sheet.dart';

class FullAudioPlayerSheet extends StatelessWidget {
  final PlayerController playerController;
  final LocalStorage? storage;
  final DownloadManager? downloadManager;
  final MessagesRepository? messagesRepository;

  const FullAudioPlayerSheet({
    super.key,
    required this.playerController,
    this.storage,
    this.downloadManager,
    this.messagesRepository,
  });

  static Future<void> show(
    BuildContext context, {
    required PlayerController playerController,
    LocalStorage? storage,
    DownloadManager? downloadManager,
    MessagesRepository? messagesRepository,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FullAudioPlayerSheet(
        playerController: playerController,
        storage: storage,
        downloadManager: downloadManager,
        messagesRepository: messagesRepository,
      ),
    );
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return ListenableBuilder(
      listenable: playerController,
      builder: (context, _) {
        final message = playerController.currentMessage;
        if (message == null) {
          return const SizedBox.shrink();
        }

        final position = playerController.position;
        final duration = playerController.duration;
        final remaining = duration > position ? duration - position : Duration.zero;

        return Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadii.sheetTop,
            border: Border(top: BorderSide(color: colors.border, width: 1)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              const SizedBox(height: AppSpacing.s12),
              // Drag Handle
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: AppRadii.borderFull,
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              // Top Bar with Close Chevron, Title, Video Switch (if available), Share
              Row(
                children: [
                  IconButton(
                    icon: Icon(LucideIcons.chevronDown, color: colors.textSecondary),
                    tooltip: 'Minimize player',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        'NOW PLAYING',
                        style: AppTypography.labelSmall(color: colors.brand),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if ((message.hasVideo || message.youtubeVideoId.isNotEmpty) &&
                      downloadManager != null)
                    IconButton(
                      icon: Icon(LucideIcons.video, color: colors.brand, size: 20),
                      tooltip: 'Switch to Video',
                      onPressed: () {
                        final resumeAt = playerController.position;
                        if (playerController.isPlaying) {
                          unawaited(playerController.pause());
                        }
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.push(
                          MaterialPageRoute(
                            builder: (_) => VideoPlayerScreen(
                              message: message,
                              playerController: playerController,
                              downloadManager: downloadManager!,
                              messagesRepository: messagesRepository,
                              storage: storage ?? playerController.storage,
                              initialPosition:
                                  resumeAt > Duration.zero ? resumeAt : null,
                            ),
                          ),
                        );
                      },
                    ),
                  Builder(
                    builder: (btnCtx) => IconButton(
                      icon: Icon(LucideIcons.share2, color: colors.textSecondary, size: 20),
                      tooltip: 'Share message',
                      onPressed: () => AppShare.shareMessage(btnCtx, message),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              // 240x240 Artwork Container (12dp radius)
              Center(
                child: ClipRRect(
                  borderRadius: AppRadii.borderBtn,
                  child: Container(
                    width: 240,
                    height: 240,
                    color: colors.brandTint,
                    child: message.thumbnailUrl.isNotEmpty
                        ? Image.network(
                            message.thumbnailUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Center(
                              child: BrandIcon(
                                icon: BrandIconType.messages,
                                size: 64,
                                color: colors.brand,
                              ),
                            ),
                          )
                        : Center(
                            child: BrandIcon(
                              icon: BrandIconType.messages,
                              size: 64,
                              color: colors.brand,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s24),
              // Message Title & Speaker
              Text(
                message.title,
                style: AppTypography.titleMedium(color: colors.textPrimary),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                '${message.speaker} • ${message.scriptureRef} ${message.scriptureTranslation}',
                style: AppTypography.bodyMedium(color: colors.textSecondary),
                textAlign: TextAlign.center,
              ),
              if (playerController.playbackErrorMessage != null) ...[
                const SizedBox(height: AppSpacing.s8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: colors.surfaceAlt,
                    borderRadius: AppRadii.borderSm,
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        playerController.playbackErrorMessage!,
                        style: AppTypography.caption(color: colors.textSecondary),
                        textAlign: TextAlign.center,
                      ),
                      if ((message.hasVideo || message.youtubeVideoId.isNotEmpty) &&
                          downloadManager != null) ...[
                        const SizedBox(height: AppSpacing.s8),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: () {
                            final resumeAt = playerController.position;
                            final navigator = Navigator.of(context);
                            navigator.pop();
                            navigator.push(
                              MaterialPageRoute(
                                builder: (_) => VideoPlayerScreen(
                                  message: message,
                                  playerController: playerController,
                                  downloadManager: downloadManager!,
                                  messagesRepository: messagesRepository,
                                  storage: storage ?? playerController.storage,
                                  initialPosition: resumeAt > Duration.zero
                                      ? resumeAt
                                      : null,
                                ),
                              ),
                            );
                          },
                          icon: Icon(LucideIcons.video, size: 15, color: colors.brand),
                          label: Text(
                            'Watch Video Instead',
                            style: AppTypography.labelSmall(color: colors.brand),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.s16),
              // Interactive Scrubber Slider
              SliderTheme(
                data: SliderThemeData(
                  trackHeight: 4,
                  activeTrackColor: colors.brand,
                  inactiveTrackColor: colors.border,
                  thumbColor: colors.brand,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                ),
                child: Slider(
                  value: duration.inSeconds > 0
                      ? (position.inSeconds / duration.inSeconds).clamp(0.0, 1.0)
                      : 0.0,
                  onChanged: (val) {
                    final newSec = (val * duration.inSeconds).round();
                    playerController.seek(Duration(seconds: newSec));
                  },
                ),
              ),
              // Elapsed & Remaining Timestamps
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDuration(position),
                      style: AppTypography.caption(color: colors.textSecondary),
                    ),
                    Text(
                      '-${_formatDuration(remaining)}',
                      style: AppTypography.caption(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              // Primary Playback Controls: 15s Back, Play/Pause (64dp), 15s Forward
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    iconSize: 32,
                    icon: const BrandIcon(
                      icon: BrandIconType.skipBack15,
                      size: 28,
                    ),
                    tooltip: 'Skip back 15 seconds',
                    onPressed: () => playerController.skip15Back(),
                  ),
                  const SizedBox(width: AppSpacing.s24),
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: colors.brand,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      iconSize: 32,
                      icon: Icon(
                        playerController.isPlaying ? LucideIcons.pause : LucideIcons.play,
                        color: AppColors.white,
                      ),
                      tooltip: playerController.isPlaying ? 'Pause' : 'Play',
                      onPressed: () => playerController.togglePlayPause(),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s24),
                  IconButton(
                    iconSize: 32,
                    icon: const BrandIcon(
                      icon: BrandIconType.skipForward15,
                      size: 28,
                    ),
                    tooltip: 'Skip forward 15 seconds',
                    onPressed: () => playerController.skip15Forward(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s24),
              // Bottom Utility Bar: Speed, Sleep, Queue, Quality, Scripture
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8),
                    ),
                    onPressed: () => SpeedSheet.show(context, playerController),
                    child: Text(
                      '${playerController.speed}x',
                      style: AppTypography.labelMedium(color: colors.textSecondary),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      LucideIcons.moon,
                      size: 20,
                      color: playerController.sleepTimer != SleepTimerOption.off
                          ? colors.brand
                          : colors.textSecondary,
                    ),
                    tooltip: 'Sleep timer',
                    onPressed: () => SleepTimerSheet.show(context, playerController),
                  ),
                  IconButton(
                    icon: Icon(LucideIcons.listMusic, size: 20, color: colors.textSecondary),
                    tooltip: 'Queue',
                    onPressed: () => QueueSheet.show(context, playerController),
                  ),
                  IconButton(
                    icon: Icon(LucideIcons.sliders, size: 20, color: colors.textSecondary),
                    tooltip: 'Audio Quality',
                    onPressed: () => QualitySheet.show(context, message: message, storage: storage),
                  ),
                  if (message.scriptureRef.isNotEmpty &&
                      !message.scriptureRef.toLowerCase().contains('scripture focus') &&
                      !message.scriptureRef.toLowerCase().contains('broadcast') &&
                      !message.scriptureRef.toLowerCase().contains('audio message'))
                    IconButton(
                      icon: Icon(LucideIcons.bookOpen, size: 20, color: colors.textSecondary),
                      tooltip: 'Scripture citation',
                      onPressed: () => ScriptureSheet.show(context, message),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.s16),
            ],
          ),
        ),
      );
      },
    );
  }
}
