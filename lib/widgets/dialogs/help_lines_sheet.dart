import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/external_links.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/phone_dialer.dart';
import 'external_link_sheet.dart';

class _HelpContactEntry {
  final String label;
  final String numberOrEmail;
  final String actionUrl;
  final bool isEmail;

  const _HelpContactEntry({
    required this.label,
    required this.numberOrEmail,
    required this.actionUrl,
    this.isEmail = false,
  });
}

/// Modal sheet displaying verified Heritage of Faith pastoral help-lines and
/// ministry office contacts with one-tap calling or email.
class HelpLinesSheet extends StatelessWidget {
  const HelpLinesSheet({super.key});

  static const List<_HelpContactEntry> _entries = [
    _HelpContactEntry(
      label: 'Lagos HQ & Ministry Office (Ikeja)',
      numberOrEmail: '+234 903 333 8714',
      actionUrl: 'tel:+2349033338714',
    ),
    _HelpContactEntry(
      label: 'HOF Pastoral Care Help-Line 1',
      numberOrEmail: '+234 816 750 7435',
      actionUrl: 'tel:+2348167507435',
    ),
    _HelpContactEntry(
      label: 'HOF Pastoral Care Help-Line 2',
      numberOrEmail: '+234 813 111 3218',
      actionUrl: 'tel:+2348131113218',
    ),
    _HelpContactEntry(
      label: 'HOF Pastoral Care Help-Line 3 (Ibadan)',
      numberOrEmail: '+234 806 385 7185',
      actionUrl: 'tel:+2348063857185',
    ),
    _HelpContactEntry(
      label: 'HOF Pastoral Care Help-Line 4',
      numberOrEmail: '+234 703 255 4152',
      actionUrl: 'tel:+2347032554152',
    ),
    _HelpContactEntry(
      label: 'Peter Alabi Ministries Office Email',
      numberOrEmail: 'admin@peterayoalabi.org',
      actionUrl: ExternalLinks.ministryEmail,
      isEmail: true,
    ),
    _HelpContactEntry(
      label: 'HOF Marriage Board & Counselling',
      numberOrEmail: 'marriageboard@hofng.org',
      actionUrl: ExternalLinks.marriageBoardEmail,
      isEmail: true,
    ),
  ];

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const HelpLinesSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final maxHeight = MediaQuery.of(context).size.height * 0.85;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.sheetTop,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppSpacing.s8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: AppRadii.borderFull,
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s20,
                  AppSpacing.s12,
                  AppSpacing.s20,
                  AppSpacing.s8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pastoral Help-Lines & Office',
                      style: AppTypography.titleMedium(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      'Rev. Peter Ayo-Alabi & Pastor Funlola Alabi • Faith Factory 2, LTV 8 Compound, Ikeja',
                      style: AppTypography.bodyMedium(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    for (int i = 0; i < _entries.length; i++) ...[
                      if (i > 0) const SizedBox(height: AppSpacing.s8),
                      _HelpLineRow(
                        entry: _entries[i],
                        colors: colors,
                        onTap: () {
                          final entry = _entries[i];
                          if (entry.isEmail) {
                            ExternalLinkSheet.show(
                              context,
                              url: entry.actionUrl,
                              destinationName: entry.label,
                            );
                          } else {
                            PhoneDialer.call(context, entry.actionUrl);
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s20,
                AppSpacing.s8,
                AppSpacing.s20,
                AppSpacing.s16,
              ),
              child: SizedBox(
                width: double.infinity,
                height: AppSpacing.minTouchTarget,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.brand,
                    foregroundColor: AppColors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.borderBtn,
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Done',
                    style: AppTypography.labelLarge(color: AppColors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HelpLineRow extends StatelessWidget {
  final _HelpContactEntry entry;
  final HOFColors colors;
  final VoidCallback onTap;

  const _HelpLineRow({
    required this.entry,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colors.surfaceAlt,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderMd,
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s12,
            vertical: AppSpacing.s12,
          ),
          child: Row(
            children: [
              Icon(
                entry.isEmail ? LucideIcons.mail : LucideIcons.phoneCall,
                size: 18,
                color: colors.brand,
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.numberOrEmail,
                      style: AppTypography.titleSmall(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.label,
                      style: AppTypography.caption(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Text(
                entry.isEmail ? 'Email' : 'Call',
                style: AppTypography.labelLarge(color: colors.brand),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
