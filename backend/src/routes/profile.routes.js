const express = require('express');
const { body } = require('express-validator');

const {
  getMyProfile,
  updateMyProfile,
  uploadMyCv,
  deleteMyCv,
  myCvLink,
  parseMyCv,
  myInsights,
} = require('../controllers/profile.controller');
const { protect, authorize } = require('../middleware/auth.middleware');
const { handleCvUpload } = require('../middleware/upload.middleware');
const validate = require('../middleware/validate.middleware');

const router = express.Router();

// Every profile route: logged-in candidate only
router.use(protect, authorize('candidate'));

router.get('/me', getMyProfile);


router.put(
  '/me',
  [
    body('headline').optional().isString().isLength({ max: 120 })
      .withMessage('Titre trop long (120 max)'),
    body('location').optional().isString().isLength({ max: 120 }),
    body('phone').optional().isString().isLength({ max: 30 })
      .withMessage('Téléphone invalide'),
    body('about').optional().isString().isLength({ max: 2000 })
      .withMessage('Présentation trop longue (2000 max)'),
    body('skills').optional().isArray({ max: 50 })
      .withMessage('50 compétences maximum'),
    body('experience').optional().isArray({ max: 20 }),
    body('experience.*.title').optional().isString().trim().notEmpty()
      .withMessage("L'intitulé du poste est obligatoire"),
    body('education').optional().isArray({ max: 10 }),
    body('education.*.school').optional().isString().trim().notEmpty()
      .withMessage("Le nom de l'école est obligatoire"),
  ],
  validate,
  updateMyProfile
);

router.post('/me/cv', handleCvUpload, uploadMyCv);
router.delete('/me/cv', deleteMyCv);
router.get('/me/cv-link', myCvLink);
router.post('/me/cv/parse', parseMyCv);
// AI career advice: what to improve, which skills to learn
router.get('/me/insights', myInsights);


module.exports = router;
