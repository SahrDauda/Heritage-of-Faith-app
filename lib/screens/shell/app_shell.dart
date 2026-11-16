import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_strings.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/connectivity/connectivity_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/brand_icon.dart';
import '../../widgets/common/hof_logo.dart';
import '../../widgets/common/offline_banner.dart';
import '../../widgets/dialogs/notification_settings_sheet.dart';
import '../../widgets/player/persistent_mini_player.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/repositories/announcements_repository.dart';
import '../../core/services/repositories/books_repository.dart';
import '../../core/services/repositories/centres_repository.dart';
import '../../core/services/repositories/events_repository.dart';
import '../../core/services/repositories/live_repository.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/services/repositories/mock/mock_repositories.dart';
import '../../core/services/repositories/posts_repository.dart';
import '../../core/services/repositories/testimony_repository.dart';
import '../../core/services/storage/local_storage.dart';
import '../../widgets/player/full_audio_player_sheet.dart';
import '../connect/connect_tab_screen.dart';
import '../home/home_screen.dart';
import '../messages/messages_tab_screen.dart';
import '../more/more_tab_screen.dart';
import '../read/read_tab_screen.dart';

class AppShell extends StatefulWidget {
  final PlayerController playerController;
  final ConnectivityService connectivityService;
  final DownloadManager downloadManager;
  final MessagesRepository messagesRepository;
  final PostsRepository postsRepository;
  final AnnouncementsRepository announcementsRepository;
  final LiveRepository liveRepository;
  final BooksRepository? booksRepository;
  final CentresRepository? centresRepository;
  final EventsRepository? eventsRepository;
  final TestimonyRepository? testimonyRepository;
  final LocalStorage? storage;
  final int initialIndex;
  final void Function(ThemeMode)? onThemeModeChanged;

  const AppShell({
    super.key,
    required this.playerController,
    required this.connectivityService,
    required this.downloadManager,
    required this.messagesRepository,
    required this.postsRepository,
    required this.announcementsRepository,
    required this.liveRepository,
    this.booksRepository,
    this.centresRepository,
    this.eventsRepository,
    this.testimonyRepository,
    this.storage,
    this.initialIndex = 0,
    this.onThemeModeChanged,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _currentIndex;

  List<Widget> get _tabs => [
    HomeScreen(
      messagesRepository: widget.messagesRepository,
      postsRepository: widget.postsRepository,
      announcementsRepository: widget.announcementsRepository,
      liveRepository: widget.liveRepository,
      playerController: widget.playerController,
      downloadManager: widget.downloadManager,
      storage: widget.storage,
      testimonyRepository: widget.testimonyRepository,
      onNavigateToMessages: () => _onTabSelected(1),
      onNavigateToRead: () => _onTabSelected(2),
      onNavigateToConnect: () => _onTabSelected(3),
      isTabActive: _currentIndex == 0,
    ),
    MessagesTabScreen(
      messagesRepository: widget.messagesRepository,
      playerController: widget.playerController,
      downloadManager: widget.downloadManager,
    ),
    ReadTabScreen(
      postsRepository: widget.postsRepository,
      booksRepository: widget.booksRepository ?? MockBooksRepository(),
      storage: widget.storage,
    ),
    ConnectTabScreen(
      centresRepository: widget.centresRepository,
      eventsRepository: widget.eventsRepository,
      testimonyRepository: widget.testimonyRepository,
    ),
    MoreTabScreen(
      downloadManager: widget.downloadManager,
      playerController: widget.playerController,
      messagesRepository: widget.messagesRepository,
      storage: widget.storage,
      onThemeModeChanged: widget.onThemeModeChanged,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  void _onTabSelected(int index) {
    if (_currentIndex != index) {
      setState(() => _currentIndex = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const HofLogo(height: 32),
            const SizedBox(width: AppSpacing.s8),
            Flexible(
              child: Text(
                "God's Heritage of Faith",
                style: AppTypography.titleMedium(
                  color: colors.textPrimary,
                  weight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.bell, size: 22),
            tooltip: 'Notifications',
            onPressed: () {
              NotificationSettingsSheet.show(
                context,
                storage: widget.storage,
              );
            },
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            color: colors.border,
            height: 1,
          ),
        ),
      ),
      body: Column(
        children: [
          OfflineBanner(connectivityService: widget.connectivityService),
          Expanded(
            child: IndexedStack(
              index: _currentIndex,
              children: _tabs,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PersistentMiniPlayer(
              playerController: widget.playerController,
              onTap: () {
                FullAudioPlayerSheet.show(
                  context,
                  playerController: widget.playerController,
                  storage: widget.storage,
                  downloadManager: widget.downloadManager,
                  messagesRepository: widget.messagesRepository,
                );
              },
            ),
            Container(
              height: 64,
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(
                  top: BorderSide(color: colors.border, width: 1),
                ),
              ),
              child: Row(
                children: [
                  _buildNavItem(0, BrandIconType.home, AppStrings.tabHome, colors),
                  _buildNavItem(1, BrandIconType.messages, AppStrings.tabMessages, colors),
                  _buildNavItem(2, BrandIconType.read, AppStrings.tabRead, colors),
                  _buildNavItem(3, BrandIconType.connect, AppStrings.tabConnect, colors),
                  _buildNavItem(4, BrandIconType.more, AppStrings.tabMore, colors),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(
    int index,
    BrandIconType icon,
    String label,
    HOFColors colors,
  ) {
    final isSelected = _currentIndex == index;
    final itemColor = isSelected ? colors.brand : colors.textMuted;

    return Expanded(
      child: Semantics(
        selected: isSelected,
        button: true,
        label: label,
        child: InkWell(
          onTap: () => _onTabSelected(index),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              BrandIcon(
                icon: icon,
                isFilled: isSelected,
                size: 22,
                color: itemColor,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: AppTypography.labelSmall(
                  color: itemColor,
                  weight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
                maxLines: 1,
              ),
              const SizedBox(height: 3),
              // Subtle 4dp active dot (not a pill)
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? colors.brand : Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

