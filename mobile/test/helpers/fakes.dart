import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kinetrax/core/networking/api_exception.dart';
import 'package:kinetrax/core/storage/token_store.dart';
import 'package:kinetrax/features/auth/data/auth_repository.dart';

class FakeTokenStore implements TokenStore {
  FakeTokenStore([this.token]);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String value) async => token = value;

  @override
  Future<void> clear() async => token = null;
}

const testUser = UserProfile(id: 1, name: 'Rider', email: 'rider@example.com');

class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository({this.failLogin = false, this.offline = false})
    : super(Dio());

  bool offline;
  int registerCalls = 0;

  bool failLogin;
  int logoutCalls = 0;

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    if (offline) {
      throw const ApiException(message: 'offline', isNetworkError: true);
    }
    if (failLogin) {
      throw const ApiException(
        message: 'Email atau kata sandi salah.',
        statusCode: 422,
        fieldErrors: {
          'email': ['Email atau kata sandi salah.'],
        },
      );
    }
    return const AuthResult(token: 'new-token', user: testUser);
  }

  @override
  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    registerCalls++;
    return const AuthResult(token: 'new-token', user: testUser);
  }

  @override
  Future<UserProfile> me() async => testUser;

  @override
  Future<void> logout() async => logoutCalls++;
}

/// Overrides that make the app start signed in.
List<Override> signedInOverrides() => [
  tokenStoreProvider.overrideWithValue(FakeTokenStore('stored-token')),
  authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
];

/// Overrides that make the app start on the login screen.
List<Override> signedOutOverrides() => [
  tokenStoreProvider.overrideWithValue(FakeTokenStore()),
  authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
];
