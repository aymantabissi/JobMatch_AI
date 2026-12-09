const express = require('express');
const { body } = require('express-validator');
const {
  register,
  login,
  getMe,
  forgotPassword,
  resetPassword,
  loginTwoFactor,
  verifyEmail,
  resendVerification,
} = require('../controllers/auth.controller');
const { protect } = require('../middleware/auth.middleware');
const { authLimiter, resetLimiter } = require('../middleware/rateLimit.middleware');
const validate = require('../middleware/validate.middleware');
const { strongPassword } = require('../utils/passwordPolicy');

const router = express.Router();

router.post(
  '/register',
  authLimiter,
  [
    body('fullName').trim().notEmpty().withMessage('Le nom est obligatoire'),
    body('email').isEmail().withMessage('Email invalide'),
    strongPassword('password'),
  ],
  validate,
  register
);

router.post(
  '/login',
  authLimiter,
  [
    body('email').isEmail().withMessage('Email invalide'),
    body('password').notEmpty().withMessage('Mot de passe obligatoire'),
  ],
  validate,
  login
);

router.get('/me', protect, getMe);

// Second step of the login when 2FA is on (6-digit code or recovery code)
router.post(
  '/login/2fa',
  authLimiter,
  [
    body('twoFactorToken').notEmpty().withMessage('Session expirée'),
    body('code').trim().notEmpty().withMessage('Code obligatoire'),
  ],
  validate,
  loginTwoFactor
);

// Email verification after sign-up
router.post(
  '/verify-email',
  protect,
  authLimiter,
  [body('code').matches(/^\d{6}$/).withMessage('Le code contient 6 chiffres')],
  validate,
  verifyEmail
);
router.post('/resend-verification', protect, resetLimiter, resendVerification);

// Forgot password: 1) receive a code by email  2) reset with the code
router.post(
  '/forgot-password',
  resetLimiter,
  [body('email').isEmail().withMessage('Email invalide')],
  validate,
  forgotPassword
);

router.post(
  '/reset-password',
  resetLimiter,
  [
    body('email').isEmail().withMessage('Email invalide'),
    body('code')
      .matches(/^\d{6}$/)
      .withMessage('Le code contient 6 chiffres'),
    strongPassword('password'),
  ],
  validate,
  resetPassword
);

module.exports = router;
