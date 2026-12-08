const Application = require('../models/Application');
const CandidateProfile = require('../models/CandidateProfile');
const Job = require('../models/Job');
const Notification = require('../models/Notification');
const SavedJob = require('../models/SavedJob');
const User = require('../models/User');
const generateToken = require('../utils/generateToken');
const { deleteCvIfUnused } = require('../utils/cvFiles');
const { formatUser } = require('./auth.controller');

// PATCH /api/account/me  { fullName, companyName }
exports.updateMe = async (req, res) => {
  try {
    const user = req.user;
    if (req.body.fullName !== undefined) {
      user.fullName = String(req.body.fullName).trim();
    }
    if (user.role === 'recruiter' && req.body.companyName !== undefined) {
      user.companyName = String(req.body.companyName).trim();
    }
    await user.save();

    res.json({ message: 'Compte mis à jour', user: formatUser(user) });
  } catch (error) {
    if (error.name === 'ValidationError') {
      return res.status(400).json({ message: 'Données invalides' });
    }
    console.error('Update account error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// PATCH /api/account/password  { currentPassword, newPassword }
exports.changePassword = async (req, res) => {
  try {
    const user = await User.findById(req.user._id).select('+password');
    if (!(await user.matchPassword(req.body.currentPassword || ''))) {
      return res.status(400).json({ message: 'Mot de passe actuel incorrect' });
    }
    if (req.body.currentPassword === req.body.newPassword) {
      return res
        .status(400)
        .json({ message: "Le nouveau mot de passe doit être différent de l'ancien" });
    }

    user.password = req.body.newPassword; // hashed by the model
    await user.save(); // old tokens (other devices) stop working

    // New token so THIS session stays logged in
    res.json({
      message: 'Mot de passe modifié',
      token: generateToken(user),
      user: formatUser(user),
    });
  } catch (error) {
    console.error('Change password error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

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

// DELETE /api/account/me  { password }  -> deletes the account and its data
exports.deleteMe = async (req, res) => {
  try {
    const user = await User.findById(req.user._id).select('+password');
    if (!(await user.matchPassword(req.body.password || ''))) {
      return res.status(400).json({ message: 'Mot de passe incorrect' });
    }

    let cvFiles = [];

    if (user.role === 'candidate') {
      cvFiles = await deleteApplications({ candidate: user._id });
      const profile = await CandidateProfile.findOneAndDelete({ user: user._id });
      if (profile?.cv?.fileName) cvFiles.push(profile.cv.fileName);
      await SavedJob.deleteMany({ candidate: user._id });
    }

    if (user.role === 'recruiter') {
      const jobIds = await Job.find({ recruiter: user._id }).distinct('_id');
      cvFiles = await deleteApplications({ job: { $in: jobIds } });
      await SavedJob.deleteMany({ job: { $in: jobIds } });
      await Job.deleteMany({ _id: { $in: jobIds } });
    }

    await Notification.deleteMany({ user: user._id });
    await User.deleteOne({ _id: user._id });

    // CV files no longer used by anything
    for (const file of new Set(cvFiles)) await deleteCvIfUnused(file);

    res.json({ message: 'Compte supprimé' });
  } catch (error) {
    console.error('Delete account error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};
