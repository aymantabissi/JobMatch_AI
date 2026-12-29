// Deleting a user or a job must also delete everything that points to it
// (applications, saved jobs, notifications, CV files…).
// Used by "delete my account" and by the admin.
const Application = require('../models/Application');
const CandidateProfile = require('../models/CandidateProfile');
const Job = require('../models/Job');
const Notification = require('../models/Notification');
const PushSubscription = require('../models/PushSubscription');
const SavedJob = require('../models/SavedJob');
const User = require('../models/User');
const { deleteCvIfUnused } = require('./cvFiles');

/** Deletes applications and frees their CV files + applicant counters. */
async function deleteApplications(filter) {
  const apps = await Application.find(filter);
  const cvFiles = apps.map((a) => a.cv?.fileName).filter(Boolean);

  for (const app of apps) {
    if (app.status !== 'withdrawn') {
      await Job.updateOne(
        { _id: app.job, applicantsCount: { $gt: 0 } },
        { $inc: { applicantsCount: -1 } }
      );
    }
  }
  await Application.deleteMany({ _id: { $in: apps.map((a) => a._id) } });
  return cvFiles;
}

/** CV files no longer used by anything are removed from GridFS. */
async function freeCvFiles(files) {
  for (const file of new Set(files)) await deleteCvIfUnused(file);
}

/** Deletes jobs + their applications and bookmarks. */
async function deleteJobs(jobIds) {
  const cvFiles = await deleteApplications({ job: { $in: jobIds } });
  await SavedJob.deleteMany({ job: { $in: jobIds } });
  await Notification.deleteMany({ 'data.jobId': { $in: jobIds } });
  await Job.deleteMany({ _id: { $in: jobIds } });
  await freeCvFiles(cvFiles);
}

/** Deletes a user and all their data (depends on the role). */
async function deleteUserAndData(user) {
  let cvFiles = [];

  if (user.role === 'candidate') {
    cvFiles = await deleteApplications({ candidate: user._id });
    const profile = await CandidateProfile.findOneAndDelete({ user: user._id });
    if (profile?.cv?.fileName) cvFiles.push(profile.cv.fileName);
    await SavedJob.deleteMany({ candidate: user._id });
  }

  if (user.role === 'recruiter') {
    const jobIds = await Job.find({ recruiter: user._id }).distinct('_id');
    await deleteJobs(jobIds);
  }

  await Notification.deleteMany({ user: user._id });
  await PushSubscription.deleteMany({ user: user._id });
  await User.deleteOne({ _id: user._id });
  await freeCvFiles(cvFiles);
}

module.exports = { deleteJobs, deleteUserAndData };
