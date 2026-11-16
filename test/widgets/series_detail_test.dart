import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/models/series.dart';
import 'package:hofapp/core/services/audio/player_controller.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/messages/series_detail_screen.dart';

void main() {
  testWidgets('SeriesDetailScreen renders correctly and toggles sort order', (tester) async {
    final handle = tester.ensureSemantics();
    final repo = MockMessagesRepository();
    final player = PlayerController();
    final dm = DownloadManager();

    const series = Series(
      id: 'series_40_dot',
      title: '40 Days of Transformation',
      description: 'An intensive journey in the Word.',
      artworkUrl: '',
      year: 2026,
      messageCount: 11,
      category: 'sunday',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: SeriesDetailScreen(
          series: series,
          messagesRepository: repo,
          playerController: player,
          downloadManager: dm,
        ),
      ),
    );

    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('40 Days of Transformation'), findsWidgets);
    expect(find.text('Play from Part 1'), findsOneWidget);
    expect(find.text('Download All'), findsOneWidget);
    expect(find.text('Part 1 First'), findsOneWidget);

    // Toggle sort order
    await tester.tap(find.text('Part 1 First'));
    await tester.pumpAndSettle();
    expect(find.text('Latest First'), findsOneWidget);

    // Toggle back
    await tester.tap(find.text('Latest First'));
    await tester.pumpAndSettle();
    expect(find.text('Part 1 First'), findsOneWidget);

    // Toggle audio mode
    await tester.tap(find.text('Audio'));
    await tester.pumpAndSettle();

    handle.dispose();
    player.dispose();
    dm.dispose();
  });
}

