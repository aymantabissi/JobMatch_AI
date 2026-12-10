// Demo data for the presentation.
//
//   npm run seed            -> creates the demo accounts (once)
//   npm run seed -- --reset -> deletes the demo accounts and creates them again
//
// All demo accounts end with @demo.jobmatch.ma, password: Demo1234
// Real accounts are never touched.
require('dotenv').config();
const mongoose = require('mongoose');

const connectDB = require('../config/db');
const Application = require('../models/Application');
const CandidateProfile = require('../models/CandidateProfile');
const Job = require('../models/Job');
const Notification = require('../models/Notification');
const SavedJob = require('../models/SavedJob');
const User = require('../models/User');
const { saveMatchScore } = require('../utils/matching');
const { notifyStatusChange, notifyNewApplication } = require('../utils/notify');

const DOMAIN = '@demo.jobmatch.ma';
const PASSWORD = 'Demo1234';
const DAY = 24 * 60 * 60 * 1000;
const daysAgo = (n) => new Date(Date.now() - n * DAY);

const RECRUITERS = [
  { key: 'atlas', fullName: 'Youssef Benali', email: `recruiter${DOMAIN}`, companyName: 'Atlas Digital' },
  { key: 'souk', fullName: 'Nadia Chraibi', email: `hr.souktech${DOMAIN}`, companyName: 'Souk Tech' },
];

const CANDIDATES = [
  {
    key: 'sara',
    fullName: 'Sara El Amrani',
    email: `sara${DOMAIN}`,
    profile: {
      headline: 'Full-Stack Developer (React / Node.js)',
      location: 'Casablanca, Maroc',
      phone: '+212 600 000 001',
      about: 'Full-stack developer with 2 years of experience building web apps with React, Node.js and MongoDB.',
      skills: ['React', 'Node.js', 'Express.js', 'MongoDB', 'TypeScript', 'Git', 'Docker'],
      experience: [
        { title: 'Full-Stack Developer', company: 'WebFactory', period: '2024 – Present', description: 'React front-ends and Node.js REST APIs.' },
        { title: 'Internship — Web Developer', company: 'Startup Rabat', period: '2023', description: 'Dashboard in React with charts.' },
      ],
      education: [{ school: 'ENSA Marrakech', degree: 'Software Engineering', period: '2019 – 2024' }],
    },
  },
  {
    key: 'omar',
    fullName: 'Omar Idrissi',
    email: `omar${DOMAIN}`,
    profile: {
      headline: 'Data Scientist / Machine Learning',
      location: 'Rabat, Maroc',
      about: 'Machine learning engineer: NLP, recommendation systems and model deployment.',
      skills: ['Python', 'Machine Learning', 'Scikit-learn', 'TensorFlow', 'Pandas', 'NLP', 'FastAPI', 'SQL'],
      experience: [
        { title: 'Data Scientist', company: 'Oasis Bank', period: '2023 – Present', description: 'Churn prediction and NLP on customer messages.' },
      ],
      education: [{ school: 'INPT Rabat', degree: 'Data Engineering', period: '2018 – 2023' }],
    },
  },
  {
    key: 'lina',
    fullName: 'Lina Tazi',
    email: `lina${DOMAIN}`,
    profile: {
      headline: 'UI/UX Designer',
      location: 'Marrakech, Maroc',
      about: 'Product designer: user research, design systems and Figma prototypes.',
      skills: ['Figma', 'UML', 'HTML', 'CSS'],
      experience: [{ title: 'UI/UX Designer', company: 'Medina Studio', period: '2022 – Present' }],
      education: [{ school: 'ESAV Marrakech', degree: 'Digital Design', period: '2018 – 2022' }],
    },
  },
];

