
const jwt = require('jsonwebtoken');
const User = require('../models/User');

const ALLOWED_BEFORE_VERIFICATION = ['/api/auth/', '/api/account/'];

// Protect routes using JWT
exports.protect = async (req, res, next) => {
  try {
    const header = req.headers.authorization;

    if (!header || !header.startsWith('Bearer ')) {
      return res.status(401).json({
        message: 'Non autorisé, token manquant',
      });
    }

    const token = header.split(' ')[1];

    const decoded = jwt.verify(
      token,
      process.env.JWT_SECRET
    );

    // Special-purpose tokens (2FA step, CV links) are NOT sessions
    if (decoded.purpose) {
      return res.status(401).json({ message: 'Token invalide ou expiré' });
    }

    const user = await User.findById(decoded.id);

    if (!user) {
      return res.status(401).json({
        message: 'Utilisateur introuvable',
      });
    }

    // Password changed after this token was created: log in again
    if (user.tokenIsOutdated(decoded.iat)) {
      return res.status(401).json({
        message: 'Session expirée, reconnectez-vous',
      });
    }

    // Suspended by an admin: the open sessions stop working right away
    if (user.suspended) {
      return res.status(403).json({
        code: 'ACCOUNT_SUSPENDED',
        message: 'Votre compte a été suspendu. Contactez le support.',
      });
    }

    // Email not verified yet: only the auth / account routes are allowed
    // (verify the code, resend it, change settings, delete the account)
    if (
      user.emailVerified === false &&
      !ALLOWED_BEFORE_VERIFICATION.some((p) => req.originalUrl.startsWith(p))
    ) {
      return res.status(403).json({
        code: 'EMAIL_NOT_VERIFIED',
        message: 'Vérifiez votre adresse email pour continuer',
      });
    }

    req.user = user;

    next();

  } catch (error) {
    return res.status(401).json({
      message: 'Token invalide ou expiré',
    });
  }
};

// Authorize user according to role
exports.authorize = (...roles) => {
  return (req, res, next) => {

    if (!req.user || !roles.includes(req.user.role)) {
      return res.status(403).json({
        message: 'Accès refusé',
      });
    }

    next();
  };
};

// Like "protect", but never blocks: public routes (job list) use it to
// know who is calling when a token is sent (e.g. to add match scores).
exports.optionalAuth = async (req, res, next) => {
  try {
    const header = req.headers.authorization;
    if (header && header.startsWith('Bearer ')) {
      const decoded = jwt.verify(header.split(' ')[1], process.env.JWT_SECRET);
      // Special-purpose tokens (2FA step, CV links) are not sessions
      const user = decoded.purpose ? null : await User.findById(decoded.id);
      // Unverified accounts browse like visitors
      if (
        user &&
        !user.tokenIsOutdated(decoded.iat) &&
        user.emailVerified !== false &&
        //admin blokah 
        !user.suspended
      ) {
        req.user = user;
      }
    }
  } catch (error) {
    // invalid / expired token: continue as a visitor
  }
  next();
};
