// Manual import:  npm run sync-jobs            (respects the 6 h interval)
//                 npm run sync-jobs -- --force  (calls the APIs now)
require('dotenv').config();
const mongoose = require('mongoose');

const connectDB = require('../config/db');
const { syncAll } = require('../services/jobSources');

(async () => {
  await connectDB();
  const results = await syncAll({ force: process.argv.includes('--force') });
  console.table(results);
  await mongoose.disconnect();
})().catch((error) => {
  console.error(error);
  process.exit(1);
});
