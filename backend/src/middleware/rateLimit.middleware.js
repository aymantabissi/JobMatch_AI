const { rateLimit } = require('express-rate-limit');

const MINUTE = 60 * 1000;

// JSON message like the rest of the API
const handler = (message) => (req, res) =>
  res.status(429).json({ message });

// Login / register: 10 tries per 15 minutes per IP (stops brute force)
const authLimiter = rateLimit({
  windowMs: 15 * MINUTE,
  limit: Number(process.env.AUTH_RATE_LIMIT) || 10,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  skipSuccessfulRequests: true, // only failed attempts count
  handler: handler('Trop de tentatives. Réessayez dans 15 minutes.'),
});

// Forgot / reset password: 5 per 15 minutes per IP (stops email spam and
// guessing the 6-digit code)
const resetLimiter = rateLimit({
  windowMs: 15 * MINUTE,
  limit: Number(process.env.RESET_RATE_LIMIT) || 5,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  handler: handler('Trop de demandes. Réessayez dans 15 minutes.'),
});

module.exports = { authLimiter, resetLimiter };
