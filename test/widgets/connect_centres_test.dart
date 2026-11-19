import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hofapp/core/models/centre.dart';
import 'package:hofapp/core/services/maps/hof_directions_service.dart';
import 'package:hofapp/core/services/repositories/mock/mock_data_seed.dart';
import 'package:hofapp/core/services/repositories/mock/mock_repositories.dart';
import 'package:hofapp/core/services/repositories/remote_centres_repository.dart';
import 'package:hofapp/core/theme/app_theme.dart';
import 'package:hofapp/core/utils/phone_dialer.dart';
import 'package:hofapp/screens/connect/centre_detail_screen.dart';
import 'package:hofapp/screens/connect/centre_directions_screen.dart';
import 'package:hofapp/screens/connect/connect_tab_screen.dart';
import 'package:hofapp/screens/connect/locations_map_screen.dart';
import 'package:hofapp/widgets/common/hof_location_map.dart';
import 'package:hofapp/widgets/dialogs/external_link_sheet.dart';
import 'package:hofapp/widgets/dialogs/help_lines_sheet.dart';

class _FakeDirectionsService extends HofDirectionsService {
  RouteTravelMode? lastMode;

  @override
  Future<RouteOrigin> getCurrentDeviceOrigin() async {
    return const RouteOrigin(
      label: 'My Current Location',
      latitude: 6.555,
      longitude: 3.345,
      isCurrentLocation: true,
    );
  }

  @override
  Future<List<RouteOrigin>> geocodeOriginQuery(
    String query, {
    Centre? nearCentre,
  }) async {
    return [
      RouteOrigin(
        label: query,
        latitude: 6.556,
        longitude: 3.348,
      ),
    ];
  }

