const mongoose = require('mongoose');
const { APPLICATION_STATUSES } = require('../utils/applicationStatus');

const historySchema = new mongoose.Schema(
  {
    status: { type: String, enum: APPLICATION_STATUSES, required: true },
    changedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
    note: { type: String, trim: true, default: '' },
    at: { type: Date, default: Date.now },
  },
  { _id: false }
);

const applicationSchema = new mongoose.Schema(
  {
    job: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Job',
      required: true,
    },
    candidate: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    // Copied from the job so the recruiter's queries stay simple
    recruiter: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },

    status: {
      type: String,
      enum: APPLICATION_STATUSES,
      default: 'submitted',
    },

    coverLetter: { type: String, trim: true, maxlength: 3000, default: '' },

    // Copy of the candidate's CV at the moment they applied (the recruiter
    // keeps seeing this version even if the candidate uploads a new one)
    cv: {
      type: new mongoose.Schema(
        {
          fileName: String,
          originalName: String,
          size: Number,
          uploadedAt: Date,
        },
        { _id: false }
      ),
      default: null,
    },

    // Computed by the ai-service when the candidate applies
    matchScore: { type: Number, min: 0, max: 100, default: null },
    matchedSkills: { type: [String], default: [] },
    missingSkills: { type: [String], default: [] },

    history: { type: [historySchema], default: [] },
  },
  { timestamps: true }
);

// A candidate can apply only once to the same job
applicationSchema.index({ job: 1, candidate: 1 }, { unique: true });

module.exports = mongoose.model('Application', applicationSchema);
