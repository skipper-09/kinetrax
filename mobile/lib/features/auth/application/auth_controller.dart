import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/storage/token_store.dart';
import '../data/auth_repository.dart';

enum AuthStatus { loading, signedOut, signedIn }

class AuthState {
  const AuthState({required this.status, this.user, this.isGuest = false});

  const AuthState.loading() : this(status: AuthStatus.loading);
  const AuthState.signedOut() : this(status: AuthStatus.signedOut);

  final AuthStatus status;

  /// Debug-only session without a server account or token.
  final bool isGuest;

  /// Null when signed in from a stored token while the server is unreachable.
  final UserProfile? user;
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(_restore);
    return const AuthState.loading();
  }

  /// Uses a stored token if there is one, validating it with the server.
  Future<void> _restore() async {
    final token = await ref.read(tokenStoreProvider).read();
    if (token == null) {
      state = const AuthState.signedOut();
      return;
    }

    try {
      final user = await ref.read(authRepositoryProvider).me();
      state = AuthState(status: AuthStatus.signedIn, user: user);
    } on ApiException catch (e) {
      if (e.isUnauthenticated) {
        await ref.read(tokenStoreProvider).clear();
        state = const AuthState.signedOut();
      } else {
        // Offline or server hiccup: keep the session so the app stays usable.
        state = const AuthState(status: AuthStatus.signedIn);
      }
    }
  }

  /// Throws [ApiException] on failure so the form can show field errors.
  Future<void> login({required String email, required String password}) async {
    final result = await ref
        .read(authRepositoryProvider)
        .login(email: email, password: password);
    await _accept(result);
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final result = await ref
        .read(authRepositoryProvider)
        .register(name: name, email: email, password: password);
    await _accept(result);
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    await ref.read(tokenStoreProvider).clear();
    state = const AuthState.signedOut();
  }

  static const _devEmail = 'dev@kinetrax.test';
  static const _devPassword = 'dev-password-123';

  /// Debug builds only: skip the login form.
  ///
  /// Signs in with a throw-away test account (created on first use) so API
  /// calls work. If the server cannot be reached, continues as a guest so the
  /// screens can still be explored.
  Future<void> debugSignIn() async {
    if (!kDebugMode) return;

    final repo = ref.read(authRepositoryProvider);
    try {
      try {
        await _accept(
          await repo.login(email: _devEmail, password: _devPassword),
        );
      } on ApiException catch (e) {
        if (e.isNetworkError || !e.isValidationError) rethrow;
        // Account does not exist yet.
        await _accept(
          await repo.register(
            name: 'Dev Tester',
            email: _devEmail,
            password: _devPassword,
          ),
        );
      }
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;
      state = const AuthState(status: AuthStatus.signedIn, isGuest: true);
    }
  }

  /// Called by the HTTP layer when the server rejects the token.
  void sessionExpired() {
    if (state.status != AuthStatus.signedIn || state.isGuest) return;
    ref.read(tokenStoreProvider).clear();
    state = const AuthState.signedOut();
  }

  Future<void> _accept(AuthResult result) async {
    await ref.read(tokenStoreProvider).write(result.token);
    state = AuthState(status: AuthStatus.signedIn, user: result.user);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
