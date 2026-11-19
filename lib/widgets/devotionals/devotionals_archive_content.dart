import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/models/devotional.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

enum DevotionalFilter { all, fortyDot, regular }

/// Reusable sliver builders for the Daily Devotionals feed, shared between
/// `ReadTabScreen` and standalone `DailyDevotionalsScreen`.
class DevotionalsArchiveSlivers {
  DevotionalsArchiveSlivers._();

  static List<Devotional> applyFilter(
    List<Devotional> items, {
    required DevotionalFilter filter,
    required String query,
  }) {
    final trimmed = query.trim().toLowerCase();
    return items.where((item) {
      if (filter == DevotionalFilter.fortyDot && !item.isFortyDot) {
        return false;
      }
      if (filter == DevotionalFilter.regular && item.isFortyDot) {
        return false;
      }
      if (trimmed.isEmpty) return true;
      return item.title.toLowerCase().contains(trimmed) ||
          item.eyebrowLabel.toLowerCase().contains(trimmed) ||
          item.headerScriptureSummary.toLowerCase().contains(trimmed) ||
          item.previewSnippet.toLowerCase().contains(trimmed);
    }).toList();
  }

  static List<Widget> build(
    BuildContext context, {
    required List<Devotional> allDevotionals,
    required DevotionalFilter filter,
    required ValueChanged<DevotionalFilter> onFilterChanged,
    required String searchQuery,
    required ValueChanged<Devotional> onOpenDevotional,
    required HOFColors colors,
  }) {
    final filtered = applyFilter(
      allDevotionals,
      filter: filter,
      query: searchQuery,
    );
    final isFilteredOrSearching =
        filter != DevotionalFilter.all || searchQuery.trim().isNotEmpty;
    final featured =
        (!isFilteredOrSearching && filtered.isNotEmpty) ? filtered.first : null;
    final remaining = featured != null ? filtered.skip(1).toList() : filtered;

    return [
      // Filter Chips Bar
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s16,
            AppSpacing.s4,
            AppSpacing.s16,
            AppSpacing.s12,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChipButton(
                  label: 'All (${allDevotionals.length})',
                  selected: filter == DevotionalFilter.all,
                  colors: colors,
                  onTap: () => onFilterChanged(DevotionalFilter.all),
                ),
                const SizedBox(width: AppSpacing.s8),
                _FilterChipButton(
                  label: '40 DOT',
                  selected: filter == DevotionalFilter.fortyDot,
                  colors: colors,
                  onTap: () => onFilterChanged(DevotionalFilter.fortyDot),
                ),
                const SizedBox(width: AppSpacing.s8),
                _FilterChipButton(
                  label: 'Daily Word',
                  selected: filter == DevotionalFilter.regular,
                  colors: colors,
                  onTap: () => onFilterChanged(DevotionalFilter.regular),
                ),
              ],
            ),
          ),
        ),
      ),

      // Featured Latest Devotional Showcase Card
      if (featured != null)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s16,
            0,
            AppSpacing.s16,
            AppSpacing.s20,
          ),
          sliver: SliverToBoxAdapter(
            child: _FeaturedDevotionalCard(
              devotional: featured,
              colors: colors,
              onTap: () => onOpenDevotional(featured),
            ),
          ),
        ),

      // Empty search / filter state
      if (filtered.isEmpty)
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
            vertical: AppSpacing.s24,
          ),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: Text(
                'No devotionals matched your search.',
                style: AppTypography.bodyMedium(color: colors.textSecondary),
              ),
            ),
          ),
        ),

      // Archive Section Header
      if (remaining.isNotEmpty)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s16,
            0,
            AppSpacing.s16,
            AppSpacing.s12,
          ),
          sliver: SliverToBoxAdapter(
            child: Text(
              featured != null ? 'RECENT DEVOTIONALS' : 'DEVOTIONALS',
              style: AppTypography.labelSmall(color: colors.brand),
            ),
          ),
        ),

      // Grouped Editorial Archive List
      if (remaining.isNotEmpty)
        SliverPadding(
          padding: AppSpacing.screenPadding,
          sliver: SliverToBoxAdapter(
            child: Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (int i = 0; i < remaining.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.border,
                      ),
                    _DevotionalArchiveRow(
                      devotional: remaining[i],
                      colors: colors,
                      onTap: () => onOpenDevotional(remaining[i]),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
    ];
  }
}

