// Application lifecycle:
//
// submitted -> in_review -> shortlisted -> interview -> offer -> hired
//     \___________\______________\____________\_________\----> rejected
//
// The candidate can "withdraw" at any time before a final status.

const APPLICATION_STATUSES = [
  'submitted',
  'in_review',
  'shortlisted',
  'interview',
  'offer',
  'hired',
  'rejected',
  'withdrawn',
];

// Statuses after which nothing can change anymore
const FINAL_STATUSES = ['hired', 'rejected', 'withdrawn'];

// Allowed transitions for the recruiter
const RECRUITER_TRANSITIONS = {
  submitted: ['in_review', 'rejected'],
  in_review: ['shortlisted', 'rejected'],
  shortlisted: ['interview', 'rejected'],
  interview: ['offer', 'rejected'],
  offer: ['hired', 'rejected'],
  hired: [],
  rejected: [],
  withdrawn: [],
};

const canRecruiterMove = (from, to) =>
  (RECRUITER_TRANSITIONS[from] || []).includes(to);

const canCandidateWithdraw = (status) => !FINAL_STATUSES.includes(status);

module.exports = {
  APPLICATION_STATUSES,
  FINAL_STATUSES,
  RECRUITER_TRANSITIONS,
  canRecruiterMove,
  canCandidateWithdraw,
};
