// One-time codes: email verification, password reset, 2FA recovery codes.
// Codes are never stored in clear: only their SHA-256 hash.
const crypto = require('crypto');

const hashCode = (code) =>
  crypto.createHash('sha256').update(String(code)).digest('hex');

/** Random 6-digit code, e.g. "048213". */
const sixDigitCode = () => String(crypto.randomInt(0, 1000000)).padStart(6, '0');

/** Constant-time comparison of a code with a stored hash. */
function matchesHash(code, storedHash) {
  if (!storedHash) return false;
  const given = Buffer.from(hashCode(code));
  const stored = Buffer.from(storedHash);
  return given.length === stored.length && crypto.timingSafeEqual(given, stored);
}

/** 2FA recovery code, e.g. "7F3A-91C2" (shown once to the user). */
const recoveryCode = () => {
  const hex = crypto.randomBytes(4).toString('hex').toUpperCase();
  return `${hex.slice(0, 4)}-${hex.slice(4)}`;
};

/** "7f3a 91c2" / "7F3A91C2" -> "7F3A-91C2" */
const normalizeRecoveryCode = (code) => {
  const clean = String(code || '').toUpperCase().replace(/[^0-9A-F]/g, '');
  return clean.length === 8 ? `${clean.slice(0, 4)}-${clean.slice(4)}` : '';
};

module.exports = {
  hashCode,
  sixDigitCode,
  matchesHash,
  recoveryCode,
  normalizeRecoveryCode,
};
