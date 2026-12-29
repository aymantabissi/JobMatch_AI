// Web Push (standard, no Firebase): the browser shows a notification even
// when JobMatch is closed. Keys: VAPID_PUBLIC_KEY / VAPID_PRIVATE_KEY
// (create them with "npm run vapid-keys"). Without keys push is off and
// the in-app notifications keep working as before.
const webpush = require('web-push');
const PushSubscription = require('../models/PushSubscription');
const User = require('../models/User');

let configured = null; // read once, at the first use (after dotenv)

function isEnabled() {
  if (configured === null) {
    const { VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY } = process.env;
    configured = Boolean(VAPID_PUBLIC_KEY && VAPID_PRIVATE_KEY);
    if (configured) {
      webpush.setVapidDetails(
        process.env.VAPID_SUBJECT || 'mailto:admin@jobmatch.local',
        VAPID_PUBLIC_KEY,
        VAPID_PRIVATE_KEY
      );
    }
  }
  return configured;
}

const publicKey = () => (isEnabled() ? process.env.VAPID_PUBLIC_KEY : null);

/**
 * Sends a push to every browser of this user. Never throws.
 * payload: { title, body, link }
 */
async function sendPushToUser(userId, payload) {
  if (!isEnabled()) return;
  try {
    const user = await User.findById(userId).select('suspended');
    if (!user || user.suspended) return;

    const subscriptions = await PushSubscription.find({ user: userId });
    const body = JSON.stringify(payload);

    await Promise.all(
      subscriptions.map(async (sub) => {
        try {
          await webpush.sendNotification(
            { endpoint: sub.endpoint, keys: sub.keys },
            body,
            { TTL: 24 * 60 * 60 } // not delivered after 1 day: too old
          );
        } catch (error) {
          // 404 / 410: the user blocked notifications or the browser
          // removed the subscription -> forget it
          if (error.statusCode === 404 || error.statusCode === 410) {
            await PushSubscription.deleteOne({ _id: sub._id });
          } else {
            console.error('[push]', error.statusCode || '', error.message);
          }
        }
      })
    );
  } catch (error) {
    console.error('[push]', error.message);
  }
}

module.exports = { isEnabled, publicKey, sendPushToUser };
