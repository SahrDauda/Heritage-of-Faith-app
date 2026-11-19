import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/models/devotional.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Renders a [Devotional] using either the standard Heritage of Faith Telegram
/// flyer template or the 40 Days of Transformation (40 DOT) campaign template.
///
/// Composes modular image slices over an expandable paper (or night-reading)
/// surface so any message length and accessibility font scale fit without
/// colliding with headers or venue footers.
class DevotionalFlyerView extends StatelessWidget {
  final Devotional devotional;
  final bool isPaperMode;
  final double textScale;

  const DevotionalFlyerView({
    super.key,
    required this.devotional,
    required this.isPaperMode,
    this.textScale = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final paperSurface = devotional.isFortyDot
        ? AppColors.devotionalFortyDotPaper
        : AppColors.devotionalRegularPaper;
    final canvasBg = isPaperMode ? paperSurface : colors.surface;
    final primaryInk =
        isPaperMode ? AppColors.lightTextPrimary : colors.textPrimary;
    final secondaryInk =
        isPaperMode ? AppColors.lightTextSecondary : colors.textSecondary;

    return SelectionArea(
      child: devotional.isFortyDot
          ? _buildFortyDotLayout(
              context,
              canvasBg: canvasBg,
              primaryInk: primaryInk,
              secondaryInk: secondaryInk,
            )
          : _buildRegularLayout(
              context,
              canvasBg: canvasBg,
              primaryInk: primaryInk,
              secondaryInk: secondaryInk,
            ),
    );
  }

  Widget _buildRegularLayout(
    BuildContext context, {
    required Color canvasBg,
    required Color primaryInk,
    required Color secondaryInk,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RegularHeaderBanner(devotional: devotional),
        Container(
          color: canvasBg,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s20,
            AppSpacing.s24,
            AppSpacing.s20,
            AppSpacing.s24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ..._buildPassages(primaryInk: primaryInk, secondaryInk: secondaryInk),
              ..._buildParagraphs(primaryInk: primaryInk),
              if (devotional.prayer.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s20),
                _buildPrayerBlock(
                  primaryInk: primaryInk,
                  secondaryInk: secondaryInk,
                  centered: true,
                ),
              ],
            ],
          ),
        ),
        const _RegularFooterBanner(),
      ],
    );
  }

  Widget _buildFortyDotLayout(
    BuildContext context, {
    required Color canvasBg,
    required Color primaryInk,
    required Color secondaryInk,
  }) {
    final formattedDate = DateFormat('MMMM d, y').format(devotional.date);

    return DecoratedBox(
      decoration: BoxDecoration(color: canvasBg),
      child: Stack(
        children: [
          if (isPaperMode)
            Positioned.fill(
              child: Opacity(
                opacity: 0.92,
                child: Image.asset(
                  'assets/images/devotional/forty_dot_paper_backdrop.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.bottomRight,
                ),
              ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s20,
                  AppSpacing.s20,
                  AppSpacing.s20,
                  AppSpacing.s20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          flex: 6,
                          child: Image.asset(
                            isPaperMode
                                ? 'assets/images/devotional/forty_dot_lockup_light.png'
                                : 'assets/images/devotional/forty_dot_lockup_dark.png',
                            height: 44,
                            fit: BoxFit.contain,
                            alignment: Alignment.centerLeft,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s12),
                        Flexible(
                          flex: 5,
                          child: Image.asset(
                            'assets/images/devotional/forty_dot_devotional_wordmark.png',
                            height: 22,
                            fit: BoxFit.contain,
                            alignment: Alignment.centerRight,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (devotional.dayNumber != null)
                          Text(
                            'DAY ${devotional.dayNumber}',
                            style: AppTypography.titleSmall(
                              color: primaryInk,
                              weight: FontWeight.w700,
                            ).copyWith(
                              fontSize: 15 * textScale,
                              letterSpacing: 0.4,
                            ),
                          )
                        else
                          Text(
                            '40 DAYS OF TRANSFORMATION',
                            style: AppTypography.labelSmall(color: secondaryInk),
                          ),
                        const SizedBox(width: AppSpacing.s8),
                        Flexible(
                          child: Text(
                            formattedDate,
                            style: AppTypography.caption(color: secondaryInk),
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      devotional.title,
                      style: AppTypography.titleLarge(
                        color: primaryInk,
                        weight: FontWeight.w700,
                      ).copyWith(
                        fontSize: 21 * textScale,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s20),
                    ..._buildPassages(
                      primaryInk: primaryInk,
                      secondaryInk: secondaryInk,
                    ),
                    ..._buildParagraphs(primaryInk: primaryInk),
                    if (devotional.prayer.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.s20),
                      _buildPrayerBlock(
                        primaryInk: primaryInk,
                        secondaryInk: secondaryInk,
                        centered: false,
                      ),
                    ],
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.s16,
                  0,
                  AppSpacing.s16,
                  AppSpacing.s20,
                ),
                child: _FortyDotFooterBanner(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPassages({
    required Color primaryInk,
    required Color secondaryInk,
  }) {
    if (devotional.passages.isEmpty) return const [];
    final widgets = <Widget>[];
    for (int i = 0; i < devotional.passages.length; i++) {
      final passage = devotional.passages[i];
      if (passage.reference.trim().isNotEmpty) {
        widgets.add(
          Text(
            passage.reference.trim(),
            style: AppTypography.titleSmall(
              color: primaryInk,
              weight: FontWeight.w700,
            ).copyWith(fontSize: 15 * textScale),
          ),
        );
      }
      if (passage.text.trim().isNotEmpty) {
        widgets.add(const SizedBox(height: 4));
        widgets.add(
          Text(
            passage.text.trim(),
            style: AppTypography.bodyScripture(
              color: primaryInk,
              fontSize: 16 * textScale,
            ).copyWith(fontStyle: FontStyle.normal, height: 1.48),
          ),
        );
      }
      widgets.add(
        SizedBox(
          height: i < devotional.passages.length - 1
              ? AppSpacing.s16
              : AppSpacing.s20,
        ),
      );
    }
    return widgets;
  }

  List<Widget> _buildParagraphs({required Color primaryInk}) {
    final widgets = <Widget>[];
    for (int i = 0; i < devotional.paragraphs.length; i++) {
      widgets.add(
        Text(
          devotional.paragraphs[i],
          style: AppTypography.bodyEditorial(
            color: primaryInk,
            fontSize: 16.5 * textScale,
          ).copyWith(height: 1.56),
        ),
      );
      if (i < devotional.paragraphs.length - 1) {
        widgets.add(const SizedBox(height: AppSpacing.s16));
      }
    }
    return widgets;
  }

  Widget _buildPrayerBlock({
    required Color primaryInk,
    required Color secondaryInk,
    required bool centered,
  }) {
    final prayerLine = [
      devotional.prayer.trim(),
      if (devotional.prayerReference != null &&
          devotional.prayerReference!.trim().isNotEmpty)
        '(${devotional.prayerReference!.trim()})',
    ].where((s) => s.isNotEmpty).join('\n');

    return Column(
      crossAxisAlignment:
          centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(
          'PRAYER',
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: AppTypography.titleSmall(
            color: primaryInk,
            weight: FontWeight.w800,
          ).copyWith(
            fontSize: 15 * textScale,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          prayerLine,
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: AppTypography.bodyEditorial(
            color: primaryInk,
            fontSize: 16 * textScale,
          ).copyWith(height: 1.5),
        ),
      ],
    );
  }
}

class _RegularHeaderBanner extends StatelessWidget {
  final Devotional devotional;

  const _RegularHeaderBanner({required this.devotional});

  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormat('MMMM d, y').format(devotional.date);
    final scriptureLine = devotional.headerScriptureSummary;

    return LayoutBuilder(
      builder: (context, constraints) {
        final proportionalHeight = constraints.maxWidth * 370 / 902;
        final minHeight = math.max(176.0, proportionalHeight);

        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/devotional/regular_header_banner.jpg',
                  fit: BoxFit.cover,
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.devotionalRegularHeaderScrim.withValues(
                      alpha: 0.28,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s20,
                  AppSpacing.s16,
                  AppSpacing.s20,
                  AppSpacing.s20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Clear safe area so the date never overlaps the baked top-left HOF logo.
                        const SizedBox(width: 84, height: 32),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              formattedDate,
                              textAlign: TextAlign.end,
                              style: AppTypography.labelMedium(
                                color: AppColors.white,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Text(
                      devotional.title.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: AppTypography.titleLarge(
                        color: AppColors.white,
                        weight: FontWeight.w800,
                      ).copyWith(
                        fontSize: 23,
                        letterSpacing: 0.4,
                        height: 1.2,
                      ),
                    ),
                    if (scriptureLine.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.s12),
                      Text(
                        scriptureLine,
                        textAlign: TextAlign.center,
                        style: AppTypography.labelMedium(
                          color: AppColors.white.withValues(alpha: 0.94),
                        ).copyWith(
                          letterSpacing: 0.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RegularFooterBanner extends StatelessWidget {
  const _RegularFooterBanner();

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final whiteMuted = AppColors.white.withValues(alpha: 0.92);

    return Container(
      color: AppColors.devotionalRegularPlum,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s16,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 345 || textScale > 1.15;

          final addressColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Faith Factory 2',
                style: AppTypography.labelMedium(color: AppColors.white)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                'LTV 8 Compound, Plot 1 Lateef\nJakande Road, Agidingbi, Ikeja, Lagos',
                style: AppTypography.caption(color: whiteMuted)
                    .copyWith(height: 1.35),
              ),
            ],
          );

          final timesColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sundays  |  8am & 10:30am',
                style: AppTypography.caption(color: AppColors.white)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                'Wednesdays  |  6pm',
                style: AppTypography.caption(color: AppColors.white)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          );

          final socialMark = Image.asset(
            'assets/images/devotional/regular_social_icons.png',
            height: 36,
            fit: BoxFit.contain,
          );

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                addressColumn,
                const SizedBox(height: AppSpacing.s12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: timesColumn),
                    const SizedBox(width: AppSpacing.s8),
                    socialMark,
                  ],
                ),
              ],
            );
          }

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 5, child: addressColumn),
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: AppColors.white.withValues(alpha: 0.65),
                ),
                Expanded(flex: 4, child: timesColumn),
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: AppColors.white.withValues(alpha: 0.65),
                ),
                socialMark,
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FortyDotFooterBanner extends StatelessWidget {
  const _FortyDotFooterBanner();

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Container(
      color: AppColors.devotionalFortyDotBlue,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s12,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 330 || textScale > 1.15;

          const datesBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '1ST NOV -\n10TH DEC 2026',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ],
          );

          final venueBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'FAITH FACTORY 2',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.devotionalFortyDotGold,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'LTV 8 COMPOUND PLOT 1, LATEEF\nJAKANDE ROAD, AGIDINGBI, IKEJA.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.white.withValues(alpha: 0.94),
                  fontSize: 9.5,
                  height: 1.3,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          );

          const timesBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SessionTimeRow(label: 'MORNING', time: '6AM'),
              _SessionTimeRow(label: 'AFTERNOON', time: '12PM'),
              _SessionTimeRow(label: 'EVENING', time: '6PM'),
            ],
          );

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                venueBlock,
                const SizedBox(height: AppSpacing.s12),
                const Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.s12,
                  runSpacing: AppSpacing.s8,
                  children: [datesBlock, timesBlock],
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Flexible(flex: 3, child: Center(child: datesBlock)),
              const SizedBox(width: 8),
              Expanded(flex: 5, child: venueBlock),
              const SizedBox(width: 8),
              const Flexible(flex: 3, child: timesBlock),
            ],
          );
        },
      ),
    );
  }
}

class _SessionTimeRow extends StatelessWidget {
  final String label;
  final String time;

  const _SessionTimeRow({required this.label, required this.time});

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 10.5, height: 1.3),
        children: [
          TextSpan(
            text: '$label ',
            style: const TextStyle(
              color: AppColors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextSpan(
            text: time,
            style: const TextStyle(
              color: AppColors.devotionalFortyDotGold,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
