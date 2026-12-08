const mongoose = require('mongoose');

// A job bookmarked by a candidate ("Saved jobs" tab)
const savedJobSchema = new mongoose.Schema(
  {
    candidate: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    job: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Job',
      required: true,
    },
  },
  { timestamps: true } // createdAt = date the job was saved
);

// A job is saved only once per candidate (+ fast "my saved jobs" query)
savedJobSchema.index({ candidate: 1, job: 1 }, { unique: true });
savedJobSchema.index({ candidate: 1, createdAt: -1 });

module.exports = mongoose.model('SavedJob', savedJobSchema);
