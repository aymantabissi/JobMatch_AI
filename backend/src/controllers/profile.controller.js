const {
  parseCvBuffer,
  careerInsights,
  AiServiceError,
} = require('../utils/aiService');
const { profileForMatching, jobForMatching } = require('../utils/matching');
const Job = require('../models/Job');

const CandidateProfile = require('../models/CandidateProfile');
const { formatProfile } = require('../utils/formatters');
const {
  openCvStream,
  readCvBuffer,
  deleteCvIfUnused,
  createCvLink,
  verifyCvLink,
} = require('../utils/cvFiles');

const clean = (value, max) => (value ?? '').toString().trim().slice(0, max);

// Only keep known fields (never trust the body as-is)
const sanitize = (body) => {
  const data = {};

  if (body.headline !== undefined) data.headline = clean(body.headline, 120);
  if (body.location !== undefined) data.location = clean(body.location, 120);
  if (body.phone !== undefined) data.phone = clean(body.phone, 30);
  if (body.about !== undefined) data.about = clean(body.about, 2000);

  if (Array.isArray(body.skills)) {
    // trim, remove empty + duplicates (case insensitive), max 50
    const seen = new Set();
    data.skills = body.skills
      .map((s) => clean(s, 40))
      .filter((s) => s && !seen.has(s.toLowerCase()) && seen.add(s.toLowerCase()))
      .slice(0, 50);
  }

  if (Array.isArray(body.experience)) {
    data.experience = body.experience
      .filter((e) => e && clean(e.title, 120))
      .slice(0, 20)
      .map((e) => ({
        title: clean(e.title, 120),
        company: clean(e.company, 120),
        period: clean(e.period, 60),
        description: clean(e.description, 1000),
      }));
  }

  if (Array.isArray(body.education)) {
    data.education = body.education
      .filter((e) => e && clean(e.school, 120))
      .slice(0, 10)
      .map((e) => ({
        school: clean(e.school, 120),
        degree: clean(e.degree, 120),
        period: clean(e.period, 60),
      }));
  }

  return data;
};

const findOrCreate = async (userId) => {
  let profile = await CandidateProfile.findOne({ user: userId });
  if (!profile) profile = await CandidateProfile.create({ user: userId });
  return profile;
};

// GET /api/profile/me
exports.getMyProfile = async (req, res) => {
  try {
    const profile = await findOrCreate(req.user._id);
    res.json({ profile: formatProfile(profile) });
  } catch (error) {
    console.error('Get profile error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// PUT /api/profile/me
exports.updateMyProfile = async (req, res) => {
  try {
    const profile = await findOrCreate(req.user._id);
    Object.assign(profile, sanitize(req.body));
    await profile.save();

    res.json({ message: 'Profil mis à jour', profile: formatProfile(profile) });
  } catch (error) {
    if (error.name === 'ValidationError') {
      return res.status(400).json({ message: 'Données invalides' });
    }
    console.error('Update profile error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// POST /api/profile/me/cv  (multipart/form-data, field "cv")
exports.uploadMyCv = async (req, res) => {
  try {
    const profile = await findOrCreate(req.user._id);
    const previous = profile.cv?.fileName;

    profile.cv = {
      fileName: req.file.filename,
      originalName: clean(req.file.originalname, 150) || 'cv.pdf',
      size: req.file.size,
      mimeType: 'application/pdf',
      uploadedAt: new Date(),
    };
    await profile.save();

    // Old file is removed unless an application still points to it
    await deleteCvIfUnused(previous);

    res.status(201).json({ message: 'CV envoyé', profile: formatProfile(profile) });
  } catch (error) {
    console.error('Upload CV error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// DELETE /api/profile/me/cv
exports.deleteMyCv = async (req, res) => {
  try {
    const profile = await findOrCreate(req.user._id);
    const previous = profile.cv?.fileName;

    profile.cv = null;
    await profile.save();
    await deleteCvIfUnused(previous);

    res.json({ message: 'CV supprimé', profile: formatProfile(profile) });
  } catch (error) {
    console.error('Delete CV error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// GET /api/profile/me/cv-link -> { url } valid 5 minutes
exports.myCvLink = async (req, res) => {
  try {
    const profile = await CandidateProfile.findOne({ user: req.user._id });
    if (!profile?.cv) {
      return res.status(404).json({ message: 'Aucun CV' });
    }
    res.json({ url: createCvLink(req, profile.cv) });
  } catch (error) {
    console.error('CV link error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// GET /api/files/cv/:token  (public, but the token is signed + expires)
exports.downloadCv = async (req, res) => {
  let link;
  try {
    link = verifyCvLink(req.params.token);
  } catch (_) {
    return res.status(401).json({ message: 'Lien invalide ou expiré' });
  }

  const stream = await openCvStream(link.file).catch(() => null);
  if (!stream) {
    return res.status(404).json({ message: 'Fichier introuvable' });
  }

  const safeName = link.name.replace(/[^\w.\- ]/g, '_');
  res.setHeader('Content-Type', 'application/pdf');
  res.setHeader('Content-Disposition', `inline; filename="${safeName}"`);
  res.setHeader('Cache-Control', 'private, no-store');
  stream.on('error', () => res.destroy());
  stream.pipe(res);
};
// POST /api/profile/me/cv/parse
// Reads my CV with the ai-service and returns suggestions (nothing is saved:
// the candidate reviews them in the app first)
exports.parseMyCv = async (req, res) => {
  try {
    const profile = await CandidateProfile.findOne({ user: req.user._id });
    if (!profile?.cv) {
      return res
        .status(404)
        .json({ message: "Aucun CV. Ajoutez d'abord un CV à votre profil." });
    }

    const pdf = await readCvBuffer(profile.cv.fileName);
    if (!pdf) {
      return res.status(404).json({ message: 'Fichier CV introuvable' });
    }
    const found = await parseCvBuffer(pdf, profile.cv.originalName);

    // Same cleaning as a normal profile update (lengths, duplicates…)
    res.json({ suggestions: sanitize(found) });
  } catch (error) {
    if (error instanceof AiServiceError) {
      return res.status(error.status).json({ message: error.message });
    }
    console.error('Parse CV error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

const INSIGHT_JOBS = 300; // newest open jobs analysed

// GET /api/profile/me/insights  -> "Improve my profile" (AI career advice)
exports.myInsights = async (req, res) => {
  try {
    const [profile, jobs] = await Promise.all([
      CandidateProfile.findOne({ user: req.user._id }),
      Job.find(Job.PUBLIC_FILTER).sort({ postedAt: -1 }).limit(INSIGHT_JOBS),
    ]);

    const insights = await careerInsights(
      profileForMatching(profile),
      jobs.map(jobForMatching),
      Boolean(profile?.cv?.fileName)
    );

    res.json({ insights });
  } catch (error) {
    if (error instanceof AiServiceError) {
      return res.status(error.status).json({ message: error.message });
    }
    console.error('Insights error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};
