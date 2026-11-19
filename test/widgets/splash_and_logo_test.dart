import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/services/audio/player_controller.dart';
import 'package:hofapp/core/services/connectivity/connectivity_service.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/services/storage/local_storage.dart';
import 'package:hofapp/core/theme/app_colors.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/splash/splash_screen.dart';
import 'package:hofapp/widgets/common/hof_logo.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('HofLogo tints white in Dark theme and preserves navy in Light theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('light_logo_app'),
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: HofLogo(height: 32)),
      ),
    );
    final lightImg = tester.widget<Image>(find.byType(Image));
    expect(lightImg.color, isNull);

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('dark_logo_app'),
        theme: AppTheme.darkTheme,
        home: const Scaffold(body: HofLogo(height: 32)),
      ),
    );
    final darkImg = tester.widget<Image>(find.byType(Image));
    expect(darkImg.color, AppColors.white);
    expect(darkImg.colorBlendMode, BlendMode.srcIn);
  });

  testWidgets('SplashScreen uses studio backdrop with minimalist logo fallback and zero text in Light and Dark themes', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = LocalStorage(prefs);
    final connectivity = ConnectivityService();
    final playerController = PlayerController(storage: storage);
    final downloadManager = DownloadManager(storage: storage, connectivity: connectivity);

    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ScreenUtilInit(
          key: ValueKey('splash_$mode'),
          designSize: const Size(360, 800),
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (_, _) => MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: mode,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: SplashScreen(
              playerController: playerController,
              connectivityService: connectivity,
              downloadManager: downloadManager,
              messagesRepository: MockMessagesRepository(),
              postsRepository: MockPostsRepository(),
              announcementsRepository: MockAnnouncementsRepository(),
              liveRepository: MockLiveRepository(),
              storage: storage,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      final scaffold = tester.widget<Scaffold>(
        find.descendant(
          of: find.byType(SplashScreen),
          matching: find.byType(Scaffold),
        ),
      );
      expect(scaffold.backgroundColor, AppColors.splashStudioBg);

      final splashImg = tester.widget<Image>(
        find.descendant(
          of: find.byType(SplashScreen),
          matching: find.byType(Image),
        ),
      );
      expect(splashImg.color, AppColors.lightBrandDark);
      expect(find.text('Grace and Peace.'), findsNothing);
      expect(find.text('Heritage of Faith Church'), findsNothing);
      expect(tester.takeException(), isNull);

      // Verify tap skips splash cleanly (first iteration skips via tap; second flushes timer)
      if (mode == ThemeMode.light) {
        await tester.tap(find.byType(SplashScreen));
        await tester.pumpAndSettle();
        expect(find.byType(SplashScreen), findsNothing);
      } else {
        await tester.pump(const Duration(milliseconds: 1600));
        await tester.pumpAndSettle();
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }

    playerController.dispose();
    connectivity.dispose();
    downloadManager.dispose();
  });
}
