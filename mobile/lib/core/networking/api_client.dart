import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/application/auth_controller.dart';
import '../config/server_settings.dart';
import '../storage/token_store.dart';

/// Shared HTTP client for the KineTrax REST API.
///
/// Adds the bearer token to every request and signs the user out when the
/// server says the token is no longer valid.
final dioProvider = Provider<Dio>((ref) {
  final baseUrl = ref.watch(apiBaseUrlProvider);

  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
      headers: const {'Accept': 'application/json'},
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await ref.read(tokenStoreProvider).read();
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) {
        final isAuthCall = error.requestOptions.path.contains('/auth/');
        if (error.response?.statusCode == 401 && !isAuthCall) {
          ref.read(authControllerProvider.notifier).sessionExpired();
        }
        handler.next(error);
      },
    ),
  );

  return dio;
});
