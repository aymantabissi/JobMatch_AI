// Second factor helpers shared by login, account settings and password reset.
const jwt = require('jsonwebtoken');

const User = require('../models/User');
const { verifyCode, decryptSecret } = require('./totp');
const { hashCode, normalizeRecoveryCode } = require('./codes');

const CHALLENGE_TTL = '5m';

/**
 * Password was correct but 2FA is on: instead of the session token, the user
 * gets a short "challenge" token that only allows POST /auth/login/2fa.
 */
const createChallenge = (user) =>
  jwt.sign({ id: user._id, purpose: '2fa' }, process.env.JWT_SECRET, {
    expiresIn: CHALLENGE_TTL,
  });

/** Returns the user id of a valid challenge token, or null. */
function readChallenge(token) {
  try {
    const payload = jwt.verify(String(token || ''), process.env.JWT_SECRET);
    return payload.purpose === '2fa' ? payload.id : null;
  } catch {
    return null;
  }
}

/**
 * Checks a 6-digit authenticator code OR a recovery code ("7F3A-91C2").
 * Saves what is needed (anti-replay step, used recovery code removed).
 * Returns "totp", "recovery" or null.
 */
async function checkSecondFactor(userId, code) {
  const user = await User.findById(userId).select(
    '+twoFactorSecret +twoFactorRecoveryCodes +twoFactorLastStep'
  );
  if (!user || !user.twoFactorEnabled || !user.twoFactorSecret) return null;

  const value = String(code || '').trim();

  if (/^\d{6}$/.test(value)) {
    const step = verifyCode(decryptSecret(user.twoFactorSecret), value, {
      lastUsedStep: user.twoFactorLastStep,
    });
    if (step === null) return null;
    user.twoFactorLastStep = step; // the same code can't be used twice
    await user.save();
    return 'totp';
  }

  const recovery = normalizeRecoveryCode(value);
  if (!recovery) return null;
  const hash = hashCode(recovery);
  if (!user.twoFactorRecoveryCodes.includes(hash)) return null;
  // Each recovery code works only once
  user.twoFactorRecoveryCodes = user.twoFactorRecoveryCodes.filter((h) => h !== hash);
  await user.save();
  return 'recovery';
}

module.exports = { createChallenge, readChallenge, checkSecondFactor };
