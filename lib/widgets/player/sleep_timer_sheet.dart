import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/playback_state.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

class SleepTimerSheet extends StatelessWidget {
  final PlayerController playerController;

  const SleepTimerSheet({super.key, required this.playerController});

  static Future<void> show(BuildContext context, PlayerController playerController) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => SleepTimerSheet(playerController: playerController),
    );
  }

  String _labelForOption(SleepTimerOption option) {
    switch (option) {
      case SleepTimerOption.off:
        return 'Off';
      case SleepTimerOption.fifteenMinutes:
        return '15 minutes';
      case SleepTimerOption.thirtyMinutes:
        return '30 minutes';
      case SleepTimerOption.fortyFiveMinutes:
        return '45 minutes';
      case SleepTimerOption.endOfMessage:
        return 'End of message';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Container(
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
              child: Text(
                'Sleep Timer',
                style: AppTypography.titleMedium(color: colors.textPrimary),
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            ...SleepTimerOption.values.map((opt) {
              final isSelected = playerController.sleepTimer == opt;
              return ListTile(
                title: Text(
                  _labelForOption(opt),
                  style: AppTypography.bodyLarge(
                    color: isSelected ? colors.brand : colors.textPrimary,
                    weight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                trailing: isSelected
                    ? Icon(LucideIcons.check, color: colors.brand, size: 20)
                    : null,
                onTap: () {
                  playerController.setSleepTimer(opt);
                  Navigator.of(context).pop();
                },
              );
            }),
          ],
        ),
      ),
    );
  }
}

