const multer = require('multer');

const { saveCv } = require('../utils/cvFiles');

const MAX_CV_SIZE = 5 * 1024 * 1024; // 5 MB

// Kept in memory (max 5 MB), checked, then stored in MongoDB (GridFS)
const uploadCv = multer({
  storage: multer.memoryStorage(),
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
 * Wraps multer so errors become clean JSON messages, checks that the file
 * really is a PDF (magic bytes "%PDF"), then stores it.
 * After this middleware: req.file.filename = random name of the stored CV.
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

    if (req.file.buffer.subarray(0, 4).toString('latin1') !== '%PDF') {
      return res.status(400).json({ message: "Ce fichier n'est pas un PDF valide" });
    }

    try {
      req.file.filename = await saveCv(req.file.buffer);
      req.file.buffer = null; // free the memory
    } catch (e) {
      console.error('Save CV error:', e);
      return res.status(500).json({ message: 'Erreur serveur' });
    }

    next();
  });
};

module.exports = { handleCvUpload, MAX_CV_SIZE };
