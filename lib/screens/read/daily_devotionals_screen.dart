import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/models/devotional.dart';
import '../../core/services/repositories/announcements_repository.dart';
import '../../core/services/repositories/devotionals_repository.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/devotionals/devotionals_archive_content.dart';
import 'devotional_reader_screen.dart';

/// Dedicated browsable screen for Daily Devotionals (40 DOT & Regular Word),
/// reachable from Home shortcuts and the Devotional reader.
class DailyDevotionalsScreen extends StatefulWidget {
  final DevotionalsRepository? devotionalsRepository;
  final AnnouncementsRepository? announcementsRepository;
  final LocalStorage? storage;

  const DailyDevotionalsScreen({
    super.key,
    this.devotionalsRepository,
    this.announcementsRepository,
    this.storage,
  });

  @override
  State<DailyDevotionalsScreen> createState() => _DailyDevotionalsScreenState();
}

class _DailyDevotionalsScreenState extends State<DailyDevotionalsScreen> {
  late final DevotionalsRepository _repository;
  final TextEditingController _searchController = TextEditingController();
  List<Devotional> _devotionals = const [];
  DevotionalFilter _filter = DevotionalFilter.all;
  String _searchQuery = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.devotionalsRepository ??
        DevotionalsRepository(
          announcementsRepository: widget.announcementsRepository,
        );
    _loadDevotionals();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDevotionals() async {
    try {
      final items = await _repository.getDevotionals();
      if (!mounted) return;
      setState(() {
        _devotionals = items;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _openDevotional(Devotional devotional) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DevotionalReaderScreen(
          devotional: devotional,
          archive: _devotionals,
          devotionalsRepository: _repository,
          storage: widget.storage,
          openedFromArchive: true,
        ),
      ),
    );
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
          tooltip: 'Back',
          icon: Icon(LucideIcons.arrowLeft, color: colors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Daily Devotionals',
          style: AppTypography.titleLarge(color: colors.textPrimary),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadDevotionals,
        color: colors.brand,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s16,
                  AppSpacing.s4,
                  AppSpacing.s16,
                  AppSpacing.s12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '40 Days of Transformation & Daily Word shared from Heritage of Faith.',
                      style: AppTypography.bodyMedium(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: AppTypography.bodyMedium(color: colors.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'Search devotionals by title or scripture...',
                        prefixIcon: Icon(
                          LucideIcons.search,
                          size: 18,
                          color: colors.textMuted,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(LucideIcons.x, size: 16),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: colors.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: AppRadii.borderMd,
                          borderSide: BorderSide(color: colors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: AppRadii.borderMd,
                          borderSide: BorderSide(color: colors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: AppRadii.borderMd,
                          borderSide:
                              BorderSide(color: colors.brand, width: 1.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_isLoading)
              const SliverToBoxAdapter(
                child: Shimmer(
                  child: Column(
                    children: [
                      ShimmerMessageTile(),
                      ShimmerMessageTile(),
                      ShimmerMessageTile(),
                    ],
                  ),
                ),
              )
            else
              ...DevotionalsArchiveSlivers.build(
                context,
                allDevotionals: _devotionals,
                filter: _filter,
                onFilterChanged: (next) => setState(() => _filter = next),
                searchQuery: _searchQuery,
                onOpenDevotional: _openDevotional,
                colors: colors,
              ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.s40)),
          ],
        ),
      ),
    );
  }
}
