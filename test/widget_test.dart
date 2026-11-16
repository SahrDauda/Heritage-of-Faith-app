import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/services/audio/player_controller.dart';
import 'package:hofapp/core/services/connectivity/connectivity_service.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/services/storage/local_storage.dart';
import 'package:hofapp/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('HOFApp smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = LocalStorage(prefs);
    final connectivityService = ConnectivityService();
    final playerController = PlayerController(storage: storage);
    final downloadManager = DownloadManager(storage: storage, connectivity: connectivityService);
    final messagesRepository = MockMessagesRepository();
    final postsRepository = MockPostsRepository();
    final booksRepository = MockBooksRepository();
    final announcementsRepository = MockAnnouncementsRepository();
    final liveRepository = MockLiveRepository();

    await tester.pumpWidget(HOFApp(
      storage: storage,
      connectivityService: connectivityService,
      playerController: playerController,
      downloadManager: downloadManager,
      messagesRepository: messagesRepository,
      postsRepository: postsRepository,
      booksRepository: booksRepository,
      announcementsRepository: announcementsRepository,
      liveRepository: liveRepository,
    ));
    // Pump through the splash screen timer & transition
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);

    playerController.dispose();
    connectivityService.dispose();
    downloadManager.dispose();
  });
}
