
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';
import '../data/auth_repository.dart';
import '../data/push_repository.dart';
import '../core/dio_client.dart';

class AuthState {
  final AppUser? user;
  final bool initializing;
  final bool loading;
  final String? error;

  /// Password accepted, waiting for the authenticator code (2FA).
  final String? pendingTwoFactorToken;

  const AuthState({
    this.user,
    this.initializing = false,
    this.loading = false,
    this.error,
    this.pendingTwoFactorToken,
  });

  AuthState copyWith({
    AppUser? user,
    bool clearUser = false,
    bool? initializing,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      initializing: initializing ?? this.initializing,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      pendingTwoFactorToken: pendingTwoFactorToken,
    );
  }
}

final authProvider =
    NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

class AuthNotifier extends Notifier<AuthState> {
  AuthRepository get _repo =>
      ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    Future.microtask(_restore);

    return const AuthState(initializing: true);
  }

  // Restore session
  Future<void> _restore() async {
    try {
      final user = await _repo.restoreSession();

      state = AuthState(user: user);
    } catch (e) {
      state = const AuthState();
    }
  }

  // LOGIN
  Future<bool> login(
    String email,
    String password,
  ) async {
    state = state.copyWith(
      loading: true,
      clearError: true,
    );

    try {
      final result = await _repo.login(email, password);

      if (result.needsTwoFactor) {
        // Router opens the "enter your code" page
        state = AuthState(pendingTwoFactorToken: result.twoFactorToken);
      } else {
        state = AuthState(user: result.user);
      }

      return true;
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: apiError(e),
      );

      return false;
    }
  }

  // REGISTER
  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
    String? companyName,
  }) async {
    state = state.copyWith(
      loading: true,
      clearError: true,
    );

    try {
      final user = await _repo.register(
        fullName: fullName,
        email: email,
        password: password,
        role: role,
        companyName: companyName,
      );

      state = AuthState(user: user);

      return true;
    } catch (e) {
      state = state.copyWith(
        loading: false,
        error: apiError(e),
      );

      return false;
    }
  }

  // Clear the error message (e.g. when switching between login/register)
  void clearError() {
    if (state.error != null) {
      state = state.copyWith(clearError: true);
    }
  }

  // LOGOUT
  Future<void> logout() async {
    // Before the token is removed: the server must forget this browser
    await ref.read(pushRepositoryProvider).forgetBrowser();
    await _repo.logout();

    state = const AuthState();
  }

  /// Account settings changed the name / company.
  void updateUser(AppUser user) {
    state = state.copyWith(user: user);
  }

  /// After a password reset the server logs the user in.
  void signedIn(AppUser user) {
    state = AuthState(user: user);
  }

  /// Login / reset gave a 2FA step instead of a session.
  void needsTwoFactor(String token) {
    state = AuthState(pendingTwoFactorToken: token);
  }

  /// Second login step. Returns true when logged in.
  Future<bool> completeTwoFactor(String code) async {
    final token = state.pendingTwoFactorToken;
    if (token == null) return false;

    state = state.copyWith(loading: true, clearError: true);
    try {
      final user = await _repo.loginTwoFactor(token, code);
      state = AuthState(user: user);
      return true;
    } catch (e) {
      state = AuthState(
        pendingTwoFactorToken: token,
        error: apiError(e),
      );
      return false;
    }
  }

  /// Leave the 2FA step (back to the login form).
  void cancelTwoFactor() {
    state = const AuthState();
  }

  /// Account deleted (token already removed by the repository).
  void signedOut() {
    state = const AuthState();
  }
}