const JOBS = [
  // Waiting for an admin review (anti-spam): not visible to candidates yet
  { key: 'devops', by: 'souk', title: 'DevOps Engineer', location: 'Tanger', type: 'Full-time', salary: '15 000 – 19 000 MAD / month', days: 0, moderation: 'pending',
    description: 'Run our Kubernetes clusters, CI/CD pipelines and monitoring for the Souk Tech marketplace.',
    requirements: ['Docker and Kubernetes', 'CI/CD (GitHub Actions)', 'Linux'], skills: ['Docker', 'Kubernetes', 'CI/CD', 'Linux'] },
  { key: 'fullstack', by: 'atlas', title: 'Full-Stack Developer (React / Node.js)', location: 'Casablanca', type: 'Full-time', salary: '12 000 – 16 000 MAD / month', days: 1,
    description: 'Atlas Digital builds web platforms for Moroccan companies. You will develop React front-ends and Node.js / Express APIs with MongoDB.',
    requirements: ['2+ years with React and Node.js', 'REST APIs and MongoDB', 'Git and code reviews'], skills: ['React', 'Node.js', 'Express.js', 'MongoDB', 'Git'] },
  { key: 'flutter', by: 'atlas', title: 'Flutter Developer', location: 'Casablanca', type: 'Full-time', salary: '11 000 – 15 000 MAD / month', days: 3,
    description: 'Build cross-platform mobile apps with Flutter and Dart, connected to our Node.js APIs.',
    requirements: ['Flutter and Dart', 'State management (Riverpod or Bloc)', 'REST APIs'], skills: ['Flutter', 'Dart', 'REST API', 'Git'] },
  { key: 'designer', by: 'atlas', title: 'UI/UX Designer', location: 'Marrakech', type: 'Full-time', salary: '9 000 – 12 000 MAD / month', days: 6,
    description: 'Design our web and mobile products, from user research to polished Figma prototypes.',
    requirements: ['Strong Figma portfolio', 'Design systems'], skills: ['Figma'] },
  { key: 'ml', by: 'souk', title: 'Machine Learning Engineer', location: 'Rabat', remote: true, type: 'Full-time', salary: '16 000 – 22 000 MAD / month', days: 2,
    description: 'Build recommendation and NLP models for our e-commerce platform and deploy them with FastAPI and Docker.',
    requirements: ['Python, Scikit-learn or TensorFlow', 'NLP or recommender systems', 'Model deployment (FastAPI, Docker)'], skills: ['Python', 'Machine Learning', 'NLP', 'FastAPI', 'Docker'] },
  { key: 'backend', by: 'souk', title: 'Backend Engineer (Node.js)', location: 'Rabat', remote: true, type: 'Full-time', salary: '14 000 – 20 000 MAD / month', days: 4,
    description: 'Design scalable APIs for our marketplace: Node.js, Express, MongoDB, Docker and CI/CD.',
    requirements: ['Node.js and Express', 'MongoDB', 'Docker'], skills: ['Node.js', 'Express.js', 'MongoDB', 'Docker', 'CI/CD'] },
  { key: 'intern', by: 'souk', title: 'Data Analyst Intern', location: 'Rabat', type: 'Internship', salary: '4 000 MAD / month', days: 9,
    description: '6-month internship: dashboards and analysis with SQL, Python and Power BI.',
    requirements: ['SQL', 'Python (Pandas)'], skills: ['SQL', 'Python', 'Pandas', 'Power BI'] },
];

// candidate -> job, final status (each step is added to the history)
const APPLICATIONS = [
  { who: 'sara', job: 'fullstack', status: 'shortlisted', letter: 'I build React + Node.js apps every day and would love to join Atlas Digital.' },
  { who: 'sara', job: 'backend', status: 'submitted' },
  { who: 'omar', job: 'ml', status: 'interview', letter: 'NLP and recommendation systems are exactly what I work on.' },
  { who: 'omar', job: 'intern', status: 'in_review' },
  { who: 'lina', job: 'designer', status: 'offer' },
];
const STEPS = ['submitted', 'in_review', 'shortlisted', 'interview', 'offer'];

