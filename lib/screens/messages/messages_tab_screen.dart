import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/message.dart';
import '../../core/models/series.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/messages/message_card.dart';
import '../../widgets/messages/series_poster_card.dart';
import '../video/video_player_screen.dart';
import 'all_series_screen.dart';
import 'message_filter_sheet.dart';
import 'series_detail_screen.dart';

class MessagesTabScreen extends StatefulWidget {
  final MessagesRepository messagesRepository;
  final PlayerController playerController;
  final DownloadManager downloadManager;

  const MessagesTabScreen({
    super.key,
    required this.messagesRepository,
    required this.playerController,
    required this.downloadManager,
  });

  @override
  State<MessagesTabScreen> createState() => _MessagesTabScreenState();
}

class _MessagesTabScreenState extends State<MessagesTabScreen> {
  MessageDisplayMode _displayMode = MessageDisplayMode.audio;
  final TextEditingController _searchController = TextEditingController();

  List<Series> _seriesList = [];
  List<Message> _allMessages = [];
  List<Message> _searchResults = [];
  bool _isSearching = false;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  int _displayedCount = 8;
  MessageFilterData _filterData = const MessageFilterData();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final series = await widget.messagesRepository.getRecentSeries();
    final messages = await widget.messagesRepository.getMessages();
    if (mounted) {
      setState(() {
        _seriesList = series;
        _allMessages = messages;
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() => _isLoadingMore = true);
    await Future.delayed(const Duration(milliseconds: 600));
    if (mounted) {
      setState(() {
        _displayedCount += 8;
        _isLoadingMore = false;
      });
    }
  }

  void _onSearchChanged(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _isSearching = false;
        _searchResults = [];
      });
      return;
    }

    setState(() => _isSearching = true);
    final results = await widget.messagesRepository.searchMessages(query);
    if (mounted) {
      setState(() => _searchResults = results);
    }
  }

  void _openFilter() async {
    final result = await MessageFilterSheet.show(
      context,
      availableSeries: _seriesList,
      currentFilter: _filterData,
    );
    if (result != null && mounted) {
      setState(() => _filterData = result);
    }
  }

  List<Message> get _filteredMessages {
    var list = _allMessages;
    if (_displayMode == MessageDisplayMode.video) {
      list = list.where((m) => m.hasVideo).toList();
    }
    if (_filterData.seriesId != null) {
      list = list.where((m) => m.seriesId == _filterData.seriesId).toList();
    }
    if (_filterData.year != null) {
      list = list.where((m) => m.date.year == _filterData.year).toList();
    }
    return list;
  }

  List<Message> get _visibleSearchResults {
    if (_displayMode == MessageDisplayMode.video) {
      return _searchResults.where((m) => m.hasVideo).toList();
    }
    return _searchResults;
  }

  List<Message> get _paginatedMessages {
    final list = _filteredMessages;
    if (list.length <= _displayedCount) return list;
    return list.sublist(0, _displayedCount);
  }

  bool get _hasMore => _filteredMessages.length > _displayedCount;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      body: NotificationListener<ScrollNotification>(
        onNotification: (ScrollNotification scrollInfo) {
          if (scrollInfo.metrics.pixels >= scrollInfo.metrics.maxScrollExtent - 250 &&
              !_isLoadingMore &&
              _hasMore &&
              !_isSearching) {
            _loadMore();
          }
          return false;
        },
        child: CustomScrollView(
          slivers: [
          // Search & Filter Bar + Video/Audio Segmented Toggle (Fixed — displays immediately)
          SliverToBoxAdapter(
            child: Padding(
              padding: AppSpacing.screenPaddingAll,
              child: Column(
                children: [
                  // Search Field + Filter Button
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(
                            color: colors.surfaceAlt,
                            borderRadius: AppRadii.borderMd,
                            border: Border.all(color: colors.border, width: 1),
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: _onSearchChanged,
                            style: AppTypography.bodyMedium(color: colors.textPrimary),
                            decoration: InputDecoration(
                              hintText: 'Search messages, speaker, scripture...',
                              hintStyle: AppTypography.bodyMedium(color: colors.textMuted),
                              prefixIcon: Icon(LucideIcons.search, size: 18, color: colors.textSecondary),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(LucideIcons.x, size: 16),
                                      onPressed: () {
                                        _searchController.clear();
                                        _onSearchChanged('');
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s8),
                      // Filter Button
                      IconButton.outlined(
                        style: IconButton.styleFrom(
                          shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
                          side: BorderSide(
                            color: _filterData.isEmpty ? colors.border : colors.brand,
                            width: 1,
                          ),
                          backgroundColor: _filterData.isEmpty ? colors.surfaceAlt : colors.brandTint,
                        ),
                        icon: Icon(
                          LucideIcons.slidersHorizontal,
                          size: 18,
                          color: _filterData.isEmpty ? colors.textSecondary : colors.brand,
                        ),
                        tooltip: 'Filter',
                        onPressed: _openFilter,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  // Video / Audio Segmented Toggle
                  Container(
                    height: 40,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: colors.surfaceAlt,
                      borderRadius: AppRadii.borderBtn,
                      border: Border.all(color: colors.border, width: 1),
                    ),
                    child: Row(
                      children: [
                        _buildSegmentButton(
                          MessageDisplayMode.audio,
                          'Audio',
                          LucideIcons.headphones,
                          colors,
                        ),
                        _buildSegmentButton(
                          MessageDisplayMode.video,
                          'Video',
                          LucideIcons.video,
                          colors,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Dynamic Content: Shimmer if Loading
          if (_isLoading) ...[
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(AppSpacing.s16, 0, AppSpacing.s16, AppSpacing.s12),
                child: Shimmer(child: ShimmerBox(width: 140, height: 16)),
              ),
            ),
            const SliverToBoxAdapter(
              child: ShimmerSeriesShelf(),
            ),
            const SliverToBoxAdapter(
              child: SizedBox(height: AppSpacing.s16),
            ),
            const SliverToBoxAdapter(
              child: Shimmer(
                child: Column(
                  children: [
                    ShimmerMessageTile(),
                    ShimmerMessageTile(),
                    ShimmerMessageTile(),
                    ShimmerMessageTile(),
                  ],
                ),
              ),
            ),
          ] else if (_isSearching) ...[
                  SliverPadding(
                    padding: AppSpacing.screenPadding,
                    sliver: _visibleSearchResults.isEmpty
                        ? SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 48),
                              child: Center(
                                child: Column(
                                  children: [
                                    Icon(LucideIcons.searchX, size: 40, color: colors.textMuted),
                                    const SizedBox(height: 12),
                                    Text(
                                      'No messages found',
                                      style: AppTypography.titleSmall(color: colors.textPrimary),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Try searching with a different scripture reference, title, or speaker.',
                                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final msg = _visibleSearchResults[index];
                                return MessageCard(
                                  message: msg,
                                  displayMode: _displayMode,
                                  playerController: widget.playerController,
                                  downloadManager: widget.downloadManager,
                                  onTap: () {
                                    if (_displayMode == MessageDisplayMode.audio) {
                                      widget.playerController.playMessage(msg);
                                    } else {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => VideoPlayerScreen(
                                            message: msg,
                                            playerController: widget.playerController,
                                            downloadManager: widget.downloadManager,
                                            messagesRepository: widget.messagesRepository,
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                );
                              },
                              childCount: _visibleSearchResults.length,
                            ),
                          ),
                  ),
                ] else ...[
                  // Normal View: Series Shelf
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.s16, 0, AppSpacing.s16, AppSpacing.s12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'RECENT SERIES',
                              style: AppTypography.labelSmall(color: colors.brand),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AllSeriesScreen(
                                    messagesRepository: widget.messagesRepository,
                                    playerController: widget.playerController,
                                    downloadManager: widget.downloadManager,
                                  ),
                                ),
                              );
                            },
                            child: Text(
                              'See All (${_seriesList.length})',
                              style: AppTypography.labelMedium(color: colors.brand),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 245,
                      child: ListView.builder(
                        padding: AppSpacing.screenPadding,
                        scrollDirection: Axis.horizontal,
                        itemCount: _seriesList.length,
                        itemBuilder: (context, index) {
                          final series = _seriesList[index];
                          return SeriesPosterCard(
                            series: series,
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
                          );
                        },
                      ),
                    ),
                  ),

                  // Messages Feed
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.s16, AppSpacing.s20, AppSpacing.s16, AppSpacing.s12),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              _displayMode == MessageDisplayMode.audio
                                  ? 'ALL AUDIO MESSAGES'
                                  : 'ALL VIDEO MESSAGES',
                              style: AppTypography.labelSmall(color: colors.brand),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!_filterData.isEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: colors.brandTint,
                                borderRadius: AppRadii.borderSm,
                              ),
                              child: Text(
                                'Filtered',
                                style: AppTypography.caption(color: colors.brand, weight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  SliverPadding(
                    padding: AppSpacing.screenPadding,
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final message = _paginatedMessages[index];
                          return MessageCard(
                            key: ValueKey(message.id),
                            message: message,
                            displayMode: _displayMode,
                            playerController: widget.playerController,
                            downloadManager: widget.downloadManager,
                            onTap: () {
                              if (_displayMode == MessageDisplayMode.audio) {
                                widget.playerController.playMessage(message);
                              } else {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => VideoPlayerScreen(
                                      message: message,
                                      playerController: widget.playerController,
                                      downloadManager: widget.downloadManager,
                                      messagesRepository: widget.messagesRepository,
                                    ),
                                  ),
                                );
                              }
                            },
                          );
                        },
                        childCount: _paginatedMessages.length,
                      ),
                    ),
                  ),

                  // Downward Shimmer Loading effect when scrolling for more
                  if (_isLoadingMore)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.s16),
                        child: Shimmer(
                          child: Column(
                            children: _displayMode == MessageDisplayMode.audio
                                ? const [
                                    ShimmerMessageTile(),
                                    ShimmerMessageTile(),
                                  ]
                                : const [
                                    ShimmerVideoCard(),
                                  ],
                          ),
                        ),
                      ),
                    ),

                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSpacing.s32),
                  ),
                ],
              ],
            ),
        ),
    );
  }

  Widget _buildSegmentButton(
    MessageDisplayMode mode,
    String label,
    IconData icon,
    HOFColors colors,
  ) {
    final isSelected = _displayMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _displayMode = mode;
          _displayedCount = 8;
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: isSelected ? colors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadii.btn - 2),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: colors.textPrimary.withValues(alpha: 0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    )
                  ]
                : null,
          ),
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: isSelected ? colors.brand : colors.textSecondary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: AppTypography.labelMedium(
                      color: isSelected ? colors.brand : colors.textSecondary,
                      weight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
