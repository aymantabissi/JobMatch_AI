// Admin back office: platform numbers, user accounts, job moderation.
// Every route here is behind protect + authorize('admin').
const Application = require('../models/Application');
const Job = require('../models/Job');
const User = require('../models/User');
const { APPLICATION_STATUSES } = require('../utils/applicationStatus');
const { deleteJobs, deleteUserAndData } = require('../utils/dataCleanup');
const { isValidId } = require('../utils/formatters');
const { notifyJobModerated } = require('../utils/notify');
const { notifyCandidatesInBackground } = require('../utils/newMatches');

const DAY = 24 * 60 * 60 * 1000;
const SIGNUP_DAYS = 14; // length of the sign-ups chart
const PAGE_SIZE = 20;

const escapeRegex = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/** ?page=2&limit=20 -> { page, limit, skip } (limit 1..100) */
function paging(query) {
  const page = Math.max(1, parseInt(query.page, 10) || 1);
  const limit = Math.min(100, Math.max(1, parseInt(query.limit, 10) || PAGE_SIZE));
  return { page, limit, skip: (page - 1) * limit };
}

/** "2026-12-09" (UTC) */
const dayKey = (date) => date.toISOString().slice(0, 10);

const formatAdminUser = (user, counts = {}) => ({
  id: user._id,
  fullName: user.fullName,
  email: user.email,
  role: user.role,
  companyName: user.companyName || null,
  emailVerified: user.emailVerified !== false,
  twoFactorEnabled: Boolean(user.twoFactorEnabled),
  suspended: Boolean(user.suspended),
  suspendedAt: user.suspendedAt,
  lastLoginAt: user.lastLoginAt,
  createdAt: user.createdAt,
  // recruiters: jobs posted / candidates: applications sent
  jobsCount: counts.jobs ?? 0,
  applicationsCount: counts.applications ?? 0,
});

const formatAdminJob = (job) => ({
  id: job._id,
  title: job.title,
  company: job.company,
  location: job.location,
  source: job.source || 'internal',
  status: job.status,
  blockedByAdmin: Boolean(job.blockedByAdmin),
  moderation: job.moderation || 'approved',
  rejectionReason: job.rejectionReason || '',
  // Everything the admin needs to judge the post
  type: job.type,
  remote: Boolean(job.remote),
  salary: job.salary || '',
  description: job.description,
  requirements: job.requirements || [],
  skills: job.skills || [],
  externalUrl: job.externalUrl || null,
  applicantsCount: job.applicantsCount || 0,
  postedAt: job.postedAt,
  recruiter: job.recruiter?._id
    ? { id: job.recruiter._id, fullName: job.recruiter.fullName, email: job.recruiter.email }
    : null,
});

/** Admins can't act on themselves or on other admins. */
function protectedTarget(req, user) {
  if (String(user._id) === String(req.user._id)) {
    return 'Action impossible sur votre propre compte';
  }
  if (user.role === 'admin') return 'Action impossible sur un administrateur';
  return null;
}

// ---------------------------------------------------------------------------
// Dashboard
// ---------------------------------------------------------------------------

