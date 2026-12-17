import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/geo/geo_point.dart';
import '../../../core/networking/api_exception.dart';
import '../../../core/sport/sport_type.dart';
import '../data/route_repository.dart';

enum PlanMode { loop, pointToPoint }

enum PlanStatus { idle, loading, ready, error }

class RoutePlannerState {
  const RoutePlannerState({
    this.mode = PlanMode.loop,
    this.distanceKm = 20,
    this.start,
    this.end,
    this.status = PlanStatus.idle,
    this.routes = const [],
    this.selected = 0,
    this.error,
  });

  final PlanMode mode;
  final double distanceKm;
  final GeoPoint? start;
  final GeoPoint? end;
  final PlanStatus status;
  final List<PlannedRoute> routes;
  final int selected;
  final String? error;

  PlannedRoute? get selectedRoute =>
      routes.isEmpty ? null : routes[selected.clamp(0, routes.length - 1)];

  /// Whether the Reset button has anything to clear.
  bool get hasAnythingToReset =>
      start != null ||
      end != null ||
      routes.isNotEmpty ||
      status == PlanStatus.error;

  bool get canPlan =>
      start != null &&
      status != PlanStatus.loading &&
      (mode == PlanMode.loop || end != null);

  RoutePlannerState copyWith({
    PlanMode? mode,
    double? distanceKm,
    GeoPoint? start,
    GeoPoint? end,
    bool clearEnd = false,
    PlanStatus? status,
    List<PlannedRoute>? routes,
    int? selected,
    String? error,
    bool clearError = false,
  }) => RoutePlannerState(
    mode: mode ?? this.mode,
    distanceKm: distanceKm ?? this.distanceKm,
    start: start ?? this.start,
    end: clearEnd ? null : (end ?? this.end),
    status: status ?? this.status,
    routes: routes ?? this.routes,
    selected: selected ?? this.selected,
    error: clearError ? null : (error ?? this.error),
  );
}

class RoutePlannerController extends Notifier<RoutePlannerState> {
  @override
  RoutePlannerState build() => const RoutePlannerState();

  void setMode(PlanMode mode) {
    state = state.copyWith(
      mode: mode,
      clearEnd: mode == PlanMode.loop,
      routes: const [],
      status: PlanStatus.idle,
      clearError: true,
    );
  }

  void setDistance(double km) => state = state.copyWith(distanceKm: km);

  /// A map tap: sets the start first; in point-to-point mode the next tap is
  /// the destination.
  void tapMap(GeoPoint point) {
    if (state.mode == PlanMode.pointToPoint && state.start != null) {
      state = state.copyWith(
        end: point,
        routes: const [],
        status: PlanStatus.idle,
        clearError: true,
      );
    } else {
      setStart(point);
    }
  }

  void setStart(GeoPoint point) {
    state = state.copyWith(
      start: point,
      routes: const [],
      status: PlanStatus.idle,
      clearError: true,
    );
  }

  void select(int index) => state = state.copyWith(selected: index);

  /// Removes the start, destination and any suggested routes. The chosen mode
  /// and distance stay, so planning again is one tap away.
  void reset() {
    state = RoutePlannerState(mode: state.mode, distanceKm: state.distanceKm);
  }

  Future<void> plan(SportType sport) async {
    final start = state.start;
    if (start == null || !state.canPlan) return;

    state = state.copyWith(
      status: PlanStatus.loading,
      clearError: true,
      routes: const [],
      selected: 0,
    );

    try {
      final routes = await ref
          .read(routeRepositoryProvider)
          .suggest(
            sport: sport,
            start: start,
            end: state.mode == PlanMode.pointToPoint ? state.end : null,
            distanceKm: state.distanceKm,
          );
      state = state.copyWith(
        status: routes.isEmpty ? PlanStatus.error : PlanStatus.ready,
        routes: routes,
        error: routes.isEmpty ? 'Tidak ada rute yang ditemukan.' : null,
      );
    } on ApiException catch (e) {
      state = state.copyWith(status: PlanStatus.error, error: e.message);
    }
  }
}

final routePlannerProvider =
    NotifierProvider<RoutePlannerController, RoutePlannerState>(
      RoutePlannerController.new,
    );
