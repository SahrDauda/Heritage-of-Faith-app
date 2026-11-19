import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/external_links.dart';
import '../../core/models/book.dart';
import '../../core/models/devotional.dart';
import '../../core/models/post.dart';
import '../../core/services/repositories/announcements_repository.dart';
import '../../core/services/repositories/books_repository.dart';
import '../../core/services/repositories/devotionals_repository.dart';
import '../../core/services/repositories/posts_repository.dart';
import '../../core/services/share/app_share.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/shimmer_loading.dart';
import '../../widgets/devotionals/devotionals_archive_content.dart';
import '../../widgets/dialogs/external_link_sheet.dart';
import 'article_reader_screen.dart';
import 'book_detail_screen.dart';
import 'devotional_reader_screen.dart';

enum ReadSegment { devotionals, articles, books }

class ReadTabScreen extends StatefulWidget {
  final PostsRepository postsRepository;
  final BooksRepository booksRepository;
  final AnnouncementsRepository? announcementsRepository;
  final DevotionalsRepository? devotionalsRepository;
  final LocalStorage? storage;
  final ReadSegment initialSegment;

  const ReadTabScreen({
    super.key,
    required this.postsRepository,
    required this.booksRepository,
    this.announcementsRepository,
    this.devotionalsRepository,
    this.storage,
    this.initialSegment = ReadSegment.devotionals,
  });

  @override
  State<ReadTabScreen> createState() => _ReadTabScreenState();
}

