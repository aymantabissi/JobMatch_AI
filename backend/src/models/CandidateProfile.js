const mongoose = require('mongoose');

// Uploaded CV file (stored on disk in backend/uploads/cvs, never public)
const cvSchema = new mongoose.Schema(
  {
    fileName: { type: String, required: true }, // random name on disk
    originalName: { type: String, required: true }, // name chosen by the user
    size: { type: Number, required: true },
    mimeType: { type: String, default: 'application/pdf' },
    uploadedAt: { type: Date, default: Date.now },
  },
  { _id: false }
);

const experienceSchema = new mongoose.Schema(
  {
    title: { type: String, required: true, trim: true },
    company: { type: String, trim: true, default: '' },
    period: { type: String, trim: true, default: '' }, // e.g. "2022 – Present"
    description: { type: String, trim: true, default: '' },
  },
  { _id: false }
);

const educationSchema = new mongoose.Schema(
  {
    school: { type: String, required: true, trim: true },
    degree: { type: String, trim: true, default: '' },
    period: { type: String, trim: true, default: '' },
  },
  { _id: false }
);

const candidateProfileSchema = new mongoose.Schema(
  {
    user: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      unique: true,
    },

    headline: { type: String, trim: true, default: '' }, // "Flutter Developer"
    location: { type: String, trim: true, default: '' },
    phone: { type: String, trim: true, default: '' },
    about: { type: String, trim: true, default: '' },

    skills: { type: [String], default: [] },
    experience: { type: [experienceSchema], default: [] },
    education: { type: [educationSchema], default: [] },

    cv: { type: cvSchema, default: null },
  },
  { timestamps: true }
);

module.exports = mongoose.model('CandidateProfile', candidateProfileSchema);
