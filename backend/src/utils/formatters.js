const mongoose = require('mongoose');

// JSON shape sent to the Flutter app (id instead of _id, no internals)

const formatJob = (job) => ({
  id: job._id,
  source: job.source || 'internal',
  externalUrl: job.externalUrl || null,
  companyLogo: job.companyLogo || '',
  postedAt: job.postedAt || job.createdAt,
  recruiter: job.recruiter?._id ?? job.recruiter ?? null,
  title: job.title,
  company: job.company,
  location: job.location,
  remote: job.remote,
  type: job.type,
  salary: job.salary,
  description: job.description,
  requirements: job.requirements,
  skills: job.skills,
  status: job.status,
  blockedByAdmin: Boolean(job.blockedByAdmin),
  moderation: job.moderation || 'approved',
  rejectionReason: job.rejectionReason || '',
  applicantsCount: job.applicantsCount,
  createdAt: job.createdAt,
  updatedAt: job.updatedAt,
});

// Public info about a CV (the file name on disk is never sent)
const formatCv = (cv) =>
  cv && cv.fileName
    ? {
        originalName: cv.originalName,
        size: cv.size,
        uploadedAt: cv.uploadedAt,
      }
    : null;

const formatProfile = (profile) => ({
  headline: profile.headline,
  location: profile.location,
  phone: profile.phone,
  about: profile.about,
  skills: profile.skills,
  experience: profile.experience.map((e) => ({
    title: e.title,
    company: e.company,
    period: e.period,
    description: e.description,
  })),
  education: profile.education.map((e) => ({
    school: e.school,
    degree: e.degree,
    period: e.period,
  })),
  cv: formatCv(profile.cv),
  updatedAt: profile.updatedAt,
});

const formatApplication = (app) => {
  const job = app.job;
  const candidate = app.candidate;

  return {
    id: app._id,
    status: app.status,
    coverLetter: app.coverLetter,
    cv: formatCv(app.cv),
    matchScore: app.matchScore,
    matchedSkills: app.matchedSkills || [],
    missingSkills: app.missingSkills || [],
    history: app.history.map((h) => ({
      status: h.status,
      note: h.note,
      at: h.at,
    })),
    createdAt: app.createdAt,
    updatedAt: app.updatedAt,

    // populated -> object, not populated -> just the id
    job: job && job.title ? formatJob(job) : job,
    candidate:
      candidate && candidate.email
        ? {
            id: candidate._id,
            fullName: candidate.fullName,
            email: candidate.email,
          }
        : candidate,
  };
};

const isValidId = (id) => mongoose.isValidObjectId(id);

module.exports = {
  formatJob,
  formatApplication,
  formatProfile,
  formatCv,
  isValidId,
};
