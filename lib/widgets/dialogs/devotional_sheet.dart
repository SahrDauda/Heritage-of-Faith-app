import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/constants/external_links.dart';
import '../../core/models/announcement.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import 'external_link_sheet.dart';

/// In-app reader sheet for daily devotionals shared via Telegram or remote feed.
class DevotionalSheet extends StatelessWidget {
  final Announcement devotional;

  const DevotionalSheet({super.key, required this.devotional});

  static Future<void> show(BuildContext context, Announcement devotional) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DevotionalSheet(devotional: devotional),
    );
  }

  List<String> _paragraphs(String raw) {
    return raw
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
  }

  String _sharePayload() {
    final buf = StringBuffer()..writeln(devotional.title);
    if (devotional.scriptureRef != null &&
        devotional.scriptureRef!.isNotEmpty) {
      buf.writeln(devotional.scriptureRef);
    }
    if (devotional.scriptureText != null &&
        devotional.scriptureText!.isNotEmpty) {
      buf.writeln(devotional.scriptureText);
    }
    buf
      ..writeln()
      ..writeln((devotional.fullText ?? devotional.body).trim());
    if (devotional.prayer != null && devotional.prayer!.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('PRAYER')
        ..writeln(devotional.prayer!.trim());
    }
    buf
      ..writeln()
      ..write(devotional.sourceUrl ?? devotional.actionUrl ?? ExternalLinks.telegram);
    return buf.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final bodyText =
        (devotional.fullText != null && devotional.fullText!.trim().isNotEmpty)
            ? devotional.fullText!.trim()
            : devotional.body.trim();
    final paragraphs = _paragraphs(bodyText);
    final telegramUrl =
        devotional.sourceUrl ?? devotional.actionUrl ?? ExternalLinks.telegram;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadii.sheetTop,
          border: Border(top: BorderSide(color: colors.border, width: 1)),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s20,
          AppSpacing.s12,
          AppSpacing.s20,
          AppSpacing.s24,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: AppRadii.borderFull,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      (devotional.eyebrow ?? 'DAILY DEVOTIONAL').toUpperCase(),
                      style: AppTypography.labelSmall(color: colors.brand),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Share devotional',
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: Icon(
                      LucideIcons.share2,
                      size: 20,
                      color: colors.textSecondary,
                    ),
                    onPressed: () => Share.share(_sharePayload()),
                  ),
                  IconButton(
                    tooltip: 'Close devotional',
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: Icon(
                      LucideIcons.x,
                      size: 20,
                      color: colors.textSecondary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s4),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        devotional.title,
                        style: AppTypography.bodyEditorial(
                          color: colors.textPrimary,
                          fontSize: 22,
                          weight: FontWeight.w700,
                        ).copyWith(height: 1.3),
                      ),
                      if (devotional.scriptureRef != null ||
                          devotional.scriptureText != null) ...[
                        const SizedBox(height: AppSpacing.s16),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.s16),
                          decoration: BoxDecoration(
                            color: colors.surfaceAlt,
                            borderRadius: AppRadii.borderMd,
                            border: Border.all(color: colors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (devotional.scriptureRef != null)
                                Text(
                                  devotional.scriptureRef!,
                                  style: AppTypography.labelSmall(
                                    color: colors.brand,
                                  ),
                                ),
                              if (devotional.scriptureRef != null &&
                                  devotional.scriptureText != null)
                                const SizedBox(height: 6),
                              if (devotional.scriptureText != null)
                                Text(
                                  devotional.scriptureText!,
                                  style: AppTypography.bodyScripture(
                                    color: colors.textPrimary,
                                    fontSize: 16,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      if (devotional.imageUrl != null &&
                          devotional.imageUrl!.trim().isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.s16),
                        ClipRRect(
                          borderRadius: AppRadii.borderMd,
                          child: Container(
                            decoration: BoxDecoration(
                              color: colors.surfaceAlt,
                              border: Border.all(color: colors.border),
                              borderRadius: AppRadii.borderMd,
                            ),
                            child: InteractiveViewer(
                              minScale: 1.0,
                              maxScale: 3.0,
                              child: Image.network(
                                devotional.imageUrl!,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => const SizedBox.shrink(),
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (paragraphs.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.s16),
                        for (int i = 0; i < paragraphs.length; i++) ...[
                          SelectableText(
                            paragraphs[i],
                            style: AppTypography.bodyEditorial(
                              color: colors.textPrimary,
                              fontSize: 16,
                            ),
                          ),
                          if (i < paragraphs.length - 1)
                            const SizedBox(height: AppSpacing.s12),
                        ],
                      ],
                      if (devotional.prayer != null &&
                          devotional.prayer!.trim().isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.s20),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.s16),
                          decoration: BoxDecoration(
                            color: colors.brandTint,
                            borderRadius: AppRadii.borderMd,
                            border: Border.all(
                              color: colors.brand.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PRAYER',
                                style: AppTypography.labelSmall(
                                  color: colors.brand,
                                ),
                              ),
                              const SizedBox(height: 6),
                              SelectableText(
                                devotional.prayer!.trim(),
                                style: AppTypography.bodyEditorial(
                                  color: colors.textPrimary,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (devotional.footerNote != null &&
                          devotional.footerNote!.trim().isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.s16),
                        Text(
                          devotional.footerNote!.trim(),
                          style: AppTypography.caption(
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  side: BorderSide(color: colors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadii.borderBtn,
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  ExternalLinkSheet.show(
                    context,
                    url: telegramUrl,
                    destinationName: 'Heritage of Faith Telegram',
                  );
                },
                icon: Icon(LucideIcons.externalLink, size: 16, color: colors.brand),
                label: Text(
                  'Open in Telegram',
                  style: AppTypography.labelMedium(color: colors.brand),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
