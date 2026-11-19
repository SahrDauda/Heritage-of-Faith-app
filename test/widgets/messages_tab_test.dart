import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:hofapp/core/models/message.dart';
import 'package:hofapp/core/services/audio/player_controller.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/messages/messages_tab_screen.dart';
import 'package:hofapp/widgets/player/full_audio_player_sheet.dart';
import 'package:hofapp/widgets/player/scripture_sheet.dart';

void main() {
  group('Messages Tab & Player Widget Tests', () {
    testWidgets('Toggle between Audio Messages and Video Messages', (tester) async {
      final messagesRepository = MockMessagesRepository();
      final playerController = PlayerController();
      final downloadManager = DownloadManager();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MessagesTabScreen(
            messagesRepository: messagesRepository,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Initially in Audio mode
      expect(find.text('ALL AUDIO MESSAGES'), findsOneWidget);
      expect(find.text('RECENT SERIES'), findsOneWidget);

      // Switch to Video mode
      await tester.tap(find.text('Video'));
      await tester.pumpAndSettle();

      expect(find.text('ALL VIDEO MESSAGES'), findsOneWidget);
      expect(find.text('Watch Video'), findsWidgets);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('Tapping Audio card plays message in playerController', (tester) async {
      final messagesRepository = MockMessagesRepository();
      final playerController = PlayerController();
      final downloadManager = DownloadManager();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MessagesTabScreen(
            messagesRepository: messagesRepository,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(playerController.hasMedia, isFalse);

      // Tap on first message card
      await tester.tap(find.text('Spirit of Sonship — Part 4'));
      await tester.pumpAndSettle();

      expect(playerController.hasMedia, isTrue);
      expect(playerController.currentMessage?.id, 'msg_sonship_4');
      expect(playerController.isPlaying, isTrue);

      playerController.dispose();
      downloadManager.dispose();
    });

    testWidgets('FullAudioPlayerSheet renders controls and skips 15 seconds', (tester) async {
      final playerController = PlayerController();
      final testMessage = Message(
        id: 'msg_sonship_4',
        title: 'Spirit of Sonship — Part 4',
        speaker: 'Pastor Wale',
        date: DateTime.now(),
        seriesId: 'series_sonship',
        partNumber: 4,
        scriptureRef: 'Romans 8:14–17',
        scriptureTranslation: 'NKJV',
        duration: const Duration(minutes: 58),
        youtubeVideoId: 'video_id',
        audioUrl: 'https://example.com/audio.mp3',
        standardAudioSizeBytes: 24 * 1024 * 1024,
        highAudioSizeBytes: 48 * 1024 * 1024,
        thumbnailUrl: '',
      );

      playerController.playMessage(testMessage);
      playerController.pause();
      playerController.seek(const Duration(seconds: 30));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => FullAudioPlayerSheet.show(context, playerController: playerController),
                child: const Text('Open Player'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Player'));
      await tester.pumpAndSettle();

      expect(find.text('NOW PLAYING'), findsOneWidget);
      expect(find.text('Spirit of Sonship — Part 4'), findsOneWidget);

      // Tap skip forward 15s
      await tester.tap(find.byTooltip('Skip forward 15 seconds'));
      await tester.pumpAndSettle();

      expect(playerController.position, const Duration(seconds: 45));

      playerController.dispose();
    });

    testWidgets('ScriptureSheet renders verse citation and copy action', (tester) async {
      final testMessage = Message(
        id: 'msg_sonship_4',
        title: 'Spirit of Sonship — Part 4',
        speaker: 'Pastor Wale',
        date: DateTime.now(),
        seriesId: 'series_sonship',
        partNumber: 4,
        scriptureRef: 'Romans 8:14–17',
        scriptureTranslation: 'NKJV',
        duration: const Duration(minutes: 58),
        youtubeVideoId: 'video_id',
        audioUrl: 'https://example.com/audio.mp3',
        standardAudioSizeBytes: 24 * 1024 * 1024,
        highAudioSizeBytes: 48 * 1024 * 1024,
        thumbnailUrl: '',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ScriptureSheet.show(context, testMessage),
                child: const Text('Open Scripture'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Scripture'));
      await tester.pumpAndSettle();

      expect(find.text('Romans 8:14–17 NKJV'), findsOneWidget);
      expect(find.text('Copy Verse'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
    });

    testWidgets('MessageCard reacts immediately when PlayerController pauses or switches tracks', (tester) async {
      final messagesRepository = MockMessagesRepository();
      final playerController = PlayerController();
      final downloadManager = DownloadManager();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MessagesTabScreen(
            messagesRepository: messagesRepository,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Spirit of Sonship — Part 4'));
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.pause), findsOneWidget);
      expect(find.text('Controls'), findsOneWidget);

      await playerController.pause();
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.pause), findsNothing);

      playerController.dispose();
      downloadManager.dispose();
    });
  });
}
