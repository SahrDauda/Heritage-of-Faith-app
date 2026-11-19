import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/models/announcement.dart';
import 'package:hofapp/core/models/devotional.dart';
import 'package:hofapp/core/services/repositories/announcements_repository.dart';
import 'package:hofapp/core/services/repositories/devotionals_repository.dart';
import 'package:hofapp/core/services/repositories/mock/mock_data_seed.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/read/article_reader_screen.dart';
import 'package:hofapp/screens/read/book_detail_screen.dart';
import 'package:hofapp/screens/read/daily_devotionals_screen.dart';
import 'package:hofapp/screens/read/devotional_reader_screen.dart';
import 'package:hofapp/screens/read/read_tab_screen.dart';

void main() {
  group('Phase 5: Read Tab (Devotionals, Blog & Books) Tests', () {
    testWidgets('ReadTabScreen displays Devotionals first and allows switching to Articles and Books', (tester) async {
      final postsRepo = MockPostsRepository();
      final booksRepo = MockBooksRepository();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ReadTabScreen(
            postsRepository: postsRepo,
            booksRepository: booksRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify initial Devotionals view
      expect(find.text('Read & Study'), findsOneWidget);
      expect(find.text('Devotionals'), findsOneWidget);
      expect(find.text('Articles'), findsOneWidget);
      expect(find.text('Books'), findsOneWidget);
      expect(find.text('Fully Persuaded — Salvation 1'), findsOneWidget);

      // Filter to Daily Word (Regular Devotionals) and open flyer reader
      await tester.tap(find.text('Daily Word'));
      await tester.pumpAndSettle();
      expect(find.text('BOLDNESS IN PRAYER IV'), findsOneWidget);

      await tester.tap(find.text('BOLDNESS IN PRAYER IV'));
      await tester.pumpAndSettle();
      expect(find.byType(DevotionalReaderScreen), findsOneWidget);
      expect(find.text('FAITH FACTORY 2', skipOffstage: false), findsNothing); // Regular uses Faith Factory 2 title case
      expect(find.text('Faith Factory 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Close devotional'));
      await tester.pumpAndSettle();

      // Switch to Articles segment
      await tester.tap(find.text('Articles'));
      await tester.pumpAndSettle();
      expect(find.text('FEATURED ARTICLE'), findsOneWidget);
      expect(find.textContaining('Fear No Evil'), findsAtLeastNWidgets(1));

      // Switch to Books segment
      await tester.tap(find.text('Books'));
      await tester.pumpAndSettle();

      expect(find.text('Pastor Peter Ayo-Alabi Bookstore'), findsOneWidget);
      expect(find.textContaining('Prières Pauliennes'), findsAtLeastNWidgets(1));

      await tester.scrollUntilVisible(
        find.text('Visit peterayoalabi.org Store'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Visit peterayoalabi.org Store'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    });

    testWidgets('ReadTabScreen search filters articles', (tester) async {
      final postsRepo = MockPostsRepository();
      final booksRepo = MockBooksRepository();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ReadTabScreen(
            postsRepository: postsRepo,
            booksRepository: booksRepo,
            initialSegment: ReadSegment.articles,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Enter search query
      await tester.enterText(find.byType(TextField), 'Transformation');
      await tester.pumpAndSettle();

      expect(find.textContaining('Transformation'), findsAtLeastNWidgets(1));
    });

    testWidgets('ArticleReaderScreen renders content and allows text size adjustment', (tester) async {
      final post = MockDataSeed.blogPosts.first;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ArticleReaderScreen(post: post),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(post.title), findsOneWidget);
      expect(find.textContaining(post.author), findsOneWidget);
      expect(find.byIcon(Icons.adaptive.share), findsNothing); // Uses Lucide share

      // Tap text size button
      await tester.tap(find.byTooltip('Text Size'));
      await tester.pumpAndSettle();

      expect(find.text('Reading Text Size'), findsOneWidget);
      expect(find.text('Large'), findsOneWidget);

      await tester.tap(find.text('Large'));
      await tester.pumpAndSettle();
    });

    testWidgets('BookDetailScreen renders book details and store trigger', (tester) async {
      final book = MockDataSeed.booksList.first;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: BookDetailScreen(book: book),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(book.title), findsAtLeastNWidgets(1));
      expect(find.text(book.author), findsAtLeastNWidgets(1));
      expect(find.text('Get on Official Store'), findsOneWidget);
      expect(find.text('ABOUT THE AUTHOR'), findsOneWidget);

      // Tap Get on Official Store
      await tester.tap(find.text('Get on Official Store'));
      await tester.pumpAndSettle();

      expect(find.text('Opens in your browser'), findsOneWidget);
      expect(find.textContaining('peterayoalabi.org'), findsOneWidget);
    });

    testWidgets('ReadTabScreen zero overflow at 320x640 with 130% text scale in Light & Dark', (tester) async {
      final postsRepo = MockPostsRepository();
      final booksRepo = MockBooksRepository();

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Light Theme
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: ReadTabScreen(
              postsRepository: postsRepo,
              booksRepository: booksRepo,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      // Switch to Books
      await tester.tap(find.text('Books'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      // Dark Theme
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: ReadTabScreen(
              postsRepository: postsRepo,
              booksRepository: booksRepo,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('DailyDevotionalsScreen and DevotionalReaderScreen render Regular & 40 DOT templates with zero 320px/130% overflow in Paper & Night modes', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Test standalone DailyDevotionalsScreen + 40 DOT flyer opening
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const DailyDevotionalsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Daily Devotionals'), findsOneWidget);
      final devScrollable = find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('DOUBTING NOTHING V'),
        200,
        scrollable: devScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('DOUBTING NOTHING V'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Open 40 DOT Day 13 devotional
      await tester.ensureVisible(find.text('DOUBTING NOTHING V'));
      await tester.tap(find.text('DOUBTING NOTHING V'));
      await tester.pumpAndSettle();
      expect(find.byType(DevotionalReaderScreen), findsOneWidget);
      expect(find.text('DAY 13'), findsOneWidget);
      expect(find.text('FAITH FACTORY 2'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Toggle Night reading mode & navigate to older devotional cleanly
      await tester.tap(find.byTooltip('Switch to Night reading'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Previous devotional'));
      await tester.pumpAndSettle();
      expect(find.text('DOUBTING NOTHING IV'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Navigate into a Regular Daily Word template devotional at 320px/1.3x in Dark Theme
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: MaterialApp(
            key: UniqueKey(),
            theme: AppTheme.darkTheme,
            home: const DailyDevotionalsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Daily Word'));
      await tester.tap(find.text('Daily Word'));
      await tester.pumpAndSettle();
      final darkScrollable = find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('BOLDNESS IN PRAYER II'),
        200,
        scrollable: darkScrollable,
      );
      await tester.ensureVisible(find.text('BOLDNESS IN PRAYER II'));
      await tester.tap(find.text('BOLDNESS IN PRAYER II'));
      await tester.pumpAndSettle();
      expect(find.text('BOLDNESS IN PRAYER II'), findsAtLeastNWidgets(1));
      expect(find.text('PRAYER'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('DevotionalsRepository classifies Regular & 40 DOT remote announcements cleanly', () async {
      final repo = DevotionalsRepository(
        announcementsRepository: _FakeDevotionalAnnouncementsRepo(),
      );
      final items = await repo.getDevotionals();
      expect(items.length, greaterThanOrEqualTo(12));
      expect(items.first.id, 'remote_daily_word');
      expect(items.first.templateStyle, DevotionalTemplateStyle.regular);
      expect(
        items.where((d) => d.isFortyDot && d.dayNumber == 16).length,
        1,
      );
    });
  });
}

class _FakeDevotionalAnnouncementsRepo implements AnnouncementsRepository {
  @override
  Future<List<Announcement>> getActiveAnnouncements() async => [
        Announcement(
          id: 'remote_daily_word',
          eyebrow: 'DAILY DEVOTIONAL',
          title: 'Walking in Love',
          body: 'God has poured His love into our hearts.',
          fullText: 'First paragraph.\n\nSecond paragraph.',
          scriptureRef: 'Romans 5:5',
          prayer: 'Father, teach me to walk in love.',
          actionType: AnnouncementActionType.devotional,
          date: DateTime(2026, 11, 20),
        ),
      ];
}
