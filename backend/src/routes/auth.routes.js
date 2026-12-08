const express = require('express');
const { body } = require('express-validator');
const {
  register,
  login,
  getMe,
  forgotPassword,
  resetPassword,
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
