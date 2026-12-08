require('dotenv').config();
const app = require('./app');
const connectDB = require('./config/db');
const { startJobSync } = require('./services/jobSources');

const PORT = process.env.PORT || 5000;

connectDB().then(() => {
  app.listen(PORT, () => {
    console.log(`Server running on port ${PORT}`);
  });

  // Import jobs from external APIs (Remotive, Jooble) in the background
  startJobSync();
});
