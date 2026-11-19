import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/external_links.dart';
import '../../core/models/post.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../common/brand_icon.dart';
import '../dialogs/external_link_sheet.dart';

/// Editorial blog post preview card on the Home screen.
class HomeEditorialPostCard extends StatelessWidget {
  final Post post;
  final VoidCallback? onNavigateToRead;

  const HomeEditorialPostCard({
    super.key,
    required this.post,
    this.onNavigateToRead,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final dateFormatted = DateFormat('MMM d, yyyy').format(post.date);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border, width: 1),
      ),
      padding: const EdgeInsets.all(AppSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'FROM THE BLOG',
                  style: AppTypography.labelSmall(color: colors.brand),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Text(
                '${post.readingTimeMinutes} min read',
                style: AppTypography.caption(color: colors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            post.title,
            style: AppTypography.bodyEditorial(
              color: colors.textPrimary,
              fontSize: 18,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            post.excerpt,
            style: AppTypography.bodyMedium(color: colors.textSecondary),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${post.author} • $dateFormatted',
                style: AppTypography.caption(color: colors.textMuted),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                ),
                onPressed: () {
                  if (onNavigateToRead != null) {
                    onNavigateToRead!();
                  } else {
                    ExternalLinkSheet.show(
                      context,
                      url: ExternalLinks.blog,
                      destinationName: 'Heritage of Faith Blog',
                    );
                  }
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Read Article',
                      style: AppTypography.labelSmall(color: colors.brand),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 14,
                      color: colors.brand,
                    ),
                  ],
                ),
              ),
              Builder(
                builder: (btnCtx) => IconButton(
                  tooltip: 'Share article',
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  icon: Icon(
                    LucideIcons.share2,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                  onPressed: () => AppShare.shareArticle(btnCtx, post),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Online giving navigation strip rendered at the base of Home.
class HomeGiveCard extends StatelessWidget {
  const HomeGiveCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.borderMd,
          onTap: () {
            ExternalLinkSheet.show(
              context,
              url: ExternalLinks.giving,
              destinationName: 'HOF Online Giving',
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colors.brandTint,
                    borderRadius: AppRadii.borderSm,
                  ),
                  child: const BrandIcon(
                    icon: BrandIconType.give,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpacing.s16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Give',
                        style: AppTypography.titleSmall(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Partner in the Gospel through our secure giving portal.',
                        style: AppTypography.caption(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.arrowUpRight, size: 18, color: colors.brand),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
