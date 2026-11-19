import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/phone_dialer.dart';

class ExternalLinkSheet extends StatelessWidget {
  final String url;
  final String? destinationName;

  const ExternalLinkSheet({
    super.key,
    required this.url,
    this.destinationName,
  });

  static Future<void> show(
    BuildContext context, {
    required String url,
    String? destinationName,
  }) {
    if (url.trim().toLowerCase().startsWith('tel:')) {
      return PhoneDialer.call(context, url).then((_) {});
    }
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ExternalLinkSheet(
        url: url,
        destinationName: destinationName,
      ),
    );
  }

  String get _domain {
    try {
      final uri = Uri.parse(url);
      return uri.host.isNotEmpty ? uri.host : url;
    } catch (_) {
      return url;
    }
  }

  Future<void> _handleContinue(BuildContext context) async {
    Navigator.of(context).pop();
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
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
            const SizedBox(height: AppSpacing.s20),
            Row(
              children: [
                Icon(
                  LucideIcons.externalLink,
                  size: 20,
                  color: colors.brand,
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Text(
                    AppStrings.externalSheetTitle,
                    style: AppTypography.titleMedium(color: colors.textPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            Text(
              '${AppStrings.externalSheetBody} ${destinationName != null ? "$destinationName\n" : ""}$_domain',
              style: AppTypography.bodyMedium(color: colors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.s24),
            ElevatedButton(
              onPressed: () => _handleContinue(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.brand,
                foregroundColor: AppColors.white,
                minimumSize: const Size.fromHeight(AppSpacing.minTouchTarget),
                shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderBtn),
              ),
              child: Text(
                AppStrings.continueAction,
                style: AppTypography.labelLarge(color: AppColors.white),
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: colors.textSecondary,
                minimumSize: const Size.fromHeight(AppSpacing.minTouchTarget),
              ),
              child: Text(
                AppStrings.cancelAction,
                style: AppTypography.labelLarge(color: colors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

