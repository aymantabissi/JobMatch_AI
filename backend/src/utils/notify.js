// Creates notifications when something happens in the apply lifecycle.
// A notification must NEVER break the main action (apply, status change…):
// every function catches its own errors.
const Notification = require('../models/Notification');
const { sendPushToUser } = require('./push');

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
    return;
  }
  // Also on the user's devices (Web Push). Not awaited: the push services
  // can be slow and the main action must answer right away.
  sendPushToUser(doc.user, {
    title: doc.title,
    body: doc.message,
    link: doc.link || '/notifications',
  });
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
 * Recruiter: the JobMatch team reviewed / closed / removed my job.
 * action: approved | rejected | closed | removed
 * A removed job no longer exists, so no jobId / link to it.
 */
function notifyJobModerated({ job, action, reason = '' }) {
  const t = `"${job.title}"`;
  const content = {
    approved: {
      title: 'Your job post is live',
      message: `${t} was approved by the JobMatch team and is now visible to candidates.`,
    },
    rejected: {
      title: 'Your job post was not approved',
      message: `${t} was not approved${reason ? `: ${reason}` : '.'} Edit it to send it again.`,
    },
    closed: {
      title: 'Your job post was closed',
      message: `${t} was closed by the JobMatch team. It no longer accepts applications.`,
    },
    removed: {
      title: 'Your job post was removed',
      message: `${t} was removed by the JobMatch team (it did not follow our rules).`,
    },
  }[action];
  if (!content) return Promise.resolve();

  const removed = action === 'removed';
  return safeCreate({
    user: job.recruiter?._id ?? job.recruiter,
    type: 'job_moderated',
    ...content,
    link: removed ? '/recruiter/jobs' : `/recruiter/jobs/${job._id}`,
    data: removed ? {} : { jobId: job._id, status: action },
  });
}

/** Admins: a recruiter posted (or changed) a job that must be reviewed. */
async function notifyAdminsJobToReview(job) {
  try {
    const User = require('../models/User');
    const admins = await User.find({ role: 'admin', suspended: { $ne: true } }).distinct('_id');
    await Promise.all(
      admins.map((admin) =>
        safeCreate({
          user: admin,
          type: 'job_pending',
          title: 'New job to review',
          message: `"${job.title}" at ${job.company} is waiting for approval.`,
          link: '/admin/jobs?moderation=pending',
          data: { jobId: job._id, status: 'pending' },
        })
      )
    );
  } catch (error) {
    console.error('[notify]', error.message);
  }
}

module.exports = {
  notifyAdminsJobToReview,
  notifyJobModerated,
  notifyStatusChange,
  notifyNewApplication,
  notifyWithdrawn,
  notifyNewMatches,
};
