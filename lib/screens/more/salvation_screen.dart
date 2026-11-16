import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/dialogs/external_link_sheet.dart';

class SalvationScreen extends StatelessWidget {
  const SalvationScreen({super.key});

  void _contactPastoralCare(BuildContext context) {
    ExternalLinkSheet.show(
      context,
      url: 'mailto:pastoralcare@hofng.org?subject=I%20Accepted%20Jesus%20Today',
      destinationName: 'Heritage of Faith Pastoral Care',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text(
          'Know Jesus',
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
            // Hero Card with Scripture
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
                    AppStrings.salvationScript,
                    style: AppTypography.scriptMoment(color: colors.brand),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    'The Gift of Eternal Life',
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
                      '“For God so loved the world that He gave His only begotten Son, that whoever believes in Him should not perish but have everlasting life.” — John 3:16 NKJV',
                      style: AppTypography.bodyScripture(color: colors.textPrimary),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    'God loves you unconditionally. No matter where you have been or what you have done, Jesus Christ gave His life so that you might be reconciled to God and receive eternal life today.',
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.s20),

            // Biblical Steps of Salvation Card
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
                  Text(
                    'UNDERSTANDING SALVATION',
                    style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  _buildStepRow(
                    stepNumber: '1',
                    title: 'God’s Love & Christ’s Sacrifice',
                    description: 'Jesus died for our sins according to the Scriptures, was buried, and rose again on the third day for our justification.',
                    colors: colors,
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  _buildStepRow(
                    stepNumber: '2',
                    title: 'Believe in Your Heart',
                    description: 'Salvation is a gift received by simple faith, not by human effort or good works.',
                    colors: colors,
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  _buildStepRow(
                    stepNumber: '3',
                    title: 'Confess With Your Mouth',
                    description: '“If you confess with your mouth the Lord Jesus and believe in your heart that God has raised Him from the dead, you will be saved.” — Romans 10:9',
                    colors: colors,
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.s20),

            // Salvation Prayer Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s20),
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: AppRadii.borderLg,
                border: Border.all(color: colors.brand.withValues(alpha: 0.3), width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.heartHandshake, color: colors.brand, size: 24),
                      const SizedBox(width: AppSpacing.s8),
                      Text(
                        'Pray From Your Heart',
                        style: AppTypography.titleMedium(color: colors.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    'If you would like to receive Jesus Christ as your Lord and personal Saviour right now, pray this prayer out loud with sincere faith:',
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.s16),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: AppRadii.borderMd,
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      '“Heavenly Father, I come to You in the name of Jesus. I believe that Jesus Christ is the Son of God, that He died for my sins and rose again from the dead. Today, I turn away from sin and confess Jesus as my Lord and Saviour. Thank You Father for forgiving me, saving me, and making me Your child. I am now born again in Christ Jesus. Amen.”',
                      style: AppTypography.bodyScripture(color: colors.textPrimary).copyWith(
                        fontStyle: FontStyle.italic,
                        height: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.s24),

            // Next Steps / Follow Up CTA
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
                  Text(
                    'Welcome to the Family of God!',
                    style: AppTypography.titleSmall(color: colors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'If you prayed this prayer, we rejoice with heaven over your salvation! Let our pastoral team know so we can send you foundational discipleship materials and help you grow in your faith.',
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
                    icon: const Icon(LucideIcons.mail, size: 18, color: AppColors.white),
                    label: Text(
                      'I Prayed This Prayer (Notify Pastoral Team)',
                      style: AppTypography.labelLarge(color: AppColors.white),
                    ),
                    onPressed: () => _contactPastoralCare(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepRow({
    required String stepNumber,
    required String title,
    required String description,
    required HOFColors colors,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: colors.brandTint,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              stepNumber,
              style: AppTypography.caption(color: colors.brand, weight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.titleSmall(color: colors.textPrimary),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: AppTypography.bodyMedium(color: colors.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

