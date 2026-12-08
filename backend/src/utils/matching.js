// Glue between our MongoDB documents and the ai-service /match endpoint.
const CandidateProfile = require('../models/CandidateProfile');
const { matchJobs, recommendJobs } = require('./aiService');

/** Only what the matching engine needs (no phone, no CV file…). */
const profileForMatching = (profile) => ({
  headline: profile?.headline || '',
  location: profile?.location || '',
  about: profile?.about || '',
  skills: profile?.skills || [],
  experience: (profile?.experience || []).map((e) => ({
    title: e.title || '',
    company: e.company || '',
    description: e.description || '',
  })),
  education: (profile?.education || []).map((e) => ({
    school: e.school || '',
    degree: e.degree || '',
  })),
});

const DAY = 24 * 60 * 60 * 1000;

const jobForMatching = (job) => ({
  id: String(job._id),
  title: job.title || '',
  company: job.company || '',
  postedDaysAgo: Math.max(
    0,
    Math.floor((Date.now() - new Date(job.postedAt || job.createdAt || Date.now())) / DAY)
  ),
  // Long imported descriptions: the beginning is enough and keeps it fast
  description: (job.description || '').slice(0, 4000),
  requirements: job.requirements || [],
  skills: job.skills || [],
  location: job.location || '',
  remote: Boolean(job.remote),
});

/**
 * Scores jobs for a candidate.
 * Returns { status, byJobId } where status is:
 * - "ok"                 scores computed
 * - "incomplete-profile" the candidate has no skills / text yet
 * - "unavailable"        ai-service down: the app still works, without scores
 */
async function scoreJobsForUser(userId, jobs) {
  if (!jobs.length) return { status: 'ok', byJobId: new Map() };

  const profile = await CandidateProfile.findOne({ user: userId });
  try {
    const { enoughProfile, results } = await matchJobs(
      profileForMatching(profile),
      jobs.map(jobForMatching)
    );
    if (!enoughProfile) {
      return { status: 'incomplete-profile', byJobId: new Map() };
    }
    return {
      status: 'ok',
      byJobId: new Map(results.map((r) => [String(r.jobId), r])),
    };
  } catch (error) {
    console.error('[matching]', error.message);
    return { status: 'unavailable', byJobId: new Map() };
  }
}

/** Fields added to a job / application in the API responses. */
const matchFields = (result) =>
  result
    ? {
        matchScore: result.score,
        matchedSkills: result.matchedSkills || [],
        missingSkills: result.missingSkills || [],
      }
    : {};

/**
 * "Recommended for you" for one candidate.
 * Returns { status, results } (same statuses as scoreJobsForUser).
 */
async function recommendForUser(userId, jobs, limit = 10) {
  if (!jobs.length) return { status: 'ok', results: [] };

  const profile = await CandidateProfile.findOne({ user: userId });
  try {
    const { enoughProfile, results } = await recommendJobs(
      profileForMatching(profile),
      jobs.map(jobForMatching),
      limit
    );
    if (!enoughProfile) return { status: 'incomplete-profile', results: [] };
    return { status: 'ok', results };
  } catch (error) {
    console.error('[recommend]', error.message);
    return { status: 'unavailable', results: [] };
  }
}

/** Computes and stores the match score of one application. */
async function saveMatchScore(application, job) {
  const candidateId = application.candidate?._id ?? application.candidate;
  const { status, byJobId } = await scoreJobsForUser(candidateId, [job]);
  const result = byJobId.get(String(job._id));
  if (status !== 'ok' || !result) return false;

  application.matchScore = result.score;
  application.matchedSkills = result.matchedSkills || [];
  application.missingSkills = result.missingSkills || [];
  await application.save();
  return true;
}

module.exports = {
  saveMatchScore,
  scoreJobsForUser,
  recommendForUser,
  matchFields,
  profileForMatching,
  jobForMatching,
};
