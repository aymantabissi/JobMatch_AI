
const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');

const userSchema = new mongoose.Schema(
  {
    fullName: {
      type: String,
      required: true,
      trim: true,
    },

    email: {
      type: String,
      required: true,
      unique: true,
      lowercase: true,
      trim: true,
    },

    password: {
      type: String,
      required: true,
      minlength: 6,
      select: false,
    },

    role: {
      type: String,
      enum: ['candidate', 'recruiter', 'admin'],
      default: 'candidate',
    },

    companyName: {
      type: String,
      trim: true,
    },

    // Tokens created before this date are refused (password changed / reset)
    passwordChangedAt: { type: Date, default: null },

    // "Forgot password": 6-digit code, stored hashed, valid 15 minutes
    resetCodeHash: { type: String, select: false, default: null },
    resetCodeExpires: { type: Date, select: false, default: null },
    resetAttempts: { type: Number, select: false, default: 0 },

    // Email verification after sign-up (6-digit code by email)
    emailVerified: { type: Boolean, default: false },
    verifyCodeHash: { type: String, select: false, default: null },
    verifyCodeExpires: { type: Date, select: false, default: null },
    verifyAttempts: { type: Number, select: false, default: 0 },

    // Two-factor authentication (authenticator app, TOTP)
    twoFactorEnabled: { type: Boolean, default: false },
    twoFactorSecret: { type: String, select: false, default: null }, // encrypted
    twoFactorTempSecret: { type: String, select: false, default: null }, // during setup
    twoFactorRecoveryCodes: { type: [String], select: false, default: [] }, // hashed
    twoFactorLastStep: { type: Number, select: false, default: -1 }, // anti replay

    // Admin: a suspended account cannot sign in (sessions stop working)
    suspended: { type: Boolean, default: false, index: true },
    suspendedAt: { type: Date, default: null },

    lastLoginAt: { type: Date, default: null },
  },
  {
    timestamps: true,
  }
);

// Hash password before saving
userSchema.pre('save', async function () {
  if (!this.isModified('password')) return;

  this.password = await bcrypt.hash(this.password, 10);

  // Changing the password logs out the other sessions (old tokens).
  // -1 s: the new token created right after stays valid.
  if (!this.isNew) this.passwordChangedAt = new Date(Date.now() - 1000);
});

/** True if the JWT was issued before the last password change. */
userSchema.methods.tokenIsOutdated = function (tokenIssuedAtSeconds) {
  if (!this.passwordChangedAt) return false;
  return tokenIssuedAtSeconds * 1000 < this.passwordChangedAt.getTime();
};

// Compare passwords
userSchema.methods.matchPassword = function (enteredPassword) {
  return bcrypt.compare(enteredPassword, this.password);
};

module.exports = mongoose.model('User', userSchema);
