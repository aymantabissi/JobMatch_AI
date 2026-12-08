const mongoose = require('mongoose');

const Application = require('../models/Application');
const Job = require('../models/Job');
const { formatApplication, isValidId } = require('../utils/formatters');
const { formatApplicantList } = require('../utils/applicants');
const { APPLICATION_STATUSES } = require('../utils/applicationStatus');

const WEEK = 7 * 24 * 60 * 60 * 1000;

// GET /api/recruiter/applications?status=interview&job=<jobId>
// All applicants of all my jobs (best match first)
exports.allApplications = async (req, res) => {
  try {
    const { status, job } = req.query;
    const filter = { recruiter: req.user._id, status: { $ne: 'withdrawn' } };

    if (status) {
      if (!APPLICATION_STATUSES.includes(status) || status === 'withdrawn') {
        return res.status(400).json({ message: 'Statut invalide' });
      }
      filter.status = status;
    }
    if (job) {
      if (!isValidId(job)) {
        return res.status(404).json({ message: 'Offre introuvable' });
      }
      filter.job = job;
    }

    const applications = await Application.find(filter)
      .sort({ matchScore: -1, createdAt: -1 })
      .limit(300)
      .populate('candidate', 'fullName email')
      .populate('job');

    res.json({
      applications: await formatApplicantList(applications, (a) => a.job),
    });
  } catch (error) {
    console.error('All applications error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// GET /api/recruiter/stats  -> numbers for the dashboard
exports.stats = async (req, res) => {
  try {
    const me = new mongoose.Types.ObjectId(String(req.user._id));

    const [jobCounts, statusCounts, newThisWeek, recent] = await Promise.all([
      Job.aggregate([
        { $match: { recruiter: me } },
        { $group: { _id: '$status', count: { $sum: 1 } } },
      ]),
      Application.aggregate([
        { $match: { recruiter: me } },
        { $group: { _id: '$status', count: { $sum: 1 } } },
      ]),
      Application.countDocuments({
        recruiter: me,
        status: { $ne: 'withdrawn' },
        createdAt: { $gte: new Date(Date.now() - WEEK) },
      }),
      Application.find({ recruiter: me, status: { $ne: 'withdrawn' } })
        .sort({ createdAt: -1 })
        .limit(5)
        .populate('candidate', 'fullName email')
        .populate('job'),
    ]);

    const jobs = Object.fromEntries(jobCounts.map((j) => [j._id, j.count]));
    const pipeline = Object.fromEntries(
      APPLICATION_STATUSES.map((s) => [s, 0])
    );
    for (const s of statusCounts) pipeline[s._id] = s.count;

    const activeApplicants = Object.entries(pipeline)
      .filter(([s]) => !['withdrawn', 'rejected', 'hired'].includes(s))
      .reduce((sum, [, n]) => sum + n, 0);

    res.json({
      jobs: {
        open: jobs.open || 0,
        closed: jobs.closed || 0,
        draft: jobs.draft || 0,
        total: Object.values(jobs).reduce((a, b) => a + b, 0),
      },
      applications: {
        active: activeApplicants,
        newThisWeek,
        pipeline, // { submitted: 3, in_review: 1, ... }
      },
      recentApplications: recent.map(formatApplication),
    });
  } catch (error) {
    console.error('Recruiter stats error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};
