import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/services/audio/player_controller.dart';
import 'package:hofapp/core/services/connectivity/connectivity_service.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/services/storage/local_storage.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/first_run/welcome_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Onboarding & 4-Pillar Ministry Reel Tests', () {
    testWidgets('WelcomeScreen navigates through all 4 pillars (Word, Worship, Discipleship, Healing) into AppShell', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorage(prefs);
      final connectivity = ConnectivityService();
      final player = PlayerController(storage: storage);
      final downloads = DownloadManager(storage: storage, connectivity: connectivity);
      final messagesRepo = MockMessagesRepository();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: WelcomeScreen(
            storage: storage,
            connectivityService: connectivity,
            playerController: player,
            downloadManager: downloads,
            messagesRepository: messagesRepo,
            postsRepository: MockPostsRepository(),
            announcementsRepository: MockAnnouncementsRepository(),
            liveRepository: MockLiveRepository(),
            booksRepository: MockBooksRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Pillar 1: THE WORD
      expect(find.text("God's Heritage of Faith"), findsOneWidget);
      expect(find.text('PILLAR 01 OF 04 • THE WORD'), findsOneWidget);
      expect(find.text('Welcome home.'), findsOneWidget);
      expect(find.text('Rooted in the Counsel of God'), findsOneWidget);
      expect(find.text('Tap for sound'), findsOneWidget);

      // Toggle sound pill
      await tester.tap(find.text('Tap for sound'));
      await tester.pump();
      expect(find.text('Sound on'), findsOneWidget);

      // Advance to Pillar 2: WORSHIP
      await tester.ensureVisible(find.text('Next: Worship'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next: Worship'));
      await tester.pumpAndSettle();
      expect(find.text('PILLAR 02 OF 04 • WORSHIP'), findsOneWidget);
      expect(find.text('United Together in Spirit & Truth'), findsOneWidget);

      // Advance to Pillar 3: DISCIPLESHIP
      await tester.ensureVisible(find.text('Next: Discipleship'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next: Discipleship'));
      await tester.pumpAndSettle();
      expect(find.text('PILLAR 03 OF 04 • DISCIPLESHIP'), findsOneWidget);
      expect(find.text('Raising Stronger Believers Daily'), findsOneWidget);

      // Advance to Pillar 4: HEALING
      await tester.ensureVisible(find.text('Next: Healing'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next: Healing'));
      await tester.pumpAndSettle();
      expect(find.text('PILLAR 04 OF 04 • HEALING'), findsOneWidget);
      expect(find.text('Demonstrating God’s Power'), findsOneWidget);

      // Finish onboarding -> enters AppShell
      await tester.ensureVisible(find.text('Enter Heritage of Faith'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enter Heritage of Faith'));
      await tester.pumpAndSettle();
      expect(storage.isOnboardingCompleted(), isTrue);
      expect(find.text('Home'), findsOneWidget);

      player.dispose();
      connectivity.dispose();
      downloads.dispose();
    });

    testWidgets('WelcomeScreen holds zero overflow at 320x640 with 130% OS text scale in Light & Dark', (tester) async {
      const size = Size(320, 640);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final connectivity = ConnectivityService();
      final player = PlayerController();
      final downloads = DownloadManager();
      final messagesRepo = MockMessagesRepository();

      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(1.3),
            ),
            child: MaterialApp(
              theme: theme,
              home: WelcomeScreen(
                connectivityService: connectivity,
                playerController: player,
                downloadManager: downloads,
                messagesRepository: messagesRepo,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      player.dispose();
      connectivity.dispose();
      downloads.dispose();
    });
  });
}