  @override
  Future<HofRouteResult> fetchRoute({
    required RouteOrigin origin,
    required Centre destination,
    RouteTravelMode mode = RouteTravelMode.driving,
  }) async {
    lastMode = mode;
    return HofRouteResult(
      polylinePoints: [
        LatLng(origin.latitude, origin.longitude),
        const LatLng(6.590, 3.350),
        LatLng(destination.latitude, destination.longitude),
      ],
      steps: [
        const RouteStep(
          instruction: 'Head north along Agege Motor Road',
          streetName: 'Agege Motor Road',
          distanceMeters: 4200,
          durationSeconds: 600,
        ),
        const RouteStep(
          instruction: 'Turn right onto Lateef Jakande Road',
          streetName: 'Lateef Jakande Road',
          distanceMeters: 4200,
          durationSeconds: 480,
        ),
        RouteStep(
          instruction: 'Arrive at ${destination.name}',
          streetName: '',
          distanceMeters: 0,
          durationSeconds: 0,
        ),
      ],
      distanceMeters: 8400,
      durationSeconds: mode == RouteTravelMode.walking ? 3600 : 1080,
      mode: mode,
      origin: origin,
    );
  }
}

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
        expect(find.text('© Esri Satellite'), findsOneWidget);
        expect(find.text('Lagos'), findsOneWidget);
        expect(find.text('UK'), findsOneWidget);
        await tester.tap(find.byTooltip('Zoom in'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Map').last);
        await tester.pumpAndSettle();
        expect(find.text('© Esri Maps'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Satellite'));
        await tester.pumpAndSettle();
        expect(find.text('© Esri Satellite'), findsOneWidget);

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

    testWidgets(
      'HofLocationMap mounts GoogleMap with Standard vs Hybrid Satellite toggle when API key is configured',
      (tester) async {
        HofMapsConfig.testUseGoogleMapsOverride = true;
        addTearDown(() => HofMapsConfig.testUseGoogleMapsOverride = null);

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
              home: Scaffold(
                body: SizedBox(
                  height: 300,
                  child: HofLocationMap(
                    centres: MockDataSeed.centresList,
                    selectedCentre: MockDataSeed.centresList.first,
                    onExpand: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(GoogleMap), findsOneWidget);
        expect(
          tester.widget<GoogleMap>(find.byType(GoogleMap)).mapType,
          MapType.hybrid,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Map'));
        await tester.pumpAndSettle();

        expect(
          tester.widget<GoogleMap>(find.byType(GoogleMap)).mapType,
          MapType.normal,
        );
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'HofDirectionsService parses OSRM turn-by-turn routes and Centre builds turn-by-turn Maps URLs',
      () {
        final lagos = MockDataSeed.centresList
            .firstWhere((c) => c.id == 'centre_lagos_hq');

        expect(
          lagos.googleMapsDirectionsUrl,
          startsWith('https://www.google.com/maps/dir/?api=1&destination='),
        );
        expect(
          lagos.googleMapsDirectionsFrom(
            originLat: 6.555,
            originLon: 3.345,
            travelMode: 'walking',
          ),
          contains('origin=6.555,3.345&destination='),
        );
        expect(
          lagos.appleMapsDirectionsUrl(originLat: 6.555, originLon: 3.345),
          startsWith('https://maps.apple.com/?saddr=6.555,3.345&daddr='),
        );

        final parsed = HofDirectionsService.parseOsrmResponse(
          {
            'code': 'Ok',
            'routes': [
              {
                'distance': 4320.0,
                'duration': 780.0,
                'geometry': {
                  'coordinates': [
                    [3.345, 6.555],
                    [3.350, 6.590],
                    [3.3537, 6.6257],
                  ],
                },
                'legs': [
                  {
                    'steps': [
                      {
                        'name': 'Agege Motor Road',
                        'distance': 2100.0,
                        'duration': 360.0,
                        'maneuver': {'type': 'depart', 'modifier': 'north'},
                      },
                      {
                        'name': 'Lateef Jakande Road',
                        'distance': 2220.0,
                        'duration': 420.0,
                        'maneuver': {'type': 'turn', 'modifier': 'right'},
                      },
                      {
                        'name': '',
                        'distance': 0.0,
                        'duration': 0.0,
                        'maneuver': {'type': 'arrive'},
                      },
                    ],
                  },
                ],
              },
            ],
          },
          origin: const RouteOrigin(
            label: 'Oshodi',
            latitude: 6.555,
            longitude: 3.345,
          ),
          destinationName: lagos.name,
          mode: RouteTravelMode.driving,
        );

        expect(parsed, isNotNull);
        expect(parsed!.formattedDistance, '4.3 km');
        expect(parsed.formattedDuration, '13 min');
        expect(parsed.polylinePoints.length, 3);
        expect(parsed.steps.length, 3);
        expect(
          parsed.steps[0].instruction,
          'Head north along Agege Motor Road',
        );
        expect(
          parsed.steps[1].instruction,
          'Turn right onto Lateef Jakande Road',
        );
        expect(
          parsed.steps[2].instruction,
          'Arrive at ${lagos.name}',
        );
      },
    );

    testWidgets(
      'CentreDirectionsScreen calculates in-app route, renders steps & Google Maps handoff with zero 320px/130% overflow',
      (tester) async {
        final fakeDirections = _FakeDirectionsService();
        final lagos = MockDataSeed.centresList
            .firstWhere((c) => c.id == 'centre_lagos_hq');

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
              home: CentreDirectionsScreen(
                centre: lagos,
                directionsService: fakeDirections,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(find.text('Directions'), findsOneWidget);
        expect(find.text(lagos.name), findsAtLeastNWidgets(1));
        expect(find.text('Use My Current Location'), findsOneWidget);

        await tester.tap(find.text('Use My Current Location'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(find.text('18 min'), findsOneWidget);
        expect(find.text('(8.4 km)'), findsOneWidget);
        expect(
          find.text('Head north along Agege Motor Road'),
          findsOneWidget,
        );
        expect(
          find.text('Turn right onto Lateef Jakande Road'),
          findsOneWidget,
        );

        // Switch to Walk travel mode and verify recomputation without overflow
        await tester.ensureVisible(find.text('Walk'));
        await tester.tap(find.text('Walk'));
        await tester.pumpAndSettle();
        expect(fakeDirections.lastMode, RouteTravelMode.walking);
        expect(find.text('1h'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Verify external GPS handoff uses ExternalLinkSheet
        await tester.scrollUntilVisible(
          find.text('Start Navigation in Google Maps'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Start Navigation in Google Maps'));
        await tester.pumpAndSettle();
        expect(find.text('Opens in your browser'), findsOneWidget);
        expect(find.textContaining('Google Maps Directions'), findsOneWidget);
      },
    );

    test('PhoneDialer normalizes raw numbers and tel URIs cleanly', () {
      expect(
        PhoneDialer.buildTelUri('+234 903 333 8714').toString(),
        'tel:+2349033338714',
      );
      expect(
        PhoneDialer.buildTelUri('tel:+2348167507435').toString(),
        'tel:+2348167507435',
      );
      expect(
        PhoneDialer.buildTelUri('(020) 123-4567').toString(),
        'tel:0201234567',
      );
      expect(PhoneDialer.buildTelUri('   '), isNull);
      expect(PhoneDialer.buildTelUri('abc'), isNull);
    });

    testWidgets(
      'Call actions in CentreDetailScreen, HelpLinesSheet, and ConnectTabScreen launch phone dialer directly instead of ExternalLinkSheet',
      (tester) async {
        final launchedUris = <Uri>[];
        var returnLaunched = true;
        PhoneDialer.testLaunchOverride = (uri) async {
          launchedUris.add(uri);
          return returnLaunched;
        };
        addTearDown(() => PhoneDialer.testLaunchOverride = null);

        final lagos = MockDataSeed.centresList
            .firstWhere((c) => c.id == 'centre_lagos_hq');

        // 1. CentreDetailScreen Call row & Call Office CTA launch tel: directly.
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: CentreDetailScreen(centre: lagos),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('+234 903 333 8714'));
        await tester.tap(find.text('+234 903 333 8714'));
        await tester.pumpAndSettle();

        expect(find.text('Opens in your browser'), findsNothing);
        expect(launchedUris.last.toString(), 'tel:+2349033338714');

        await tester.ensureVisible(find.text('Call Office'));
        await tester.tap(find.text('Call Office'));
        await tester.pumpAndSettle();
        expect(find.text('Opens in your browser'), findsNothing);
        expect(launchedUris.length, 2);

        // Fallback SnackBar when device lacks a Phone app (e.g. simulator/tablet).
        returnLaunched = false;
        await tester.tap(find.text('Call Office'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Phone dialer unavailable'),
          findsOneWidget,
        );
        expect(find.text('Copy'), findsOneWidget);

        // 2. HelpLinesSheet phone rows launch tel: directly without browser sheet.
        returnLaunched = true;
        launchedUris.clear();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: HelpLinesSheet()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('+234 816 750 7435'));
        await tester.tap(find.text('+234 816 750 7435'));
        await tester.pumpAndSettle();
        expect(find.text('Opens in your browser'), findsNothing);
        expect(launchedUris.single.toString(), 'tel:+2348167507435');

        // 3. ConnectTabScreen single-phone Call & Testimonies Call Prayer Line launch tel: directly.
        launchedUris.clear();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: ConnectTabScreen(
                centresRepository: MockCentresRepository(),
                eventsRepository: MockEventsRepository(),
                testimonyRepository: MockTestimonyRepository(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final verticalScrollable = find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first;

        final singlePhoneCentre = MockDataSeed.centresList.firstWhere(
          (c) => c.allPhones.length == 1 && c.phone.isNotEmpty,
        );
        final expectedSingleUri =
            PhoneDialer.buildTelUri(singlePhoneCentre.phone)!;
        await tester.scrollUntilVisible(
          find.text(singlePhoneCentre.name),
          200,
          scrollable: verticalScrollable,
        );
        await tester.ensureVisible(find.text(singlePhoneCentre.name));
        final callUnderCard = find.descendant(
          of: find.ancestor(
            of: find.text(singlePhoneCentre.name),
            matching: find.byType(InkWell),
          ),
          matching: find.text('Call'),
        );
        await tester.scrollUntilVisible(
          callUnderCard,
          150,
          scrollable: verticalScrollable,
        );
        await tester.pumpAndSettle();
        expect(callUnderCard, findsOneWidget);
        await tester.tap(callUnderCard);
        await tester.pumpAndSettle();
        expect(find.text('Opens in your browser'), findsNothing);
        expect(launchedUris.last.toString(), expectedSingleUri.toString());

        await tester.scrollUntilVisible(
          find.text('Testimonies'),
          -300,
          scrollable: verticalScrollable,
        );
        await tester.tap(find.text('Testimonies'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Call Prayer Line'),
          200,
          scrollable: verticalScrollable,
        );
        await tester.drag(verticalScrollable, const Offset(0, -120));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Call Prayer Line'));
        await tester.pumpAndSettle();
        expect(find.text('Opens in your browser'), findsNothing);
        expect(launchedUris.last.toString(), 'tel:+2349033338714');

        // 4. Even if tel: is passed to ExternalLinkSheet.show, it routes straight to PhoneDialer.
        launchedUris.clear();
        await ExternalLinkSheet.show(
          tester.element(find.text('Call Prayer Line')),
          url: 'tel:+2349033338714',
        );
        await tester.pumpAndSettle();
        expect(find.text('Opens in your browser'), findsNothing);
        expect(launchedUris.single.toString(), 'tel:+2349033338714');
      },
    );
  });
}
