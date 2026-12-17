import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/core/geo/geo_point.dart';
import 'package:kinetrax/features/route_planner/data/route_repository.dart';
import 'package:kinetrax/features/route_planner/presentation/elevation_chart.dart';

PlannedRoute _route({bool withElevation = true}) => PlannedRoute(
  geometry: const [GeoPoint(-6.9, 107.6), GeoPoint(-6.8, 107.6)],
  distanceMeters: 10600,
  durationSeconds: 2600,
  ascentMeters: withElevation ? 545 : null,
  descentMeters: withElevation ? 64 : null,
  profile: withElevation
      ? const [
          ElevationPoint(distanceMeters: 0, elevationMeters: 760),
          ElevationPoint(distanceMeters: 5000, elevationMeters: 1023),
          ElevationPoint(distanceMeters: 10600, elevationMeters: 1241),
        ]
      : const [],
);

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

void main() {
  testWidgets('shows climb, descent and the height range', (tester) async {
    await tester.pumpWidget(_wrap(ElevationChart(route: _route())));

    expect(find.text('545 m'), findsOneWidget);
    expect(find.text('64 m'), findsOneWidget);
    expect(find.text('760–1241 m dpl'), findsOneWidget);
    expect(find.text('11 km'), findsOneWidget);
    expect(find.textContaining('Perkiraan'), findsOneWidget);
  });

  testWidgets('says so when there is no elevation data', (tester) async {
    await tester.pumpWidget(
      _wrap(ElevationChart(route: _route(withElevation: false))),
    );

    expect(find.textContaining('tidak tersedia'), findsOneWidget);
    expect(find.text('545 m'), findsNothing);
  });

  testWidgets('a flat route does not crash the painter', (tester) async {
    final flat = PlannedRoute(
      geometry: const [GeoPoint(-6.2, 106.8), GeoPoint(-6.21, 106.8)],
      distanceMeters: 1000,
      durationSeconds: 300,
      ascentMeters: 0,
      descentMeters: 0,
      profile: const [
        ElevationPoint(distanceMeters: 0, elevationMeters: 8),
        ElevationPoint(distanceMeters: 1000, elevationMeters: 8),
      ],
    );

    await tester.pumpWidget(_wrap(ElevationChart(route: flat)));

    expect(tester.takeException(), isNull);
    expect(find.text('0 m'), findsNWidgets(2));
  });

  test('parses the elevation profile from the API', () {
    final route = PlannedRoute.fromJson({
      'distance_m': 1000,
      'duration_s': 300,
      'ascent_m': 12.5,
      'descent_m': 3,
      'elevation_profile': [
        {'d': 0, 'e': 100.0},
        {'d': 1000, 'e': 112.5},
      ],
      'geometry': [
        {'lat': -6.2, 'lng': 106.8},
        {'lat': -6.21, 'lng': 106.8},
      ],
    });

    expect(route.hasElevation, isTrue);
    expect(route.profile.last.elevationMeters, 112.5);
  });

  test('a route without a profile has no elevation', () {
    final route = PlannedRoute.fromJson({
      'distance_m': 1000,
      'duration_s': 300,
      'ascent_m': null,
      'descent_m': null,
      'elevation_profile': [],
      'geometry': [
        {'lat': -6.2, 'lng': 106.8},
        {'lat': -6.21, 'lng': 106.8},
      ],
    });

    expect(route.hasElevation, isFalse);
  });
}
