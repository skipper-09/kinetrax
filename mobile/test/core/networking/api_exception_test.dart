import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/core/networking/api_exception.dart';

void main() {
  final requestOptions = RequestOptions(path: '/auth/login');

  test('maps a Laravel validation response', () {
    final exception = ApiException.fromDioException(
      DioException(
        requestOptions: requestOptions,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 422,
          data: <String, dynamic>{
            'message': 'These credentials do not match our records.',
            'errors': <String, dynamic>{
              'email': <dynamic>['These credentials do not match our records.'],
            },
          },
        ),
      ),
    );

    expect(exception.isValidationError, isTrue);
    expect(exception.message, 'These credentials do not match our records.');
    expect(exception.fieldErrors['email'], hasLength(1));
  });

  test('maps a missing response to a network error', () {
    final exception = ApiException.fromDioException(
      DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.connectionError,
      ),
    );

    expect(exception.isNetworkError, isTrue);
    expect(exception.statusCode, isNull);
  });

  test('flags unauthenticated responses', () {
    final exception = ApiException.fromDioException(
      DioException(
        requestOptions: requestOptions,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 401,
          data: <String, dynamic>{'message': 'Unauthenticated.'},
        ),
      ),
    );

    expect(exception.isUnauthenticated, isTrue);
  });
}
