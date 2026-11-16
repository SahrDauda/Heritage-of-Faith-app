import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/book.dart';
import '../../core/services/share/app_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/linkable_text.dart';
import '../../widgets/dialogs/external_link_sheet.dart';

class BookDetailScreen extends StatelessWidget {
  final Book book;

  const BookDetailScreen({
    super.key,
    required this.book,
  });

  void _openStore(BuildContext context) {
    ExternalLinkSheet.show(
      context,
      url: book.storeUrl.isNotEmpty ? book.storeUrl : 'https://peterayoalabi.org',
      destinationName: 'Pastor Peter Ayo-Alabi Bookstore',
    );
  }

  void _shareBook(BuildContext context) {
    AppShare.shareBook(context, book);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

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
          Builder(
            builder: (btnCtx) => IconButton(
              icon: Icon(LucideIcons.share2, color: colors.textPrimary),
              tooltip: 'Share',
              onPressed: () => _shareBook(btnCtx),
            ),
          ),
          IconButton(
            icon: Icon(LucideIcons.externalLink, color: colors.brand),
            tooltip: 'Open Bookstore',
            onPressed: () => _openStore(context),
          ),
        ],
      ),
      body: SelectionArea(
        child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: AppSpacing.s48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Center Book Cover Banner (2:3 aspect ratio)
            Container(
              width: double.infinity,
              color: colors.surfaceAlt,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s32),
              child: Center(
                child: Container(
                  width: 170,
                  height: 255,
                  decoration: BoxDecoration(
                    color: colors.brandTint,
                    borderRadius: AppRadii.borderMd,
                    border: Border.all(color: colors.border, width: 1),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: book.coverUrl.isNotEmpty
                      ? Image.network(
                          book.coverUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _buildTypographicCover(colors),
                        )
                      : _buildTypographicCover(colors),
                ),
              ),
            ),

            // Book Details
            Padding(
              padding: AppSpacing.screenPaddingAll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    style: AppTypography.titleLarge(color: colors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    book.author,
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.s12),

                  // Store Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.brandTint,
                      borderRadius: AppRadii.borderSm,
                    ),
                    child: Text(
                      book.priceNote,
                      style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s20),

                  // Primary Action Buttons
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                      ),
                      icon: const Icon(LucideIcons.shoppingBag, size: 18, color: AppColors.white),
                      label: Text('Get on Official Store', style: AppTypography.labelLarge(color: AppColors.white)),
                      onPressed: () => _openStore(context),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s24),

                  // Synopsis
                  Text(
                    'ABOUT THIS BOOK',
                    style: AppTypography.labelSmall(color: colors.brand),
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  LinkableText(
                    text: book.description.isNotEmpty
                        ? book.description
                        : 'A foundational resource written to anchor the believer in apostolic sound doctrine, spiritual growth, and the vital ministry of the Spirit.',
                    selectable: false,
                    style: AppTypography.bodyLarge(color: colors.textPrimary),
                  ),
                  const SizedBox(height: AppSpacing.s24),

                  // Publisher / Author Note
                  Container(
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
                          'ABOUT THE AUTHOR',
                          style: AppTypography.labelSmall(color: colors.brand),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Pastor Peter Ayo-Alabi is an apostle of the Lord Jesus Christ and the set-man of Heritage of Faith Church. His teachings emphasize the reality of the believer\'s identity, the authority of the Word, and the manifest power of the Holy Spirit.',
                          style: AppTypography.bodyMedium(color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildTypographicCover(HOFColors colors) {
    return Container(
      color: colors.brandDark,
      padding: const EdgeInsets.all(AppSpacing.s16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'HOF BOOKS',
            style: AppTypography.caption(color: colors.brandTint, weight: FontWeight.w700),
          ),
          Text(
            book.title,
            textAlign: TextAlign.center,
            style: AppTypography.titleSmall(color: AppColors.white, weight: FontWeight.w700),
          ),
          Text(
            book.author,
            textAlign: TextAlign.center,
            style: AppTypography.caption(color: colors.brandTint),
          ),
        ],
      ),
    );
  }
}
