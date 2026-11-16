import 'package:flutter/material.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

class TextSizeSheet extends StatefulWidget {
  final double currentScale;
  final ValueChanged<double> onScaleChanged;
  final LocalStorage? storage;

  const TextSizeSheet({
    super.key,
    required this.currentScale,
    required this.onScaleChanged,
    this.storage,
  });

  static Future<void> show(
    BuildContext context, {
    required double currentScale,
    required ValueChanged<double> onScaleChanged,
    LocalStorage? storage,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => TextSizeSheet(
        currentScale: currentScale,
        onScaleChanged: onScaleChanged,
        storage: storage,
      ),
    );
  }

  @override
  State<TextSizeSheet> createState() => _TextSizeSheetState();
}

class _TextSizeSheetState extends State<TextSizeSheet> {
  late double _scale;

  final List<double> _scales = const [0.85, 1.0, 1.15, 1.3];
  final List<String> _labels = const ['Small', 'Normal', 'Large', 'Extra'];

  @override
  void initState() {
    super.initState();
    _scale = widget.currentScale;
  }

  void _selectScale(double scale) {
    setState(() => _scale = scale);
    widget.onScaleChanged(scale);
    widget.storage?.setArticleTextScale(scale);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.sheetTop,
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s20,
        AppSpacing.s12,
        AppSpacing.s20,
        AppSpacing.s32,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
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

          Text(
            'Reading Text Size',
            style: AppTypography.titleMedium(color: colors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            'Adjust size for comfortable article study.',
            style: AppTypography.caption(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.s20),

          // Scale Selection Buttons
          Row(
            children: List.generate(_scales.length, (index) {
              final scale = _scales[index];
              final label = _labels[index];
              final isSelected = (_scale - scale).abs() < 0.05;

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index < _scales.length - 1 ? 8 : 0),
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: isSelected ? colors.brand : colors.surfaceAlt,
                      foregroundColor: isSelected ? AppColors.white : colors.textPrimary,
                      side: BorderSide(
                        color: isSelected ? colors.brand : colors.border,
                        width: isSelected ? 1.5 : 1,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () => _selectScale(scale),
                    child: Text(
                      label,
                      style: AppTypography.labelSmall(
                        color: isSelected ? AppColors.white : colors.textPrimary,
                        weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: AppSpacing.s20),

          // Live Preview Area in Newsreader Serif
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.s16),
            decoration: BoxDecoration(
              color: colors.bg,
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: colors.border),
            ),
            child: Text(
              '“For as many as are led by the Spirit of God, these are sons of God.”',
              style: AppTypography.bodyScripture(
                color: colors.textPrimary,
                fontSize: 16 * _scale,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
