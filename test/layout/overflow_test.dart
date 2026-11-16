import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/services/audio/player_controller.dart';
import 'package:hofapp/core/services/connectivity/connectivity_service.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/messages/messages_tab_screen.dart';
import 'package:hofapp/screens/shell/app_shell.dart';

void main() {
  group('Responsive Layout & 130% Text Scale Tests', () {
    final sizes = [
      const Size(320, 640), // Budget Android
      const Size(360, 800), // Standard baseline Android
      const Size(412, 915), // High-density Android
    ];

    for (final size in sizes) {
      testWidgets('Zero overflow at ${size.width.toInt()}x${size.height.toInt()} with 130% text scale in Light & Dark', (tester) async {
        final playerController = PlayerController();
        final connectivityService = ConnectivityService();
        final downloadManager = DownloadManager();
        final messagesRepository = MockMessagesRepository();
        final postsRepository = MockPostsRepository();
        final announcementsRepository = MockAnnouncementsRepository();
        final liveRepository = MockLiveRepository();

        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // Test Light Theme with 130% text scale
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: const TextScaler.linear(1.3),
            ),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: AppShell(
                playerController: playerController,
                connectivityService: connectivityService,
                downloadManager: downloadManager,
                messagesRepository: messagesRepository,
                postsRepository: postsRepository,
                announcementsRepository: announcementsRepository,
                liveRepository: liveRepository,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        // Test Dark Theme with 130% text scale
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: const TextScaler.linear(1.3),
            ),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: AppShell(
                playerController: playerController,
                connectivityService: connectivityService,
                downloadManager: downloadManager,
                messagesRepository: messagesRepository,
                postsRepository: postsRepository,
                announcementsRepository: announcementsRepository,
                liveRepository: liveRepository,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        playerController.dispose();
        connectivityService.dispose();
        downloadManager.dispose();
      });

      testWidgets('MessagesTabScreen zero overflow at ${size.width.toInt()}x${size.height.toInt()} with 130% text scale', (tester) async {
        final playerController = PlayerController();
        final downloadManager = DownloadManager();
        final messagesRepository = MockMessagesRepository();

        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: const TextScaler.linear(1.3),
            ),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: MessagesTabScreen(
                messagesRepository: messagesRepository,
                playerController: playerController,
                downloadManager: downloadManager,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final errDark = tester.takeException();
        if (errDark != null) {
          debugPrint('FOUND ERROR DARK: $errDark');
          if (errDark is FlutterError) {
            debugPrint('ERROR DETAILS: ${errDark.diagnostics.map((d) => d.toString()).join("\n")}');
          }
        }
        expect(errDark, isNull);

        playerController.dispose();
        downloadManager.dispose();
      });
    }
  });
}
