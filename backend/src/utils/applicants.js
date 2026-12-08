// Builds the recruiter's applicant lists (one job, or all jobs).
const CandidateProfile = require('../models/CandidateProfile');
const { formatApplication } = require('./formatters');
const { saveMatchScore } = require('./matching');

const MAX_SCORES_PER_REQUEST = 20;

/**
 * - computes missing AI scores (applications sent while the ai-service was
 *   down, or before matching existed), max 20 per request
 * - sorts best match first
 * - adds the candidate's headline / location / skills
 *
 * `jobFor(application)` returns the Job document of an application.
 */
async function formatApplicantList(applications, jobFor) {
  const missing = applications
    .filter((a) => a.matchScore == null && jobFor(a))
    .slice(0, MAX_SCORES_PER_REQUEST);

  for (const app of missing) {
    // ai-service unavailable: stop, the others will be computed next time
    if (!(await saveMatchScore(app, jobFor(app)))) break;
  }

  const sorted = [...applications].sort(
    (a, b) =>
      (b.matchScore ?? -1) - (a.matchScore ?? -1) || b.createdAt - a.createdAt
  );

  // Profiles of all candidates in one query
  const profiles = await CandidateProfile.find({
    user: { $in: sorted.map((a) => a.candidate?._id).filter(Boolean) },
  }).select('user headline location skills');
  const byUser = new Map(profiles.map((p) => [p.user.toString(), p]));

  return sorted.map((a) => {
    const p = byUser.get(a.candidate?._id?.toString());
    return {
      ...formatApplication(a),
      candidateProfile: p
        ? { headline: p.headline, location: p.location, skills: p.skills }
        : null,
    };
  });
}

module.exports = { formatApplicantList };
