const express = require('express');
const { body } = require('express-validator');

const PushSubscription = require('../models/PushSubscription');
const { protect } = require('../middleware/auth.middleware');
const validate = require('../middleware/validate.middleware');
const { publicKey } = require('../utils/push');

const router = express.Router();

// GET /api/push/public-key -> { enabled, publicKey }
// Public: the browser needs it to subscribe. It is not a secret.
router.get('/public-key', (req, res) => {
  const key = publicKey();
  res.json({ enabled: Boolean(key), publicKey: key });
});

router.use(protect);

// POST /api/push/subscribe  { endpoint, keys: { p256dh, auth } }
// Same browser again (or another user on it): the subscription moves to
// the user who is signed in now.
router.post(
  '/subscribe',
  [
    body('endpoint').isURL({ protocols: ['https'], require_tld: false }).isLength({ max: 1000 }),
    body('keys.p256dh').isString().notEmpty().isLength({ max: 200 }),
    body('keys.auth').isString().notEmpty().isLength({ max: 100 }),
  ],
  validate,
  async (req, res) => {
    try {
      if (!publicKey()) {
        return res.status(503).json({ message: 'Notifications push désactivées' });
      }
      const { endpoint, keys } = req.body;
      await PushSubscription.findOneAndUpdate(
        { endpoint },
        {
          user: req.user._id,
          endpoint,
          keys: { p256dh: keys.p256dh, auth: keys.auth },
          userAgent: String(req.headers['user-agent'] || '').slice(0, 300),
        },
        { upsert: true, setDefaultsOnInsert: true }
      );
      res.status(201).json({ message: 'Notifications activées' });
    } catch (error) {
      console.error('Push subscribe error:', error);
      res.status(500).json({ message: 'Erreur serveur' });
    }
  }
);

// POST /api/push/unsubscribe  { endpoint }   (switch off, or logout)
router.post(
  '/unsubscribe',
  [body('endpoint').isString().notEmpty()],
  validate,
  async (req, res) => {
    try {
      await PushSubscription.deleteOne({ endpoint: req.body.endpoint, user: req.user._id });
      res.json({ message: 'Notifications désactivées' });
    } catch (error) {
      console.error('Push unsubscribe error:', error);
      res.status(500).json({ message: 'Erreur serveur' });
    }
  }
);

module.exports = router;
