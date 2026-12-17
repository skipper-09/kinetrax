import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinetrax/app/app.dart';
import 'package:kinetrax/core/storage/token_store.dart';
import 'package:kinetrax/features/auth/application/auth_controller.dart';
import 'package:kinetrax/features/auth/data/auth_repository.dart';

import '../../helpers/fakes.dart';

Widget _app({String? token, FakeAuthRepository? repo, FakeTokenStore? store}) =>
    ProviderScope(
      overrides: [
        tokenStoreProvider.overrideWithValue(store ?? FakeTokenStore(token)),
        authRepositoryProvider.overrideWithValue(repo ?? FakeAuthRepository()),
      ],
      child: const KineTraxApp(),
    );

void main() {
  testWidgets('shows the login screen when there is no stored token', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('Masuk ke akun Anda'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('a stored token goes straight into the app', (tester) async {
    await tester.pumpWidget(_app(token: 'abc'));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('logging in stores the token and opens the app', (tester) async {
    final store = FakeTokenStore();
    await tester.pumpWidget(_app(store: store));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'a@b.c',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kata sandi'),
      'secret-password',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(store.token, 'new-token');
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('wrong credentials show the server message and stay on login', (
    tester,
  ) async {
    final store = FakeTokenStore();
    await tester.pumpWidget(
      _app(store: store, repo: FakeAuthRepository(failLogin: true)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'a@b.c',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kata sandi'),
      'wrong',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Email atau kata sandi salah.'), findsOneWidget);
    expect(store.token, isNull);
    expect(find.byType(NavigationBar), findsNothing);
  });

  test('sessionExpired signs the user out and clears the token', () async {
    final store = FakeTokenStore('abc');
    final container = ProviderContainer(
      overrides: [
        tokenStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
      ],
    );
    addTearDown(container.dispose);

    container.read(authControllerProvider);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(authControllerProvider).status, AuthStatus.signedIn);

    container.read(authControllerProvider.notifier).sessionExpired();

    expect(container.read(authControllerProvider).status, AuthStatus.signedOut);
    expect(store.token, isNull);
  });

  group('debug skip login', () {
    ProviderContainer make(FakeAuthRepository repo, FakeTokenStore store) {
      final c = ProviderContainer(
        overrides: [
          tokenStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('creates the dev account when it does not exist yet', () async {
      final repo = FakeAuthRepository(failLogin: true);
      final store = FakeTokenStore();
      final c = make(repo, store);

      await c.read(authControllerProvider.notifier).debugSignIn();

      expect(repo.registerCalls, 1);
      expect(store.token, 'new-token');
      final state = c.read(authControllerProvider);
      expect(state.status, AuthStatus.signedIn);
      expect(state.isGuest, isFalse);
    });

    test('falls back to guest mode when the server is unreachable', () async {
      final repo = FakeAuthRepository(offline: true);
      final store = FakeTokenStore();
      final c = make(repo, store);

      await c.read(authControllerProvider.notifier).debugSignIn();

      final state = c.read(authControllerProvider);
      expect(state.status, AuthStatus.signedIn);
      expect(state.isGuest, isTrue);
      expect(store.token, isNull);
    });

    test('a guest is not kicked out by a 401', () async {
      final c = make(FakeAuthRepository(offline: true), FakeTokenStore());
      final notifier = c.read(authControllerProvider.notifier);
      await notifier.debugSignIn();

      notifier.sessionExpired();

      expect(c.read(authControllerProvider).status, AuthStatus.signedIn);
    });
  });
}
