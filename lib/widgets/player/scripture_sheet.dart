import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/message.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

class ScriptureSheet extends StatelessWidget {
  final Message message;

  const ScriptureSheet({super.key, required this.message});

  static Future<void> show(BuildContext context, Message message) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ScriptureSheet(message: message),
    );
  }

  String get _sampleVerseText {
    if (message.scriptureRef.contains('Romans 8:14')) {
      return 'For as many as are led by the Spirit of God, these are sons of God. For you did not receive the spirit of bondage again to fear, but you received the Spirit of adoption by whom we cry out, "Abba, Father." The Spirit Himself bears witness with our spirit that we are children of God.';
    } else if (message.scriptureRef.contains('Galatians 4:4')) {
      return 'But when the fullness of the time had come, God sent forth His Son, born of a woman, born under the law, to redeem those who were under the law, that we might receive the adoption as sons.';
    } else if (message.scriptureRef.contains('Hebrews 5')) {
      return 'For though by this time you ought to be teachers, you need someone to teach you again the first principles of the oracles of God; and you have come to need milk and not solid food. For everyone who partakes only of milk is unskilled in the word of righteousness, for he is a babe.';
    } else {
      return 'But you shall receive power when the Holy Spirit has come upon you; and you shall be witnesses to Me in Jerusalem, and in all Judea and Samaria, and to the end of the earth.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final fullReference = '${message.scriptureRef} ${message.scriptureTranslation}';

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.sheetTop,
        border: Border(top: BorderSide(color: colors.border, width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s16,
        AppSpacing.s16,
        AppSpacing.s32,
      ),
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    fullReference,
                    style: AppTypography.titleMedium(color: colors.textPrimary),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: colors.brandTint,
                    borderRadius: AppRadii.borderSm,
                  ),
                  child: Text(
                    message.scriptureTranslation,
                    style: AppTypography.labelSmall(color: colors.brand),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            Container(
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border, width: 1),
              ),
              child: Text(
                '“$_sampleVerseText”',
                style: AppTypography.bodyScripture(
                  color: colors.textPrimary,
                  fontSize: 17,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: Icon(LucideIcons.copy, size: 18, color: colors.brand),
                    label: Text('Copy Verse', style: AppTypography.labelLarge(color: colors.brand)),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: '$_sampleVerseText ($fullReference)'));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Scripture copied to clipboard', style: AppTypography.bodyMedium(color: AppColors.white)),
                          backgroundColor: colors.brandDark,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                      Navigator.of(context).pop();
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Builder(
                    builder: (btnCtx) => ElevatedButton.icon(
                      icon: const Icon(LucideIcons.share2, size: 18, color: AppColors.white),
                      label: Text('Share', style: AppTypography.labelLarge(color: AppColors.white)),
                      onPressed: () {
                        AppShare.shareScripture(btnCtx, message, _sampleVerseText);
                        Navigator.of(context).pop();
                      },
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

