require('dotenv').config();
const app = require('./app');
const connectDB = require('./config/db');
const { startJobSync } = require('./services/jobSources');
const User = require('./models/User');

const PORT = process.env.PORT || 5000;

connectDB().then(async () => {
  // Accounts created before email verification existed count as verified
  await User.updateMany(
    { emailVerified: { $exists: false } },
    { $set: { emailVerified: true } }
  );

  app.listen(PORT, () => {
    console.log(`Server running on port ${PORT}`);
  });

  // Import jobs from external APIs (Remotive, Jooble) in the background
  startJobSync();
});
