// When new jobs arrive (a recruiter publishes one, or the Remotive sync
// imports some), tell the candidates for whom they are a strong match.
//
// Runs in the background: the request that published the job does not wait.
const CandidateProfile = require('../models/CandidateProfile');
const { matchJobs } = require('./aiService');
const { profileForMatching, jobForMatching } = require('./matching');
const { notifyNewMatches } = require('./notify');

const STRONG_MATCH = 75; // only notify for really good matches
const MAX_CANDIDATES = 300; // safety limit per run

async function notifyCandidatesAboutNewJobs(jobs) {
  // Only jobs candidates can see (open + approved by the team)
  const open = jobs.filter((j) => j && j.status === 'open' && j.isApproved?.() !== false);
  if (!open.length) return { notified: 0 };

  // Candidates with at least one skill (others can't be matched)
  const profiles = await CandidateProfile.find({ 'skills.0': { $exists: true } })
    .sort({ updatedAt: -1 })
    .limit(MAX_CANDIDATES);

  const payload = open.map(jobForMatching);
  const byId = new Map(open.map((j) => [String(j._id), j]));
  let notified = 0;

  for (const profile of profiles) {
    let results;
    try {
      ({ results } = await matchJobs(profileForMatching(profile), payload));
    } catch (error) {
      console.error('[new-matches] ai-service unavailable:', error.message);
      break; // ai-service down: stop, don't fail the others one by one
    }

    const strong = results
      .filter((r) => r.score >= STRONG_MATCH)
      .sort((a, b) => b.score - a.score)
      .map((r) => ({
        jobId: r.jobId,
        score: r.score,
        title: byId.get(String(r.jobId))?.title || 'A job',
        company: byId.get(String(r.jobId))?.company || '',
      }));

    if (strong.length) {
      await notifyNewMatches({ userId: profile.user, jobs: strong });
      notified++;
    }
  }

  if (notified) console.log(`[new-matches] ${notified} candidate(s) notified`);
  return { notified };
}

/** Fire-and-forget version (never throws, never blocks the caller). */
function notifyCandidatesInBackground(jobs) {
  notifyCandidatesAboutNewJobs(jobs).catch((error) =>
    console.error('[new-matches]', error.message)
  );
}

module.exports = { notifyCandidatesAboutNewJobs, notifyCandidatesInBackground };
