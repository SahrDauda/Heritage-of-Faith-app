import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../dialogs/external_link_sheet.dart';

/// Renders text with clickable URLs that open [ExternalLinkSheet].
/// Also supports text selection and copying.
class LinkableText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextStyle? linkStyle;
  final TextAlign textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool selectable;

  const LinkableText({
    super.key,
    required this.text,
    this.style,
    this.linkStyle,
    this.textAlign = TextAlign.start,
    this.maxLines,
    this.overflow,
    this.selectable = true,
  });

  static final RegExp _urlRegex = RegExp(
    r'(https?:\/\/[^\s<>()]+|www\.[^\s<>()]+)',
    caseSensitive: false,
  );

  List<InlineSpan> _buildSpans(BuildContext context, TextStyle defaultStyle, TextStyle activeLinkStyle) {
    final spans = <InlineSpan>[];
    final matches = _urlRegex.allMatches(text);

    int lastIndex = 0;
    for (final match in matches) {
      if (match.start > lastIndex) {
        spans.add(TextSpan(
          text: text.substring(lastIndex, match.start),
          style: defaultStyle,
        ));
      }

      final rawUrl = match.group(0)!;
      final fullUrl = rawUrl.startsWith('http') ? rawUrl : 'https://$rawUrl';

      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: GestureDetector(
            onTap: () {
              ExternalLinkSheet.show(
                context,
                url: fullUrl,
                destinationName: 'Link: $rawUrl',
              );
            },
            child: Text(
              rawUrl,
              style: activeLinkStyle,
            ),
          ),
        ),
      );

      lastIndex = match.end;
    }

    if (lastIndex < text.length) {
      spans.add(TextSpan(
        text: text.substring(lastIndex),
        style: defaultStyle,
      ));
    }

    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final defaultStyle = style ?? TextStyle(
      fontSize: 15,
      height: 1.55,
      color: colors.textSecondary,
    );

    final activeLinkStyle = linkStyle ?? defaultStyle.copyWith(
      color: colors.brand,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationColor: colors.brand.withValues(alpha: 0.5),
    );

    if (text.isEmpty) {
      return const SizedBox.shrink();
    }

    final spans = _buildSpans(context, defaultStyle, activeLinkStyle);

    final richText = Text.rich(
      TextSpan(children: spans),
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow ?? TextOverflow.clip,
    );

    if (selectable) {
      return SelectionArea(child: richText);
    }

    return richText;
  }
}

