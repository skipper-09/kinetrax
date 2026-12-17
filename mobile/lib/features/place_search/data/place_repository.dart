import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/geo/geo_point.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/networking/api_exception.dart';

class PlaceResult {
  const PlaceResult({
    required this.name,
    required this.address,
    required this.point,
    required this.type,
  });

  factory PlaceResult.fromJson(Map<String, dynamic> json) => PlaceResult(
    name: json['name'] as String,
    address: (json['address'] as String?) ?? '',
    point: GeoPoint(
      (json['lat'] as num).toDouble(),
      (json['lng'] as num).toDouble(),
    ),
    type: (json['type'] as String?) ?? 'place',
  );

  final String name;
  final String address;
  final GeoPoint point;
  final String type;
}

class PlaceRepository {
  const PlaceRepository(this._dio);

  final Dio _dio;

  Future<List<PlaceResult>> search(String query) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/places/search',
        queryParameters: {'q': query},
      );
      return [
        for (final p in response.data!['data'] as List<dynamic>)
          PlaceResult.fromJson(p as Map<String, dynamic>),
      ];
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}

final placeRepositoryProvider = Provider<PlaceRepository>(
  (ref) => PlaceRepository(ref.watch(dioProvider)),
);
