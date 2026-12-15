import 'package:dio/dio.dart';

/// Normalized error raised by the API layer.
///
/// The backend returns `{"message": "...", "errors": {"field": ["..."]}}`.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
    this.isNetworkError = false,
  });

  factory ApiException.fromDioException(DioException exception) {
    final response = exception.response;

    if (response == null) {
      return const ApiException(
        message: 'Tidak dapat terhubung ke server. Periksa koneksi internet.',
        isNetworkError: true,
      );
    }

    final data = response.data;
    var message = 'Terjadi kesalahan pada server.';
    final fieldErrors = <String, List<String>>{};

    if (data is Map<String, dynamic>) {
      final rawMessage = data['message'];
      if (rawMessage is String && rawMessage.isNotEmpty) {
        message = rawMessage;
      }

      final rawErrors = data['errors'];
      if (rawErrors is Map<String, dynamic>) {
        rawErrors.forEach((field, value) {
          if (value is List<dynamic>) {
            fieldErrors[field] = value.whereType<String>().toList();
          }
        });
      }
    }

    return ApiException(
      message: message,
      statusCode: response.statusCode,
      fieldErrors: fieldErrors,
    );
  }

  final String message;
  final int? statusCode;
  final Map<String, List<String>> fieldErrors;
  final bool isNetworkError;

  bool get isUnauthenticated => statusCode == 401;

  bool get isValidationError => statusCode == 422;

  @override
  String toString() => 'ApiException($statusCode): $message';
}
