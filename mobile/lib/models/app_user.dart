class AppUser {
  final String id;
  final String fullName;
  final String email;
  final String role;
  final String? companyName;

  /// False right after sign-up, until the 6-digit email code is entered.
  final bool emailVerified;

  /// Login asks for an authenticator-app code.
  final bool twoFactorEnabled;

  const AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.companyName,
    this.emailVerified = true,
    this.twoFactorEnabled = false,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      fullName: json['fullName']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'candidate',
      companyName: json['companyName']?.toString(),
      // Older backends don't send it: treat as verified
      emailVerified: json['emailVerified'] != false,
      twoFactorEnabled: json['twoFactorEnabled'] == true,
    );
  }

  AppUser copyWith({bool? emailVerified, bool? twoFactorEnabled}) => AppUser(
        id: id,
        fullName: fullName,
        email: email,
        role: role,
        companyName: companyName,
        emailVerified: emailVerified ?? this.emailVerified,
        twoFactorEnabled: twoFactorEnabled ?? this.twoFactorEnabled,
      );

  String get firstName {
    final name = fullName.trim();

    if (name.isEmpty) return '';

    return name.split(' ').first;
  }
}

/// Result of a login / password reset: either logged in ([user]) or the
/// password was right and an authenticator code is needed ([twoFactorToken]).
class LoginResult {
  final AppUser? user;
  final String? twoFactorToken;

  const LoginResult.loggedIn(AppUser this.user) : twoFactorToken = null;
  const LoginResult.needsTwoFactor(String this.twoFactorToken) : user = null;

  bool get needsTwoFactor => twoFactorToken != null;
}

/// Data to show while setting up 2FA.
class TwoFactorSetup {
  final String secret; // to type manually in the app
  final String otpauthUrl; // shown as a QR code

  const TwoFactorSetup({required this.secret, required this.otpauthUrl});
}
