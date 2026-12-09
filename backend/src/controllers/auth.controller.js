const User = require('../models/User');
const generateToken = require('../utils/generateToken');
const { sendMail } = require('../utils/mailer');
const { hashCode, sixDigitCode, matchesHash } = require('../utils/codes');
const {
  createChallenge,
  readChallenge,
  checkSecondFactor,
} = require('../utils/twoFactor');

const CODE_TTL = 15 * 60 * 1000; // 15 minutes (reset + email verification)
const MAX_ATTEMPTS = 5;

const formatUser = (user) => ({
  id: user._id,
  fullName: user.fullName,
  email: user.email,
  role: user.role,
  companyName: user.companyName,
  emailVerified: user.emailVerified !== false,
  twoFactorEnabled: Boolean(user.twoFactorEnabled),
});

const SUSPENDED = {
  code: 'ACCOUNT_SUSPENDED',
  message: 'Votre compte a été suspendu. Contactez le support.',
};

/** Logged in: session token + user (never for a suspended account). */
const session = (res, user, message, status = 200) => {
  if (user.suspended) return res.status(403).json(SUSPENDED);
  // Shown to the admin ("last sign-in"); must not slow down the login
  User.updateOne({ _id: user._id }, { lastLoginAt: new Date() }).catch(() => {});
  return res
    .status(status)
    .json({ message, token: generateToken(user), user: formatUser(user) });
};

/** Password ok but 2FA on: ask for the authenticator code. */
const twoFactorStep = (res, user, message) => {
  if (user.suspended) return res.status(403).json(SUSPENDED);
  return res.json({
    message,
    twoFactorRequired: true,
    twoFactorToken: createChallenge(user),
  });
};

/** Creates a new verification code and emails it. */
async function sendVerificationCode(user) {
  const code = sixDigitCode();
  user.verifyCodeHash = hashCode(code);
  user.verifyCodeExpires = new Date(Date.now() + CODE_TTL);
  user.verifyAttempts = 0;
  await user.save();

  await sendMail({
    to: user.email,
    subject: 'JobMatch AI - Confirmez votre email',
    text:
      `Bonjour ${user.fullName},\n\n` +
      `Bienvenue sur JobMatch AI ! Votre code de vérification : ${code}\n` +
      `Il est valable 15 minutes.\n\n` +
      `Si vous n'avez pas créé de compte, ignorez cet email.`,
  });
}

