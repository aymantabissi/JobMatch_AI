// Two-factor authentication with an authenticator app (Google Authenticator,
// Microsoft Authenticator, Authy…). Standard TOTP (RFC 6238), written with
// Node's crypto module only:
//   code = last 6 digits of HMAC-SHA1(secret, floor(time / 30 s))
const crypto = require('crypto');

const STEP_SECONDS = 30;
const DIGITS = 6;
const BASE32 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

// ---------------------------------------------------------------- base32

function base32Encode(buffer) {
  let bits = 0;
  let value = 0;
  let out = '';
  for (const byte of buffer) {
    value = (value << 8) | byte;
    bits += 8;
    while (bits >= 5) {
      out += BASE32[(value >>> (bits - 5)) & 31];
      bits -= 5;
    }
  }
  if (bits > 0) out += BASE32[(value << (5 - bits)) & 31];
  return out;
}

function base32Decode(text) {
  const clean = String(text).toUpperCase().replace(/[^A-Z2-7]/g, '');
  let bits = 0;
  let value = 0;
  const bytes = [];
  for (const char of clean) {
    value = (value << 5) | BASE32.indexOf(char);
    bits += 5;
    if (bits >= 8) {
      bytes.push((value >>> (bits - 8)) & 255);
      bits -= 8;
    }
  }
  return Buffer.from(bytes);
}

// ---------------------------------------------------------------- TOTP

/** New random secret (160 bits), base32 like authenticator apps expect. */
const generateSecret = () => base32Encode(crypto.randomBytes(20));

/** 6-digit code for a given time step. */
function codeAt(secret, step) {
  const counter = Buffer.alloc(8);
  counter.writeBigUInt64BE(BigInt(step));
  const hmac = crypto.createHmac('sha1', base32Decode(secret)).update(counter).digest();
  const offset = hmac[hmac.length - 1] & 0x0f;
  const number = (hmac.readUInt32BE(offset) & 0x7fffffff) % 10 ** DIGITS;
  return String(number).padStart(DIGITS, '0');
}

const currentStep = (now = Date.now()) => Math.floor(now / 1000 / STEP_SECONDS);

/**
 * Checks a code. Accepts the previous / next 30 s window (phone clock a bit
 * off). Returns the matching time step, or null.
 * `lastUsedStep`: a code already used cannot be used again (replay).
 */
function verifyCode(secret, code, { lastUsedStep = -1, now = Date.now() } = {}) {
  if (!/^\d{6}$/.test(String(code || ''))) return null;
  const step = currentStep(now);
  for (const s of [step - 1, step, step + 1]) {
    if (s <= lastUsedStep) continue;
    const expected = Buffer.from(codeAt(secret, s));
    if (crypto.timingSafeEqual(expected, Buffer.from(String(code)))) return s;
  }
  return null;
}

/** Link shown as a QR code: the app adds the account by scanning it. */
const otpauthUrl = (secret, email, issuer = 'JobMatch AI') =>
  `otpauth://totp/${encodeURIComponent(`${issuer}:${email}`)}` +
  `?secret=${secret}&issuer=${encodeURIComponent(issuer)}` +
  `&algorithm=SHA1&digits=${DIGITS}&period=${STEP_SECONDS}`;

// ---------------------------------------------------------------- storage

// The TOTP secret is stored ENCRYPTED (AES-256-GCM): a database leak alone
// does not give the codes. Key: TWO_FACTOR_KEY, or derived from JWT_SECRET.
const key = () =>
  crypto
    .createHash('sha256')
    .update(process.env.TWO_FACTOR_KEY || `2fa:${process.env.JWT_SECRET}`)
    .digest();

function encryptSecret(secret) {
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv('aes-256-gcm', key(), iv);
  const data = Buffer.concat([cipher.update(secret, 'utf8'), cipher.final()]);
  return [iv, cipher.getAuthTag(), data].map((b) => b.toString('base64')).join('.');
}

function decryptSecret(stored) {
  const [iv, tag, data] = String(stored).split('.').map((p) => Buffer.from(p, 'base64'));
  const decipher = crypto.createDecipheriv('aes-256-gcm', key(), iv);
  decipher.setAuthTag(tag);
  return Buffer.concat([decipher.update(data), decipher.final()]).toString('utf8');
}

module.exports = {
  generateSecret,
  codeAt,
  currentStep,
  verifyCode,
  otpauthUrl,
  encryptSecret,
  decryptSecret,
  base32Encode,
  base32Decode,
};
