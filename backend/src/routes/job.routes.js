const express = require('express');
const { body } = require('express-validator');

const {
  listJobs,
  getJob,
  createJob,
  updateJob,
  myJobs,
} = require('../controllers/job.controller');
const {
  applyToJob,
  jobApplications,
} = require('../controllers/application.controller');
const {
  protect,
  authorize,
  optionalAuth,
} = require('../middleware/auth.middleware');
const validate = require('../middleware/validate.middleware');
const { JOB_TYPES, JOB_STATUSES } = require('../models/Job');

const router = express.Router();

const jobRules = (optional = false) => {
  const field = (name) => (optional ? body(name).optional() : body(name));

  return [
    field('title').trim().notEmpty().withMessage('Le titre est obligatoire'),
    field('location')
      .trim()
      .notEmpty()
      .withMessage('La localisation est obligatoire'),
    field('description')
      .trim()
      .notEmpty()
      .withMessage('La description est obligatoire'),
    body('type').optional().isIn(JOB_TYPES).withMessage('Type de contrat invalide'),
    body('status').optional().isIn(JOB_STATUSES).withMessage('Statut invalide'),
    body('remote').optional().isBoolean().withMessage('remote doit être true/false'),
    body('requirements').optional().isArray(),
    body('skills').optional().isArray(),
  ];
};

// Public (+ match scores when a candidate token is sent)
router.get('/', optionalAuth, listJobs);

// Recruiter ("/mine" must be declared before "/:id")
router.get('/mine', protect, authorize('recruiter'), myJobs);
router.post('/', protect, authorize('recruiter'), jobRules(), validate, createJob);
router.patch('/:id', protect, authorize('recruiter'), jobRules(true), validate, updateJob);
router.get('/:id/applications', protect, authorize('recruiter'), jobApplications);

// Candidate
router.post(
  '/:id/apply',
  protect,
  authorize('candidate'),
  [
    body('coverLetter')
      .optional()
      .isLength({ max: 3000 })
      .withMessage('Lettre trop longue (3000 caractères max)'),
  ],
  validate,
  applyToJob
);

// Public (after the more specific routes). The token, when sent, lets the
// recruiter / an admin see a job that is still waiting for review.
router.get('/:id', optionalAuth, getJob);

module.exports = router;
