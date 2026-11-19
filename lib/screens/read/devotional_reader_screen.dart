import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/models/announcement.dart';
import '../../core/models/devotional.dart';
import '../../core/services/repositories/announcements_repository.dart';
import '../../core/services/repositories/devotionals_repository.dart';
import '../../core/services/share/app_share.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/devotionals/devotional_flyer_view.dart';
import '../../widgets/dialogs/external_link_sheet.dart';
import '../../widgets/read/text_size_sheet.dart';
import 'daily_devotionals_screen.dart';

/// Full-screen reader for Heritage of Faith daily devotionals using the
/// Regular Daily Word or 40 DOT Telegram flyer visual templates.
class DevotionalReaderScreen extends StatefulWidget {
  final Devotional devotional;
  final List<Devotional>? archive;
  final DevotionalsRepository? devotionalsRepository;
  final AnnouncementsRepository? announcementsRepository;
  final LocalStorage? storage;
  final bool openedFromArchive;

  const DevotionalReaderScreen({
    super.key,
    required this.devotional,
    this.archive,
    this.devotionalsRepository,
    this.announcementsRepository,
    this.storage,
    this.openedFromArchive = false,
  });

  /// Convenience helper to open an [Announcement] devotional full screen.
  static Future<void> openAnnouncement(
    BuildContext context,
    Announcement announcement, {
    AnnouncementsRepository? announcementsRepository,
    DevotionalsRepository? devotionalsRepository,
    LocalStorage? storage,
  }) {
    final devotional = Devotional.fromAnnouncement(announcement);
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DevotionalReaderScreen(
          devotional: devotional,
          announcementsRepository: announcementsRepository,
          devotionalsRepository: devotionalsRepository ??
              DevotionalsRepository(
                announcementsRepository: announcementsRepository,
              ),
          storage: storage,
        ),
      ),
    );
  }

  @override
  State<DevotionalReaderScreen> createState() => _DevotionalReaderScreenState();
}

class _DevotionalReaderScreenState extends State<DevotionalReaderScreen> {
  late List<Devotional> _archive;
  late int _currentIndex;
  late double _textScale;
  bool? _paperModeOverride;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final initialArchive = widget.archive;
    if (initialArchive != null && initialArchive.isNotEmpty) {
      _archive = List<Devotional>.from(initialArchive);
      final idx = _archive.indexWhere((d) => d.id == widget.devotional.id);
      _currentIndex = idx >= 0 ? idx : 0;
    } else {
      _archive = [widget.devotional];
      _currentIndex = 0;
      _hydrateArchive();
    }
    _textScale = widget.storage?.getArticleTextScale() ?? 1.0;
    _paperModeOverride = widget.storage?.getDevotionalPaperMode();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _hydrateArchive() async {
    final repo = widget.devotionalsRepository ??
        DevotionalsRepository(
          announcementsRepository: widget.announcementsRepository,
        );
    try {
      final loaded = await repo.getArchiveIncluding(widget.devotional);
      if (!mounted || loaded.isEmpty) return;
      final activeId = _activeDevotional.id;
      final idx = loaded.indexWhere((d) => d.id == activeId);
      setState(() {
        _archive = loaded;
        _currentIndex = idx >= 0 ? idx : 0;
      });
    } catch (_) {
      // Keep standalone devotional open cleanly if archive hydration fails.
    }
  }

  Devotional get _activeDevotional => _archive[_currentIndex];

  bool _effectivePaperMode(BuildContext context) {
    if (_paperModeOverride != null) return _paperModeOverride!;
    return Theme.of(context).brightness == Brightness.light;
  }

  void _togglePaperMode(BuildContext context) {
    final next = !_effectivePaperMode(context);
    setState(() => _paperModeOverride = next);
    widget.storage?.setDevotionalPaperMode(next);
  }

