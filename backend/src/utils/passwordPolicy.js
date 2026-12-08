const { body } = require('express-validator');

// Password rules, used by register, change password and reset password.
// (Old accounts with a shorter password can still log in.)
const MIN_LENGTH = 8;

const strongPassword = (field = 'password') =>
  body(field)
    .isString()
    .isLength({ min: MIN_LENGTH, max: 128 })
    .withMessage(`Le mot de passe doit contenir au moins ${MIN_LENGTH} caractères`)
    .matches(/[A-Za-z]/)
    .withMessage('Le mot de passe doit contenir au moins une lettre')
    .matches(/\d/)
    .withMessage('Le mot de passe doit contenir au moins un chiffre');

module.exports = { strongPassword, MIN_LENGTH };
