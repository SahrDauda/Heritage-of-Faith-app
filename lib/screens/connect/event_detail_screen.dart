import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/models/event.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/dialogs/external_link_sheet.dart';

class EventDetailScreen extends StatelessWidget {
  final Event event;

  const EventDetailScreen({
    super.key,
    required this.event,
  });

  void _registerForEvent(BuildContext context) {
    if (event.registrationUrl.isNotEmpty) {
      ExternalLinkSheet.show(context, url: event.registrationUrl);
    }
  }

  void _shareEvent() {
    final startStr = DateFormat('MMMM d, yyyy').format(event.startDate);
    final endStr = DateFormat('MMMM d, yyyy').format(event.endDate);
    final text = '''
${event.title}
${event.subtitle}

Date: $startStr – $endStr
Venue: ${event.venue}

Register: ${event.registrationUrl}
Heritage of Faith Church
''';
    Share.share(text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final startFormatted = DateFormat('MMM d').format(event.startDate);
    final endFormatted = DateFormat('d, yyyy').format(event.endDate);
    final fullDateRange = '$startFormatted–$endFormatted';

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text(
          event.isCampMeeting ? 'Camp Meeting' : 'Church Event',
          style: AppTypography.titleMedium(color: colors.textPrimary),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.share2),
            tooltip: 'Share Event',
            onPressed: _shareEvent,
          ),
        ],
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
            // Event Header Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s20),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderLg,
                border: Border.all(color: colors.border, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (event.isCampMeeting) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: colors.brandTint,
                        borderRadius: AppRadii.borderSm,
                      ),
                      child: Text(
                        'ANNUAL CONVOCATION',
                        style: AppTypography.labelSmall(
                          color: colors.brand,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                  ],
                  Text(
                    event.title,
                    style: AppTypography.titleLarge(color: colors.textPrimary),
                  ),
                  if (event.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      event.subtitle,
                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.s20),

            // Date & Venue Details Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SCHEDULE & LOCATION',
                    style: AppTypography.labelSmall(
                      color: colors.brand,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(LucideIcons.calendar, size: 20, color: colors.brand),
                      ),
                      const SizedBox(width: AppSpacing.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Date & Duration',
                              style: AppTypography.labelMedium(color: colors.textSecondary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              fullDateRange,
                              style: AppTypography.bodyMedium(
                                color: colors.textPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(LucideIcons.mapPin, size: 20, color: colors.brand),
                      ),
                      const SizedBox(width: AppSpacing.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Venue',
                              style: AppTypography.labelMedium(color: colors.textSecondary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              event.venue,
                              style: AppTypography.bodyMedium(
                                color: colors.textPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (event.description.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.s16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: AppRadii.borderMd,
                  border: Border.all(color: colors.border, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ABOUT THIS EVENT',
                      style: AppTypography.labelSmall(
                        color: colors.brand,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    Text(
                      event.description,
                      style: AppTypography.bodyMedium(
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: AppSpacing.s24),

            // Register CTA
            if (event.registrationUrl.isNotEmpty)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.brand,
                  foregroundColor: AppColors.white,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
                ),
                icon: const Icon(LucideIcons.ticket, size: 20, color: AppColors.white),
                label: Text(
                  event.isCampMeeting ? 'Register Free for HCM' : 'Register for Event',
                  style: AppTypography.labelLarge(color: AppColors.white),
                ),
                onPressed: () => _registerForEvent(context),
              ),
          ],
        ),
      ),
    );
  }
}
