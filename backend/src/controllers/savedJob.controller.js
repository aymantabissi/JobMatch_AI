const Job = require('../models/Job');
const SavedJob = require('../models/SavedJob');
const { formatJob, isValidId } = require('../utils/formatters');
const { scoreJobsForUser, matchFields } = require('../utils/matching');

// GET /api/saved-jobs  -> my saved jobs, newest first (+ AI match score)
exports.listSavedJobs = async (req, res) => {
  try {
    const saved = await SavedJob.find({ candidate: req.user._id })
      .sort({ createdAt: -1 })
      .populate('job');

    // Imported jobs are deleted when they expire: clean those bookmarks
    const orphans = saved.filter((s) => !s.job).map((s) => s._id);
    if (orphans.length) await SavedJob.deleteMany({ _id: { $in: orphans } });

    // A job the team rejected (or sent back to review) is not shown
    const valid = saved.filter((s) => s.job && s.job.isVisible());
    const { status, byJobId } = await scoreJobsForUser(
      req.user._id,
      valid.map((s) => s.job)
    );

    res.json({
      matching: status,
      savedJobs: valid.map((s) => ({
        savedAt: s.createdAt,
        job: {
          ...formatJob(s.job),
          ...matchFields(byJobId.get(String(s.job._id))),
        },
      })),
    });
  } catch (error) {
    console.error('List saved jobs error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// PUT /api/saved-jobs/:jobId  -> save (doing it twice is fine)
exports.saveJob = async (req, res) => {
  try {
    if (!isValidId(req.params.jobId)) {
      return res.status(404).json({ message: 'Offre introuvable' });
    }

    const job = await Job.findById(req.params.jobId);
    if (!job || !job.isVisible()) {
      return res.status(404).json({ message: 'Offre introuvable' });
    }

    await SavedJob.updateOne(
      { candidate: req.user._id, job: job._id },
      { $setOnInsert: { candidate: req.user._id, job: job._id } },
      { upsert: true }
    );

    res.json({ message: 'Offre sauvegardée', jobId: job._id, saved: true });
  } catch (error) {
    if (error.code === 11000) {
      return res.json({ jobId: req.params.jobId, saved: true });
    }
    console.error('Save job error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// DELETE /api/saved-jobs/:jobId  -> unsave (also fine if not saved)
exports.unsaveJob = async (req, res) => {
  try {
    if (!isValidId(req.params.jobId)) {
      return res.status(404).json({ message: 'Offre introuvable' });
    }

    await SavedJob.deleteOne({ candidate: req.user._id, job: req.params.jobId });
    res.json({ message: 'Offre retirée', jobId: req.params.jobId, saved: false });
  } catch (error) {
    console.error('Unsave job error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};
