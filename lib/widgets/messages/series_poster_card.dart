import 'package:flutter/material.dart';
import '../../core/models/series.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../common/brand_icon.dart';

class SeriesPosterCard extends StatelessWidget {
  final Series series;
  final VoidCallback? onTap;

  const SeriesPosterCard({
    super.key,
    required this.series,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Container(
      width: 120,
      margin: const EdgeInsets.only(right: AppSpacing.s12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.borderMd,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 3:4 Portrait Poster Container
              AspectRatio(
                aspectRatio: 3 / 4,
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.brandTint,
                    borderRadius: AppRadii.borderMd,
                    border: Border.all(color: colors.border, width: 1),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: series.artworkUrl.isNotEmpty
                      ? Image.network(
                          series.artworkUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Center(
                            child: BrandIcon(
                              icon: BrandIconType.messages,
                              size: 32,
                              color: colors.brand,
                            ),
                          ),
                        )
                      : Center(
                          child: BrandIcon(
                            icon: BrandIconType.messages,
                            size: 32,
                            color: colors.brand,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              // Series Title (2 lines max)
              Text(
                series.title,
                style: AppTypography.titleSmall(color: colors.textPrimary),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              // Caption: Year and Message Count
              Text(
                '${series.year} • ${series.messageCount} parts',
                style: AppTypography.caption(color: colors.textSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
