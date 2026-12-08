const express = require('express');

const { allApplications, stats } = require('../controllers/recruiter.controller');
const { protect, authorize } = require('../middleware/auth.middleware');

const router = express.Router();

router.use(protect, authorize('recruiter'));

router.get('/stats', stats);
router.get('/applications', allApplications);

module.exports = router;
