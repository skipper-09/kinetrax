import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/geo/geo_point.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/networking/api_exception.dart';
import '../../../core/sport/sport_type.dart';

/// One sample of the elevation profile.
class ElevationPoint {
  const ElevationPoint({
    required this.distanceMeters,
    required this.elevationMeters,
  });

  factory ElevationPoint.fromJson(Map<String, dynamic> json) => ElevationPoint(
    distanceMeters: (json['d'] as num).toDouble(),
    elevationMeters: (json['e'] as num).toDouble(),
  );

  final double distanceMeters;
  final double elevationMeters;
}

/// A route proposed by the routing engine.
class PlannedRoute {
  const PlannedRoute({
    required this.geometry,
    required this.distanceMeters,
    required this.durationSeconds,
    this.ascentMeters,
    this.descentMeters,
    this.profile = const [],
  });

  factory PlannedRoute.fromJson(Map<String, dynamic> json) => PlannedRoute(
    geometry: [
      for (final p in json['geometry'] as List<dynamic>)
        GeoPoint.fromJson(p as Map<String, dynamic>),
    ],
    distanceMeters: (json['distance_m'] as num).toDouble(),
    durationSeconds: (json['duration_s'] as num).toInt(),
    ascentMeters: (json['ascent_m'] as num?)?.toDouble(),
    descentMeters: (json['descent_m'] as num?)?.toDouble(),
    profile: [
      for (final e in (json['elevation_profile'] as List<dynamic>? ?? const []))
        ElevationPoint.fromJson(e as Map<String, dynamic>),
    ],
  );

  final List<GeoPoint> geometry;
  final double distanceMeters;
  final int durationSeconds;

  /// Null when the routing engine did not return elevation data.
  final double? ascentMeters;
  final double? descentMeters;

  /// Empty when elevation data could not be fetched.
  final List<ElevationPoint> profile;

  bool get hasElevation => ascentMeters != null && profile.length >= 2;

  double get distanceKm => distanceMeters / 1000;
  Duration get duration => Duration(seconds: durationSeconds);
}

class RouteRepository {
  const RouteRepository(this._dio);

  final Dio _dio;

  /// Round trip of about [distanceKm] from [start], or a route to [end].
  Future<List<PlannedRoute>> suggest({
    required SportType sport,
    required GeoPoint start,
    GeoPoint? end,
    double? distanceKm,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/routes/suggestions',
        data: {
          'sport': sport.apiValue,
          'start': start.toJson(),
          if (end != null) 'end': end.toJson() else 'distance_km': distanceKm,
        },
      );
      return [
        for (final r in response.data!['data'] as List<dynamic>)
          PlannedRoute.fromJson(r as Map<String, dynamic>),
      ];
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}

final routeRepositoryProvider = Provider<RouteRepository>(
  (ref) => RouteRepository(ref.watch(dioProvider)),
);
