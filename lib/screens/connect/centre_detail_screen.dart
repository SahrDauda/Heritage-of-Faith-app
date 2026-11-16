import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/models/centre.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/hof_location_map.dart';
import '../../widgets/dialogs/external_link_sheet.dart';
import 'locations_map_screen.dart';

class CentreDetailScreen extends StatelessWidget {
  final Centre centre;

  const CentreDetailScreen({
    super.key,
    required this.centre,
  });

  void _getDirections(BuildContext context) {
    ExternalLinkSheet.show(
      context,
      url: centre.googleMapsDirectionsUrl,
      destinationName: '${centre.name} on Maps',
    );
  }

  void _callPhone(BuildContext context, String rawPhone, {String? label}) {
    if (rawPhone.isNotEmpty) {
      ExternalLinkSheet.show(
        context,
        url: 'tel:${rawPhone.replaceAll(' ', '')}',
        destinationName: label ?? centre.name,
      );
    }
  }

  void _shareCentre() {
    final scheduleSummary = centre.serviceSchedules
        .map((s) => '• ${s.dayOfWeek} ${s.timeText}: ${s.title}')
        .join('\n');
    final phones = centre.allPhones.join(', ');
    final text = '''
${centre.name} (${centre.typeLabel})
${centre.address}, ${centre.locationSubtitle}
${centre.directionsNote.isNotEmpty ? '\nDirections: ${centre.directionsNote}' : ''}
${centre.contactPerson.isNotEmpty ? 'Contact: ${centre.contactPerson}' : ''}
${phones.isNotEmpty ? 'Phone: $phones' : ''}
${centre.email.isNotEmpty ? 'Email: ${centre.email}' : ''}
${scheduleSummary.isNotEmpty ? '\nService Times:\n$scheduleSummary' : ''}
Heritage of Faith Church
''';
    Share.share(text.trim());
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
                    centre.locationSubtitle,
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                  ),
                ],
              ),
            ),

            if (centre.latitude != 0 || centre.longitude != 0) ...[
              const SizedBox(height: AppSpacing.s16),
              SizedBox(
                height: 210,
                width: double.infinity,
                child: HofLocationMap(
                  centres: [centre],
                  selectedCentre: centre,
                  initialZoom: 15,
                  onExpand: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => LocationsMapScreen(
                          centres: [centre],
                          initialCentre: centre,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],

            const SizedBox(height: AppSpacing.s20),

            // Location, Contacts & Directions Card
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
                    'LOCATION, CONTACT & DIRECTIONS',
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
                  if (centre.directionsNote.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.s12),
                      decoration: BoxDecoration(
                        color: colors.surfaceAlt,
                        borderRadius: AppRadii.borderSm,
                        border: Border.all(color: colors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'HOW TO FIND THIS PLACE',
                            style: AppTypography.labelSmall(
                              color: colors.brand,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            centre.directionsNote,
                            style: AppTypography.bodyMedium(color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (centre.contactPerson.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(LucideIcons.user, size: 20, color: colors.brand),
                        ),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: Text(
                            centre.contactPerson,
                            style: AppTypography.bodyMedium(
                              color: colors.textPrimary,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  for (final phone in centre.allPhones) ...[
                    const SizedBox(height: AppSpacing.s8),
                    Material(
                      color: colors.surfaceAlt,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.borderSm,
                        side: BorderSide(color: colors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _callPhone(context, phone),
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: AppSpacing.minTouchTarget,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s12,
                            vertical: AppSpacing.s8,
                          ),
                          child: Row(
                            children: [
                              Icon(LucideIcons.phone, size: 18, color: colors.brand),
                              const SizedBox(width: AppSpacing.s12),
                              Expanded(
                                child: Text(
                                  phone,
                                  style: AppTypography.bodyMedium(
                                    color: colors.textPrimary,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                'Call',
                                style: AppTypography.labelLarge(color: colors.brand),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (centre.email.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.s8),
                    Material(
                      color: colors.surfaceAlt,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.borderSm,
                        side: BorderSide(color: colors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          ExternalLinkSheet.show(
                            context,
                            url: 'mailto:${centre.email}',
                            destinationName: centre.email,
                          );
                        },
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: AppSpacing.minTouchTarget,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s12,
                            vertical: AppSpacing.s8,
                          ),
                          child: Row(
                            children: [
                              Icon(LucideIcons.mail, size: 18, color: colors.brand),
                              const SizedBox(width: AppSpacing.s12),
                              Expanded(
                                child: Text(
                                  centre.email,
                                  style: AppTypography.bodyMedium(
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                'Email',
                                style: AppTypography.labelLarge(color: colors.brand),
                              ),
                            ],
                          ),
                        ),
                      ),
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
                            'Call Office',
                            style: AppTypography.labelLarge(color: colors.brand),
                          ),
                          onPressed: () => _callPhone(context, centre.phone),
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
                    centre.type == CentreType.noteworthyPlace
                        ? 'PROGRAMME & VENUE NOTES'
                        : 'WEEKLY SERVICE TIMES',
                    style: AppTypography.labelSmall(
                      color: colors.brand,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  if (centre.serviceSchedules.isEmpty)
                    Text(
                      centre.type == CentreType.noteworthyPlace
                          ? 'Used for Heritage of Faith special events, training, accommodation, or ministry logistics. Contact the desk above before visiting.'
                          : (centre.phone.isNotEmpty
                              ? 'Call ${centre.phone} for this centre’s latest weekly meeting schedule.'
                              : 'Service schedules are announced on hofng.org and HOF Telegram.'),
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

