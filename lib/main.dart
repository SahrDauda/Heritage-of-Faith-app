import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/services/audio/hof_audio_handler.dart';
import 'core/services/audio/player_controller.dart';
import 'core/services/connectivity/connectivity_service.dart';
import 'core/services/download/download_manager.dart';
import 'core/services/notifications/hof_notification_service.dart';
import 'core/services/repositories/announcements_repository.dart';
import 'core/services/repositories/books_repository.dart';
import 'core/services/repositories/centres_repository.dart';
import 'core/services/repositories/live_repository.dart';
import 'core/services/repositories/messages_repository.dart';
import 'core/services/repositories/posts_repository.dart';
import 'core/services/repositories/real_live_repository.dart';
import 'core/services/repositories/remote_announcements_repository.dart';
import 'core/services/repositories/remote_centres_repository.dart';
import 'core/services/repositories/woocommerce_books_repository.dart';
import 'core/services/repositories/wordpress_posts_repository.dart';
import 'core/services/repositories/youtube_messages_repository.dart';
import 'core/services/storage/local_storage.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'screens/splash/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  final prefs = await SharedPreferences.getInstance();
  final storage = LocalStorage(prefs);
  final connectivityService = ConnectivityService();
  final audioPlayer = AudioPlayer();
  HOFAudioHandler? audioHandler;
  try {
    audioHandler = await AudioService.init<HOFAudioHandler>(
      builder: () => HOFAudioHandler(audioPlayer),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.example.hofapp.channel.audio',
        androidNotificationChannelName: 'Heritage of Faith Audio',
        androidNotificationChannelDescription: 'Sermon audio and live service playback',
        notificationColor: AppColors.lightBrand,
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: false,
        fastForwardInterval: Duration(seconds: 15),
        rewindInterval: Duration(seconds: 15),
      ),
    );
  } catch (e) {
    debugPrint('AudioService initialization skipped: $e');
  }
  final playerController = PlayerController(
    storage: storage,
    audioPlayer: audioPlayer,
    audioHandler: audioHandler,
  );
  final downloadManager = DownloadManager(storage: storage, connectivity: connectivityService);
  final messagesRepository = YouTubeMessagesRepository(storage: storage);
  final postsRepository = WordPressPostsRepository(storage: storage);
  final booksRepository = WooCommerceBooksRepository(storage: storage);
  final announcementsRepository = RemoteAnnouncementsRepository(storage: storage);
  final centresRepository = RemoteCentresRepository(storage: storage);
  final liveRepository = RealLiveRepository();
  final notificationService = HofNotificationService(
    storage: storage,
    messagesRepository: messagesRepository,
    liveRepository: liveRepository,
    announcementsRepository: announcementsRepository,
    postsRepository: postsRepository,
  );

  runApp(HOFApp(
    storage: storage,
    connectivityService: connectivityService,
    playerController: playerController,
    downloadManager: downloadManager,
    messagesRepository: messagesRepository,
    postsRepository: postsRepository,
    booksRepository: booksRepository,
    announcementsRepository: announcementsRepository,
    centresRepository: centresRepository,
    liveRepository: liveRepository,
    notificationService: notificationService,
  ));
}

class HOFApp extends StatefulWidget {
  final LocalStorage storage;
  final ConnectivityService connectivityService;
  final PlayerController playerController;
  final DownloadManager downloadManager;
  final MessagesRepository messagesRepository;
  final PostsRepository postsRepository;
  final BooksRepository booksRepository;
  final AnnouncementsRepository announcementsRepository;
  final CentresRepository? centresRepository;
  final LiveRepository liveRepository;
  final HofNotificationService? notificationService;

  const HOFApp({
    super.key,
    required this.storage,
    required this.connectivityService,
    required this.playerController,
    required this.downloadManager,
    required this.messagesRepository,
    required this.postsRepository,
    required this.booksRepository,
    required this.announcementsRepository,
    this.centresRepository,
    required this.liveRepository,
    this.notificationService,
  });

  @override
  State<HOFApp> createState() => _HOFAppState();
}

class _HOFAppState extends State<HOFApp> {
  late ThemeMode _themeMode;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.storage.getThemeMode();
  }

  void updateThemeMode(ThemeMode mode) {
    setState(() => _themeMode = mode);
    widget.storage.setThemeMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(360, 800),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        return MaterialApp(
          title: 'HOF',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: _themeMode,
          home: SplashScreen(
            playerController: widget.playerController,
            connectivityService: widget.connectivityService,
            downloadManager: widget.downloadManager,
            messagesRepository: widget.messagesRepository,
            postsRepository: widget.postsRepository,
            booksRepository: widget.booksRepository,
            announcementsRepository: widget.announcementsRepository,
            centresRepository: widget.centresRepository,
            liveRepository: widget.liveRepository,
            storage: widget.storage,
            notificationService: widget.notificationService,
            onThemeModeChanged: updateThemeMode,
          ),
        );
      },
    );
  }
}
