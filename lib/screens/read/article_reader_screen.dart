import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/external_links.dart';
import '../../core/models/post.dart';
import '../../core/services/share/app_share.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/linkable_text.dart';
import '../../widgets/dialogs/external_link_sheet.dart';
import '../../widgets/read/text_size_sheet.dart';

enum ArticleBlockType {
  heading1,
  heading2,
  heading3,
  heading4,
  paragraph,
  blockquote,
  bulletItem,
}

class ArticleBlock {
  final ArticleBlockType type;
  final String text;

  const ArticleBlock(this.type, this.text);
}

class ArticleReaderScreen extends StatefulWidget {
  final Post post;
  final LocalStorage? storage;

  const ArticleReaderScreen({
    super.key,
    required this.post,
    this.storage,
  });

  @override
  State<ArticleReaderScreen> createState() => _ArticleReaderScreenState();
}

class _ArticleReaderScreenState extends State<ArticleReaderScreen> {
  late double _textScale;

  @override
  void initState() {
    super.initState();
    _textScale = widget.storage?.getArticleTextScale() ?? 1.0;
  }

  void _shareArticle(BuildContext context) {
    AppShare.shareArticle(context, widget.post);
  }

  void _openInBrowser() {
    final url = widget.post.slug.isNotEmpty
        ? 'https://hofng.org/${widget.post.slug}/'
        : ExternalLinks.blog;
    ExternalLinkSheet.show(
      context,
      url: url,
      destinationName: 'Heritage of Faith Blog',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final dateFormatted = DateFormat('MMMM d, yyyy').format(widget.post.date);

    final blocks = _parseHtmlToBlocks(widget.post.contentHtml.isNotEmpty
        ? widget.post.contentHtml
        : widget.post.excerpt);

    // Primary category name
    final primaryCategory = widget.post.categories.isNotEmpty
        ? widget.post.categories.first
        : 'CHURCH BLOG';

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(LucideIcons.arrowLeft, color: colors.textPrimary),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: Icon(LucideIcons.type, color: colors.textPrimary),
            tooltip: 'Text Size',
            onPressed: () {
              TextSizeSheet.show(
                context,
                currentScale: _textScale,
                storage: widget.storage,
                onScaleChanged: (scale) => setState(() => _textScale = scale),
              );
            },
          ),
          Builder(
            builder: (btnCtx) => IconButton(
              icon: Icon(LucideIcons.share2, color: colors.textPrimary),
              tooltip: 'Share',
              onPressed: () => _shareArticle(btnCtx),
            ),
          ),
          IconButton(
            icon: Icon(LucideIcons.externalLink, color: colors.brand),
            tooltip: 'Read on Website',
            onPressed: _openInBrowser,
          ),
        ],
      ),
      body: SelectionArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpacing.s48),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Article Header matching the website
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s20,
                AppSpacing.s12,
                AppSpacing.s20,
                AppSpacing.s16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category Tag Pill matching website
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.surfaceAlt,
                      borderRadius: AppRadii.borderSm,
                      border: Border.all(color: colors.border.withValues(alpha: 0.6)),
                    ),
                    child: Text(
                      primaryCategory.toUpperCase(),
                      style: AppTypography.caption(
                        color: colors.textSecondary,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),

                  // Headline matching website font size, weight and tight tracking
                  Text(
                    widget.post.title,
                    style: TextStyle(
                      fontFamily: 'Source Sans 3',
                      fontSize: 26 * _textScale,
                      height: 1.25,
                      letterSpacing: -0.4,
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),

                  // Author & Date row matching website
                  Row(
                    children: [
                      Text(
                        widget.post.author,
                        style: AppTypography.bodyMedium(
                          color: colors.textSecondary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '  •  ',
                        style: AppTypography.bodyMedium(color: colors.textMuted),
                      ),
                      Text(
                        dateFormatted,
                        style: AppTypography.bodyMedium(color: colors.textSecondary),
                      ),
                      const Spacer(),
                      Text(
                        '${widget.post.readingTimeMinutes} min read',
                        style: AppTypography.caption(color: colors.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Featured Image (if available)
            if (widget.post.featuredImageUrl.isNotEmpty) ...[
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.network(
                  widget.post.featuredImageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              const SizedBox(height: AppSpacing.s20),
            ],

            // Article Body Elements (Headings with custom weight & size, clean paragraphs)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: blocks.map((block) => _buildBlockWidget(block, colors)).toList(),
              ),
            ),

            const SizedBox(height: AppSpacing.s24),

            // Editorial Sign-off Footer
            Padding(
              padding: AppSpacing.screenPadding,
              child: Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: AppRadii.borderMd,
                  border: Border.all(color: colors.border),
                ),
                padding: const EdgeInsets.all(AppSpacing.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HERITAGE OF FAITH CHURCH BLOG',
                      style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Published by the teaching ministry of Heritage of Faith Church to equip and build believers in Christ.',
                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Builder(
                      builder: (btnCtx) => ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.brand,
                          foregroundColor: AppColors.white,
                          minimumSize: const Size(double.infinity, 44),
                          shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
                        ),
                        icon: const Icon(LucideIcons.share2, size: 16, color: AppColors.white),
                        label: Text('Share this Article', style: AppTypography.labelMedium(color: AppColors.white)),
                        onPressed: () => _shareArticle(btnCtx),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildBlockWidget(ArticleBlock block, HOFColors colors) {
    switch (block.type) {
      case ArticleBlockType.heading1:
      case ArticleBlockType.heading2:
        return Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 10),
          child: Text(
            block.text,
            style: TextStyle(
              fontFamily: 'Source Sans 3',
              fontSize: 22 * _textScale,
              height: 1.3,
              letterSpacing: -0.3,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
            ),
          ),
        );

      case ArticleBlockType.heading3:
        return Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text(
            block.text,
            style: TextStyle(
              fontFamily: 'Source Sans 3',
              fontSize: 19 * _textScale,
              height: 1.35,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        );

      case ArticleBlockType.heading4:
        return Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 6),
          child: Text(
            block.text,
            style: TextStyle(
              fontFamily: 'Source Sans 3',
              fontSize: 17 * _textScale,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        );

      case ArticleBlockType.blockquote:
        return Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 18),
          child: Container(
            decoration: BoxDecoration(
              color: colors.surfaceAlt,
              borderRadius: AppRadii.borderSm,
              border: Border(
                left: BorderSide(color: colors.brand, width: 4),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Text(
              block.text,
              style: AppTypography.bodyScripture(color: colors.textPrimary).copyWith(
                fontSize: 16.5 * _textScale,
                fontStyle: FontStyle.italic,
                height: 1.55,
              ),
            ),
          ),
        );

      case ArticleBlockType.bulletItem:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: colors.brand,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  block.text,
                  style: TextStyle(
                    fontFamily: 'Source Sans 3',
                    fontSize: 16.5 * _textScale,
                    height: 1.6,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        );

      case ArticleBlockType.paragraph:
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: LinkableText(
            text: block.text,
            selectable: false,
            style: TextStyle(
              fontFamily: 'Source Sans 3',
              fontSize: 16.5 * _textScale,
              height: 1.65,
              color: colors.textPrimary.withValues(alpha: 0.95),
            ),
          ),
        );
    }
  }

  List<ArticleBlock> _parseHtmlToBlocks(String rawHtml) {
    if (rawHtml.isEmpty) return [];

    final blocks = <ArticleBlock>[];

    // Regular expression matching HTML tags: h1-h4, p, blockquote, li
    final tagRegex = RegExp(
      r'<(h[1-4]|p|blockquote|li)[^>]*>(.*?)</\1>',
      caseSensitive: false,
      dotAll: true,
    );

    final matches = tagRegex.allMatches(rawHtml);

    if (matches.isNotEmpty) {
      for (final match in matches) {
        final tag = match.group(1)?.toLowerCase() ?? 'p';
        final inner = match.group(2) ?? '';
        final cleanText = _cleanHtmlText(inner);

        if (cleanText.isEmpty) continue;

        switch (tag) {
          case 'h1':
            blocks.add(ArticleBlock(ArticleBlockType.heading1, cleanText));
            break;
          case 'h2':
            blocks.add(ArticleBlock(ArticleBlockType.heading2, cleanText));
            break;
          case 'h3':
            blocks.add(ArticleBlock(ArticleBlockType.heading3, cleanText));
            break;
          case 'h4':
            blocks.add(ArticleBlock(ArticleBlockType.heading4, cleanText));
            break;
          case 'blockquote':
            blocks.add(ArticleBlock(ArticleBlockType.blockquote, cleanText));
            break;
          case 'li':
            blocks.add(ArticleBlock(ArticleBlockType.bulletItem, cleanText));
            break;
          default:
            blocks.add(ArticleBlock(ArticleBlockType.paragraph, cleanText));
            break;
        }
      }
    } else {
      // Fallback: split by newlines if no HTML tags found
      final clean = _cleanHtmlText(rawHtml);
      final paras = clean.split('\n\n').map((p) => p.trim()).where((p) => p.isNotEmpty);
      for (final p in paras) {
        blocks.add(ArticleBlock(ArticleBlockType.paragraph, p));
      }
    }

    return blocks;
  }

  static String _cleanHtmlText(String html) {
    return html
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#8217;', "'")
        .replaceAll('&#8216;', "'")
        .replaceAll('&#8220;', '"')
        .replaceAll('&#8221;', '"')
        .replaceAll('&#038;', '&')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
