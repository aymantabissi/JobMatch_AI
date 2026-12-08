const cors = require('cors');

// Which websites may call the API from a browser.
//
// CORS_ORIGINS in .env, comma separated, e.g.
//   CORS_ORIGINS=https://jobmatch.vercel.app,https://www.jobmatch.ma
//
// - Mobile apps / Postman / curl send no "Origin": always allowed
//   (CORS only protects browsers).
// - In development, any http://localhost:<port> is allowed (Flutter web
//   uses a random port).
const allowed = () =>
  (process.env.CORS_ORIGINS || '')
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);

const isLocalhost = (origin) =>
  /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin);

module.exports = cors({
  origin(origin, callback) {
    if (!origin) return callback(null, true);
    if (allowed().includes(origin)) return callback(null, true);
    if (process.env.NODE_ENV !== 'production' && isLocalhost(origin)) {
      return callback(null, true);
    }
    // Not allowed: no CORS headers, the browser blocks the response
    return callback(null, false);
  },
});
