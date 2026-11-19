import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_strings.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/connectivity/connectivity_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/common/brand_icon.dart';
import '../../widgets/common/hof_logo.dart';
import '../../widgets/common/offline_banner.dart';
import '../notifications/notifications_screen.dart';
import '../../core/models/app_notification.dart';
import '../../core/services/notifications/hof_notification_service.dart';
import '../live/live_service_screen.dart';
import '../messages/message_detail_screen.dart';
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
import '../read/devotional_reader_screen.dart';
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
  final HofNotificationService? notificationService;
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
    this.notificationService,
    this.initialIndex = 0,
    this.onThemeModeChanged,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  late int _currentIndex;
  late final HofNotificationService _notificationService;
  bool _ownsNotificationService = false;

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
      onRefreshNotifications: () => _notificationService.checkForUpdates(),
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
      announcementsRepository: widget.announcementsRepository,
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
      notificationService: _notificationService,
      onNotificationSelected: _handleNotificationItem,
      onThemeModeChanged: widget.onThemeModeChanged,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    WidgetsBinding.instance.addObserver(this);
    if (widget.notificationService != null) {
      _notificationService = widget.notificationService!;
    } else {
      _notificationService = HofNotificationService(
        storage: widget.storage,
        messagesRepository: widget.messagesRepository,
        liveRepository: widget.liveRepository,
        announcementsRepository: widget.announcementsRepository,
        postsRepository: widget.postsRepository,
      );
      _ownsNotificationService = true;
    }
    _notificationService.attachTapRouter(_handleNotificationPayload);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initNotifications());
  }

  Future<void> _initNotifications() async {
    await _notificationService.initialize();
    if (!mounted) return;
    final isTestEnv =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (!isTestEnv &&
        !(widget.storage?.hasAskedNotificationPermission() ?? false) &&
        !_notificationService.osPermissionGranted) {
      await widget.storage?.setNotificationPermissionAsked(true);
      if (!mounted) return;
      await _askUserToEnableNotifications();
    }
  }

  Future<void> _askUserToEnableNotifications() async {
    final colors = context.hofColors;
    final deniedByOs = _notificationService.isPermissionDeniedByOs;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(borderRadius: AppRadii.borderLg),
          title: Text(
            'Receive Notifications?',
            style: AppTypography.titleMedium(color: colors.textPrimary),
          ),
          content: Text(
            deniedByOs
                ? 'Allow notifications for Heritage of Faith in your phone Settings.'
                : 'Allow Heritage of Faith to send notifications to your phone?',
            style: AppTypography.bodyMedium(color: colors.textSecondary),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(
                  AppSpacing.minTouchTarget,
                  AppSpacing.minTouchTarget,
                ),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Not Now',
                style: AppTypography.labelLarge(color: colors.textSecondary),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.brand,
                foregroundColor: AppColors.white,
                elevation: 0,
                minimumSize: const Size(
                  AppSpacing.minTouchTarget,
                  AppSpacing.minTouchTarget,
                ),
                shape: RoundedRectangleBorder(borderRadius: AppRadii.borderBtn),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                deniedByOs ? 'Phone Settings' : 'Allow',
                style: AppTypography.labelLarge(color: AppColors.white),
              ),
            ),
          ],
        );
      },
    );

    if (accepted == true) {
      if (deniedByOs) {
        await _notificationService.openPhoneNotificationSettings();
      } else {
        await _notificationService.requestPermissionAndSync();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _notificationService.refreshPermissionStatus().then((_) {
        _notificationService.syncSchedules();
        _notificationService.checkForUpdates();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsNotificationService) {
      _notificationService.dispose();
    }
    super.dispose();
  }

  void _handleNotificationPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    final sepIndex = payload.indexOf(':');
    final actionType =
        sepIndex == -1 ? payload : payload.substring(0, sepIndex);
    final actionTarget = sepIndex == -1 || sepIndex + 1 >= payload.length
        ? null
        : payload.substring(sepIndex + 1);
    _routeNotificationAction(actionType, actionTarget);
  }

  void _handleNotificationItem(AppNotification item) {
    _routeNotificationAction(item.actionType, item.actionTarget);
  }

  Future<void> _routeNotificationAction(
    String actionType,
    String? actionTarget,
  ) async {
    if (!mounted) return;
    switch (actionType) {
      case 'live':
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => LiveServiceScreen(
              liveRepository: widget.liveRepository,
              messagesRepository: widget.messagesRepository,
              playerController: widget.playerController,
              downloadManager: widget.downloadManager,
              storage: widget.storage,
            ),
          ),
        );
        break;
      case 'message':
        try {
          final messages = await widget.messagesRepository.getMessages();
          final target = actionTarget != null && actionTarget.isNotEmpty
              ? messages.where((m) => m.id == actionTarget).firstOrNull
              : null;
          final resolved = target ??
              (messages.isNotEmpty
                  ? messages.first
                  : await widget.messagesRepository.getLatestMessage());
          if (!mounted) return;
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => MessageDetailScreen(
                message: resolved,
                messagesRepository: widget.messagesRepository,
                playerController: widget.playerController,
                downloadManager: widget.downloadManager,
              ),
            ),
          );
        } catch (_) {
          _onTabSelected(1);
        }
        break;
      case 'devotional':
      case 'announcement':
        try {
          final list =
              await widget.announcementsRepository.getActiveAnnouncements();
          final match = actionTarget != null && actionTarget.isNotEmpty
              ? list.where((a) => a.id == actionTarget).firstOrNull
              : list.firstOrNull;
          if (!mounted) return;
          if (match != null && match.body.isNotEmpty) {
            await DevotionalReaderScreen.openAnnouncement(
              context,
              match,
              announcementsRepository: widget.announcementsRepository,
              storage: widget.storage,
            );
          } else {
            _onTabSelected(2);
          }
        } catch (_) {
          _onTabSelected(0);
        }
        break;
      case 'read':
        _onTabSelected(2);
        break;
      default:
        _onTabSelected(0);
        break;
    }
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
          ListenableBuilder(
            listenable: _notificationService,
            builder: (context, _) {
              final unread = _notificationService.unreadCount;
              return IconButton(
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(LucideIcons.bell, size: 22),
                    if (unread > 0)
                      Positioned(
                        right: -5,
                        top: -5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          decoration: BoxDecoration(
                            color: colors.error,
                            borderRadius: AppRadii.borderFull,
                            border: Border.all(
                              color: colors.surface,
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            unread > 9 ? '9+' : '$unread',
                            textAlign: TextAlign.center,
                            style: AppTypography.labelSmall(
                              color: AppColors.white,
                              weight: FontWeight.w700,
                            ).copyWith(fontSize: 10, height: 1.1),
                          ),
                        ),
                      ),
                  ],
                ),
                tooltip: 'Notifications',
                onPressed: () {
                  _notificationService.checkForUpdates();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => NotificationsScreen(
                        notificationService: _notificationService,
                        storage: widget.storage,
                        onNotificationSelected: _handleNotificationItem,
                      ),
                    ),
                  );
                },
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
          ListenableBuilder(
            listenable: _notificationService,
            builder: (context, _) {
              final banner = _notificationService.activeBanner;
              if (banner == null) return const SizedBox.shrink();
              return _InAppNotificationBanner(
                notification: banner,
                colors: colors,
                onOpen: () {
                  _notificationService.dismissBanner();
                  _notificationService.markRead(banner.id);
                  _handleNotificationItem(banner);
                },
                onDismiss: _notificationService.dismissBanner,
              );
            },
          ),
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


