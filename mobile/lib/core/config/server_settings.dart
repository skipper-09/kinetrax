import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_config.dart';

/// Persists a user-chosen API address (debug builds only).
class ServerUrlStore {
  const ServerUrlStore([this._storage = const FlutterSecureStorage()]);

  static const _key = 'api_base_url_override';
  final FlutterSecureStorage _storage;

  Future<String?> read() => _storage.read(key: _key);
  Future<void> write(String url) => _storage.write(key: _key, value: url);
  Future<void> clear() => _storage.delete(key: _key);
}

final serverUrlStoreProvider = Provider<ServerUrlStore>(
  (ref) => const ServerUrlStore(),
);

/// The API base URL in use. Defaults to the build-time `API_BASE_URL`, and can
/// be changed at runtime so a real phone does not need a rebuild to point at
/// the dev server.
class ApiBaseUrlNotifier extends Notifier<String> {
  ApiBaseUrlNotifier({String? initial}) : _initial = initial;

  final String? _initial;

  @override
  String build() => _initial ?? AppConfig.fromEnvironment().apiBaseUrl;

  /// Whether [url] is a usable http(s) address.
  static bool isValid(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  Future<void> update(String url) async {
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (!isValid(clean)) {
      throw ArgumentError.value(url, 'url', 'Alamat tidak valid');
    }
    await ref.read(serverUrlStoreProvider).write(clean);
    state = clean;
  }

  Future<void> reset() async {
    await ref.read(serverUrlStoreProvider).clear();
    state = AppConfig.fromEnvironment().apiBaseUrl;
  }
}

final apiBaseUrlProvider = NotifierProvider<ApiBaseUrlNotifier, String>(
  ApiBaseUrlNotifier.new,
);

/// Result of probing a server address.
class ConnectionCheck {
  const ConnectionCheck({required this.reachable, required this.message});

  final bool reachable;
  final String message;
}

/// Any HTTP answer, even a 404, proves the phone can reach the server.
Future<ConnectionCheck> checkConnection(String baseUrl, {Dio? client}) async {
  final dio =
      client ??
      Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
          validateStatus: (_) => true,
          headers: const {'Accept': 'application/json'},
        ),
      );

  try {
    final response = await dio.get<void>('$baseUrl/does-not-exist');
    return ConnectionCheck(
      reachable: true,
      message: 'Server terjangkau (HTTP ${response.statusCode}).',
    );
  } on DioException catch (e) {
    final answered = e.response;
    if (answered != null) {
      // The server replied (e.g. 404 for our probe path): it is reachable.
      return ConnectionCheck(
        reachable: true,
        message: 'Server terjangkau (HTTP ${answered.statusCode}).',
      );
    }

    final reason = switch (e.type) {
      DioExceptionType.connectionTimeout || DioExceptionType.receiveTimeout =>
        'waktu habis. Periksa IP dan pastikan HP satu Wi-Fi dengan komputer.',
      DioExceptionType.connectionError =>
        'koneksi ditolak. Pastikan server jalan dengan --host=0.0.0.0.',
      _ => e.message ?? 'kesalahan tidak diketahui',
    };
    return ConnectionCheck(
      reachable: false,
      message: 'Tidak terjangkau: $reason',
    );
  }
}
