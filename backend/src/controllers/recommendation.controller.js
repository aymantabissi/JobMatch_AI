const Application = require('../models/Application');
const Job = require('../models/Job');
const { formatJob } = require('../utils/formatters');
const { recommendForUser, matchFields } = require('../utils/matching');

// Candidates are compared with the most recent open jobs only (fast)
const MAX_JOBS = 300;

// GET /api/recommendations?limit=10  (candidate)
exports.getRecommendations = async (req, res) => {
  try {
    const limit = Math.min(Math.max(Number(req.query.limit) || 10, 1), 30);

    // Jobs I already applied to (and did not withdraw) are not recommended
    const applied = await Application.find({
      candidate: req.user._id,
      status: { $ne: 'withdrawn' },
    }).distinct('job');

    const jobs = await Job.find({ ...Job.PUBLIC_FILTER, _id: { $nin: applied } })
      .sort({ postedAt: -1, createdAt: -1 })
      .limit(MAX_JOBS);

    const { status, results } = await recommendForUser(req.user._id, jobs, limit);
    const byId = new Map(jobs.map((j) => [String(j._id), j]));

    res.json({
      matching: status, // "ok" | "incomplete-profile" | "unavailable"
      recommendations: results
        .filter((r) => byId.has(String(r.jobId)))
        .map((r) => ({
          reason: r.reason,
          job: { ...formatJob(byId.get(String(r.jobId))), ...matchFields(r) },
        })),
    });
  } catch (error) {
    console.error('Recommendations error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};
