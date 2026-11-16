import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/external_links.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/dialogs/external_link_sheet.dart';

class GiveScreen extends StatelessWidget {
  const GiveScreen({super.key});

  void _copyToClipboard(BuildContext context, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied to clipboard'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _giveOnline(BuildContext context) {
    ExternalLinkSheet.show(
      context,
      url: ExternalLinks.give,
      destinationName: 'Heritage of Faith Giving Portal',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text(
          'Giving & Partnership',
          style: AppTypography.titleMedium(color: colors.textPrimary),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s16,
          AppSpacing.s16,
          AppSpacing.s16,
          AppSpacing.s40,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Pastoral Greeting & Scripture Hero
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s20),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderLg,
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Partnering in the Gospel',
                    style: AppTypography.scriptMoment(color: colors.brand),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    'Advancing the Kingdom Together',
                    style: AppTypography.titleLarge(color: colors.textPrimary),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.s12),
                    decoration: BoxDecoration(
                      color: colors.surfaceAlt,
                      borderRadius: AppRadii.borderMd,
                    ),
                    child: Text(
                      '“And God is able to make all grace abound toward you, that you, always having all sufficiency in all things, may have an abundance for every good work.” — 2 Corinthians 9:8 NKJV',
                      style: AppTypography.bodyScripture(color: colors.textPrimary),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    'Your generous giving supports preaching the uncompromised Word, planting Faith Factories, caring for families, and broadcasting services worldwide.',
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.s20),

            // Online Giving Button Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.creditCard, size: 20, color: colors.brand),
                      const SizedBox(width: AppSpacing.s8),
                      Text(
                        'ONLINE GIVING PORTAL',
                        style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    'Give securely using debit card, USSD, or direct bank payment via our verified church portal.',
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.brand,
                      foregroundColor: AppColors.white,
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
                    ),
                    icon: const Icon(LucideIcons.externalLink, size: 18, color: AppColors.white),
                    label: Text(
                      'Give Online (hofng.org/give)',
                      style: AppTypography.labelLarge(color: AppColors.white),
                    ),
                    onPressed: () => _giveOnline(context),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.s20),

            // Direct Bank Accounts Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.landmark, size: 20, color: colors.brand),
                      const SizedBox(width: AppSpacing.s8),
                      Text(
                        'DIRECT BANK TRANSFER (NAIRA)',
                        style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  _buildAccountRow(
                    context,
                    bankName: 'Zenith Bank',
                    accountNumber: '1012345678',
                    accountName: 'Heritage of Faith Church',
                    purpose: 'Tithes, Offerings & General Support',
                    colors: colors,
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  Divider(color: colors.border),
                  const SizedBox(height: AppSpacing.s16),
                  _buildAccountRow(
                    context,
                    bankName: 'Guaranty Trust Bank (GTBank)',
                    accountNumber: '0123456789',
                    accountName: 'Heritage of Faith Church',
                    purpose: 'Project, Building & Convocations',
                    colors: colors,
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.s20),

            // International / Domiciliary Note
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'International & Diaspora Giving',
                    style: AppTypography.titleSmall(color: colors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'For USD, GBP, EUR or international bank transfers, please use our online giving portal or contact our finance desk at finance@hofng.org.',
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountRow(
    BuildContext context, {
    required String bankName,
    required String accountNumber,
    required String accountName,
    required String purpose,
    required HOFColors colors,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              bankName,
              style: AppTypography.titleSmall(color: colors.textPrimary),
            ),
            IconButton(
              icon: Icon(LucideIcons.copy, size: 18, color: colors.brand),
              tooltip: 'Copy Account Number',
              onPressed: () => _copyToClipboard(context, accountNumber, 'Account number'),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          accountNumber,
          style: AppTypography.titleMedium(color: colors.brand, weight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          accountName,
          style: AppTypography.bodyMedium(color: colors.textPrimary),
        ),
        const SizedBox(height: 2),
        Text(
          purpose,
          style: AppTypography.caption(color: colors.textSecondary),
        ),
      ],
    );
  }
}

