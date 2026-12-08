const crypto = require('crypto');

const User = require('../models/User');
const generateToken = require('../utils/generateToken');
const { sendMail } = require('../utils/mailer');

const RESET_CODE_TTL = 15 * 60 * 1000; // 15 minutes
const RESET_MAX_ATTEMPTS = 5;

const hashCode = (code) =>
  crypto.createHash('sha256').update(String(code)).digest('hex');

const formatUser = (user) => ({
  id: user._id,
  fullName: user.fullName,
  email: user.email,
  role: user.role,
  companyName: user.companyName,
});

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
    });

    res.status(201).json({
      message: 'Compte créé avec succès',
      token: generateToken(user),
      user: formatUser(user),
    });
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

    res.json({
      message: 'Connexion réussie',
      token: generateToken(user),
      user: formatUser(user),
    });
  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// GET /api/auth/me
exports.getMe = async (req, res) => {
  res.json({ user: formatUser(req.user) });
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
    const code = String(crypto.randomInt(0, 1000000)).padStart(6, '0');
    user.resetCodeHash = hashCode(code);
    user.resetCodeExpires = new Date(Date.now() + RESET_CODE_TTL);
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
      user.resetAttempts >= RESET_MAX_ATTEMPTS
    ) {
      return invalid();
    }

    // Constant-time comparison of the hashes
    const given = Buffer.from(hashCode(req.body.code));
    const stored = Buffer.from(user.resetCodeHash);
    if (given.length !== stored.length || !crypto.timingSafeEqual(given, stored)) {
      user.resetAttempts += 1;
      await user.save();
      return invalid();
    }

    user.password = req.body.password; // hashed by the model
    user.resetCodeHash = null;
    user.resetCodeExpires = null;
    user.resetAttempts = 0;
    await user.save(); // also logs out the other sessions

    res.json({
      message: 'Mot de passe réinitialisé',
      token: generateToken(user),
      user: formatUser(user),
    });
  } catch (error) {
    console.error('Reset password error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

exports.formatUser = formatUser;
