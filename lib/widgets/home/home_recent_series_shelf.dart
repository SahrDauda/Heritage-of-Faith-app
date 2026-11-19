import 'package:flutter/material.dart';
import '../../core/models/series.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../messages/series_poster_card.dart';

/// Horizontal shelf of recent sermon series rendered on the Home screen.
class HomeRecentSeriesShelf extends StatelessWidget {
  final List<Series> seriesList;
  final VoidCallback onSeeAll;
  final ValueChanged<Series> onOpenSeries;

  const HomeRecentSeriesShelf({
    super.key,
    required this.seriesList,
    required this.onSeeAll,
    required this.onOpenSeries,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'RECENT TEACHING SERIES',
                  style: AppTypography.labelSmall(color: colors.brand),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                onPressed: onSeeAll,
                child: Text(
                  'See All',
                  style: AppTypography.labelMedium(color: colors.brand),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        SizedBox(
          height: 245,
          child: ListView.builder(
            padding: AppSpacing.screenPadding,
            scrollDirection: Axis.horizontal,
            itemCount: seriesList.length,
            itemBuilder: (context, index) {
              final series = seriesList[index];
              return SeriesPosterCard(
                series: series,
                onTap: () => onOpenSeries(series),
              );
            },
          ),
        ),
      ],
    );
  }
}
