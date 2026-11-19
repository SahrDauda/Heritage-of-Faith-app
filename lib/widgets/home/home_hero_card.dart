import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/live_status.dart';
import '../../core/models/message.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Live Service or Latest Message hero card displayed at the top of Home.
class HomeHeroCard extends StatelessWidget {
  final LiveStatus liveStatus;
  final Message? latestMessage;
  final PlayerController playerController;
  final bool isHeroPlayerActive;
  final bool isInCardAudioMode;
  final bool isCardPlaying;
  final Widget Function(BuildContext context, HOFColors colors) mediaStageBuilder;
  final VoidCallback onOpenLiveScreen;
  final VoidCallback onOpenMessageDetail;
  final VoidCallback onPlayHeroVideo;
  final VoidCallback onAudioPrimaryTap;
  final bool canListenAudio;

  const HomeHeroCard({
    super.key,
    required this.liveStatus,
    required this.latestMessage,
    required this.playerController,
    required this.isHeroPlayerActive,
    required this.isInCardAudioMode,
    required this.isCardPlaying,
    required this.mediaStageBuilder,
    required this.onOpenLiveScreen,
    required this.onOpenMessageDetail,
    required this.onPlayHeroVideo,
    required this.onAudioPrimaryTap,
    this.canListenAudio = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    if (liveStatus.state == LiveState.liveNow) {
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
            mediaStageBuilder(context, colors),
            InkWell(
              onTap: onOpenLiveScreen,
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
                            liveStatus.streamTitle,
                            style: AppTypography.titleMedium(
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            liveStatus.streamDescription,
                            style: AppTypography.caption(
                              color: colors.textSecondary,
                            ),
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
                        icon: Icon(
                          LucideIcons.share2,
                          size: 20,
                          color: colors.brand,
                        ),
                        onPressed: () =>
                            AppShare.shareLiveStatus(btnCtx, liveStatus),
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

    final msg = latestMessage;
    if (msg == null) return const SizedBox.shrink();

    final dateFormatted = DateFormat('MMMM d, yyyy').format(msg.date);
    final isOwnAudioActive =
        isHeroPlayerActive &&
        isInCardAudioMode &&
        playerController.currentMessage?.id == msg.id;
    final audioError =
        isOwnAudioActive ? playerController.playbackErrorMessage : null;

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
          if (isHeroPlayerActive)
            mediaStageBuilder(context, colors)
          else
            AspectRatio(
              aspectRatio: 16 / 9,
              child: GestureDetector(
                onTap: onPlayHeroVideo,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    msg.thumbnailUrl.isNotEmpty
                        ? Image.network(
                            msg.thumbnailUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                Container(color: colors.brandTint),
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
                          icon: const Icon(
                            LucideIcons.play,
                            color: AppColors.white,
                            size: 24,
                          ),
                          tooltip: 'Play Message',
                          onPressed: onPlayHeroVideo,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lightTextPrimary
                              .withValues(alpha: 0.85),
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
              onTap: onOpenMessageDetail,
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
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
                            if (canListenAudio)
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(110, 38),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                icon: Icon(
                                  isHeroPlayerActive &&
                                          isInCardAudioMode &&
                                          isCardPlaying
                                      ? LucideIcons.pause
                                      : LucideIcons.headphones,
                                  size: 16,
                                  color: AppColors.white,
                                ),
                                label: Text(
                                  isHeroPlayerActive &&
                                          isInCardAudioMode &&
                                          isCardPlaying
                                      ? 'Pause Audio'
                                      : (isHeroPlayerActive && isInCardAudioMode
                                          ? 'Resume Audio'
                                          : 'Listen Audio'),
                                  style: AppTypography.labelSmall(
                                    color: AppColors.white,
                                  ),
                                ),
                                onPressed: onAudioPrimaryTap,
                              ),
                            Builder(
                              builder: (btnCtx) => OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(48, 38),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  side: BorderSide(color: colors.border),
                                ),
                                icon: Icon(
                                  LucideIcons.share2,
                                  size: 15,
                                  color: colors.brand,
                                ),
                                label: Text(
                                  'Share',
                                  style: AppTypography.labelSmall(
                                    color: colors.brand,
                                  ),
                                ),
                                onPressed: () =>
                                    AppShare.shareMessage(btnCtx, msg),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (audioError != null && audioError.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.s8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              audioError,
                              style: AppTypography.caption(color: colors.error),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (msg.hasVideo) ...[
                            const SizedBox(width: AppSpacing.s8),
                            TextButton(
                              onPressed: onPlayHeroVideo,
                              child: Text(
                                'Watch Video',
                                style: AppTypography.labelSmall(
                                  color: colors.brand,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
