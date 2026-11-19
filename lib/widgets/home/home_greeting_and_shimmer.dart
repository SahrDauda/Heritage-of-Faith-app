import 'package:flutter/material.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../common/shimmer_loading.dart';

/// Fixed pastoral greeting banner displayed at the top of the Home screen.
class HomeGreetingHeader extends StatelessWidget {
  const HomeGreetingHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s16,
        AppSpacing.s16,
        AppSpacing.s12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.homeGreetingScript,
            style: AppTypography.scriptMoment(color: colors.brand),
          ),
          const SizedBox(height: 2),
          Text(
            'Heritage of Faith Church',
            style: AppTypography.titleLarge(color: colors.textPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            'Raising Stronger Believers, Families, Local Churches.',
            style: AppTypography.bodyMedium(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Shimmer loading placeholders matching the Home screen hierarchy.
class HomeLoadingPlaceholders extends StatelessWidget {
  const HomeLoadingPlaceholders({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: AppSpacing.screenPadding,
          child: ShimmerHeroCard(),
        ),
        const SizedBox(height: AppSpacing.s16),
        const Padding(
          padding: AppSpacing.screenPadding,
          child: Shimmer(
            child: ShimmerBox(width: double.infinity, height: 68),
          ),
        ),
        const SizedBox(height: AppSpacing.s24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
          child: Text(
            'RECENT TEACHING SERIES',
            style: AppTypography.labelSmall(color: colors.brand),
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        const ShimmerSeriesShelf(),
        const SizedBox(height: AppSpacing.s20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
          child: Text(
            'FROM THE BLOG',
            style: AppTypography.labelSmall(color: colors.brand),
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        const Padding(
          padding: AppSpacing.screenPadding,
          child: Shimmer(
            child: ShimmerBox(width: double.infinity, height: 110),
          ),
        ),
      ],
    );
  }
}