class _FilterChipButton extends StatelessWidget {
  final String label;
  final bool selected;
  final HOFColors colors;
  final VoidCallback onTap;

  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? colors.brand : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderSm,
        side: BorderSide(color: selected ? colors.brand : colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s12,
              vertical: AppSpacing.s8,
            ),
            child: Center(
              child: Text(
                label,
                style: AppTypography.labelMedium(
                  color: selected ? AppColors.white : colors.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeaturedDevotionalCard extends StatelessWidget {
  final Devotional devotional;
  final HOFColors colors;
  final VoidCallback onTap;

  const _FeaturedDevotionalCard({
    required this.devotional,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateFormatted = DateFormat('MMMM d, y').format(devotional.date);
    final scripture = devotional.headerScriptureSummary;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Distinct Template Visual Cap matching Telegram edition style
              if (devotional.isFortyDot)
                Container(
                  color: isDark
                      ? colors.brandTint
                      : AppColors.devotionalFortyDotPaper,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s16,
                    vertical: AppSpacing.s12,
                  ),
                  child: Row(
                    children: [
                      Flexible(
                        flex: 6,
                        child: Image.asset(
                          isDark
                              ? 'assets/images/devotional/forty_dot_lockup_dark.png'
                              : 'assets/images/devotional/forty_dot_lockup_light.png',
                          height: 30,
                          fit: BoxFit.contain,
                          alignment: Alignment.centerLeft,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s12),
                      Flexible(
                        flex: 5,
                        child: Image.asset(
                          'assets/images/devotional/forty_dot_devotional_wordmark.png',
                          height: 15,
                          fit: BoxFit.contain,
                          alignment: Alignment.centerRight,
                        ),
                      ),
                    ],
                  ),
                )
              else
                SizedBox(
                  height: 76,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/images/devotional/regular_header_banner.jpg',
                        fit: BoxFit.cover,
                      ),
                      Container(
                        color: AppColors.devotionalRegularHeaderScrim.withValues(
                          alpha: 0.28,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.s16,
                          vertical: AppSpacing.s12,
                        ),
                        child: Align(
                          alignment: Alignment.bottomRight,
                          child: Text(
                            dateFormatted,
                            style: AppTypography.labelSmall(
                              color: AppColors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              Padding(
                padding: const EdgeInsets.all(AppSpacing.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            devotional.eyebrowLabel,
                            style: AppTypography.labelSmall(color: colors.brand)
                                .copyWith(fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s8),
                        Text(
                          dateFormatted,
                          style: AppTypography.caption(color: colors.textMuted),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      devotional.title,
                      style: AppTypography.titleMedium(color: colors.textPrimary)
                          .copyWith(fontSize: 19),
                    ),
                    if (scripture.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        scripture,
                        style: AppTypography.labelSmall(
                          color: colors.accentText,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.s8),
                    Text(
                      devotional.previewSnippet,
                      style: AppTypography.bodyEditorial(
                        color: colors.textSecondary,
                        fontSize: 15,
                      ).copyWith(height: 1.45),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Read in Flyer View',
                            style: AppTypography.labelMedium(color: colors.brand),
                          ),
                        ),
                        Builder(
                          builder: (btnCtx) => IconButton(
                            tooltip: 'Share devotional',
                            constraints: const BoxConstraints(
                              minWidth: AppSpacing.minTouchTarget,
                              minHeight: AppSpacing.minTouchTarget,
                            ),
                            icon: Icon(
                              LucideIcons.share2,
                              size: 18,
                              color: colors.textSecondary,
                            ),
                            onPressed: () => AppShare.shareDevotional(
                              btnCtx,
                              devotional.toAnnouncement(),
                            ),
                          ),
                        ),
                        Icon(
                          LucideIcons.chevronRight,
                          size: 18,
                          color: colors.brand,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DevotionalArchiveRow extends StatelessWidget {
  final Devotional devotional;
  final HOFColors colors;
  final VoidCallback onTap;

  const _DevotionalArchiveRow({
    required this.devotional,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final badgeLabel = devotional.isFortyDot && devotional.dayNumber != null
        ? 'DAY ${devotional.dayNumber}'
        : DateFormat('MMM d').format(devotional.date).toUpperCase();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s16,
              vertical: AppSpacing.s12,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 58,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: devotional.isFortyDot
                        ? colors.brandTint
                        : AppColors.devotionalRegularPlum.withValues(alpha: 0.12),
                    borderRadius: AppRadii.borderSm,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        badgeLabel,
                        textAlign: TextAlign.center,
                        style: AppTypography.caption(
                          color: devotional.isFortyDot
                              ? colors.brand
                              : colors.accentText,
                          weight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 1),
                      Text(
                        devotional.isFortyDot ? '40 DOT' : 'WORD',
                        textAlign: TextAlign.center,
                        style: AppTypography.caption(
                          color: colors.textMuted,
                          weight: FontWeight.w600,
                        ).copyWith(fontSize: 9.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        devotional.title,
                        style: AppTypography.titleSmall(
                          color: colors.textPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (devotional.headerScriptureSummary.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          devotional.headerScriptureSummary,
                          style: AppTypography.caption(
                            color: colors.textSecondary,
                            weight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 3),
                      Text(
                        devotional.previewSnippet,
                        style: AppTypography.caption(color: colors.textMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: colors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
