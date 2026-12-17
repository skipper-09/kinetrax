import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/app/app.dart';
import 'package:kinetrax/core/config/server_settings.dart';
import 'package:kinetrax/core/networking/api_client.dart';

import '../../helpers/fakes.dart';

class _FailingAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) => throw DioException(
    requestOptions: options,
    type: DioExceptionType.connectionError,
  );

  @override
  void close({bool force = false}) {}
}

class _StatusAdapter implements HttpClientAdapter {
  _StatusAdapter(this.status);

  final int status;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString('{}', status);

  @override
  void close({bool force = false}) {}
}

class FakeServerUrlStore implements ServerUrlStore {
  String? saved;

  @override
  Future<String?> read() async => saved;

  @override
  Future<void> write(String url) async => saved = url;

  @override
  Future<void> clear() async => saved = null;
}

void main() {
  late FakeServerUrlStore store;
  late ProviderContainer container;

  setUp(() {
    store = FakeServerUrlStore();
    container = ProviderContainer(
      overrides: [serverUrlStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
  });

  test('validates http(s) addresses', () {
    expect(
      ApiBaseUrlNotifier.isValid('http://192.168.1.53:8001/api/v1'),
      isTrue,
    );
    expect(
      ApiBaseUrlNotifier.isValid('https://api.example.com/api/v1'),
      isTrue,
    );
    expect(ApiBaseUrlNotifier.isValid('192.168.1.53:8001'), isFalse);
    expect(ApiBaseUrlNotifier.isValid('ftp://example.com'), isFalse);
    expect(ApiBaseUrlNotifier.isValid(''), isFalse);
  });

  test('update normalises, persists and rebuilds the HTTP client', () async {
    final before = container.read(dioProvider).options.baseUrl;
    expect(before, contains('10.0.2.2'));

    await container
        .read(apiBaseUrlProvider.notifier)
        .update('  http://192.168.1.53:8001/api/v1/  ');

    expect(
      container.read(apiBaseUrlProvider),
      'http://192.168.1.53:8001/api/v1',
    );
    expect(store.saved, 'http://192.168.1.53:8001/api/v1');
    // The client the app actually uses now points at the new server.
    expect(
      container.read(dioProvider).options.baseUrl,
      'http://192.168.1.53:8001/api/v1',
    );
  });

  test('rejects an invalid address without saving it', () async {
    await expectLater(
      container.read(apiBaseUrlProvider.notifier).update('not a url'),
      throwsArgumentError,
    );
    expect(store.saved, isNull);
    expect(container.read(apiBaseUrlProvider), contains('10.0.2.2'));
  });

  test(
    'reset goes back to the default and forgets the saved address',
    () async {
      await container
          .read(apiBaseUrlProvider.notifier)
          .update('http://192.168.1.53:8001/api/v1');

      await container.read(apiBaseUrlProvider.notifier).reset();

      expect(store.saved, isNull);
      expect(container.read(apiBaseUrlProvider), contains('10.0.2.2'));
    },
  );

  test('an unreachable server is reported, not thrown', () async {
    final client = Dio()..httpClientAdapter = _FailingAdapter();

    final result = await checkConnection(
      'http://192.168.1.53:8001/api/v1',
      client: client,
    );

    expect(result.reachable, isFalse);
    expect(result.message, startsWith('Tidak terjangkau'));
    expect(result.message, contains('0.0.0.0'));
  });

  test('any HTTP answer counts as reachable, even a 404', () async {
    final client = Dio()..httpClientAdapter = _StatusAdapter(404);

    final result = await checkConnection(
      'http://192.168.1.53:8001/api/v1',
      client: client,
    );

    expect(result.reachable, isTrue);
    expect(result.message, contains('404'));
  });

  testWidgets('login screen lets you change the server address', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serverUrlStoreProvider.overrideWithValue(store),
          ...signedOutOverrides(),
        ],
        child: const KineTraxApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Alamat server'));
    await tester.tap(find.text('Alamat server'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'http://192.168.1.53:8001/api/v1',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();

    expect(store.saved, 'http://192.168.1.53:8001/api/v1');
    expect(find.text('http://192.168.1.53:8001/api/v1'), findsOneWidget);
  });
}
