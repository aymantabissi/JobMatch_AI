const express = require('express');

const {
  stats,
  listUsers,
  setSuspended,
  deleteUser,
  listJobs,
  setJobStatus,
  deleteJob,
  approveJob,
  rejectJob,
} = require('../controllers/admin.controller');
const { protect, authorize } = require('../middleware/auth.middleware');

const router = express.Router();

// Admins only (an admin account is created with "npm run make-admin")
router.use(protect, authorize('admin'));

router.get('/stats', stats);

router.get('/users', listUsers);
router.patch('/users/:id', setSuspended);
router.delete('/users/:id', deleteUser);

router.get('/jobs', listJobs);
router.patch('/jobs/:id', setJobStatus);
router.delete('/jobs/:id', deleteJob);
router.post('/jobs/:id/approve', approveJob);
router.post('/jobs/:id/reject', rejectJob);

module.exports = router;
