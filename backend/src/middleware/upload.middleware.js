const crypto = require('crypto');
const multer = require('multer');

const { CV_DIR, deleteCvFile } = require('../utils/cvFiles');

const MAX_CV_SIZE = 5 * 1024 * 1024; // 5 MB

const storage = multer.diskStorage({
  destination: (req, file, cb) => cb(null, CV_DIR),
  // Random name: the original name is never used on disk
  filename: (req, file, cb) =>
    cb(null, `${crypto.randomBytes(16).toString('hex')}.pdf`),
});

const uploadCv = multer({
  storage,
  limits: { fileSize: MAX_CV_SIZE, files: 1 },
  fileFilter: (req, file, cb) => {
    const isPdf =
      file.mimetype === 'application/pdf' ||
      file.originalname.toLowerCase().endsWith('.pdf');
    if (!isPdf) return cb(new Error('ONLY_PDF'));
    cb(null, true);
  },
}).single('cv');

/**
 * Wraps multer so errors become clean JSON messages, and checks that the
 * file really is a PDF (magic bytes "%PDF").
 */
const handleCvUpload = (req, res, next) => {
  uploadCv(req, res, async (err) => {
    if (err) {
      const message =
        err.code === 'LIMIT_FILE_SIZE'
          ? 'Le CV ne doit pas dépasser 5 Mo'
          : err.message === 'ONLY_PDF'
            ? 'Seuls les fichiers PDF sont acceptés'
            : "Erreur lors de l'envoi du fichier";
      return res.status(400).json({ message });
    }

    if (!req.file) {
      return res.status(400).json({ message: 'Aucun fichier reçu (champ "cv")' });
    }

    try {
      const fd = await require('fs').promises.open(req.file.path, 'r');
      const { buffer } = await fd.read(Buffer.alloc(4), 0, 4, 0);
      await fd.close();

      if (buffer.toString('latin1') !== '%PDF') {
        await deleteCvFile(req.file.filename);
        return res.status(400).json({ message: "Ce fichier n'est pas un PDF valide" });
      }
    } catch (e) {
      return res.status(500).json({ message: 'Erreur serveur' });
    }

    next();
  });
};

module.exports = { handleCvUpload, MAX_CV_SIZE };
