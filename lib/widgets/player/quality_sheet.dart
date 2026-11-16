import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/app_settings.dart';
import '../../core/models/message.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

class QualitySheet extends StatefulWidget {
  final Message message;
  final LocalStorage? storage;

  const QualitySheet({
    super.key,
    required this.message,
    this.storage,
  });

  static Future<void> show(
    BuildContext context, {
    required Message message,
    LocalStorage? storage,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => QualitySheet(message: message, storage: storage),
    );
  }

  @override
  State<QualitySheet> createState() => _QualitySheetState();
}

class _QualitySheetState extends State<QualitySheet> {
  late AudioQualityPreference _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.storage?.getListeningQuality() ?? AudioQualityPreference.saveData;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    final standardMb = (widget.message.standardAudioSizeBytes / (1024 * 1024)).toStringAsFixed(0);
    final highMb = (widget.message.highAudioSizeBytes / (1024 * 1024)).toStringAsFixed(0);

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
                'Audio Quality',
                style: AppTypography.titleMedium(color: colors.textPrimary),
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
              child: Text(
                'Data-saver reduces streaming bandwidth and storage footprint on your device.',
                style: AppTypography.bodyMedium(color: colors.textSecondary),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            ListTile(
              title: Text(
                'Save Data (Standard)',
                style: AppTypography.bodyLarge(
                  color: _selected == AudioQualityPreference.saveData ? colors.brand : colors.textPrimary,
                  weight: _selected == AudioQualityPreference.saveData ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              subtitle: Text(
                '~64 kbps • $standardMb MB (Recommended for mobile data)',
                style: AppTypography.caption(color: colors.textSecondary),
              ),
              trailing: _selected == AudioQualityPreference.saveData
                  ? Icon(LucideIcons.check, color: colors.brand, size: 20)
                  : null,
              onTap: () {
                setState(() => _selected = AudioQualityPreference.saveData);
                widget.storage?.setListeningQuality(AudioQualityPreference.saveData);
                Navigator.of(context).pop();
              },
            ),
            ListTile(
              title: Text(
                'Best Quality (High)',
                style: AppTypography.bodyLarge(
                  color: _selected == AudioQualityPreference.bestQuality ? colors.brand : colors.textPrimary,
                  weight: _selected == AudioQualityPreference.bestQuality ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              subtitle: Text(
                '~128 kbps • $highMb MB (Crisper fidelity, higher data usage)',
                style: AppTypography.caption(color: colors.textSecondary),
              ),
              trailing: _selected == AudioQualityPreference.bestQuality
                  ? Icon(LucideIcons.check, color: colors.brand, size: 20)
                  : null,
              onTap: () {
                setState(() => _selected = AudioQualityPreference.bestQuality);
                widget.storage?.setListeningQuality(AudioQualityPreference.bestQuality);
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}

