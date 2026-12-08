const Application = require('../models/Application');
const CandidateProfile = require('../models/CandidateProfile');
const Job = require('../models/Job');
const {
  formatApplication,
  formatProfile,
  isValidId,
} = require('../utils/formatters');
const { createCvLink, deleteCvIfUnused } = require('../utils/cvFiles');
const { scoreJobsForUser } = require('../utils/matching');
const {
  notifyStatusChange,
  notifyNewApplication,
  notifyWithdrawn,
} = require('../utils/notify');
const {
  canRecruiterMove,
  canCandidateWithdraw,
  RECRUITER_TRANSITIONS,
} = require('../utils/applicationStatus');

const notFound = (res) =>
  res.status(404).json({ message: 'Candidature introuvable' });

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

// POST /api/jobs/:id/apply  (candidate)
exports.applyToJob = async (req, res) => {
  try {
    if (!isValidId(req.params.id)) {
      return res.status(404).json({ message: 'Offre introuvable' });
    }

    const job = await Job.findById(req.params.id);
    if (!job || job.status !== 'open') {
      return res
        .status(400)
        .json({ message: "Cette offre n'accepte plus de candidatures" });
    }

    // Imported jobs (Remotive, Jooble…): apply on the original website
    if (job.source && job.source !== 'internal') {
      return res.status(400).json({
        message: "Postulez directement sur le site de l'offre",
        externalUrl: job.externalUrl,
      });
    }

    const coverLetter = (req.body.coverLetter || '').toString().trim();
    const entry = {
      status: 'submitted',
      changedBy: req.user._id,
      note: 'Candidature envoyée',
    };

    let application = await Application.findOne({
      job: job._id,
      candidate: req.user._id,
    });

    if (application && application.status !== 'withdrawn') {
      return res
        .status(400)
        .json({ message: 'Vous avez déjà postulé à cette offre' });
    }

    // Attach the CV from the profile (snapshot at apply time)
    const profile = await CandidateProfile.findOne({ user: req.user._id });
    const cv = profile?.cv
      ? {
          fileName: profile.cv.fileName,
          originalName: profile.cv.originalName,
          size: profile.cv.size,
          uploadedAt: profile.cv.uploadedAt,
        }
      : null;

    if (application) {
      // Re-apply after a withdrawal: reuse the same document
      const previousCv = application.cv?.fileName;
      application.status = 'submitted';
      application.coverLetter = coverLetter;
      application.cv = cv;
      application.history.push(entry);
      await application.save();
      if (previousCv && previousCv !== cv?.fileName) {
        await deleteCvIfUnused(previousCv);
      }
    } else {
      application = await Application.create({
        job: job._id,
        candidate: req.user._id,
        recruiter: job.recruiter,
        coverLetter,
        cv,
        history: [entry],
      });
    }

    await Job.updateOne({ _id: job._id }, { $inc: { applicantsCount: 1 } });

    // AI match score saved with the application (the recruiter sorts by it).
    // If the ai-service is down, the application is still sent.
    await saveMatchScore(application, job);

    // Tell the recruiter (after the score, so the notification shows it)
    await notifyNewApplication({
      application,
      job,
      candidateName: req.user.fullName,
    });

    await application.populate('job');

    res.status(201).json({
      message: 'Candidature envoyée avec succès',
      application: formatApplication(application),
    });
  } catch (error) {
    // Unique index (job + candidate): two requests at the same time
    if (error.code === 11000) {
      return res
        .status(400)
        .json({ message: 'Vous avez déjà postulé à cette offre' });
    }
    console.error('Apply error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// GET /api/applications/me  (candidate)
exports.myApplications = async (req, res) => {
  try {
    const applications = await Application.find({ candidate: req.user._id })
      .sort({ updatedAt: -1 })
      .populate('job');

    res.json({ applications: applications.map(formatApplication) });
  } catch (error) {
    console.error('My applications error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

/**
 * Loads an application if the logged-in user is its candidate or the
 * recruiter of the job. Returns null otherwise (-> 404, we don't leak it).
 */
const loadForUser = async (req) => {
  if (!isValidId(req.params.id)) return null;

  const application = await Application.findById(req.params.id)
    .populate('job')
    .populate('candidate', 'fullName email');
  if (!application) return null;

  const userId = req.user._id.toString();
  const isCandidate = application.candidate?._id?.toString() === userId;
  const isRecruiter = application.recruiter.toString() === userId;
  if (!isCandidate && !isRecruiter) return null;

  return { application, isRecruiter };
};

// GET /api/applications/:id  (the candidate or the recruiter of the job)
exports.getApplication = async (req, res) => {
  try {
    const found = await loadForUser(req);
    if (!found) return notFound(res);
    const { application, isRecruiter } = found;

    // Candidate profile (skills, experience…) so the recruiter can evaluate
    const profile = await CandidateProfile.findOne({
      user: application.candidate?._id,
    });

    res.json({
      application: formatApplication(application),
      profile: profile ? formatProfile(profile) : null,
      // Tell the recruiter app which buttons to show
      allowedTransitions: isRecruiter
        ? RECRUITER_TRANSITIONS[application.status]
        : [],
    });
  } catch (error) {
    console.error('Get application error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// GET /api/applications/:id/cv-link -> { url } valid 5 minutes
exports.applicationCvLink = async (req, res) => {
  try {
    const found = await loadForUser(req);
    if (!found) return notFound(res);

    const { cv } = found.application;
    if (!cv?.fileName) {
      return res
        .status(404)
        .json({ message: "Aucun CV joint à cette candidature" });
    }

    res.json({ url: createCvLink(req, cv) });
  } catch (error) {
    console.error('Application CV link error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// PATCH /api/applications/:id/withdraw  (candidate)
exports.withdraw = async (req, res) => {
  try {
    if (!isValidId(req.params.id)) return notFound(res);

    const application = await Application.findOne({
      _id: req.params.id,
      candidate: req.user._id,
    });
    if (!application) return notFound(res);

    if (!canCandidateWithdraw(application.status)) {
      return res
        .status(400)
        .json({ message: 'Cette candidature ne peut plus être retirée' });
    }

    application.status = 'withdrawn';
    application.history.push({
      status: 'withdrawn',
      changedBy: req.user._id,
      note: 'Candidature retirée par le candidat',
    });
    await application.save();

    await Job.updateOne(
      { _id: application.job, applicantsCount: { $gt: 0 } },
      { $inc: { applicantsCount: -1 } }
    );
    await application.populate('job');

    if (application.job) {
      await notifyWithdrawn({
        application,
        job: application.job,
        candidateName: req.user.fullName,
      });
    }

    res.json({
      message: 'Candidature retirée',
      application: formatApplication(application),
    });
  } catch (error) {
    console.error('Withdraw error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// GET /api/jobs/:id/applications  (recruiter, owner of the job)
exports.jobApplications = async (req, res) => {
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

    const applications = await Application.find({
      job: job._id,
      status: { $ne: 'withdrawn' },
    })
      .sort({ matchScore: -1, createdAt: -1 })
      .populate('candidate', 'fullName email');

    // Applications sent before matching existed (or while the ai-service was
    // down) have no score yet: compute up to 20 of them now
    const missing = applications.filter((a) => a.matchScore == null).slice(0, 20);
    let computed = false;
    for (const app of missing) {
      if (await saveMatchScore(app, job)) computed = true;
      else break; // ai-service unavailable: don't retry the others now
    }
    if (computed) {
      // Best matches first
      applications.sort(
        (a, b) =>
          (b.matchScore ?? -1) - (a.matchScore ?? -1) || b.createdAt - a.createdAt
      );
    }

    // Add headline + skills of each candidate (one query for all)
    const profiles = await CandidateProfile.find({
      user: { $in: applications.map((a) => a.candidate?._id).filter(Boolean) },
    }).select('user headline location skills');
    const byUser = new Map(profiles.map((p) => [p.user.toString(), p]));

    res.json({
      applications: applications.map((a) => {
        const p = byUser.get(a.candidate?._id?.toString());
        return {
          ...formatApplication(a),
          candidateProfile: p
            ? { headline: p.headline, location: p.location, skills: p.skills }
            : null,
        };
      }),
    });
  } catch (error) {
    console.error('Job applications error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// PATCH /api/applications/:id/status  (recruiter)  body: { status, note }
exports.updateStatus = async (req, res) => {
  try {
    if (!isValidId(req.params.id)) return notFound(res);

    const { status, note } = req.body;

    const application = await Application.findOne({
      _id: req.params.id,
      recruiter: req.user._id,
    });
    if (!application) return notFound(res);

    if (!canRecruiterMove(application.status, status)) {
      return res.status(400).json({
        message: `Impossible de passer de "${application.status}" à "${status}"`,
      });
    }

    const cleanNote = (note || '').toString().trim();
    application.status = status;
    application.history.push({
      status,
      changedBy: req.user._id,
      note: cleanNote,
    });
    await application.save();

    // Tell the candidate about the new status
    const job = await Job.findById(application.job);
    if (job) {
      await notifyStatusChange({ application, job, status, note: cleanNote });
    }

    await application.populate('candidate', 'fullName email');

    res.json({
      message: 'Statut mis à jour',
      application: formatApplication(application),
      allowedTransitions: RECRUITER_TRANSITIONS[status],
    });
  } catch (error) {
    console.error('Update status error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};
