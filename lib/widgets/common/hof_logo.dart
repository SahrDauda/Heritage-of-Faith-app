import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'brand_icon.dart';

/// Displays the Heritage of Faith insignia seal with automatic Dark Mode tinting.
///
/// [hof_logo.png] contains dark-navy strokes on a transparent canvas, so on
/// dark surfaces it is tinted white unless an explicit [color] is supplied.
class HofLogo extends StatelessWidget {
  final double? width;
  final double? height;
  final Color? color;
  final WidgetBuilder? fallbackBuilder;

  const HofLogo({
    super.key,
    this.width,
    this.height,
    this.color,
    this.fallbackBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedColor = color ?? (isDark ? AppColors.white : null);

    return Image.asset(
      'assets/images/hof_logo.png',
      width: width,
      height: height,
      fit: BoxFit.contain,
      color: resolvedColor,
      colorBlendMode: resolvedColor != null ? BlendMode.srcIn : null,
      errorBuilder: (ctx, _, _) {
        if (fallbackBuilder != null) {
          return fallbackBuilder!(ctx);
        }
        return BrandIcon(
          icon: BrandIconType.messages,
          size: (height ?? width ?? 24) * 0.75,
          color: resolvedColor ?? Theme.of(ctx).colorScheme.primary,
        );
      },
    );
  }
}
