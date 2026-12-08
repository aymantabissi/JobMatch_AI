// Form validators shared by register, account settings and reset password.
// Same rules as the backend (backend/src/utils/passwordPolicy.js).

const minPasswordLength = 8;

String? validatePassword(String? value) {
  final v = value ?? '';
  if (v.length < minPasswordLength) {
    return 'Minimum $minPasswordLength caractères';
  }
  if (!RegExp(r'[A-Za-z]').hasMatch(v)) return 'Au moins une lettre';
  if (!RegExp(r'\d').hasMatch(v)) return 'Au moins un chiffre';
  return null;
}

String? validateEmail(String? value) {
  final v = (value ?? '').trim();
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) {
    return 'Email invalide';
  }
  return null;
}

/// 0 = empty, 1 = weak, 2 = ok, 3 = strong (for the strength bar).
int passwordStrength(String value) {
  if (value.isEmpty) return 0;
  var score = 0;
  if (value.length >= minPasswordLength) score++;
  if (RegExp(r'[A-Za-z]').hasMatch(value) && RegExp(r'\d').hasMatch(value)) {
    score++;
  }
  if (value.length >= 12 || RegExp(r'[^A-Za-z0-9]').hasMatch(value)) score++;
  return score.clamp(1, 3);
}
