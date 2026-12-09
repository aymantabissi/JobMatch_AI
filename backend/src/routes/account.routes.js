const express = require('express');
const { body } = require('express-validator');

const {
  updateMe,
  changePassword,
  deleteMe,
  setupTwoFactor,
  enableTwoFactor,
  disableTwoFactor,
  regenerateRecoveryCodes,
} = require('../controllers/account.controller');
const { protect } = require('../middleware/auth.middleware');
const { authLimiter } = require('../middleware/rateLimit.middleware');
const validate = require('../middleware/validate.middleware');
const { strongPassword } = require('../utils/passwordPolicy');

const router = express.Router();

router.use(protect);

router.patch(
  '/me',
  [
    body('fullName')
      .optional()
      .trim()
      .notEmpty()
      .withMessage('Le nom est obligatoire')
      .isLength({ max: 100 }),
    body('companyName').optional().trim().isLength({ max: 120 }),
  ],
  validate,
  updateMe
);

// Rate limited too: the current password could be guessed here
router.patch(
  '/password',
  authLimiter,
  [
    body('currentPassword').notEmpty().withMessage('Mot de passe actuel obligatoire'),
    strongPassword('newPassword'),
  ],
  validate,
  changePassword
);

router.delete(
  '/me',
  authLimiter,
  [body('password').notEmpty().withMessage('Mot de passe obligatoire')],
  validate,
  deleteMe
);

// Two-factor authentication (rate limited: codes could be guessed)
router.post('/2fa/setup', setupTwoFactor);
router.post(
  '/2fa/enable',
  authLimiter,
  [body('code').matches(/^\d{6}$/).withMessage('Le code contient 6 chiffres')],
  validate,
  enableTwoFactor
);
router.post(
  '/2fa/disable',
  authLimiter,
  [
    body('password').notEmpty().withMessage('Mot de passe obligatoire'),
    body('code').trim().notEmpty().withMessage('Code obligatoire'),
  ],
  validate,
  disableTwoFactor
);
router.post(
  '/2fa/recovery-codes',
  authLimiter,
  [body('code').matches(/^\d{6}$/).withMessage('Le code contient 6 chiffres')],
  validate,
  regenerateRecoveryCodes
);

module.exports = router;
