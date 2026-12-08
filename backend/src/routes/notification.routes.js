const express = require('express');

const {
  listNotifications,
  getUnreadCount,
  markAsRead,
  markAllAsRead,
} = require('../controllers/notification.controller');
const { protect } = require('../middleware/auth.middleware');

const router = express.Router();

// Candidates and recruiters: each one only sees their own notifications
router.use(protect);

router.get('/', listNotifications);
router.get('/unread-count', getUnreadCount);
// "/read-all" before "/:id/read"
router.patch('/read-all', markAllAsRead);
router.patch('/:id/read', markAsRead);

module.exports = router;
