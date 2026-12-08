const Notification = require('../models/Notification');
const { isValidId } = require('../utils/formatters');

const formatNotification = (n) => ({
  id: n._id,
  type: n.type,
  title: n.title,
  message: n.message,
  link: n.link,
  status: n.data?.status || null,
  applicationId: n.data?.applicationId || null,
  jobId: n.data?.jobId || null,
  read: n.read,
  createdAt: n.createdAt,
});

const unreadCount = (userId) =>
  Notification.countDocuments({ user: userId, read: false });

// GET /api/notifications?limit=30  -> newest first + unread count
exports.listNotifications = async (req, res) => {
  try {
    const limit = Math.min(Math.max(Number(req.query.limit) || 30, 1), 100);
    const [items, unread] = await Promise.all([
      Notification.find({ user: req.user._id })
        .sort({ createdAt: -1 })
        .limit(limit),
      unreadCount(req.user._id),
    ]);

    res.json({ notifications: items.map(formatNotification), unreadCount: unread });
  } catch (error) {
    console.error('List notifications error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// GET /api/notifications/unread-count  -> cheap call for the bell badge
exports.getUnreadCount = async (req, res) => {
  try {
    res.json({ unreadCount: await unreadCount(req.user._id) });
  } catch (error) {
    console.error('Unread count error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// PATCH /api/notifications/:id/read
exports.markAsRead = async (req, res) => {
  try {
    if (!isValidId(req.params.id)) {
      return res.status(404).json({ message: 'Notification introuvable' });
    }

    // Filter by user: nobody can touch someone else's notification
    const n = await Notification.findOneAndUpdate(
      { _id: req.params.id, user: req.user._id },
      { read: true, readAt: new Date() },
      { returnDocument: 'after' }
    );
    if (!n) return res.status(404).json({ message: 'Notification introuvable' });

    res.json({
      notification: formatNotification(n),
      unreadCount: await unreadCount(req.user._id),
    });
  } catch (error) {
    console.error('Mark read error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};

// PATCH /api/notifications/read-all
exports.markAllAsRead = async (req, res) => {
  try {
    const result = await Notification.updateMany(
      { user: req.user._id, read: false },
      { read: true, readAt: new Date() }
    );
    res.json({ updated: result.modifiedCount, unreadCount: 0 });
  } catch (error) {
    console.error('Mark all read error:', error);
    res.status(500).json({ message: 'Erreur serveur' });
  }
};
