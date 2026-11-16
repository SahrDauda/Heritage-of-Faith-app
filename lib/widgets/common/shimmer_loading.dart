import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';

/// Provides a synchronized sweep animation to all descendant [ShimmerBox] widgets.
class Shimmer extends StatefulWidget {
  final Widget child;
  final Duration duration;

  const Shimmer({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1400),
  });

  static Animation<double>? of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_ShimmerScope>();
    return scope?.animation;
  }

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerScope extends InheritedWidget {
  final Animation<double> animation;

  const _ShimmerScope({
    required this.animation,
    required super.child,
  });

  @override
  bool updateShouldNotify(_ShimmerScope oldWidget) => animation != oldWidget.animation;
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: _ShimmerScope(
        animation: _controller,
        child: widget.child,
      ),
    );
  }
}

/// A high-performance skeleton box that animates with a GPU-rendered gradient sweep.
/// Uses [CustomPainter] with a repaint listener instead of rebuilding the widget tree,
/// preventing any semantics desynchronization or parentDataDirty assertion errors.
class ShimmerBox extends StatelessWidget {
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  const ShimmerBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? const Color(0xFF1E1E1E) : const Color(0xFFE8E2D8);
    final highlightColor = isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF7F4EE);

    final animation = Shimmer.of(context);
    final radius = borderRadius ?? AppRadii.borderMd;

    if (animation == null) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: radius,
        ),
      );
    }

    return RepaintBoundary(
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _ShimmerPainter(
            animation: animation,
            baseColor: baseColor,
            highlightColor: highlightColor,
            borderRadius: radius,
          ),
        ),
      ),
    );
  }
}

class _ShimmerPainter extends CustomPainter {
  final Animation<double> animation;
  final Color baseColor;
  final Color highlightColor;
  final BorderRadius borderRadius;

  _ShimmerPainter({
    required this.animation,
    required this.baseColor,
    required this.highlightColor,
    required this.borderRadius,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect);
    final val = animation.value;

    final gradient = LinearGradient(
      begin: Alignment(-2.0 + (val * 3.5), -0.2),
      end: Alignment(-0.5 + (val * 3.5), 0.2),
      colors: [baseColor, highlightColor, baseColor],
      stops: const [0.0, 0.5, 1.0],
    );

    final paint = Paint()..shader = gradient.createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_ShimmerPainter oldDelegate) {
    return oldDelegate.baseColor != baseColor ||
        oldDelegate.highlightColor != highlightColor ||
        oldDelegate.borderRadius != borderRadius;
  }
}

