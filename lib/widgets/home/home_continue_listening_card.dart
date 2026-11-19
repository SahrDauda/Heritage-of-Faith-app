import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/message.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Displays the currently playing or most recently resumed sermon and stays
/// synchronized with [PlayerController] across all tabs.
class HomeContinueListeningCard extends StatelessWidget {
  final Message fallbackMessage;
  final PlayerController playerController;
  final void Function(Message message) onTogglePlayPause;
  final void Function(Message message)? onOpenFullPlayer;

  const HomeContinueListeningCard({
    super.key,
    required this.fallbackMessage,
    required this.playerController,
    required this.onTogglePlayPause,
    this.onOpenFullPlayer,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return ListenableBuilder(
      listenable: playerController,
      builder: (context, _) {
        final msg = fallbackMessage;
        final isCurrent = playerController.currentMessage?.id == msg.id;
        final isPlaying = isCurrent && playerController.isPlaying;
        final isBuffering = isCurrent && playerController.isBuffering;
        final errorMsg =
            isCurrent ? playerController.playbackErrorMessage : null;

        return Container(
          decoration: BoxDecoration(
            color: colors.surfaceAlt,
            borderRadius: AppRadii.borderMd,
            border: Border.all(color: colors.border, width: 1),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: AppRadii.borderMd,
              onTap: onOpenFullPlayer != null && isCurrent
                  ? () => onOpenFullPlayer!(msg)
                  : () => onTogglePlayPause(msg),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colors.brandTint,
                            borderRadius: AppRadii.borderSm,
                          ),
                          child: Icon(
                            LucideIcons.disc,
                            color: colors.brand,
                            size: 20,
                          ),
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
                                style: AppTypography.titleSmall(
                                  color: colors.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isBuffering
                                    ? '${msg.speaker} • Loading audio...'
                                    : '${msg.speaker} • ${msg.durationFormatted}',
                                style: AppTypography.caption(
                                  color: isBuffering
                                      ? colors.brand
                                      : colors.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
                            icon: Icon(
                              LucideIcons.share2,
                              color: colors.textSecondary,
                            ),
                            tooltip: msg.hasVideo
                                ? 'Share video link'
                                : 'Share message',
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
                          onPressed: () => onTogglePlayPause(msg),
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
      },
    );
  }
}
