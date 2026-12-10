const mongoose = require('mongoose');

const JOB_TYPES = ['Full-time', 'Part-time', 'Internship', 'Contract'];
const JOB_STATUSES = ['draft', 'open', 'closed'];

// Where a job comes from:
// - "internal": posted by a recruiter in JobMatch (apply inside the app)
// - others: imported from an official job API (apply on the original site)
const JOB_SOURCES = ['internal', 'remotive', 'jooble'];

// Anti-spam: a recruiter's job is reviewed by an admin before it is public.
// Imported jobs (official APIs) and jobs created before this rule have no
// "pending"/"rejected" value, so they count as approved.
const MODERATION = ['pending', 'approved', 'rejected'];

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

    moderation: { type: String, enum: MODERATION, default: 'approved', index: true },
    rejectionReason: { type: String, trim: true, default: '' },
    reviewedAt: { type: Date, default: null },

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

/** Jobs everybody can see: open and approved. */
const PUBLIC_FILTER = { status: 'open', moderation: { $nin: ['pending', 'rejected'] } };

/** Approved (or older / imported job without a moderation value). */
jobSchema.methods.isApproved = function () {
  return this.moderation !== 'pending' && this.moderation !== 'rejected';
};

/** Visible to candidates and visitors (not a draft, approved). */
jobSchema.methods.isVisible = function () {
  return this.status !== 'draft' && this.isApproved();
};

module.exports = mongoose.model('Job', jobSchema);
module.exports.PUBLIC_FILTER = PUBLIC_FILTER;
module.exports.MODERATION = MODERATION;
module.exports.JOB_TYPES = JOB_TYPES;
module.exports.JOB_STATUSES = JOB_STATUSES;
module.exports.JOB_SOURCES = JOB_SOURCES;
