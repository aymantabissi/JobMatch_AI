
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
