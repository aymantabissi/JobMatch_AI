const mongoose = require('mongoose');

const NOTIFICATION_TYPES = [
  'application_status', // candidate: the recruiter changed my status
  'new_application', // recruiter: someone applied to my job
  'application_withdrawn', // recruiter: a candidate withdrew
  'new_matches', // candidate: new jobs that match my profile
  'job_moderated', // recruiter: an admin approved / rejected / closed / removed my job
  'job_pending', // admin: a recruiter's job is waiting for review
];

const notificationSchema = new mongoose.Schema(
  {
    // Who receives it
    user: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },

    type: { type: String, enum: NOTIFICATION_TYPES, required: true },
    title: { type: String, required: true, trim: true },
    message: { type: String, trim: true, default: '' },

    // Page to open in the app when the notification is tapped
    link: { type: String, default: '' },

    // Extra info for the app (icon / colour by status…)
    data: {
      applicationId: { type: mongoose.Schema.Types.ObjectId, ref: 'Application' },
      jobId: { type: mongoose.Schema.Types.ObjectId, ref: 'Job' },
      status: { type: String },
    },

    read: { type: Boolean, default: false },
    readAt: { type: Date, default: null },
  },
  { timestamps: true }
);

// "My notifications, newest first" and "how many unread"
notificationSchema.index({ user: 1, createdAt: -1 });
notificationSchema.index({ user: 1, read: 1 });

module.exports = mongoose.model('Notification', notificationSchema);
module.exports.NOTIFICATION_TYPES = NOTIFICATION_TYPES;
