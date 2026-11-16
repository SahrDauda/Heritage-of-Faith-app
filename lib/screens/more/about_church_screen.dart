import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/external_links.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/hof_logo.dart';
import '../../widgets/dialogs/external_link_sheet.dart';

class AboutChurchScreen extends StatelessWidget {
  const AboutChurchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'About HOF Church',
          style: AppTypography.titleMedium(color: colors.textPrimary),
        ),
        actions: [
          Builder(
            builder: (btnCtx) => IconButton(
              icon: Icon(LucideIcons.share2, color: colors.textPrimary),
              tooltip: 'Share Heritage of Faith Church',
              onPressed: () => AppShare.shareChurch(btnCtx),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: AppSpacing.screenPaddingAll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Church Header Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s24),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderLg,
                border: Border.all(color: colors.border),
              ),
              child: Column(
                children: [
                  HofLogo(
                    height: 52,
                    fallbackBuilder: (_) => Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: colors.brandTint,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(LucideIcons.church, color: colors.brand, size: 28),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Text(
                    'Heritage of Faith Church',
                    textAlign: TextAlign.center,
                    style: AppTypography.titleLarge(color: colors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Raising Stronger Believers, Families, Local Churches',
                    textAlign: TextAlign.center,
                    style: AppTypography.scriptMoment(color: colors.brand),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s24),

            // Vision & Mandate
            Text(
              'OUR VISION & MANDATE',
              style: AppTypography.labelSmall(color: colors.textMuted, weight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.s8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border),
              ),
              child: Text(
                'Heritage of Faith Church is a Christ-centered, Word-rooted global family devoted to teaching the unqualified grace of God, unveiling the reality of spiritual sonship, and raising grounded believers who manifest the authority and nature of Christ in every sphere of life.',
                style: AppTypography.bodyEditorial(color: colors.textPrimary),
              ),
            ),
            const SizedBox(height: AppSpacing.s24),

            // Senior Leadership
            Text(
              'SENIOR LEADERSHIP',
              style: AppTypography.labelSmall(color: colors.textMuted, weight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.s8),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Authentic Portrait of Rev. Peter Ayo-Alabi & Pastor Funlola Alabi
                  AspectRatio(
                    aspectRatio: 16 / 11,
                    child: Image.asset(
                      'assets/images/rev_and_pastor_funlola.jpg',
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      errorBuilder: (_, _, _) => Container(
                        color: colors.brandTint,
                        child: Center(
                          child: Icon(LucideIcons.users, color: colors.brand, size: 48),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.s16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rev. Peter Ayo-Alabi & Pastor Funlola Alabi',
                          style: AppTypography.titleMedium(color: colors.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Senior Pastors & Founders',
                          style: AppTypography.caption(color: colors.brand, weight: FontWeight.w700),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        Text(
                          'Reverend Peter Ayo-Alabi is an apostle of the grace of God and a teacher of biblical truth with an apostolic mandate to establish churches and raise solid believers. Together with Pastor Funlola Alabi, they oversee Heritage of Faith Church across multiple centres and international assemblies.',
                          style: AppTypography.bodyMedium(color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s24),

            // Statement of Faith
            Text(
              'STATEMENT OF FAITH',
              style: AppTypography.labelSmall(color: colors.textMuted, weight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.s8),
            _buildFaithPoint(
              context,
              colors,
              title: 'The Inerrant Word of God',
              desc: 'We believe the Holy Bible is the inspired, infallible, and preserved Word of God — our ultimate standard for faith, life, and doctrine.',
            ),
            _buildFaithPoint(
              context,
              colors,
              title: 'The Eternal Trinity',
              desc: 'We believe in one God eternally existent in three co-equal persons: the Father, the Son, and the Holy Spirit.',
            ),
            _buildFaithPoint(
              context,
              colors,
              title: 'Salvation by Grace through Faith',
              desc: 'Salvation is the free gift of God to humanity, received entirely by faith in the finished sacrifice and resurrection of Jesus Christ, not by works.',
            ),
            _buildFaithPoint(
              context,
              colors,
              title: 'The Work of the Holy Spirit',
              desc: 'We believe in the baptism and ongoing power of the Holy Spirit, enabling believers to live victoriously, pray with supernatural utterance, and minister with spiritual gifts.',
            ),
            const SizedBox(height: AppSpacing.s24),

            // Official Channels & Contact
            Text(
              'OFFICIAL CHANNELS',
              style: AppTypography.labelSmall(color: colors.textMuted, weight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.s8),
            _buildLinkTile(
              context,
              colors,
              icon: LucideIcons.globe,
              title: 'Official Website',
              subtitle: 'hofng.org',
              url: 'https://hofng.org',
            ),
            _buildLinkTile(
              context,
              colors,
              icon: LucideIcons.bookOpen,
              title: 'Rev. Peter Alabi Bookstore',
              subtitle: 'peterayoalabi.org',
              url: ExternalLinks.bookstore,
            ),
            _buildLinkTile(
              context,
              colors,
              icon: LucideIcons.tv,
              title: 'YouTube Broadcasts',
              subtitle: '@HoFChurchGlobal',
              url: ExternalLinks.youtube,
            ),
            _buildLinkTile(
              context,
              colors,
              icon: LucideIcons.send,
              title: 'Telegram Audio Archive',
              subtitle: '@hofchurchng',
              url: ExternalLinks.telegram,
            ),
            const SizedBox(height: AppSpacing.s32),
          ],
        ),
      ),
    );
  }

  Widget _buildFaithPoint(
    BuildContext context,
    HOFColors colors, {
    required String title,
    required String desc,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.s8),
      padding: const EdgeInsets.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: colors.brand,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Text(
                title,
                style: AppTypography.titleSmall(color: colors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Text(
              desc,
              style: AppTypography.caption(color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkTile(
    BuildContext context,
    HOFColors colors, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String url,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.s8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border),
      ),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: colors.surfaceAlt,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: colors.brand, size: 20),
        ),
        title: Text(title, style: AppTypography.titleSmall(color: colors.textPrimary)),
        subtitle: Text(subtitle, style: AppTypography.caption(color: colors.textMuted)),
        trailing: Icon(LucideIcons.externalLink, size: 16, color: colors.textMuted),
        onTap: () {
          ExternalLinkSheet.show(
            context,
            url: url,
            destinationName: title,
          );
        },
      ),
    );
  }
}
