import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/announcement.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Spotlight announcement carousel card rendered on the Home screen.
class HomeAnnouncementCard extends StatelessWidget {
  final List<Announcement> items;
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final ValueChanged<Announcement> onAction;
  final ValueChanged<String> onDismiss;

  const HomeAnnouncementCard({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onIndexChanged,
    required this.onAction,
    required this.onDismiss,
  });

  IconData _iconData(AnnouncementIcon icon) {
    switch (icon) {
      case AnnouncementIcon.radio:
        return LucideIcons.radio;
      case AnnouncementIcon.headphones:
        return LucideIcons.headphones;
      case AnnouncementIcon.video:
        return LucideIcons.video;
      case AnnouncementIcon.book:
        return LucideIcons.bookOpen;
      case AnnouncementIcon.heart:
        return LucideIcons.heartHandshake;
      case AnnouncementIcon.mapPin:
        return LucideIcons.mapPin;
      case AnnouncementIcon.megaphone:
        return LucideIcons.megaphone;
      case AnnouncementIcon.calendar:
        return LucideIcons.calendar;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final safeIndex = currentIndex.clamp(0, items.length - 1);
    final ann = items[safeIndex];
    final hasMultiple = items.length > 1;
    final hasAction = ann.actionLabel != null &&
        ann.actionType != AnnouncementActionType.none;

    final Color bgColor;
    final Color borderColor;
    final Color iconTileBg;
    final Color accentColor;
    switch (ann.tone) {
      case AnnouncementTone.warm:
        bgColor = colors.surfaceAlt;
        borderColor = colors.accentText.withValues(alpha: 0.28);
        iconTileBg = colors.surface;
        accentColor = colors.accentText;
        break;
      case AnnouncementTone.neutral:
        bgColor = colors.surface;
        borderColor = colors.border;
        iconTileBg = colors.brandTint;
        accentColor = colors.brand;
        break;
      case AnnouncementTone.brand:
        bgColor = colors.brandTint;
        borderColor = colors.brand.withValues(alpha: 0.3);
        iconTileBg = colors.surface;
        accentColor = colors.brand;
        break;
    }

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: borderColor, width: 1),
      ),
      padding: const EdgeInsets.all(AppSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconTileBg,
                  borderRadius: AppRadii.borderSm,
                ),
                child: Icon(
                  _iconData(ann.icon),
                  color: accentColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (ann.eyebrow != null && ann.eyebrow!.isNotEmpty) ...[
                      Text(
                        ann.eyebrow!,
                        style: AppTypography.caption(
                          color: accentColor,
                          weight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      ann.title,
                      style: AppTypography.titleSmall(color: colors.textPrimary),
                    ),
                    if (ann.scriptureRef != null &&
                        ann.scriptureRef!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        ann.scriptureRef!,
                        style: AppTypography.caption(
                          color: accentColor,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      ann.body,
                      style: AppTypography.bodyMedium(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (ann.dismissible)
                IconButton(
                  tooltip: 'Dismiss notice',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    LucideIcons.x,
                    size: 18,
                    color: colors.textMuted,
                  ),
                  onPressed: () => onDismiss(ann.id),
                ),
            ],
          ),
          if (hasAction || hasMultiple) ...[
            const SizedBox(height: AppSpacing.s8),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (hasAction)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(48, 48),
                        alignment: Alignment.centerLeft,
                      ),
                      onPressed: () => onAction(ann),
                      icon: Icon(
                        ann.actionType == AnnouncementActionType.externalUrl
                            ? LucideIcons.externalLink
                            : LucideIcons.arrowRight,
                        size: 14,
                        color: accentColor,
                      ),
                      label: Text(
                        ann.actionLabel!,
                        style: AppTypography.labelMedium(color: accentColor),
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Builder(
                        builder: (btnCtx) => IconButton(
                          tooltip: 'Share notice',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            LucideIcons.share2,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                          onPressed: () =>
                              AppShare.shareAnnouncement(btnCtx, ann),
                        ),
                      ),
                      if (hasMultiple) ...[
                        IconButton(
                          tooltip: 'Previous notice',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            LucideIcons.chevronLeft,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                          onPressed: () => onIndexChanged(
                            (safeIndex - 1 + items.length) % items.length,
                          ),
                        ),
                        Text(
                          '${safeIndex + 1} / ${items.length}',
                          style: AppTypography.caption(
                            color: colors.textSecondary,
                            weight: FontWeight.w600,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next notice',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            LucideIcons.chevronRight,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                          onPressed: () => onIndexChanged(
                            (safeIndex + 1) % items.length,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
