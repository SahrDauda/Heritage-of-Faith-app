import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/models/centre.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/dialogs/external_link_sheet.dart';

class CentreDetailScreen extends StatelessWidget {
  final Centre centre;

  const CentreDetailScreen({
    super.key,
    required this.centre,
  });

  void _getDirections(BuildContext context) {
    final query = Uri.encodeComponent('${centre.name}, ${centre.address}, ${centre.city}, Nigeria');
    final mapsUrl = 'https://www.google.com/maps/search/?api=1&query=$query';
    ExternalLinkSheet.show(context, url: mapsUrl);
  }

  void _callCentre(BuildContext context) {
    if (centre.phone.isNotEmpty) {
      ExternalLinkSheet.show(
        context,
        url: 'tel:${centre.phone.replaceAll(' ', '')}',
      );
    }
  }

  void _shareCentre() {
    final scheduleSummary = centre.serviceSchedules
        .map((s) => '• ${s.dayOfWeek} ${s.timeText}: ${s.title}')
        .join('\n');
    final text = '''
${centre.name} (${centre.typeLabel})
${centre.address}, ${centre.city}, ${centre.state}

Service Times:
$scheduleSummary

Phone: ${centre.phone}
Heritage of Faith Church
''';
    Share.share(text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text(
          centre.typeLabel,
          style: AppTypography.titleMedium(color: colors.textPrimary),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.share2),
            tooltip: 'Share Centre',
            onPressed: _shareCentre,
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
            // Centre Name & Badge Header Card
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
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: centre.type == CentreType.megaFactory
                          ? colors.brandTint
                          : colors.surfaceAlt,
                      borderRadius: AppRadii.borderSm,
                    ),
                    child: Text(
                      centre.typeLabel.toUpperCase(),
                      style: AppTypography.labelSmall(
                        color: centre.type == CentreType.megaFactory
                            ? colors.brand
                            : colors.textSecondary,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    centre.name,
                    style: AppTypography.titleLarge(color: colors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${centre.city}, ${centre.state}',
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.s20),

            // Location & Actions Card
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
                    'LOCATION & CONTACT',
                    style: AppTypography.labelSmall(
                      color: colors.brand,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(LucideIcons.mapPin, size: 20, color: colors.brand),
                      ),
                      const SizedBox(width: AppSpacing.s12),
                      Expanded(
                        child: Text(
                          centre.address,
                          style: AppTypography.bodyMedium(color: colors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                  if (centre.phone.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.phone, size: 20, color: colors.brand),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: Text(
                            centre.phone,
                            style: AppTypography.bodyMedium(color: colors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s16),
                  Wrap(
                    spacing: AppSpacing.s12,
                    runSpacing: AppSpacing.s8,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.brand,
                          foregroundColor: AppColors.white,
                          minimumSize: const Size(140, 48),
                        ),
                        icon: const Icon(LucideIcons.navigation, size: 18, color: AppColors.white),
                        label: Text(
                          'Directions',
                          style: AppTypography.labelLarge(color: AppColors.white),
                        ),
                        onPressed: () => _getDirections(context),
                      ),
                      if (centre.phone.isNotEmpty)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: colors.border),
                            minimumSize: const Size(140, 48),
                          ),
                          icon: Icon(LucideIcons.phoneCall, size: 18, color: colors.brand),
                          label: Text(
                            'Call Centre',
                            style: AppTypography.labelLarge(color: colors.brand),
                          ),
                          onPressed: () => _callCentre(context),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.s20),

            // Service Times Card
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
                    'WEEKLY SERVICE TIMES',
                    style: AppTypography.labelSmall(
                      color: colors.brand,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  if (centre.serviceSchedules.isEmpty)
                    Text(
                      'Service schedules will be announced soon.',
                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: centre.serviceSchedules.length,
                      separatorBuilder: (_, _) => Divider(color: colors.border, height: 16),
                      itemBuilder: (context, index) {
                        final schedule = centre.serviceSchedules[index];
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: colors.surfaceAlt,
                                borderRadius: AppRadii.borderSm,
                              ),
                              child: Text(
                                schedule.dayOfWeek.toUpperCase(),
                                style: AppTypography.labelSmall(
                                  color: colors.textPrimary,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.s12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    schedule.title,
                                    style: AppTypography.titleSmall(color: colors.textPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    schedule.timeText,
                                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.s20),

            // Warm Pastoral Welcome note
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'You are Welcome Here',
                    style: AppTypography.titleSmall(color: colors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Every Faith Factory is a spiritual home where believers are taught the uncompromised Word, established in faith, and released to fulfill God’s purpose.',
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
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