// GET /api/admin/stats
exports.stats = async (req, res) => {
  try {
    const weekAgo = new Date(Date.now() - 7 * DAY);
    const chartStart = new Date(Date.now() - (SIGNUP_DAYS - 1) * DAY);
    chartStart.setUTCHours(0, 0, 0, 0);

    const [
      roleCounts,
      suspended,
      unverified,
      twoFactor,
      newUsers,
      jobCounts,
      applicationCounts,
      newApplications,
      avgScore,
      signups,
      recentUsers,
      pendingJobs,
    ] = await Promise.all([
      User.aggregate([{ $group: { _id: '$role', count: { $sum: 1 } } }]),
      User.countDocuments({ suspended: true }),
      User.countDocuments({ emailVerified: false }),
      User.countDocuments({ twoFactorEnabled: true }),
      User.countDocuments({ createdAt: { $gte: weekAgo } }),
      Job.aggregate([
        {
          $group: {
            _id: { source: { $ifNull: ['$source', 'internal'] }, status: '$status' },
            count: { $sum: 1 },
          },
        },
      ]),
      Application.aggregate([{ $group: { _id: '$status', count: { $sum: 1 } } }]),
      Application.countDocuments({ createdAt: { $gte: weekAgo } }),
      Application.aggregate([
        { $match: { matchScore: { $ne: null } } },
        { $group: { _id: null, avg: { $avg: '$matchScore' } } },
      ]),
      User.aggregate([
        { $match: { createdAt: { $gte: chartStart } } },
        {
          $group: {
            _id: { $dateToString: { format: '%Y-%m-%d', date: '$createdAt' } },
            count: { $sum: 1 },
          },
        },
      ]),
      User.find().sort({ createdAt: -1 }).limit(5),
      Job.countDocuments({ moderation: 'pending' }),
    ]);

    const roles = Object.fromEntries(roleCounts.map((r) => [r._id, r.count]));

    const jobs = { total: 0, internal: 0, external: 0, open: 0, closed: 0, draft: 0 };
    for (const { _id, count } of jobCounts) {
      jobs.total += count;
      jobs[_id.source === 'internal' ? 'internal' : 'external'] += count;
      if (_id.status in jobs) jobs[_id.status] += count;
    }

    const byStatus = Object.fromEntries(APPLICATION_STATUSES.map((s) => [s, 0]));
    for (const a of applicationCounts) byStatus[a._id] = a.count;

    // One point per day, days without sign-ups included (0)
    const perDay = Object.fromEntries(signups.map((s) => [s._id, s.count]));
    const signupChart = Array.from({ length: SIGNUP_DAYS }, (_, i) => {
      const date = dayKey(new Date(chartStart.getTime() + i * DAY));
      return { date, count: perDay[date] || 0 };
    });

    res.json({
      users: {
        total: Object.values(roles).reduce((a, b) => a + b, 0),
        candidates: roles.candidate || 0,
        recruiters: roles.recruiter || 0,
        admins: roles.admin || 0,
        suspended,
        unverified,
        twoFactor,
        newThisWeek: newUsers,
      },
      jobs: { ...jobs, pending: pendingJobs },
      applications: {
        total: Object.values(byStatus).reduce((a, b) => a + b, 0),
        newThisWeek: newApplications,
        byStatus,
        averageMatchScore: avgScore[0] ? Math.round(avgScore[0].avg) : null,
      },
      signups: signupChart,
      recentUsers: recentUsers.map((u) => formatAdminUser(u)),
    });
  } catch (error) {
    console.error('Admin stats error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// ---------------------------------------------------------------------------
// Users
// ---------------------------------------------------------------------------

// GET /api/admin/users?q=&role=candidate|recruiter|admin&status=active|suspended&page=
exports.listUsers = async (req, res) => {
  try {
    const { q, role, status } = req.query;
    const filter = {};

    if (q) {
      const rx = new RegExp(escapeRegex(String(q).trim()), 'i');
      filter.$or = [{ fullName: rx }, { email: rx }, { companyName: rx }];
    }
    if (role) {
      if (!['candidate', 'recruiter', 'admin'].includes(role)) {
        return res.status(400).json({ message: 'Rôle invalide' });
      }
      filter.role = role;
    }
    if (status === 'suspended') filter.suspended = true;
    else if (status === 'active') filter.suspended = { $ne: true };
    else if (status) return res.status(400).json({ message: 'Statut invalide' });

    const { page, limit, skip } = paging(req.query);
    const [users, total] = await Promise.all([
      User.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
      User.countDocuments(filter),
    ]);

    // Activity of the users of this page only
    const ids = users.map((u) => u._id);
    const [jobs, applications] = await Promise.all([
      Job.aggregate([
        { $match: { recruiter: { $in: ids } } },
        { $group: { _id: '$recruiter', count: { $sum: 1 } } },
      ]),
      Application.aggregate([
        { $match: { candidate: { $in: ids } } },
        { $group: { _id: '$candidate', count: { $sum: 1 } } },
      ]),
    ]);
    const jobsBy = Object.fromEntries(jobs.map((j) => [String(j._id), j.count]));
    const appsBy = Object.fromEntries(applications.map((a) => [String(a._id), a.count]));

    res.json({
      users: users.map((u) =>
        formatAdminUser(u, {
          jobs: jobsBy[String(u._id)],
          applications: appsBy[String(u._id)],
        })
      ),
      total,
      page,
      pages: Math.max(1, Math.ceil(total / limit)),
    });
  } catch (error) {
    console.error('Admin users error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// PATCH /api/admin/users/:id  { suspended: true|false }
// Suspending a recruiter also closes their open jobs (no new applications).
exports.setSuspended = async (req, res) => {
  try {
    if (!isValidId(req.params.id)) {
      return res.status(404).json({ message: 'Utilisateur introuvable' });
    }
    if (typeof req.body.suspended !== 'boolean') {
      return res.status(400).json({ message: '"suspended" doit être true ou false' });
    }

    const user = await User.findById(req.params.id);
    if (!user) return res.status(404).json({ message: 'Utilisateur introuvable' });

    const refused = protectedTarget(req, user);
    if (refused) return res.status(403).json({ message: refused });

    const suspended = req.body.suspended;
    user.suspended = suspended;
    user.suspendedAt = suspended ? new Date() : null;
    await user.save();

    let jobsClosed = 0;
    if (suspended && user.role === 'recruiter') {
      const result = await Job.updateMany(
        { recruiter: user._id, status: 'open' },
        { status: 'closed' }
      );
      jobsClosed = result.modifiedCount;
    }

    res.json({
      message: suspended ? 'Compte suspendu' : 'Compte réactivé',
      user: formatAdminUser(user),
      jobsClosed,
    });
  } catch (error) {
    console.error('Admin suspend error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// DELETE /api/admin/users/:id  -> the account and all its data
exports.deleteUser = async (req, res) => {
  try {
    if (!isValidId(req.params.id)) {
      return res.status(404).json({ message: 'Utilisateur introuvable' });
    }
    const user = await User.findById(req.params.id);
    if (!user) return res.status(404).json({ message: 'Utilisateur introuvable' });

    const refused = protectedTarget(req, user);
    if (refused) return res.status(403).json({ message: refused });

    await deleteUserAndData(user);
    res.json({ message: 'Utilisateur supprimé' });
  } catch (error) {
    console.error('Admin delete user error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// ---------------------------------------------------------------------------
// Jobs (moderation)
// ---------------------------------------------------------------------------

// GET /api/admin/jobs?q=&source=internal|external&status=open|closed|draft&page=
exports.listJobs = async (req, res) => {
  try {
    const { q, source, status, moderation } = req.query;
    const filter = {};

    if (q) {
      const rx = new RegExp(escapeRegex(String(q).trim()), 'i');
      filter.$or = [{ title: rx }, { company: rx }, { location: rx }];
    }
    if (moderation === 'approved') filter.moderation = { $nin: ['pending', 'rejected'] };
    else if (moderation === 'pending' || moderation === 'rejected') filter.moderation = moderation;
    else if (moderation) return res.status(400).json({ message: 'Modération invalide' });
    if (source === 'internal') filter.source = 'internal';
    else if (source === 'external') filter.source = { $ne: 'internal' };
    else if (source) return res.status(400).json({ message: 'Source invalide' });

    if (status) {
      if (!Job.JOB_STATUSES.includes(status)) {
        return res.status(400).json({ message: 'Statut invalide' });
      }
      filter.status = status;
    }

    const { page, limit, skip } = paging(req.query);
    const [jobs, total] = await Promise.all([
      Job.find(filter)
        // Review queue: oldest first (first come, first served)
        .sort(moderation === 'pending' ? { createdAt: 1 } : { postedAt: -1 })
        .skip(skip)
        .limit(limit)
        .populate('recruiter', 'fullName email'),
      Job.countDocuments(filter),
    ]);

    res.json({
      jobs: jobs.map(formatAdminJob),
      total,
      page,
      pages: Math.max(1, Math.ceil(total / limit)),
    });
  } catch (error) {
    console.error('Admin jobs error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// PATCH /api/admin/jobs/:id  { status: 'open' | 'closed' }
exports.setJobStatus = async (req, res) => {
  try {
    if (!isValidId(req.params.id)) {
      return res.status(404).json({ message: 'Offre introuvable' });
    }
    const { status } = req.body;
    if (!['open', 'closed'].includes(status)) {
      return res.status(400).json({ message: 'Statut invalide (open ou closed)' });
    }

    const job = await Job.findById(req.params.id).populate('recruiter', 'fullName email');
    if (!job) return res.status(404).json({ message: 'Offre introuvable' });

    const changed = job.status !== status;
    job.status = status;
    // Closed by the team: the recruiter / the job import can't reopen it
    job.blockedByAdmin = status === 'closed';
    await job.save();

    // Tell the recruiter when the team closes their job
    if (changed && status === 'closed' && job.source === 'internal') {
      await notifyJobModerated({
        job: { _id: job._id, title: job.title, recruiter: job.recruiter._id },
        action: 'closed',
      });
    }

    res.json({
      message: status === 'closed' ? 'Offre fermée' : 'Offre réouverte',
      job: formatAdminJob(job),
    });
  } catch (error) {
    console.error('Admin job status error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// DELETE /api/admin/jobs/:id  -> the job, its applications and bookmarks
exports.deleteJob = async (req, res) => {
  try {
    if (!isValidId(req.params.id)) {
      return res.status(404).json({ message: 'Offre introuvable' });
    }
    const job = await Job.findById(req.params.id);
    if (!job) return res.status(404).json({ message: 'Offre introuvable' });

    // An imported job would come back with the next import: close it instead
    if (job.source !== 'internal') {
      return res.status(400).json({
        message: 'Une offre importée ne peut pas être supprimée : fermez-la',
      });
    }

    await deleteJobs([job._id]);

    if (job.recruiter) {
      await notifyJobModerated({ job, action: 'removed' });
    }

    res.json({ message: 'Offre supprimée' });
  } catch (error) {
    console.error('Admin delete job error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// ---------------------------------------------------------------------------
// Review queue (anti-spam): recruiter jobs wait for an admin before going live
// ---------------------------------------------------------------------------

async function findJobToReview(req, res) {
  if (!isValidId(req.params.id)) {
    res.status(404).json({ message: 'Offre introuvable' });
    return null;
  }
  const job = await Job.findById(req.params.id).populate('recruiter', 'fullName email');
  if (!job) {
    res.status(404).json({ message: 'Offre introuvable' });
    return null;
  }
  if (job.source !== 'internal') {
    res.status(400).json({ message: 'Les offres importées ne sont pas vérifiées ici' });
    return null;
  }
  return job;
}

// POST /api/admin/jobs/:id/approve  -> public + matching candidates told
exports.approveJob = async (req, res) => {
  try {
    const job = await findJobToReview(req, res);
    if (!job) return;

    const wasApproved = job.isApproved();
    job.moderation = 'approved';
    job.rejectionReason = '';
    job.reviewedAt = new Date();
    // Shown as "new" from the moment candidates can see it
    if (!wasApproved) job.postedAt = new Date();
    await job.save();

    if (!wasApproved) {
      await notifyJobModerated({ job, action: 'approved' });
      notifyCandidatesInBackground([job]);
    }

    res.json({ message: 'Offre approuvée et publiée', job: formatAdminJob(job) });
  } catch (error) {
    console.error('Admin approve job error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// POST /api/admin/jobs/:id/reject  { reason }  -> hidden, recruiter told why
exports.rejectJob = async (req, res) => {
  try {
    const reason = String(req.body.reason || '').trim();
    if (reason.length < 5 || reason.length > 500) {
      return res
        .status(400)
        .json({ message: 'Expliquez la raison du refus (5 à 500 caractères)' });
    }

    const job = await findJobToReview(req, res);
    if (!job) return;

    job.moderation = 'rejected';
    job.rejectionReason = reason;
    job.reviewedAt = new Date();
    await job.save();

    await notifyJobModerated({ job, action: 'rejected', reason });

    res.json({ message: 'Offre refusée', job: formatAdminJob(job) });
  } catch (error) {
    console.error('Admin reject job error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};
