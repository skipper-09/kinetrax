import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../core/geo/geo_point.dart';
import '../../../core/location/location_service.dart';
import '../../../core/map/map_overlays.dart';
import '../../../core/map/map_style.dart';
import '../../../core/map/route_arrows.dart';
import '../../../core/map/route_markers.dart';
import '../../place_search/data/place_repository.dart';
import '../../place_search/presentation/place_search_bar.dart';
import '../../route_planner/application/route_planner_controller.dart';
import '../../route_planner/data/route_repository.dart';
import '../../route_planner/presentation/route_planner_panel.dart';

/// Map for planning routes: tap to set the start (and destination), then ask
/// for recommended routes.
class ExplorePage extends ConsumerStatefulWidget {
  const ExplorePage({super.key});

  @override
  ConsumerState<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends ConsumerState<ExplorePage> {
  /// Fallback camera (Jakarta) until the user's position is known.
  static const _initialCamera = CameraPosition(
    target: LatLng(-6.2088, 106.8456),
    zoom: 11,
  );

  static const _selectedColor = '#0E9F6E';
  static const _otherColor = '#7A8B84';

  MapLibreMapController? _controller;
  bool _locationGranted = false;
  bool _locating = false;
  bool _autoLocated = false;

  LatLng _latLng(GeoPoint p) => LatLng(p.lat, p.lng);

  /// Asks the device for its position. [quiet] is used for the automatic
  /// attempt on open, so a failing GPS (indoors) does not nag the user.
  Future<void> _goToMyLocation({bool quiet = false}) async {
    if (_locating) return;
    setState(() => _locating = true);

    final service = ref.read(locationServiceProvider);
    try {
      final access = await service.ensureAccess();
      if (!mounted) return;

      if (access != LocationAccess.granted) {
        if (!quiet) _showAccessProblem(access, service);
        return;
      }

      setState(() => _locationGranted = true);
      final position = await service.currentPosition();
      final here = GeoPoint(position.latitude, position.longitude);

      final planner = ref.read(routePlannerProvider.notifier);
      if (ref.read(routePlannerProvider).start == null) planner.setStart(here);

      await _controller?.animateCamera(
        CameraUpdate.newLatLngZoom(_latLng(here), 14),
      );
    } on TimeoutException {
      if (!mounted) return;
      _snack(
        quiet
            ? 'Lokasi belum didapat. Tap peta untuk menandai titik awal.'
            : 'Sinyal GPS belum didapat. Coba di tempat terbuka, atau tap peta untuk menandai titik awal.',
      );
    } catch (error, stack) {
      debugPrint('Location error: $error\n$stack');
      if (!mounted) return;
      if (!quiet) _snack('Tidak bisa mendapatkan lokasi: $error');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _showAccessProblem(LocationAccess access, LocationService service) {
    switch (access) {
      case LocationAccess.serviceDisabled:
        _snack(
          'GPS mati. Aktifkan layanan lokasi, atau tap peta untuk menandai titik awal.',
          actionLabel: 'Pengaturan',
          onAction: service.openLocationSettings,
        );
      case LocationAccess.deniedForever:
        _snack(
          'Izin lokasi ditolak permanen. Aktifkan dari pengaturan, atau tap peta untuk menandai titik awal.',
          actionLabel: 'Pengaturan',
          onAction: service.openAppSettings,
        );
      case LocationAccess.denied:
        _snack(
          'Izin lokasi ditolak. Anda tetap bisa menandai titik awal dengan tap peta.',
        );
      case LocationAccess.granted:
        break;
    }
  }

  void _snack(String message, {String? actionLabel, VoidCallback? onAction}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: actionLabel == null
              ? null
              : SnackBarAction(label: actionLabel, onPressed: onAction!),
        ),
      );
  }

  /// Redraws run one after another so quick changes cannot interleave.
  Future<void> _drawQueue = Future.value();

  /// A new base map drops its images, so arrows and badges are re-registered.
  bool _imagesReady = false;

  /// A searched place becomes the route start (or the destination in A-to-B
  /// mode once a start exists), exactly like tapping the map there.
  Future<void> _onPlacePicked(PlaceResult place) async {
    ref.read(routePlannerProvider.notifier).tapMap(place.point);
    await _controller?.animateCamera(
      CameraUpdate.newLatLngZoom(_latLng(place.point), 14),
    );
  }

  Future<void> _redraw(RoutePlannerState planner) {
    _drawQueue = _drawQueue.then((_) => _drawNow(planner)).catchError((
      Object error,
      StackTrace stack,
    ) {
      debugPrint('Map redraw failed: $error\n$stack');
    });
    return _drawQueue;
  }

  Future<void> _drawNow(RoutePlannerState planner) async {
    final map = _controller;
    if (map == null) return;

    await map.clearLines();

    // Unselected routes first so the selected one is painted on top.
    for (var i = 0; i < planner.routes.length; i++) {
      if (i == planner.selected) continue;
      await _addRoute(map, planner.routes[i], _otherColor, 4, 0.6);
    }
    if (!_imagesReady) {
      await RouteArrows.registerImage(map);
      await RouteMarkers.registerImages(map);
      _imagesReady = true;
    }

    final selected = planner.selectedRoute;
    if (selected != null) {
      await _addRoute(map, selected, _selectedColor, 6, 0.95);
      await RouteArrows.show(map, [
        for (final p in selected.geometry) _latLng(p),
      ]);
    } else {
      await RouteArrows.hide(map);
    }

    // Added last so the badges sit on top of the line and arrows. A loop
    // starts and ends at the same place, so it only gets the start badge.
    final start = planner.start;
    final end = planner.end;
    await RouteMarkers.show(
      map,
      start: start == null ? null : _latLng(start),
      finish: end == null ? null : _latLng(end),
    );
  }

  Future<void> _addRoute(
    MapLibreMapController map,
    PlannedRoute route,
    String color,
    double width,
    double opacity,
  ) => map.addLine(
    LineOptions(
      geometry: [for (final p in route.geometry) _latLng(p)],
      lineColor: color,
      lineWidth: width,
      lineOpacity: opacity,
    ),
  );

  Future<void> _fitTo(PlannedRoute route) async {
    final points = route.geometry;
    if (points.isEmpty) return;

    var south = points.first.lat, north = points.first.lat;
    var west = points.first.lng, east = points.first.lng;
    for (final p in points) {
      south = math.min(south, p.lat);
      north = math.max(north, p.lat);
      west = math.min(west, p.lng);
      east = math.max(east, p.lng);
    }

    await _controller?.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south, west),
          northeast: LatLng(north, east),
        ),
        left: 40,
        right: 40,
        top: 80,
        bottom: 420,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(routePlannerProvider, (previous, next) {
      _redraw(next);
      final becameReady =
          next.status == PlanStatus.ready &&
          previous?.status != PlanStatus.ready;
      if (becameReady && next.selectedRoute != null) {
        _fitTo(next.selectedRoute!);
      }
    });