// POST /api/auth/register
exports.register = async (req, res) => {
  try {
    const { fullName, email, password, role, companyName } = req.body;

    const exists = await User.findOne({ email });
    if (exists) {
      return res.status(400).json({ message: 'Cet email est déjà utilisé' });
    }

    // Sécurité: ma-khellich l-user ykhtar "admin" mn register
    const safeRole = role === 'recruiter' ? 'recruiter' : 'candidate';

    if (safeRole === 'recruiter' && !companyName) {
      return res
        .status(400)
        .json({ message: "Le nom de l'entreprise est obligatoire pour un recruteur" });
    }

    const user = await User.create({
      fullName,
      email,
      password,
      role: safeRole,
      companyName: safeRole === 'recruiter' ? companyName : undefined,
      emailVerified: false,
    });

    // Logged in, but the app asks for the email code before anything else
    await sendVerificationCode(user);
    session(res, user, 'Compte créé. Un code de vérification a été envoyé par email.', 201);
  } catch (error) {
    console.error('Register error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// POST /api/auth/login
exports.login = async (req, res) => {
  try {
    const { email, password } = req.body;

    // password fih select:false, khassna nzidouh b +password
    const user = await User.findOne({ email }).select('+password');
    if (!user || !(await user.matchPassword(password))) {
      return res.status(401).json({ message: 'Email ou mot de passe incorrect' });
    }

    if (user.twoFactorEnabled) {
      return twoFactorStep(res, user, 'Code de vérification requis');
    }
    session(res, user, 'Connexion réussie');
  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// POST /api/auth/login/2fa  { twoFactorToken, code }
// code = 6 digits from the authenticator app, or a recovery code
exports.loginTwoFactor = async (req, res) => {
  try {
    const userId = readChallenge(req.body.twoFactorToken);
    if (!userId) {
      return res
        .status(401)
        .json({ message: 'Session expirée, reconnectez-vous avec votre mot de passe' });
    }

    const method = await checkSecondFactor(userId, req.body.code);
    if (!method) {
      return res.status(400).json({ message: 'Code incorrect' });
    }

    const user = await User.findById(userId);
    session(
      res,
      user,
      method === 'recovery'
        ? 'Connexion réussie (code de secours utilisé)'
        : 'Connexion réussie'
    );
  } catch (error) {
    console.error('Login 2FA error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// GET /api/auth/me
exports.getMe = async (req, res) => {
  res.json({ user: formatUser(req.user) });
};

// POST /api/auth/verify-email  { code }   (logged in, email not verified)
exports.verifyEmail = async (req, res) => {
  try {
    const user = await User.findById(req.user._id).select(
      '+verifyCodeHash +verifyCodeExpires +verifyAttempts'
    );
    if (user.emailVerified) {
      return res.json({ message: 'Email déjà vérifié', user: formatUser(user) });
    }

    if (
      !user.verifyCodeHash ||
      !user.verifyCodeExpires ||
      user.verifyCodeExpires < new Date() ||
      user.verifyAttempts >= MAX_ATTEMPTS
    ) {
      return res
        .status(400)
        .json({ message: 'Code expiré. Demandez un nouveau code.' });
    }

    if (!matchesHash(req.body.code, user.verifyCodeHash)) {
      user.verifyAttempts += 1;
      await user.save();
      return res.status(400).json({ message: 'Code incorrect' });
    }

    user.emailVerified = true;
    user.verifyCodeHash = null;
    user.verifyCodeExpires = null;
    user.verifyAttempts = 0;
    await user.save();

    res.json({ message: 'Email vérifié', user: formatUser(user) });
  } catch (error) {
    console.error('Verify email error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// POST /api/auth/resend-verification   (logged in)
exports.resendVerification = async (req, res) => {
  try {
    const user = await User.findById(req.user._id);
    if (user.emailVerified) {
      return res.json({ message: 'Email déjà vérifié' });
    }
    await sendVerificationCode(user);
    res.json({ message: 'Nouveau code envoyé' });
  } catch (error) {
    console.error('Resend verification error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// POST /api/auth/forgot-password  { email }
// Always the same answer: we never say whether an email has an account.
exports.forgotPassword = async (req, res) => {
  const answer = {
    message:
      'Si un compte existe avec cet email, un code de réinitialisation a été envoyé.',
  };

  try {
    const email = String(req.body.email || '').toLowerCase().trim();
    const user = await User.findOne({ email });
    if (!user) return res.json(answer);

    // 6-digit code, random and stored hashed (like a password)
    const code = sixDigitCode();
    user.resetCodeHash = hashCode(code);
    user.resetCodeExpires = new Date(Date.now() + CODE_TTL);
    user.resetAttempts = 0;
    await user.save();

    await sendMail({
      to: user.email,
      subject: 'JobMatch AI - Code de réinitialisation',
      text:
        `Bonjour ${user.fullName},\n\n` +
        `Votre code pour réinitialiser votre mot de passe : ${code}\n` +
        `Il est valable 15 minutes.\n\n` +
        `Si vous n'avez rien demandé, ignorez cet email.`,
    });

    res.json(answer);
  } catch (error) {
    console.error('Forgot password error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// POST /api/auth/reset-password  { email, code, password }
exports.resetPassword = async (req, res) => {
  const invalid = () =>
    res.status(400).json({ message: 'Code invalide ou expiré' });

  try {
    const email = String(req.body.email || '').toLowerCase().trim();
    const user = await User.findOne({ email }).select(
      '+resetCodeHash +resetCodeExpires +resetAttempts'
    );

    if (
      !user ||
      !user.resetCodeHash ||
      !user.resetCodeExpires ||
      user.resetCodeExpires < new Date() ||
      user.resetAttempts >= MAX_ATTEMPTS
    ) {
      return invalid();
    }

    if (!matchesHash(req.body.code, user.resetCodeHash)) {
      user.resetAttempts += 1;
      await user.save();
      return invalid();
    }

    user.password = req.body.password; // hashed by the model
    user.resetCodeHash = null;
    user.resetCodeExpires = null;
    user.resetAttempts = 0;
    // The code came by email: the email is proven
    user.emailVerified = true;
    await user.save(); // also logs out the other sessions

    // Access to the mailbox must NOT bypass 2FA
    if (user.twoFactorEnabled) {
      return twoFactorStep(res, user, 'Mot de passe réinitialisé. Code 2FA requis.');
    }
    session(res, user, 'Mot de passe réinitialisé');
  } catch (error) {
    console.error('Reset password error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

exports.formatUser = formatUser;
