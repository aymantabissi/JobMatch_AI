const mongoose = require('mongoose');

const JOB_TYPES = ['Full-time', 'Part-time', 'Internship', 'Contract'];
const JOB_STATUSES = ['draft', 'open', 'closed'];

// Where a job comes from:
// - "internal": posted by a recruiter in JobMatch (apply inside the app)
// - others: imported from an official job API (apply on the original site)
const JOB_SOURCES = ['internal', 'remotive', 'jooble'];

const jobSchema = new mongoose.Schema(
  {
    source: {
      type: String,
      enum: JOB_SOURCES,
      default: 'internal',
      index: true,
    },

    // Only for internal jobs
    recruiter: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required() {
        return this.source === 'internal';
      },
      index: true,
    },

    // Only for imported jobs
    externalId: { type: String },
    externalUrl: { type: String, trim: true },
    companyLogo: { type: String, trim: true, default: '' },

    title: { type: String, required: true, trim: true },
    company: { type: String, required: true, trim: true },
    location: { type: String, required: true, trim: true },
    remote: { type: Boolean, default: false },

    type: {
      type: String,
      enum: JOB_TYPES,
      default: 'Full-time',
    },

    // Free text, e.g. "12 000 – 16 000 MAD / month"
    salary: { type: String, trim: true, default: '' },

    description: { type: String, required: true, trim: true },
    requirements: { type: [String], default: [] },
    skills: { type: [String], default: [] },

    status: {
      type: String,
      enum: JOB_STATUSES,
      default: 'open',
      index: true,
    },

    // Publication date shown to candidates (for imported jobs: the date on
    // the original site, not the date we imported it)
    postedAt: { type: Date, default: Date.now, index: true },

    // Closed by an admin (moderation): the recruiter can't reopen it and
    // the job import never reopens it
    blockedByAdmin: { type: Boolean, default: false },

    // Number of active applications (not withdrawn) — internal jobs only
    applicantsCount: { type: Number, default: 0, min: 0 },
  },
  { timestamps: true }
);

// The same imported job is stored only once (sync can run many times)
jobSchema.index(
  { source: 1, externalId: 1 },
  { unique: true, partialFilterExpression: { externalId: { $type: 'string' } } }
);

module.exports = mongoose.model('Job', jobSchema);
module.exports.JOB_TYPES = JOB_TYPES;
module.exports.JOB_STATUSES = JOB_STATUSES;
module.exports.JOB_SOURCES = JOB_SOURCES;
