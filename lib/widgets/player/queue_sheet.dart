import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

class QueueSheet extends StatelessWidget {
  final PlayerController playerController;

  const QueueSheet({super.key, required this.playerController});

  static Future<void> show(BuildContext context, PlayerController playerController) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => QueueSheet(playerController: playerController),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return ListenableBuilder(
      listenable: playerController,
      builder: (context, _) {
        final current = playerController.currentMessage;
        final queue = playerController.queue;

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.75,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadii.sheetTop,
            border: Border(top: BorderSide(color: colors.border, width: 1)),
          ),
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s16),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: AppRadii.borderFull,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Up Next (${queue.length})',
                        style: AppTypography.titleMedium(color: colors.textPrimary),
                      ),
                      if (queue.isNotEmpty)
                        TextButton(
                          onPressed: () => playerController.clearQueue(),
                          child: Text(
                            'Clear',
                            style: AppTypography.labelMedium(color: colors.error),
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                if (current != null) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text(
                      'NOW PLAYING',
                      style: AppTypography.labelSmall(color: colors.brand),
                    ),
                  ),
                  ListTile(
                    title: Text(
                      current.title,
                      style: AppTypography.titleSmall(color: colors.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      current.speaker,
                      style: AppTypography.caption(color: colors.textSecondary),
                    ),
                    trailing: Icon(LucideIcons.volume2, color: colors.brand, size: 20),
                  ),
                  const Divider(height: 1),
                ],
                Expanded(
                  child: queue.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.s32),
                            child: Text(
                              'Queue is empty. Messages added to queue will play next automatically.',
                              style: AppTypography.bodyMedium(color: colors.textMuted),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
                          itemCount: queue.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final msg = queue[index];
                            return ListTile(
                              title: Text(
                                msg.title,
                                style: AppTypography.bodyLarge(color: colors.textPrimary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${msg.speaker} • ${msg.durationFormatted}',
                                style: AppTypography.caption(color: colors.textSecondary),
                              ),
                              trailing: IconButton(
                                icon: Icon(LucideIcons.trash2, color: colors.textMuted, size: 18),
                                tooltip: 'Remove from queue',
                                onPressed: () => playerController.removeFromQueue(index),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