class _InAppNotificationBanner extends StatelessWidget {
  final AppNotification notification;
  final HOFColors colors;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  const _InAppNotificationBanner({
    required this.notification,
    required this.colors,
    required this.onOpen,
    required this.onDismiss,
  });

  IconData _iconFor(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.liveNow:
        return LucideIcons.radio;
      case AppNotificationType.serviceReminder:
        return LucideIcons.clock;
      case AppNotificationType.newMessage:
        return LucideIcons.headphones;
      case AppNotificationType.devotional:
      case AppNotificationType.blogPost:
        return LucideIcons.bookOpen;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colors.brandTint,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s12,
          AppSpacing.s8,
          AppSpacing.s4,
          AppSpacing.s8,
        ),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.border),
          ),
        ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            _iconFor(notification.type),
            size: 18,
            color: colors.brand,
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: InkWell(
              onTap: onOpen,
              borderRadius: AppRadii.borderSm,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLarge(
                        color: colors.textPrimary,
                        weight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      notification.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(
                AppSpacing.minTouchTarget,
                AppSpacing.minTouchTarget,
              ),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8),
            ),
            onPressed: onOpen,
            child: Text(
              'Open',
              style: AppTypography.labelLarge(color: colors.brand),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss notification',
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            icon: Icon(
              LucideIcons.x,
              size: 18,
              color: colors.textSecondary,
            ),
            onPressed: onDismiss,
          ),
        ],
      ),
      ),
    );
  }
}