class _ReadTabScreenState extends State<ReadTabScreen> {
  late ReadSegment _currentSegment;
  late final DevotionalsRepository _devotionalsRepository;
  List<Devotional> _devotionals = [];
  DevotionalFilter _devotionalFilter = DevotionalFilter.all;
  List<Post> _posts = [];
  List<Book> _books = [];
  bool _isLoading = true;
  bool _isLoadingMoreArticles = false;
  bool _isLoadingMoreBooks = false;
  int _displayedArticlesCount = 10;
  int _displayedBooksCount = 12;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _currentSegment = widget.initialSegment;
    _devotionalsRepository = widget.devotionalsRepository ??
        DevotionalsRepository(
          announcementsRepository: widget.announcementsRepository,
        );
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        _devotionalsRepository.getDevotionals(),
        widget.postsRepository.getPosts(),
        widget.booksRepository.getBooks(),
      ]);
      if (mounted) {
        setState(() {
          _devotionals = results[0] as List<Devotional>;
          _posts = results[1] as List<Post>;
          _books = results[2] as List<Book>;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadMoreArticles() async {
    if (_isLoadingMoreArticles) return;
    setState(() => _isLoadingMoreArticles = true);
    try {
      final nextPage = (_posts.length ~/ 10) + 1;
      final more = await widget.postsRepository.getPosts(page: nextPage);
      if (mounted) {
        setState(() {
          if (more.isNotEmpty) {
            _posts.addAll(more.where((m) => !_posts.any((p) => p.id == m.id)));
          }
          _displayedArticlesCount += 10;
          _isLoadingMoreArticles = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _displayedArticlesCount += 10;
          _isLoadingMoreArticles = false;
        });
      }
    }
  }

  Future<void> _loadMoreBooks() async {
    if (_isLoadingMoreBooks) return;
    setState(() => _isLoadingMoreBooks = true);
    await Future.delayed(const Duration(milliseconds: 600));
    if (mounted) {
      setState(() {
        _displayedBooksCount += 12;
        _isLoadingMoreBooks = false;
      });
    }
  }

  List<Post> get _filteredPosts {
    if (_searchQuery.trim().isEmpty) return _posts;
    final q = _searchQuery.toLowerCase();
    return _posts.where((p) {
      return p.title.toLowerCase().contains(q) ||
          p.author.toLowerCase().contains(q) ||
          p.excerpt.toLowerCase().contains(q);
    }).toList();
  }

  List<Post> get _paginatedPosts {
    final list = _filteredPosts;
    if (_searchQuery.trim().isNotEmpty) return list;
    if (list.length <= _displayedArticlesCount) return list;
    return list.sublist(0, _displayedArticlesCount);
  }

  bool get _hasMoreArticles =>
      _searchQuery.trim().isEmpty && _filteredPosts.length > _displayedArticlesCount;

  List<Book> get _filteredBooks {
    if (_searchQuery.trim().isEmpty) return _books;
    final q = _searchQuery.toLowerCase();
    return _books.where((b) {
      return b.title.toLowerCase().contains(q) ||
          b.author.toLowerCase().contains(q) ||
          b.description.toLowerCase().contains(q);
    }).toList();
  }

  List<Book> get _paginatedBooks {
    final list = _filteredBooks;
    if (_searchQuery.trim().isNotEmpty) return list;
    if (list.length <= _displayedBooksCount) return list;
    return list.sublist(0, _displayedBooksCount);
  }

  bool get _hasMoreBooks =>
      _searchQuery.trim().isEmpty && _filteredBooks.length > _displayedBooksCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadData,
          color: colors.brand,
          child: NotificationListener<ScrollNotification>(
            onNotification: (ScrollNotification scrollInfo) {
              if (scrollInfo.metrics.pixels >= scrollInfo.metrics.maxScrollExtent - 250 &&
                  _searchQuery.trim().isEmpty) {
                if (_currentSegment == ReadSegment.articles &&
                    !_isLoadingMoreArticles &&
                    _hasMoreArticles) {
                  _loadMoreArticles();
                } else if (_currentSegment == ReadSegment.books &&
                    !_isLoadingMoreBooks &&
                    _hasMoreBooks) {
                  _loadMoreBooks();
                }
              }
              return false;
            },
            child: SelectionArea(
              child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                    // Top App Bar & Segment Control
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.s16,
                          AppSpacing.s16,
                          AppSpacing.s16,
                          AppSpacing.s12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Read & Study',
                              style: AppTypography.titleLarge(color: colors.textPrimary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Daily devotionals, apostolic articles, and books to ground you in sound doctrine.',
                              style: AppTypography.bodyMedium(color: colors.textSecondary),
                            ),
                            const SizedBox(height: AppSpacing.s16),

                            // Segmented Button (Devotionals / Articles / Books)
                            Container(
                              height: 44,
                              decoration: BoxDecoration(
                                color: colors.surfaceAlt,
                                borderRadius: AppRadii.borderMd,
                                border: Border.all(color: colors.border, width: 1),
                              ),
                              padding: const EdgeInsets.all(3),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _buildSegmentButton(
                                      segment: ReadSegment.devotionals,
                                      label: 'Devotionals',
                                      colors: colors,
                                    ),
                                  ),
                                  Expanded(
                                    child: _buildSegmentButton(
                                      segment: ReadSegment.articles,
                                      label: 'Articles',
                                      colors: colors,
                                    ),
                                  ),
                                  Expanded(
                                    child: _buildSegmentButton(
                                      segment: ReadSegment.books,
                                      label: 'Books',
                                      colors: colors,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.s12),

                            // Search Field
                            TextField(
                              controller: _searchController,
                              onChanged: (val) => setState(() => _searchQuery = val),
                              style: AppTypography.bodyMedium(color: colors.textPrimary),
                              decoration: InputDecoration(
                                hintText: _currentSegment == ReadSegment.devotionals
                                    ? 'Search devotionals by title or scripture...'
                                    : _currentSegment == ReadSegment.articles
                                        ? 'Search articles by title or keyword...'
                                        : 'Search books by title or author...',
                                prefixIcon: Icon(LucideIcons.search, size: 18, color: colors.textMuted),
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
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                                  borderSide: BorderSide(color: colors.brand, width: 1.5),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Dynamic Content: Shimmer if Loading
                    if (_isLoading) ...[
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
                    ] else ...[
                      // Content Area (Devotionals, Articles, or Books)
                      if (_currentSegment == ReadSegment.devotionals)
                        ...DevotionalsArchiveSlivers.build(
                          context,
                          allDevotionals: _devotionals,
                          filter: _devotionalFilter,
                          onFilterChanged: (next) =>
                              setState(() => _devotionalFilter = next),
                          searchQuery: _searchQuery,
                          onOpenDevotional: (devotional) {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => DevotionalReaderScreen(
                                  devotional: devotional,
                                  archive: _devotionals,
                                  devotionalsRepository: _devotionalsRepository,
                                  storage: widget.storage,
                                  openedFromArchive: true,
                                ),
                              ),
                            );
                          },
                          colors: colors,
                        )
                      else if (_currentSegment == ReadSegment.articles)
                        ..._buildArticlesSlivers(context, colors)
                      else
                        ..._buildBooksSlivers(context, colors),
                    ],

                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.s40),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ),
    );
  }

  Widget _buildSegmentButton({
    required ReadSegment segment,
    required String label,
    required HOFColors colors,
  }) {
    final isSelected = _currentSegment == segment;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadii.borderSm,
        onTap: () => setState(() => _currentSegment = segment),
        child: Container(
          decoration: BoxDecoration(
            color: isSelected ? colors.surface : Colors.transparent,
            borderRadius: AppRadii.borderSm,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppTypography.labelMedium(
                color: isSelected ? colors.brand : colors.textSecondary,
                weight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // ARTICLES SLIVERS
  // ---------------------------------------------------------------------------
  List<Widget> _buildArticlesSlivers(BuildContext context, HOFColors colors) {
    final posts = _filteredPosts;

    if (posts.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
            child: Center(
              child: Column(
                children: [
                  Icon(LucideIcons.fileQuestion, size: 40, color: colors.textMuted),
                  const SizedBox(height: 12),
                  Text(
                    'No articles found',
                    style: AppTypography.titleSmall(color: colors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Try searching with a different topic or keyword.',
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ];
    }

    final featuredPost = posts.first;
    final otherPosts = posts.length > 1 ? posts.sublist(1) : <Post>[];
    final paginatedOther = _paginatedPosts.length > 1 ? _paginatedPosts.sublist(1) : <Post>[];

    return [
      // Featured Article Hero Card (when not searching)
      if (_searchQuery.trim().isEmpty)
        SliverPadding(
          padding: AppSpacing.screenPadding,
          sliver: SliverToBoxAdapter(
            child: _buildFeaturedArticleCard(context, featuredPost, colors),
          ),
        ),

      // Other Articles Header
      if (otherPosts.isNotEmpty || _searchQuery.trim().isNotEmpty)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.s16, AppSpacing.s20, AppSpacing.s16, AppSpacing.s8),
          sliver: SliverToBoxAdapter(
            child: Text(
              _searchQuery.trim().isEmpty ? 'ALL ARTICLES' : 'SEARCH RESULTS (${posts.length})',
              style: AppTypography.labelSmall(color: colors.brand),
            ),
          ),
        ),

      // Articles List
      SliverPadding(
        padding: AppSpacing.screenPadding,
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final post = _searchQuery.trim().isEmpty ? paginatedOther[index] : posts[index];
              return _buildArticleListItem(context, post, colors);
            },
            childCount: _searchQuery.trim().isEmpty ? paginatedOther.length : posts.length,
          ),
        ),
      ),

      // Downward Shimmer Loading effect when scrolling for more articles
      if (_isLoadingMoreArticles)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.s16),
            child: Shimmer(
              child: Column(
                children: [
                  ShimmerArticleCard(),
                  ShimmerArticleCard(),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  Widget _buildFeaturedArticleCard(BuildContext context, Post post, HOFColors colors) {
    final dateFormatted = DateFormat('MMM d, yyyy').format(post.date);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderLg,
        border: Border.all(color: colors.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ArticleReaderScreen(post: post, storage: widget.storage),
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (post.featuredImageUrl.isNotEmpty)
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.network(
                    post.featuredImageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(color: colors.brandTint),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: colors.brandTint,
                              borderRadius: AppRadii.borderSm,
                            ),
                            child: Text(
                              'FEATURED ARTICLE',
                              style: AppTypography.caption(color: colors.brand, weight: FontWeight.w700),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${post.readingTimeMinutes} min read',
                          style: AppTypography.caption(color: colors.textMuted),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    // Newsreader Serif Editorial Headline
                    Text(
                      post.title,
                      style: AppTypography.bodyEditorial(
                        color: colors.textPrimary,
                        fontSize: 20,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      post.excerpt,
                      style: AppTypography.bodyMedium(color: colors.textSecondary),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    Wrap(
                      spacing: AppSpacing.s8,
                      runSpacing: AppSpacing.s4,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${post.author} • $dateFormatted',
                          style: AppTypography.caption(color: colors.textMuted),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Builder(
                              builder: (btnCtx) => IconButton(
                                tooltip: 'Share article',
                                constraints: const BoxConstraints(
                                  minWidth: AppSpacing.minTouchTarget,
                                  minHeight: AppSpacing.minTouchTarget,
                                ),
                                icon: Icon(
                                  LucideIcons.share2,
                                  size: 16,
                                  color: colors.textSecondary,
                                ),
                                onPressed: () =>
                                    AppShare.shareArticle(btnCtx, post),
                              ),
                            ),
                            Text(
                              'Read Article',
                              style: AppTypography.labelSmall(color: colors.brand, weight: FontWeight.w600),
                            ),
                            const SizedBox(width: 4),
                            Icon(LucideIcons.chevronRight, size: 14, color: colors.brand),
                          ],
                        ),
                      ],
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

  Widget _buildArticleListItem(BuildContext context, Post post, HOFColors colors) {
    final dateFormatted = DateFormat('MMM d, yyyy').format(post.date);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.s12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.borderMd,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ArticleReaderScreen(post: post, storage: widget.storage),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      post.categories.isNotEmpty ? post.categories.first.toUpperCase() : 'EDITORIAL',
                      style: AppTypography.caption(color: colors.brand, weight: FontWeight.w700),
                    ),
                    Text(
                      '${post.readingTimeMinutes} min read',
                      style: AppTypography.caption(color: colors.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  post.title,
                  style: AppTypography.bodyEditorial(
                    color: colors.textPrimary,
                    fontSize: 17,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  post.excerpt,
                  style: AppTypography.bodyMedium(color: colors.textSecondary),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.s12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${post.author} • $dateFormatted',
                        style: AppTypography.caption(color: colors.textMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Builder(
                      builder: (btnCtx) => IconButton(
                        tooltip: 'Share article',
                        constraints: const BoxConstraints(
                          minWidth: AppSpacing.minTouchTarget,
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        icon: Icon(
                          LucideIcons.share2,
                          size: 16,
                          color: colors.textSecondary,
                        ),
                        onPressed: () => AppShare.shareArticle(btnCtx, post),
                      ),
                    ),
                    Icon(LucideIcons.chevronRight, size: 16, color: colors.textMuted),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BOOKS SLIVERS (Bookstore Grid)
  // ---------------------------------------------------------------------------
  List<Widget> _buildBooksSlivers(BuildContext context, HOFColors colors) {
    final books = _filteredBooks;

    if (books.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
            child: Center(
              child: Column(
                children: [
                  Icon(LucideIcons.bookX, size: 40, color: colors.textMuted),
                  const SizedBox(height: 12),
                  Text(
                    'No books found',
                    style: AppTypography.titleSmall(color: colors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Try searching with another book title or topic.',
                    style: AppTypography.bodyMedium(color: colors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ];
    }

    return [
      // Store Header Banner
      SliverPadding(
        padding: AppSpacing.screenPadding,
        sliver: SliverToBoxAdapter(
          child: Container(
            decoration: BoxDecoration(
              color: colors.brandTint,
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: colors.brand.withValues(alpha: 0.2)),
            ),
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Row(
              children: [
                Icon(LucideIcons.store, color: colors.brand, size: 24),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pastor Peter Ayo-Alabi Bookstore',
                        style: AppTypography.titleSmall(color: colors.brandDark),
                      ),
                      Text(
                        'Books ship nationwide across Nigeria and worldwide.',
                        style: AppTypography.caption(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),

      const SliverToBoxAdapter(
        child: SizedBox(height: AppSpacing.s16),
      ),

      // 2-Column Responsive Book Grid
      SliverPadding(
        padding: AppSpacing.screenPadding,
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 16,
            childAspectRatio: 0.58,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final book = _searchQuery.trim().isEmpty ? _paginatedBooks[index] : books[index];
              return _buildBookGridCard(context, book, colors);
            },
            childCount: _searchQuery.trim().isEmpty ? _paginatedBooks.length : books.length,
          ),
        ),
      ),

      // Downward Shimmer Loading effect when scrolling for more books
      if (_isLoadingMoreBooks)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.s12),
            child: Shimmer(
              child: ShimmerBookGrid(),
            ),
          ),
        ),

      // Visit Full Bookstore link
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.s16, AppSpacing.s20, AppSpacing.s16, 0),
        sliver: SliverToBoxAdapter(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 44),
            ),
            icon: Icon(LucideIcons.externalLink, size: 16, color: colors.brand),
            label: Text('Visit peterayoalabi.org Store', style: AppTypography.labelMedium(color: colors.brand)),
            onPressed: () {
              ExternalLinkSheet.show(
                context,
                url: ExternalLinks.bookstore,
                destinationName: 'Pastor Peter Ayo-Alabi Official Store',
              );
            },
          ),
        ),
      ),
    ];
  }

  Widget _buildBookGridCard(BuildContext context, Book book, HOFColors colors) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: colors.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => BookDetailScreen(book: book),
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 2:3 Book Cover
              Expanded(
                child: SizedBox(
                  width: double.infinity,
                  child: book.coverUrl.isNotEmpty
                      ? Image.network(
                          book.coverUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _buildTypographicCover(book, colors),
                        )
                      : _buildTypographicCover(book, colors),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.s8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.title,
                      style: AppTypography.titleSmall(color: colors.textPrimary),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      book.author,
                      style: AppTypography.caption(color: colors.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      book.priceNote,
                      style: AppTypography.caption(color: colors.brand, weight: FontWeight.w600),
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

  Widget _buildTypographicCover(Book book, HOFColors colors) {
    return Container(
      color: colors.brandDark,
      padding: const EdgeInsets.all(8),
      alignment: Alignment.center,
      child: Text(
        book.title,
        textAlign: TextAlign.center,
        style: AppTypography.labelSmall(color: AppColors.white, weight: FontWeight.w700),
      ),
    );
  }
}
