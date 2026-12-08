const express = require('express');

const {
  listSavedJobs,
  saveJob,
  unsaveJob,
} = require('../controllers/savedJob.controller');
const { protect, authorize } = require('../middleware/auth.middleware');

const router = express.Router();

// Logged-in candidates only
router.use(protect, authorize('candidate'));

router.get('/', listSavedJobs);
// PUT / DELETE: same request twice gives the same result (idempotent)
router.put('/:jobId', saveJob);
router.delete('/:jobId', unsaveJob);

module.exports = router;
