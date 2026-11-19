import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../common/brand_icon.dart';

class PersistentMiniPlayer extends StatelessWidget {
  final PlayerController playerController;
  final VoidCallback? onTap;

  const PersistentMiniPlayer({
    super.key,
    required this.playerController,
    this.onTap,
  });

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

        return Container(
          height: 56,
          decoration: BoxDecoration(
            color: colors.surfaceAlt,
            border: Border(
              top: BorderSide(color: colors.border, width: 1),
            ),
            boxShadow: [
              BoxShadow(
                color: colors.textPrimary.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12),
                child: Row(
                  children: [
                    // Artwork or Icon thumbnail (40x40 with 6dp radius)
                    ClipRRect(
                      borderRadius: AppRadii.borderSm,
                      child: Container(
                        width: 40,
                        height: 40,
                        color: colors.brandTint,
                        child: message.thumbnailUrl.isNotEmpty
                            ? Image.network(
                                message.thumbnailUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Center(
                                  child: BrandIcon(
                                    icon: BrandIconType.messages,
                                    size: 20,
                                    color: colors.brand,
                                  ),
                                ),
                              )
                            : Center(
                                child: BrandIcon(
                                  icon: BrandIconType.messages,
                                  size: 20,
                                  color: colors.brand,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    // Title and Speaker
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            message.title,
                            style: AppTypography.titleSmall(color: colors.textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            playerController.playbackErrorMessage != null
                                ? 'Audio unavailable — tap for options'
                                : (playerController.isBuffering
                                    ? 'Loading audio...'
                                    : message.speaker),
                            style: AppTypography.caption(
                              color: playerController.playbackErrorMessage != null
                                  ? colors.error
                                  : (playerController.isBuffering
                                      ? colors.brand
                                      : colors.textSecondary),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    // Play / Pause button (48x48 touch target)
                    IconButton(
                      iconSize: 24,
                      icon: Icon(
                        playerController.isPlaying ? LucideIcons.pause : LucideIcons.play,
                        color: colors.brand,
                      ),
                      tooltip: playerController.isPlaying ? 'Pause' : 'Play',
                      onPressed: () => playerController.togglePlayPause(),
                    ),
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
