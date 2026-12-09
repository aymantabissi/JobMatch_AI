// Creates notifications when something happens in the apply lifecycle.
// A notification must NEVER break the main action (apply, status change…):
// every function catches its own errors.
const Notification = require('../models/Notification');

// Candidate side: one message per new status
const STATUS_MESSAGES = {
  in_review: (job) => ({
    title: `Your application was viewed`,
    message: `${job.company} viewed your application for ${job.title}.`,
  }),
  shortlisted: (job) => ({
    title: `You're shortlisted!`,
    message: `${job.company} shortlisted you for ${job.title}.`,
  }),
  interview: (job) => ({
    title: `Interview invitation`,
    message: `${job.company} wants to interview you for ${job.title}.`,
  }),
  offer: (job) => ({
    title: `You received an offer 🎉`,
    message: `${job.company} made you an offer for ${job.title}.`,
  }),
  hired: (job) => ({
    title: `Congratulations, you're hired!`,
    message: `You got the job: ${job.title} at ${job.company}.`,
  }),
  rejected: (job) => ({
    title: `Update on your application`,
    message: `${job.company} decided not to move forward with your application for ${job.title}.`,
  }),
};

async function safeCreate(doc) {
  try {
    await Notification.create(doc);
  } catch (error) {
    console.error('[notify]', error.message);
  }
}

/** Candidate: the recruiter moved my application to a new status. */
function notifyStatusChange({ application, job, status, note }) {
  const build = STATUS_MESSAGES[status];
  if (!build) return Promise.resolve();

  const { title, message } = build(job);
  return safeCreate({
    user: application.candidate?._id ?? application.candidate,
    type: 'application_status',
    title,
    message: note ? `${message}\nNote: ${note}` : message,
    link: '/candidate/applications',
    data: { applicationId: application._id, jobId: job._id, status },
  });
}

/** Recruiter: a candidate applied (or re-applied) to my job. */
function notifyNewApplication({ application, job, candidateName }) {
  const score =
    application.matchScore != null ? ` · ${application.matchScore}% match` : '';
  return safeCreate({
    user: job.recruiter,
    type: 'new_application',
    title: `New application for ${job.title}`,
    message: `${candidateName} applied${score}.`,
    link: `/recruiter/jobs/${job._id}`,
    data: { applicationId: application._id, jobId: job._id, status: 'submitted' },
  });
}

/** Recruiter: a candidate withdrew from my job. */
function notifyWithdrawn({ application, job, candidateName }) {
  return safeCreate({
    user: job.recruiter,
    type: 'application_withdrawn',
    title: `Application withdrawn`,
    message: `${candidateName} withdrew their application for ${job.title}.`,
    link: `/recruiter/jobs/${job._id}`,
    data: { applicationId: application._id, jobId: job._id, status: 'withdrawn' },
  });
}

/** Candidate: new jobs that match my profile well. */
function notifyNewMatches({ userId, jobs }) {
  if (!jobs.length) return Promise.resolve();
  const best = jobs[0];
  const title =
    jobs.length === 1
      ? 'A new job matches your profile'
      : `${jobs.length} new jobs match your profile`;
  const others = jobs.length > 1 ? ` and ${jobs.length - 1} more` : '';

  return safeCreate({
    user: userId,
    type: 'new_matches',
    title,
    message: `${best.title} at ${best.company} (${best.score}% match)${others}.`,
    link: '/candidate',
    data: { jobId: best.jobId },
  });
}

/**
 * Recruiter: an admin closed or removed my job (moderation).
 * A removed job no longer exists, so no jobId / link to it.
 */
function notifyJobModerated({ job, action }) {
  const removed = action === 'removed';
  return safeCreate({
    user: job.recruiter,
    type: 'job_moderated',
    title: removed ? 'Your job post was removed' : 'Your job post was closed',
    message: removed
      ? `"${job.title}" was removed by the JobMatch team (it did not follow our rules).`
      : `"${job.title}" was closed by the JobMatch team. It no longer accepts applications.`,
    link: removed ? '/recruiter/jobs' : `/recruiter/jobs/${job._id}`,
    data: removed ? {} : { jobId: job._id, status: 'closed' },
  });
}

module.exports = {
  notifyJobModerated,
  notifyStatusChange,
  notifyNewApplication,
  notifyWithdrawn,
  notifyNewMatches,
};
