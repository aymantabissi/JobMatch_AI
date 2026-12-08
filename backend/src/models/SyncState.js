const mongoose = require('mongoose');

// Remembers when each job API was last called, so restarting the server
// (nodemon restarts a lot) does not call the API again and again.
const syncStateSchema = new mongoose.Schema(
  {
    provider: { type: String, required: true, unique: true },
    lastRunAt: { type: Date, default: null },
    lastStatus: { type: String, default: '' }, // "ok" or the error message
    imported: { type: Number, default: 0 }, // new jobs in the last run
    updated: { type: Number, default: 0 },
    removed: { type: Number, default: 0 },
  },
  { timestamps: true }
);

module.exports = mongoose.model('SyncState', syncStateSchema);
