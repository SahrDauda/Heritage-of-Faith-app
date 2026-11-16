import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hofapp/core/services/repositories/mock/mock_data_seed.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/services/repositories/remote_centres_repository.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/screens/connect/centre_detail_screen.dart';
import 'package:hofapp/screens/connect/connect_tab_screen.dart';
import 'package:hofapp/screens/connect/locations_map_screen.dart';
import 'package:hofapp/widgets/common/hof_location_map.dart';

void main() {
  group('HOF Centres, Contacts & Directions Tests', () {
    test(
      'Centre.googleMapsDirectionsUrl uses accurate country context without hardcoding Nigeria on UK/Canada/Netherlands',
      () {
        final lagos = MockDataSeed.centresList
            .firstWhere((c) => c.id == 'centre_lagos_hq');
        final glasgow = MockDataSeed.centresList
            .firstWhere((c) => c.id == 'centre_glasgow');
        final toronto = MockDataSeed.centresList
            .firstWhere((c) => c.id == 'centre_toronto');
        final netherlands = MockDataSeed.centresList
            .firstWhere((c) => c.id == 'centre_netherlands');

        expect(lagos.googleMapsDirectionsUrl, contains('LTV%208%20Compound'));
        expect(lagos.googleMapsDirectionsUrl, contains('Nigeria'));
        expect(lagos.allPhones.length, 5);

        expect(glasgow.googleMapsDirectionsUrl, contains('Glasgow'));
        expect(glasgow.googleMapsDirectionsUrl, isNot(contains('Nigeria')));
        expect(toronto.googleMapsDirectionsUrl, contains('Canada'));
        expect(toronto.googleMapsDirectionsUrl, isNot(contains('Nigeria')));
        expect(
          netherlands.googleMapsDirectionsUrl,
          contains('Netherlands'),
        );
      },
    );

    test(
      'RemoteCentresRepository.mergeLiveContactUpdates merges updated phones cleanly while preserving landmarks & help-lines',
      () {
        const sampleHtml = '''
          <html><body>
            <h2>Faith Factory, Lagos</h2>
            <p>Address: Faith Factory 2, LTV 8 Compound</p>
            <p>Contact Number: +234 903 333 8714</p>
            <h2>Faith Factory, Ibadan</h2>
            <p>Contact Number: +234 806 000 1234</p>
          </body></html>
        ''';

        final merged = RemoteCentresRepository.mergeLiveContactUpdates(
          sampleHtml,
          MockDataSeed.centresList,
        );
        final ibadan = merged.firstWhere((c) => c.id == 'centre_ibadan');
        final lagos = merged.firstWhere((c) => c.id == 'centre_lagos_hq');

        expect(ibadan.phone, '+234 806 000 1234');
        expect(ibadan.directionsNote, isNotEmpty);
        expect(lagos.additionalPhones.length, 4);
      },
    );

    testWidgets(
      'ConnectTabScreen renders verified centres, HOF Places filter, HelpLinesSheet, and CentreDetailScreen with zero 320px/130% overflow',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: ConnectTabScreen(
                centresRepository: MockCentresRepository(),
                eventsRepository: MockEventsRepository(),
                testimonyRepository: MockTestimonyRepository(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('HOF Pastoral Help-Lines & HQ Contacts'),
          findsOneWidget,
        );
        expect(
          find.text('Faith Factory, Lagos (Headquarters)'),
          findsOneWidget,
        );

        // Open HelpLinesSheet and verify all 5 official phones & emails render cleanly
        await tester.tap(find.text('HOF Pastoral Help-Lines & HQ Contacts'));
        await tester.pumpAndSettle();
        expect(find.text('Pastoral Help-Lines & Office'), findsOneWidget);
        expect(find.text('+234 903 333 8714'), findsOneWidget);
        expect(find.text('+234 816 750 7435'), findsOneWidget);
        expect(find.text('+234 813 111 3218'), findsOneWidget);
        expect(find.text('+234 703 255 4152'), findsOneWidget);
        expect(find.text('Done'), findsOneWidget);
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();

        // Filter to HOF Places (Noteworthy venues)
        await tester.ensureVisible(find.text('HOF Places'));
        await tester.tap(find.text('HOF Places'));
        await tester.pumpAndSettle();
        expect(
          find.text('Eko FM Marquee (HOF Special Gatherings)'),
          findsOneWidget,
        );

        // Scroll back to top and switch to interactive Map view inside Connect -> Centres at 320px/1.3x
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Map'));
        await tester.tap(find.text('Map'));
        await tester.pumpAndSettle();
        expect(find.byType(HofLocationMap), findsOneWidget);
        expect(find.text('© OpenStreetMap'), findsOneWidget);
        expect(find.text('Lagos'), findsOneWidget);
        expect(find.text('UK'), findsOneWidget);
        await tester.tap(find.byTooltip('Zoom in'));
        await tester.pumpAndSettle();

        // Switch back to List, reset filter to All Centres, and open Headquarters CentreDetailScreen with embedded map
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
        await tester.pumpAndSettle();
        await tester.tap(find.text('List'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('All Centres'));
        await tester.tap(find.text('All Centres'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Faith Factory, Lagos (Headquarters)'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Faith Factory, Lagos (Headquarters)'));
        await tester.pumpAndSettle();

        expect(find.byType(CentreDetailScreen), findsOneWidget);
        expect(find.byType(HofLocationMap), findsOneWidget);
        expect(find.text('LOCATION, CONTACT & DIRECTIONS'), findsOneWidget);
        expect(find.text('HOW TO FIND THIS PLACE'), findsOneWidget);
        expect(
          find.text('+234 816 750 7435'),
          findsOneWidget,
        );

        // Expand into full-screen HOF Locations Map cleanly
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, 200),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byTooltip('Open full map'));
        await tester.tap(find.byTooltip('Open full map'));
        await tester.pumpAndSettle();
        expect(find.byType(LocationsMapScreen), findsOneWidget);
        expect(find.text('HOF Locations Map'), findsOneWidget);
      },
    );

    test('HofLocationMap Web Mercator projection round-trips accurately', () {
      for (final coords in [
        (lat: 6.6257, lon: 3.3537), // Ikeja LTV 8 Compound
        (lat: 55.8591, lon: -4.2470), // Glasgow Centre
        (lat: 43.5885, lon: -79.6437), // Mississauga Canada
      ]) {
        final wx = HofLocationMap.lonToWorldX(coords.lon, 14);
        final wy = HofLocationMap.latToWorldY(coords.lat, 14);
        expect(
          HofLocationMap.worldXToLon(wx, 14),
          closeTo(coords.lon, 1e-4),
        );
        expect(
          HofLocationMap.worldYToLat(wy, 14),
          closeTo(coords.lat, 1e-4),
        );
      }
    });
  });
}
