const Job = require('../models/Job');
const { formatJob, isValidId } = require('../utils/formatters');
const { scoreJobsForUser, matchFields } = require('../utils/matching');
const { notifyCandidatesInBackground } = require('../utils/newMatches');
const { notifyAdminsJobToReview } = require('../utils/notify');

// Changing one of these sends an approved job back to the admin review
// (otherwise: get approved, then edit the post into spam).
const REVIEWED_FIELDS = [
  'title',
  'company',
  'location',
  'salary',
  'description',
  'requirements',
  'skills',
];

const sameValue = (a, b) => JSON.stringify(a ?? null) === JSON.stringify(b ?? null);

const escapeRegex = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

// Fields a recruiter is allowed to set / change
const EDITABLE_FIELDS = [
  'title',
  'company',
  'location',
  'remote',
  'type',
  'salary',
  'description',
  'requirements',
  'skills',
  'status',
];

const pick = (body) =>
  Object.fromEntries(
    EDITABLE_FIELDS.filter((f) => body[f] !== undefined).map((f) => [f, body[f]])
  );

// GET /api/jobs?q=&location=&remote=true&type=&source=internal|external
// Public: only "open" + approved jobs (posted by recruiters + imported)
exports.listJobs = async (req, res) => {
  try {
    const { q, location, remote, type, source } = req.query;
    const filter = { ...Job.PUBLIC_FILTER };

    if (source === 'internal') filter.source = 'internal';
    if (source === 'external') filter.source = { $ne: 'internal' };

    if (q) {
      const rx = new RegExp(escapeRegex(String(q)), 'i');
      filter.$or = [{ title: rx }, { company: rx }, { skills: rx }];
    }
    if (location) {
      filter.location = new RegExp(escapeRegex(String(location)), 'i');
    }
    if (remote === 'true') filter.remote = true;
    if (type) filter.type = type;

    const jobs = await Job.find(filter)
      .sort({ postedAt: -1, createdAt: -1 })
      .limit(150);

    // Visitors / recruiters: plain list
    if (req.user?.role !== 'candidate') {
      return res.json({ jobs: jobs.map(formatJob) });
    }

    // Candidate: add an AI match score to every job
    const { status, byJobId } = await scoreJobsForUser(req.user._id, jobs);
    res.json({
      matching: status, // "ok" | "incomplete-profile" | "unavailable"
      jobs: jobs.map((job) => ({
        ...formatJob(job),
        ...matchFields(byJobId.get(String(job._id))),
      })),
    });
  } catch (error) {
    console.error('List jobs error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// GET /api/jobs/:id  (public: drafts and jobs waiting for review are hidden,
// except for their recruiter and for admins)
exports.getJob = async (req, res) => {
  try {
    if (!isValidId(req.params.id)) {
      return res.status(404).json({ message: 'Offre introuvable' });
    }

    const job = await Job.findById(req.params.id);
    const canSeeAll =
      job &&
      (req.user?.role === 'admin' ||
        String(job.recruiter) === String(req.user?._id));
    if (!job || (!job.isVisible() && !canSeeAll)) {
      return res.status(404).json({ message: 'Offre introuvable' });
    }

    res.json({ job: formatJob(job) });
  } catch (error) {
    console.error('Get job error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// POST /api/jobs  (recruiter)
exports.createJob = async (req, res) => {
  try {
    const data = pick(req.body);

    const job = await Job.create({
      ...data,
      company: data.company || req.user.companyName,
      recruiter: req.user._id,
      // Anti-spam: public only after an admin approves it. Candidates are
      // told about it at that moment (see admin.controller approveJob).
      moderation: 'pending',
    });

    await notifyAdminsJobToReview(job);

    res.status(201).json({
      message: "Offre envoyée : elle sera publiée après validation par l'équipe JobMatch",
      job: formatJob(job),
    });
  } catch (error) {
    if (error.name === 'ValidationError') {
      return res.status(400).json({ message: 'Données invalides' });
    }
    console.error('Create job error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// PATCH /api/jobs/:id  (recruiter, owner only)
exports.updateJob = async (req, res) => {
  try {
    if (!isValidId(req.params.id)) {
      return res.status(404).json({ message: 'Offre introuvable' });
    }

    const job = await Job.findOne({
      _id: req.params.id,
      recruiter: req.user._id,
    });
    if (!job) {
      return res.status(404).json({ message: 'Offre introuvable' });
    }

    const changes = pick(req.body);
    // Closed by the JobMatch team: only an admin can reopen it
    if (job.blockedByAdmin && changes.status && changes.status !== 'closed') {
      return res.status(403).json({
        message: "Cette offre a été fermée par l'équipe JobMatch",
      });
    }

    // Content changed: the team reviews it again before it is public
    const contentChanged = REVIEWED_FIELDS.some(
      (f) => changes[f] !== undefined && !sameValue(changes[f], job[f])
    );
    // (approved -> checked again; rejected + fixed -> sent back for review)
    const needsReview = contentChanged && job.moderation !== 'pending';

    Object.assign(job, changes);
    if (needsReview) {
      job.moderation = 'pending';
      job.rejectionReason = '';
    }
    await job.save();
    if (needsReview) await notifyAdminsJobToReview(job);

    res.json({
      message: needsReview
        ? "Offre mise à jour : elle sera de nouveau vérifiée par l'équipe JobMatch"
        : 'Offre mise à jour',
      job: formatJob(job),
    });
  } catch (error) {
    if (error.name === 'ValidationError') {
      return res.status(400).json({ message: 'Données invalides' });
    }
    console.error('Update job error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// GET /api/jobs/mine  (recruiter: all my jobs, any status)
exports.myJobs = async (req, res) => {
  try {
    const jobs = await Job.find({ recruiter: req.user._id }).sort({
      createdAt: -1,
    });

    res.json({ jobs: jobs.map(formatJob) });
  } catch (error) {
    console.error('My jobs error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};
