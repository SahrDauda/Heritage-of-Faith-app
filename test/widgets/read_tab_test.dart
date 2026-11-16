import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/services/repositories/mock/mock_data_seed.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/read/article_reader_screen.dart';
import 'package:hofapp/screens/read/book_detail_screen.dart';
import 'package:hofapp/screens/read/read_tab_screen.dart';

void main() {
  group('Phase 5: Read Tab (Blog & Books) Tests', () {
    testWidgets('ReadTabScreen displays articles and allows switching to books', (tester) async {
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

      // Verify initial Articles view
      expect(find.text('Read & Study'), findsOneWidget);
      expect(find.text('Articles'), findsOneWidget);
      expect(find.text('Books'), findsOneWidget);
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
  });
}
