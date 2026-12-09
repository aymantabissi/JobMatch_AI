const User = require('../models/User');
const generateToken = require('../utils/generateToken');
const { deleteUserAndData } = require('../utils/dataCleanup');
const { hashCode, recoveryCode } = require('../utils/codes');
const {
  generateSecret,
  verifyCode,
  otpauthUrl,
  encryptSecret,
  decryptSecret,
} = require('../utils/totp');
const { checkSecondFactor } = require('../utils/twoFactor');
const { formatUser } = require('./auth.controller');

const RECOVERY_CODES = 8;

/** 8 new recovery codes: returned once in clear, stored hashed. */
function newRecoveryCodes(user) {
  const codes = Array.from({ length: RECOVERY_CODES }, recoveryCode);
  user.twoFactorRecoveryCodes = codes.map(hashCode);
  return codes;
}

// PATCH /api/account/me  { fullName, companyName }
exports.updateMe = async (req, res) => {
  try {
    const user = req.user;
    if (req.body.fullName !== undefined) {
      user.fullName = String(req.body.fullName).trim();
    }
    if (user.role === 'recruiter' && req.body.companyName !== undefined) {
      user.companyName = String(req.body.companyName).trim();
    }
    await user.save();

    res.json({ message: 'Compte mis à jour', user: formatUser(user) });
  } catch (error) {
    if (error.name === 'ValidationError') {
      return res.status(400).json({ message: 'Données invalides' });
    }
    console.error('Update account error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// PATCH /api/account/password  { currentPassword, newPassword }
exports.changePassword = async (req, res) => {
  try {
    const user = await User.findById(req.user._id).select('+password');
    if (!(await user.matchPassword(req.body.currentPassword || ''))) {
      return res.status(400).json({ message: 'Mot de passe actuel incorrect' });
    }
    if (req.body.currentPassword === req.body.newPassword) {
      return res
        .status(400)
        .json({ message: "Le nouveau mot de passe doit être différent de l'ancien" });
    }

    user.password = req.body.newPassword; // hashed by the model
    await user.save(); // old tokens (other devices) stop working

    // New token so THIS session stays logged in
    res.json({
      message: 'Mot de passe modifié',
      token: generateToken(user),
      user: formatUser(user),
    });
  } catch (error) {
    console.error('Change password error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// DELETE /api/account/me  { password }  -> deletes the account and its data
exports.deleteMe = async (req, res) => {
  try {
    const user = await User.findById(req.user._id).select('+password');
    if (!(await user.matchPassword(req.body.password || ''))) {
      return res.status(400).json({ message: 'Mot de passe incorrect' });
    }
    if (user.twoFactorEnabled && !(await checkSecondFactor(user._id, req.body.code))) {
      return res.status(400).json({ message: 'Code 2FA incorrect' });
    }

    await deleteUserAndData(user);

    res.json({ message: 'Compte supprimé' });
  } catch (error) {
    console.error('Delete account error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// ---------------------------------------------------------------------------
// Two-factor authentication (authenticator app)
// ---------------------------------------------------------------------------

// POST /api/account/2fa/setup  -> new secret + QR code link (not active yet)
exports.setupTwoFactor = async (req, res) => {
  try {
    const user = await User.findById(req.user._id);
    if (user.twoFactorEnabled) {
      return res.status(400).json({ message: 'La 2FA est déjà activée' });
    }

    const secret = generateSecret();
    user.twoFactorTempSecret = encryptSecret(secret);
    await user.save();

    res.json({
      secret, // for manual entry in the app
      otpauthUrl: otpauthUrl(secret, user.email), // shown as a QR code
    });
  } catch (error) {
    console.error('2FA setup error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// POST /api/account/2fa/enable  { code }  -> proves the app works, turns 2FA on
exports.enableTwoFactor = async (req, res) => {
  try {
    const user = await User.findById(req.user._id).select(
      '+twoFactorTempSecret +twoFactorRecoveryCodes +twoFactorLastStep'
    );
    if (user.twoFactorEnabled) {
      return res.status(400).json({ message: 'La 2FA est déjà activée' });
    }
    if (!user.twoFactorTempSecret) {
      return res.status(400).json({ message: 'Recommencez la configuration' });
    }

    const secret = decryptSecret(user.twoFactorTempSecret);
    const step = verifyCode(secret, req.body.code);
    if (step === null) {
      return res.status(400).json({ message: 'Code incorrect. Vérifiez l\'heure de votre téléphone.' });
    }

    user.twoFactorSecret = user.twoFactorTempSecret;
    user.twoFactorTempSecret = null;
    user.twoFactorEnabled = true;
    user.twoFactorLastStep = step;
    const codes = newRecoveryCodes(user);
    await user.save();

    res.json({
      message: 'Double authentification activée',
      recoveryCodes: codes, // shown ONCE: the user must keep them
      user: formatUser(user),
    });
  } catch (error) {
    console.error('2FA enable error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// POST /api/account/2fa/disable  { password, code }
exports.disableTwoFactor = async (req, res) => {
  try {
    const user = await User.findById(req.user._id).select('+password');
    if (!user.twoFactorEnabled) {
      return res.status(400).json({ message: "La 2FA n'est pas activée" });
    }
    if (!(await user.matchPassword(req.body.password || ''))) {
      return res.status(400).json({ message: 'Mot de passe incorrect' });
    }
    if (!(await checkSecondFactor(user._id, req.body.code))) {
      return res.status(400).json({ message: 'Code 2FA incorrect' });
    }

    await User.updateOne(
      { _id: user._id },
      {
        twoFactorEnabled: false,
        twoFactorSecret: null,
        twoFactorTempSecret: null,
        twoFactorRecoveryCodes: [],
        twoFactorLastStep: -1,
      }
    );
    const updated = await User.findById(user._id);
    res.json({ message: 'Double authentification désactivée', user: formatUser(updated) });
  } catch (error) {
    console.error('2FA disable error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// POST /api/account/2fa/recovery-codes  { code }  -> 8 new codes (old ones die)
exports.regenerateRecoveryCodes = async (req, res) => {
  try {
    if (!req.user.twoFactorEnabled) {
      return res.status(400).json({ message: "La 2FA n'est pas activée" });
    }
    if ((await checkSecondFactor(req.user._id, req.body.code)) !== 'totp') {
      return res.status(400).json({ message: "Code de l'application incorrect" });
    }
    const user = await User.findById(req.user._id).select('+twoFactorRecoveryCodes');
    const codes = newRecoveryCodes(user);
    await user.save();
    res.json({ message: 'Nouveaux codes de secours', recoveryCodes: codes });
  } catch (error) {
    console.error('Recovery codes error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};
