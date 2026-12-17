import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/networking/api_exception.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    id: json['id'] as int,
    name: json['name'] as String,
    email: json['email'] as String,
  );

  final int id;
  final String name;
  final String email;
}

class AuthResult {
  const AuthResult({required this.token, required this.user});

  final String token;
  final UserProfile user;
}

class AuthRepository {
  const AuthRepository(this._dio);

  final Dio _dio;

  static const _deviceName = 'KineTrax Mobile';

  Future<AuthResult> login({required String email, required String password}) =>
      _authenticate('/auth/login', {
        'email': email,
        'password': password,
        'device_name': _deviceName,
      });

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
  }) => _authenticate('/auth/register', {
    'name': name,
    'email': email,
    'password': password,
    'password_confirmation': password,
    'device_name': _deviceName,
  });

  Future<UserProfile> me() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/me');
      final data = response.data!;
      return UserProfile.fromJson(
        (data['data'] as Map<String, dynamic>?) ?? data,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post<void>('/auth/logout');
    } on DioException {
      // The local token is discarded regardless of the server's answer.
    }
  }

  Future<AuthResult> _authenticate(
    String path,
    Map<String, Object?> body,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(path, data: body);
      final data = response.data!;
      return AuthResult(
        token: data['token'] as String,
        user: UserProfile.fromJson(data['user'] as Map<String, dynamic>),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(dioProvider)),
);
