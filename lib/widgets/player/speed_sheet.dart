import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

class SpeedSheet extends StatelessWidget {
  final PlayerController playerController;

  const SpeedSheet({super.key, required this.playerController});

  static Future<void> show(BuildContext context, PlayerController playerController) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => SpeedSheet(playerController: playerController),
    );
  }

  static const List<double> _speeds = [0.75, 1.0, 1.25, 1.5, 2.0];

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
                'Playback Speed',
                style: AppTypography.titleMedium(color: colors.textPrimary),
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            ..._speeds.map((s) {
              final isSelected = playerController.speed == s;
              return ListTile(
                title: Text(
                  '${s}x',
                  style: AppTypography.bodyLarge(
                    color: isSelected ? colors.brand : colors.textPrimary,
                    weight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                trailing: isSelected
                    ? Icon(LucideIcons.check, color: colors.brand, size: 20)
                    : null,
                onTap: () {
                  playerController.setSpeed(s);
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

