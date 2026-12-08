const express = require('express');
const { body } = require('express-validator');

const {
  myApplications,
  getApplication,
  applicationCvLink,
  withdraw,
  updateStatus,
} = require('../controllers/application.controller');
const { protect, authorize } = require('../middleware/auth.middleware');
const validate = require('../middleware/validate.middleware');
const { APPLICATION_STATUSES } = require('../utils/applicationStatus');

const router = express.Router();

router.use(protect);

router.get('/me', authorize('candidate'), myApplications);
router.get('/:id', getApplication);
router.get('/:id/cv-link', applicationCvLink);
router.patch('/:id/withdraw', authorize('candidate'), withdraw);
router.patch(
  '/:id/status',
  authorize('recruiter'),
  [
    body('status').isIn(APPLICATION_STATUSES).withMessage('Statut invalide'),
    body('note').optional().isLength({ max: 500 }),
  ],
  validate,
  updateStatus
);

module.exports = router;
