import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/core/geo/geo_point.dart';
import 'package:kinetrax/core/networking/api_exception.dart';
import 'package:kinetrax/core/sport/sport_type.dart';
import 'package:kinetrax/features/route_planner/application/route_planner_controller.dart';
import 'package:kinetrax/features/route_planner/data/route_repository.dart';

class FakeRouteRepository extends RouteRepository {
  FakeRouteRepository() : super(Dio());

  Object? failWith;
  int calls = 0;
  GeoPoint? lastStart;
  GeoPoint? lastEnd;
  double? lastDistance;

  @override
  Future<List<PlannedRoute>> suggest({
    required SportType sport,
    required GeoPoint start,
    GeoPoint? end,
    double? distanceKm,
  }) async {
    calls++;
    lastStart = start;
    lastEnd = end;
    lastDistance = distanceKm;
    if (failWith != null) throw failWith!;
    return [
      const PlannedRoute(
        geometry: [GeoPoint(-6.2, 106.8), GeoPoint(-6.21, 106.81)],
        distanceMeters: 20000,
        durationSeconds: 3600,
        ascentMeters: 40,
      ),
      const PlannedRoute(
        geometry: [GeoPoint(-6.2, 106.8), GeoPoint(-6.19, 106.79)],
        distanceMeters: 21000,
        durationSeconds: 3800,
      ),
    ];
  }
}

void main() {
  late FakeRouteRepository repo;
  late ProviderContainer container;

  setUp(() {
    repo = FakeRouteRepository();
    container = ProviderContainer(
      overrides: [routeRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
  });

  RoutePlannerController planner() =>
      container.read(routePlannerProvider.notifier);
  RoutePlannerState state() => container.read(routePlannerProvider);

  test('cannot plan until a start point is set', () async {
    expect(state().canPlan, isFalse);

    await planner().plan(SportType.cycling);

    expect(repo.calls, 0);
  });

  test(
    'loop mode plans from the tapped start with the chosen distance',
    () async {
      planner().tapMap(const GeoPoint(-6.2, 106.8));
      planner().setDistance(35);

      await planner().plan(SportType.cycling);

      expect(state().status, PlanStatus.ready);
      expect(state().routes, hasLength(2));
      expect(repo.lastStart, const GeoPoint(-6.2, 106.8));
      expect(repo.lastEnd, isNull);
      expect(repo.lastDistance, 35);
    },
  );

  test('point to point needs a destination; the second tap sets it', () async {
    planner().setMode(PlanMode.pointToPoint);
    planner().tapMap(const GeoPoint(-6.2, 106.8));
    expect(state().canPlan, isFalse);

    planner().tapMap(const GeoPoint(-6.3, 106.9));
    expect(state().end, const GeoPoint(-6.3, 106.9));
    expect(state().canPlan, isTrue);

    await planner().plan(SportType.hiking);
    expect(repo.lastEnd, const GeoPoint(-6.3, 106.9));
  });

  test('moving the start clears old results', () async {
    planner().tapMap(const GeoPoint(-6.2, 106.8));
    await planner().plan(SportType.cycling);
    expect(state().routes, isNotEmpty);

    planner().tapMap(const GeoPoint(-6.5, 106.5));

    expect(state().routes, isEmpty);
    expect(state().status, PlanStatus.idle);
  });

  test('selecting a suggestion changes the selected route', () async {
    planner().tapMap(const GeoPoint(-6.2, 106.8));
    await planner().plan(SportType.cycling);

    planner().select(1);

    expect(state().selectedRoute?.distanceMeters, 21000);
  });

  test('a server error is surfaced, not swallowed', () async {
    repo.failWith = const ApiException(
      message: 'Layanan rute sedang tidak tersedia. Coba lagi nanti.',
      statusCode: 503,
    );
    planner().tapMap(const GeoPoint(-6.2, 106.8));

    await planner().plan(SportType.cycling);

    expect(state().status, PlanStatus.error);
    expect(state().error, contains('tidak tersedia'));
    expect(state().routes, isEmpty);
  });

  test('reset clears points and routes but keeps mode and distance', () async {
    planner().setMode(PlanMode.pointToPoint);
    planner().setDistance(42);
    planner().tapMap(const GeoPoint(-6.2, 106.8));
    planner().tapMap(const GeoPoint(-6.3, 106.9));
    await planner().plan(SportType.cycling);
    expect(state().routes, isNotEmpty);
    expect(state().hasAnythingToReset, isTrue);

    planner().reset();

    expect(state().start, isNull);
    expect(state().end, isNull);
    expect(state().routes, isEmpty);
    expect(state().status, PlanStatus.idle);
    expect(state().mode, PlanMode.pointToPoint);
    expect(state().distanceKm, 42);
    expect(state().hasAnythingToReset, isFalse);
  });

  test('reset also clears an error state', () async {
    repo.failWith = const ApiException(message: 'gagal', statusCode: 503);
    planner().tapMap(const GeoPoint(-6.2, 106.8));
    await planner().plan(SportType.cycling);
    expect(state().status, PlanStatus.error);

    planner().reset();

    expect(state().status, PlanStatus.idle);
    expect(state().error, isNull);
  });

  test('PlannedRoute parses the API payload', () {
    final route = PlannedRoute.fromJson({
      'distance_m': 1500.5,
      'duration_s': 600,
      'ascent_m': null,
      'descent_m': null,
      'geometry': [
        {'lat': -6.2, 'lng': 106.8},
        {'lat': -6.21, 'lng': 106.81},
      ],
    });

    expect(route.distanceKm, closeTo(1.5005, 1e-6));
    expect(route.ascentMeters, isNull);
    expect(route.geometry.last.lng, 106.81);
  });
}