/// Shimmer placeholder for the Home Hero card
class ShimmerHeroCard extends StatelessWidget {
  const ShimmerHeroCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    return Shimmer(
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadii.borderLg,
          border: Border.all(color: colors.border, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 16:9 frame
            const AspectRatio(
              aspectRatio: 16 / 9,
              child: ShimmerBox(
                borderRadius: BorderRadius.zero,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ShimmerBox(width: 100, height: 14),
                  const SizedBox(height: 8),
                  const ShimmerBox(width: double.infinity, height: 18),
                  const SizedBox(height: 6),
                  const ShimmerBox(width: 180, height: 14),
                  const SizedBox(height: AppSpacing.s12),
                  Row(
                    children: const [
                      Expanded(child: ShimmerBox(height: 40)),
                      SizedBox(width: AppSpacing.s12),
                      Expanded(child: ShimmerBox(height: 40)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shimmer placeholder for a horizontal shelf of series posters
class ShimmerSeriesShelf extends StatelessWidget {
  const ShimmerSeriesShelf({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: SizedBox(
        height: 245,
        child: ListView.builder(
          padding: AppSpacing.screenPadding,
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 3,
          itemBuilder: (context, index) {
            return Padding(
              padding: const EdgeInsets.only(right: AppSpacing.s12),
              child: SizedBox(
                width: 140,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: ShimmerBox(borderRadius: AppRadii.borderMd),
                    ),
                    const SizedBox(height: 8),
                    const ShimmerBox(width: 120, height: 14),
                    const SizedBox(height: 4),
                    const ShimmerBox(width: 80, height: 12),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Shimmer placeholder for message list items
class ShimmerMessageTile extends StatelessWidget {
  const ShimmerMessageTile({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: AppSpacing.s4),
      padding: const EdgeInsets.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Row(
        children: [
          const ShimmerBox(width: 56, height: 56),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                ShimmerBox(width: double.infinity, height: 14),
                SizedBox(height: 6),
                ShimmerBox(width: 140, height: 12),
                SizedBox(height: 4),
                ShimmerBox(width: 80, height: 10),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shimmer placeholder for video messages
class ShimmerVideoCard extends StatelessWidget {
  const ShimmerVideoCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: AppSpacing.s8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: ShimmerBox(borderRadius: BorderRadius.zero),
          ),
          Padding(
            padding: EdgeInsets.all(AppSpacing.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerBox(width: double.infinity, height: 16),
                SizedBox(height: 6),
                ShimmerBox(width: 160, height: 12),
                SizedBox(height: 8),
                ShimmerBox(width: 80, height: 14),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shimmer placeholder for article items in Read tab
class ShimmerArticleCard extends StatelessWidget {
  const ShimmerArticleCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.screenMargin, vertical: AppSpacing.s8),
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ShimmerBox(width: 80, height: 12),
              ShimmerBox(width: 60, height: 12),
            ],
          ),
          SizedBox(height: 10),
          ShimmerBox(width: double.infinity, height: 16),
          SizedBox(height: 6),
          ShimmerBox(width: 220, height: 14),
          SizedBox(height: 8),
          ShimmerBox(width: double.infinity, height: 12),
          SizedBox(height: 12),
          ShimmerBox(width: 140, height: 10),
        ],
      ),
    );
  }
}

/// Shimmer placeholder for bookstore grid items
class ShimmerBookGrid extends StatelessWidget {
  const ShimmerBookGrid({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AppSpacing.screenPadding,
      child: Row(
        children: const [
          Expanded(child: ShimmerBookCard()),
          SizedBox(width: 12),
          Expanded(child: ShimmerBookCard()),
        ],
      ),
    );
  }
}

class ShimmerBookCard extends StatelessWidget {
  const ShimmerBookCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          AspectRatio(
            aspectRatio: 3 / 4,
            child: ShimmerBox(borderRadius: BorderRadius.zero),
          ),
          Padding(
            padding: EdgeInsets.all(AppSpacing.s8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerBox(width: double.infinity, height: 14),
                SizedBox(height: 4),
                ShimmerBox(width: 80, height: 12),
                SizedBox(height: 8),
                ShimmerBox(width: double.infinity, height: 28),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shimmer placeholder for LiveServiceScreen matching the 16:9 broadcast stage & details.
class ShimmerLiveService extends StatelessWidget {
  const ShimmerLiveService({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    return Shimmer(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AspectRatio(
              aspectRatio: 16 / 9,
              child: ShimmerBox(borderRadius: BorderRadius.zero),
            ),
            Padding(
              padding: AppSpacing.screenPaddingAll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ShimmerBox(width: double.infinity, height: 22),
                  const SizedBox(height: 8),
                  const ShimmerBox(width: 220, height: 18),
                  const SizedBox(height: 10),
                  const ShimmerBox(width: 240, height: 14),
                  const SizedBox(height: AppSpacing.s20),
                  Container(
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: AppRadii.borderMd,
                      border: Border.all(color: colors.border),
                    ),
                    padding: const EdgeInsets.all(AppSpacing.s12),
                    child: Row(
                      children: [
                        const ShimmerBox(width: 24, height: 24, borderRadius: AppRadii.borderFull),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              ShimmerBox(width: 170, height: 14),
                              SizedBox(height: 6),
                              ShimmerBox(width: double.infinity, height: 12),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s12),
                        const ShimmerBox(width: 44, height: 26, borderRadius: AppRadii.borderFull),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  const ShimmerBox(
                    width: double.infinity,
                    height: 48,
                    borderRadius: AppRadii.borderBtn,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