async function removeDemoData() {
  const users = await User.find({ email: { $regex: `${DOMAIN.replace(/\./g, '\\.')}$` } });
  const ids = users.map((u) => u._id);
  const jobIds = await Job.find({ recruiter: { $in: ids } }).distinct('_id');

  await Application.deleteMany({ $or: [{ candidate: { $in: ids } }, { job: { $in: jobIds } }] });
  await SavedJob.deleteMany({ $or: [{ candidate: { $in: ids } }, { job: { $in: jobIds } }] });
  await Job.deleteMany({ _id: { $in: jobIds } });
  await CandidateProfile.deleteMany({ user: { $in: ids } });
  await Notification.deleteMany({ user: { $in: ids } });
  await User.deleteMany({ _id: { $in: ids } });
  return users.length;
}

async function seed() {
  const users = {};
  for (const r of RECRUITERS) {
    users[r.key] = await User.create({ ...r, role: 'recruiter', password: PASSWORD, emailVerified: true });
  }
  for (const c of CANDIDATES) {
    users[c.key] = await User.create({ fullName: c.fullName, email: c.email, role: 'candidate', password: PASSWORD, emailVerified: true });
    await CandidateProfile.create({ user: users[c.key]._id, ...c.profile });
  }

  const jobs = {};
  for (const j of JOBS) {
    const { key, by, days, ...data } = j;
    jobs[key] = await Job.create({
      ...data,
      company: users[by].companyName,
      recruiter: users[by]._id,
      postedAt: daysAgo(days),
    });
  }

  let scored = 0;
  for (const a of APPLICATIONS) {
    const job = jobs[a.job];
    const candidate = users[a.who];
    const last = STEPS.indexOf(a.status);
    const history = STEPS.slice(0, last + 1).map((status, i) => ({
      status,
      changedBy: i === 0 ? candidate._id : job.recruiter,
      note: i === 0 ? 'Candidature envoyée' : '',
      at: daysAgo(Math.max(0, last - i)),
    }));

    const app = await Application.create({
      job: job._id,
      candidate: candidate._id,
      recruiter: job.recruiter,
      status: a.status,
      coverLetter: a.letter || '',
      history,
    });
    await Job.updateOne({ _id: job._id }, { $inc: { applicantsCount: 1 } });

    // AI score (only if the ai-service is running)
    if (await saveMatchScore(app, job)) scored++;

    await notifyNewApplication({ application: app, job, candidateName: candidate.fullName });
    if (a.status !== 'submitted') {
      await notifyStatusChange({ application: app, job, status: a.status });
    }
  }

  await SavedJob.create({ candidate: users.sara._id, job: jobs.flutter._id });
  await SavedJob.create({ candidate: users.omar._id, job: jobs.backend._id });

  return { users: Object.keys(users).length, jobs: JOBS.length, applications: APPLICATIONS.length, scored };
}

(async () => {
  await connectDB();

  if (process.argv.includes('--reset')) {
    console.log(`Removed ${await removeDemoData()} demo account(s).`);
  } else if (await User.exists({ email: RECRUITERS[0].email })) {
    console.log('Demo data already exists. Use "npm run seed -- --reset" to recreate it.');
    await mongoose.disconnect();
    return;
  }

  const result = await seed();
  console.log('Demo data created:', result);
  if (!result.scored) {
    console.log('(AI scores will be computed later: the ai-service was not reachable.)');
  }
  console.log(`\nLogin with any of these accounts, password: ${PASSWORD}`);
  for (const u of [...RECRUITERS, ...CANDIDATES]) {
    console.log(`  ${u.email.padEnd(34)} ${RECRUITERS.includes(u) ? 'recruiter' : 'candidate'}`);
  }
  await mongoose.disconnect();
})().catch(async (error) => {
  console.error(error);
  await mongoose.disconnect();
  process.exit(1);
});