    return Scaffold(
      body: Stack(
        children: [
          MapLibreMap(
            styleString: MapStyle.styleFor(ref.watch(mapLayerProvider)),
            initialCameraPosition: _initialCamera,
            onMapCreated: (controller) => _controller = controller,
            onStyleLoadedCallback: () {
              // Switching the base map wipes lines, markers and images.
              _imagesReady = false;
              _redraw(ref.read(routePlannerProvider));
              if (!_autoLocated) {
                _autoLocated = true;
                _goToMyLocation(quiet: true);
              }
            },
            onMapClick: (point, latLng) => ref
                .read(routePlannerProvider.notifier)
                .tapMap(GeoPoint(latLng.latitude, latLng.longitude)),
            myLocationEnabled: _locationGranted,
            myLocationTrackingMode: MyLocationTrackingMode.none,
            compassEnabled: true,
          ),
          const Positioned(left: 8, top: 100, child: MapAttribution()),
          Positioned(
            left: 12,
            right: 64,
            top: 44,
            child: PlaceSearchBar(onSelected: _onPlacePicked),
          ),
          const Positioned(right: 12, top: 48, child: MapLayerButton()),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 16, bottom: 12),
                  child: FloatingActionButton(
                    tooltip: 'Lokasi saya',
                    onPressed: _goToMyLocation,
                    child: _locating
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Icon(Icons.my_location),
                  ),
                ),
                const SizedBox(
                  width: double.infinity,
                  child: RoutePlannerPanel(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