  void _selectIndex(int nextIndex) {
    if (nextIndex < 0 || nextIndex >= _archive.length) return;
    setState(() => _currentIndex = nextIndex);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final devotional = _activeDevotional;
    final isPaperMode = _effectivePaperMode(context);
    final hasNewer = _currentIndex > 0;
    final hasOlder = _currentIndex < _archive.length - 1;

    return Scaffold(
      backgroundColor: isPaperMode
          ? (devotional.isFortyDot
              ? AppColors.devotionalFortyDotPaper
              : AppColors.devotionalRegularPaper)
          : colors.surface,
      appBar: AppBar(
        backgroundColor: colors.surface,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Close devotional',
          icon: Icon(LucideIcons.arrowLeft, color: colors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          devotional.eyebrowLabel,
          style: AppTypography.labelSmall(color: colors.brand)
              .copyWith(fontWeight: FontWeight.w700),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (!widget.openedFromArchive)
            IconButton(
              tooltip: 'All Devotionals',
              icon: Icon(LucideIcons.calendarDays, color: colors.textPrimary),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DailyDevotionalsScreen(
                      devotionalsRepository: widget.devotionalsRepository ??
                          DevotionalsRepository(
                            announcementsRepository:
                                widget.announcementsRepository,
                          ),
                      storage: widget.storage,
                    ),
                  ),
                );
              },
            ),
          IconButton(
            tooltip:
                isPaperMode ? 'Switch to Night reading' : 'Switch to Flyer paper',
            icon: Icon(
              isPaperMode ? LucideIcons.moon : LucideIcons.sun,
              color: colors.textPrimary,
            ),
            onPressed: () => _togglePaperMode(context),
          ),
          IconButton(
            tooltip: 'Text Size',
            icon: Icon(LucideIcons.type, color: colors.textPrimary),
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
              tooltip: 'Share devotional',
              icon: Icon(LucideIcons.share2, color: colors.textPrimary),
              onPressed: () => AppShare.shareDevotional(
                btnCtx,
                devotional.toAnnouncement(),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              child: DevotionalFlyerView(
                devotional: devotional,
                isPaperMode: isPaperMode,
                textScale: _textScale,
              ),
            ),
          ),
          _DevotionalBottomBar(
            colors: colors,
            hasNewer: hasNewer,
            hasOlder: hasOlder,
            onNewer: hasNewer ? () => _selectIndex(_currentIndex - 1) : null,
            onOlder: hasOlder ? () => _selectIndex(_currentIndex + 1) : null,
            onOpenTelegram: () {
              ExternalLinkSheet.show(
                context,
                url: devotional.sourceUrl,
                destinationName: 'Heritage of Faith Telegram',
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DevotionalBottomBar extends StatelessWidget {
  final HOFColors colors;
  final bool hasNewer;
  final bool hasOlder;
  final VoidCallback? onNewer;
  final VoidCallback? onOlder;
  final VoidCallback onOpenTelegram;

  const _DevotionalBottomBar({
    required this.colors,
    required this.hasNewer,
    required this.hasOlder,
    this.onNewer,
    this.onOlder,
    required this.onOpenTelegram,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border, width: 1)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s8,
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (hasNewer || hasOlder)
              IconButton(
                tooltip: 'Previous devotional',
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                onPressed: onOlder,
                icon: Icon(
                  LucideIcons.chevronLeft,
                  size: 20,
                  color: hasOlder ? colors.textPrimary : colors.textMuted,
                ),
              ),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, AppSpacing.minTouchTarget),
                  side: BorderSide(color: colors.border),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadii.borderBtn,
                  ),
                ),
                onPressed: onOpenTelegram,
                icon: Icon(
                  LucideIcons.externalLink,
                  size: 16,
                  color: colors.brand,
                ),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Open in Telegram',
                    style: AppTypography.labelMedium(color: colors.brand),
                    maxLines: 1,
                  ),
                ),
              ),
            ),
            if (hasNewer || hasOlder)
              IconButton(
                tooltip: 'Next devotional',
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                onPressed: onNewer,
                icon: Icon(
                  LucideIcons.chevronRight,
                  size: 20,
                  color: hasNewer ? colors.textPrimary : colors.textMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
