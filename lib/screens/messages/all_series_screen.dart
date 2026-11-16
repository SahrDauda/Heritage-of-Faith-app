import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/series.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/brand_icon.dart';
import '../../widgets/common/shimmer_loading.dart';
import 'series_detail_screen.dart';

class AllSeriesScreen extends StatefulWidget {
  final MessagesRepository messagesRepository;
  final PlayerController playerController;
  final DownloadManager downloadManager;

  const AllSeriesScreen({
    super.key,
    required this.messagesRepository,
    required this.playerController,
    required this.downloadManager,
  });

  @override
  State<AllSeriesScreen> createState() => _AllSeriesScreenState();
}

class _AllSeriesScreenState extends State<AllSeriesScreen> {
  List<Series> _allSeries = [];
  bool _isLoading = true;
  String _selectedCategory = 'all'; // 'all', 'sunday', 'wednesday'
  bool _isSearching = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSeries();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSeries() async {
    final list = await widget.messagesRepository.getAllSeries();
    if (mounted) {
      setState(() {
        _allSeries = list;
        _isLoading = false;
      });
    }
  }

  List<Series> get _filteredSeries {
    var list = _selectedCategory == 'all'
        ? _allSeries
        : _allSeries.where((s) => s.category == _selectedCategory).toList();

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      list = list.where((s) {
        return s.title.toLowerCase().contains(q) || s.description.toLowerCase().contains(q);
      }).toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: AppTypography.titleMedium(color: colors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search series by title or topic...',
                  hintStyle: AppTypography.bodyMedium(color: colors.textMuted),
                  border: InputBorder.none,
                ),
                onChanged: (val) => setState(() => _searchQuery = val),
              )
            : Text('All Series', style: AppTypography.titleMedium(color: colors.textPrimary)),
        leading: IconButton(
          icon: Icon(LucideIcons.chevronLeft, color: colors.textPrimary),
          tooltip: 'Back',
          onPressed: () {
            if (_isSearching) {
              setState(() {
                _isSearching = false;
                _searchQuery = '';
                _searchController.clear();
              });
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
        actions: [
          IconButton(
            icon: Icon(_isSearching ? LucideIcons.x : LucideIcons.search, color: colors.textPrimary),
            tooltip: _isSearching ? 'Close search' : 'Search series',
            onPressed: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) {
                  _searchQuery = '';
                  _searchController.clear();
                }
              });
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Search input bar
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.s16, AppSpacing.s8, AppSpacing.s16, AppSpacing.s8),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: colors.border),
              ),
              child: TextField(
                controller: _searchController,
                style: AppTypography.bodyMedium(color: colors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search all series by title or topic...',
                  hintStyle: AppTypography.bodyMedium(color: colors.textMuted),
                  prefixIcon: Icon(LucideIcons.search, size: 18, color: colors.textMuted),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: Icon(LucideIcons.x, size: 16, color: colors.textMuted),
                          onPressed: () {
                            setState(() {
                              _searchQuery = '';
                              _searchController.clear();
                            });
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                onChanged: (val) => setState(() => _searchQuery = val),
              ),
            ),
          ),
          // Category Filter Segment (Horizontal Scrollable — never overflows)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: AppSpacing.s4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildChip('All Series', 'all', colors),
                  const SizedBox(width: 8),
                  _buildChip('Sunday Celebration', 'sunday', colors),
                  const SizedBox(width: 8),
                  _buildChip('Wednesday Midweek', 'wednesday', colors),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _isLoading
                ? GridView.builder(
                    padding: AppSpacing.screenPaddingAll,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.50,
                      crossAxisSpacing: AppSpacing.s12,
                      mainAxisSpacing: AppSpacing.s16,
                    ),
                    itemCount: 4,
                    itemBuilder: (context, index) {
                      return Shimmer(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const AspectRatio(
                              aspectRatio: 3 / 4,
                              child: ShimmerBox(),
                            ),
                            const SizedBox(height: 8),
                            const ShimmerBox(width: 120, height: 14),
                            const SizedBox(height: 4),
                            const ShimmerBox(width: 70, height: 12),
                          ],
                        ),
                      );
                    },
                  )
                : _filteredSeries.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.s32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(LucideIcons.searchX, size: 48, color: colors.textMuted),
                              const SizedBox(height: AppSpacing.s12),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? 'No series matching "$_searchQuery"'
                                    : 'No series available in this category',
                                style: AppTypography.bodyMedium(color: colors.textSecondary),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : GridView.builder(
                    padding: AppSpacing.screenPaddingAll,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.50,
                      crossAxisSpacing: AppSpacing.s12,
                      mainAxisSpacing: AppSpacing.s16,
                    ),
                    itemCount: _filteredSeries.length,
                    itemBuilder: (context, index) {
                      final series = _filteredSeries[index];
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: AppRadii.borderMd,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => SeriesDetailScreen(
                                  series: series,
                                  messagesRepository: widget.messagesRepository,
                                  playerController: widget.playerController,
                                  downloadManager: widget.downloadManager,
                                ),
                              ),
                            );
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 3:4 Poster Art
                              AspectRatio(
                                aspectRatio: 3 / 4,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: colors.brandTint,
                                    borderRadius: AppRadii.borderMd,
                                    border: Border.all(color: colors.border, width: 1),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: series.artworkUrl.isNotEmpty
                                      ? Image.network(
                                          series.artworkUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Center(
                                            child: BrandIcon(
                                              icon: BrandIconType.messages,
                                              size: 36,
                                              color: colors.brand,
                                            ),
                                          ),
                                        )
                                      : Center(
                                          child: BrandIcon(
                                            icon: BrandIconType.messages,
                                            size: 36,
                                            color: colors.brand,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.s8),
                              Text(
                                series.title,
                                style: AppTypography.titleSmall(color: colors.textPrimary),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${series.year} • ${series.messageCount} parts',
                                style: AppTypography.caption(color: colors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildChip(String label, String value, HOFColors colors) {
    final isSelected = _selectedCategory == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedCategory = value),
      selectedColor: colors.brand,
      backgroundColor: colors.surfaceAlt,
      labelStyle: AppTypography.caption(
        color: isSelected ? AppColors.white : colors.textPrimary,
        weight: isSelected ? FontWeight.w600 : FontWeight.w400,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderSm,
        side: BorderSide(color: isSelected ? colors.brand : colors.border),
      ),
    );
  }
}

