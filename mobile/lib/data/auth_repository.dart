
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dio_client.dart';
import '../core/storage.dart';
import '../models/app_user.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    dio: ref.read(dioProvider),
    storage: ref.read(tokenStorageProvider),
  );
});

class AuthRepository {
  final Dio dio;
  final TokenStorage storage;

  AuthRepository({
    required this.dio,
    required this.storage,
  });

  // Extract data from API response
  Map<String, dynamic> _responseData(dynamic response) {
    if (response is! Map) {
      throw Exception('Réponse serveur invalide.');
    }

    final data = response['data'];

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    return Map<String, dynamic>.from(response);
  }

  // Save token and return user
  Future<AppUser> _handleAuthResponse(dynamic response) async {
    final data = _responseData(response);

    final token = data['token'] ?? data['accessToken'];

    if (token == null || token.toString().isEmpty) {
      throw Exception('Token JWT manquant dans la réponse.');
    }

    final userData = data['user'];

    if (userData is! Map) {
      throw Exception('Informations utilisateur manquantes.');
    }

    final user = AppUser.fromJson(
      Map<String, dynamic>.from(userData),
    );

    await storage.save(token.toString());

    return user;
  }

  /// Logged in, or (2FA on) the token for the second step.
  Future<LoginResult> _loginResult(dynamic response) async {
    final data = _responseData(response);
    if (data['twoFactorRequired'] == true) {
      return LoginResult.needsTwoFactor(data['twoFactorToken'].toString());
    }
    return LoginResult.loggedIn(await _handleAuthResponse(response));
  }

  // LOGIN
  Future<LoginResult> login(
    String email,
    String password,
  ) async {
    final response = await dio.post(
      '/auth/login',
      data: {
        'email': email,
        'password': password,
      },
    );

    return _loginResult(response.data);
  }

  /// Second login step: authenticator code or recovery code.
  Future<AppUser> loginTwoFactor(String twoFactorToken, String code) async {
    final response = await dio.post(
      '/auth/login/2fa',
      data: {'twoFactorToken': twoFactorToken, 'code': code},
    );
    return _handleAuthResponse(response.data);
  }

  // REGISTER
  Future<AppUser> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
    String? companyName,
  }) async {
    final response = await dio.post(
      '/auth/register',
      data: {
        'fullName': fullName,
        'email': email,
        'password': password,
        'role': role,
        if (role == 'recruiter')
          'companyName': companyName,
      },
    );

    return _handleAuthResponse(response.data);
  }

  // RESTORE SESSION
  Future<AppUser?> restoreSession() async {
    final token = await storage.read();

    if (token == null || token.isEmpty) {
      return null;
    }

    try {
      final response = await dio.get('/auth/me');

      final data = _responseData(response.data);

      final userData = data['user'] ?? data;

      if (userData is! Map) {
        throw Exception('Utilisateur invalide.');
      }

      return AppUser.fromJson(
        Map<String, dynamic>.from(userData),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 ||
          e.response?.statusCode == 403) {
        await storage.clear();
        return null;
      }

      rethrow;
    }
  }

  // LOGOUT
  Future<void> logout() async {
    await storage.clear();
  }

  // ---------------- Account ----------------

  AppUser _userOnly(dynamic response) {
    final userData = _responseData(response)['user'];
    if (userData is! Map) throw Exception('Informations utilisateur manquantes.');
    return AppUser.fromJson(Map<String, dynamic>.from(userData));
  }

  /// Change name (and company name for recruiters).
  Future<AppUser> updateAccount({
    required String fullName,
    String? companyName,
  }) async {
    final response = await dio.patch(
      '/account/me',
      data: {'fullName': fullName, 'companyName': ?companyName},
    );
    return _userOnly(response.data);
  }

  /// The server returns a new token (other devices are logged out).
  Future<AppUser> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await dio.patch(
      '/account/password',
      data: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
    return _handleAuthResponse(response.data);
  }

  /// Deletes the account and all its data, then forgets the token.
  Future<void> deleteAccount(String password, {String? code}) async {
    await dio.delete(
      '/account/me',
      data: {'password': password, 'code': ?code},
    );
    await storage.clear();
  }

  // ---------------- Forgot password ----------------

  /// Step 1: the server emails a 6-digit code.
  Future<String> forgotPassword(String email) async {
    final response = await dio.post(
      '/auth/forgot-password',
      data: {'email': email},
    );
    return _responseData(response.data)['message']?.toString() ??
        'Code sent if the account exists.';
  }

  /// Step 2: new password with the code -> logged in (or 2FA step).
  Future<LoginResult> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async {
    final response = await dio.post(
      '/auth/reset-password',
      data: {'email': email, 'code': code, 'password': password},
    );
    return _loginResult(response.data);
  }

  // ---------------- Email verification ----------------

  Future<AppUser> verifyEmail(String code) async {
    final response = await dio.post('/auth/verify-email', data: {'code': code});
    return _userOnly(response.data);
  }

  Future<void> resendVerification() => dio.post('/auth/resend-verification');

  // ---------------- Two-factor authentication ----------------

  Future<TwoFactorSetup> setupTwoFactor() async {
    final data = _responseData((await dio.post('/account/2fa/setup')).data);
    return TwoFactorSetup(
      secret: data['secret'].toString(),
      otpauthUrl: data['otpauthUrl'].toString(),
    );
  }

  /// Returns the updated user and the recovery codes (shown once).
  Future<(AppUser, List<String>)> enableTwoFactor(String code) async {
    final response = await dio.post('/account/2fa/enable', data: {'code': code});
    return (_userOnly(response.data), _codes(response.data));
  }

  Future<AppUser> disableTwoFactor({
    required String password,
    required String code,
  }) async {
    final response = await dio.post(
      '/account/2fa/disable',
      data: {'password': password, 'code': code},
    );
    return _userOnly(response.data);
  }

  Future<List<String>> regenerateRecoveryCodes(String code) async {
    final response = await dio.post(
      '/account/2fa/recovery-codes',
      data: {'code': code},
    );
    return _codes(response.data);
  }

  List<String> _codes(dynamic response) {
    final list = _responseData(response)['recoveryCodes'];
    return list is List ? list.map((e) => e.toString()).toList() : const [];
  }
}
