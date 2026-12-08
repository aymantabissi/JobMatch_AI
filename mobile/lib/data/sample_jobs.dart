import '../models/job.dart';

/// DEMO DATA ONLY: used by the widget tests (fake repositories).
/// The app itself loads jobs from GET /api/jobs (see job_repository.dart).
const sampleJobs = <Job>[
  Job(
    id: '1',
    title: 'Flutter Developer',
    company: 'Atlas Digital',
    location: 'Casablanca',
    salary: '12 000 – 16 000 MAD / month',
    type: 'Full-time',
    postedDaysAgo: 1,
    matchScore: 94,
    matchedSkills: ['Flutter', 'Dart', 'REST API', 'Git'],
    missingSkills: ['Riverpod'],
    applicants: 38,
    description:
        'Atlas Digital is looking for a Flutter developer to build and ship '
        'cross-platform mobile apps used by thousands of customers. You will '
        'work closely with designers and backend engineers in an agile team.',
    requirements: [
      '2+ years of experience with Flutter and Dart',
      'State management (Riverpod, Bloc or Provider)',
      'REST APIs and JSON',
      'Git and code reviews',
    ],
  ),
  Job(
    id: '2',
    title: 'Backend Engineer (Node.js)',
    company: 'Souk Tech',
    location: 'Rabat',
    salary: '14 000 – 20 000 MAD / month',
    type: 'Full-time',
    remote: true,
    postedDaysAgo: 3,
    matchScore: 87,
    applicants: 52,
    description:
        'Join Souk Tech to design scalable APIs for our e-commerce platform. '
        'You will own services end-to-end, from design to production.',
    requirements: [
      'Node.js, Express and MongoDB',
      'Authentication (JWT) and security best practices',
      'Docker and CI/CD',
    ],
  ),
  Job(
    id: '3',
    title: 'UI/UX Designer',
    company: 'Medina Studio',
    location: 'Marrakech',
    salary: '9 000 – 13 000 MAD / month',
    type: 'Full-time',
    postedDaysAgo: 0,
    matchScore: 72,
    applicants: 17,
    description:
        'Medina Studio crafts digital products for international clients. '
        'We need a designer who can go from user research to polished UI.',
    requirements: [
      'Strong Figma portfolio',
      'Design systems and prototyping',
      'Basic understanding of mobile and web constraints',
    ],
  ),
  Job(
    id: '4',
    title: 'Data Analyst Intern',
    company: 'Oasis Bank',
    location: 'Casablanca',
    salary: '4 000 MAD / month',
    type: 'Internship',
    postedDaysAgo: 6,
    easyApply: false,
    matchScore: 65,
    applicants: 120,
    status: 'closed',
    description:
        'A 6-month internship in the data team: dashboards, reporting and '
        'analysis to support business decisions.',
    requirements: [
      'Final-year student in data, statistics or computer science',
      'SQL and Excel',
      'Python (pandas) is a plus',
    ],
  ),
  Job(
    id: '5',
    title: 'Machine Learning Engineer',
    company: 'Sahara AI',
    location: 'Tangier',
    salary: '18 000 – 25 000 MAD / month',
    type: 'Full-time',
    remote: true,
    postedDaysAgo: 2,
    matchScore: 81,
    applicants: 29,
    description:
        'Build and deploy ML models for document understanding and '
        'recommendation systems in production.',
    requirements: [
      'Python, PyTorch or TensorFlow',
      'NLP or recommender systems experience',
      'Model deployment (FastAPI, Docker)',
    ],
  ),
  Job(
    id: '6',
    title: 'Customer Support Specialist',
    company: 'Atlas Digital',
    location: 'Fès',
    salary: '6 000 – 7 500 MAD / month',
    type: 'Part-time',
    postedDaysAgo: 12,
    matchScore: 48,
    applicants: 64,
    description:
        'Help our customers get the most out of our products via chat, '
        'email and phone.',
    requirements: [
      'Excellent French and Arabic; English is a plus',
      'Empathy and clear written communication',
    ],
  ),
  // Imported job (like the ones synced from Remotive)
  Job(
    id: '7',
    title: 'Senior React Engineer',
    company: 'Globex Remote',
    location: 'Worldwide',
    salary: '\$90k - \$120k',
    type: 'Full-time',
    remote: true,
    postedDaysAgo: 4,
    easyApply: false,
    source: 'remotive',
    externalUrl: 'https://remotive.com/remote-jobs/software-dev/senior-react-7',
    description: 'Build product features with React and TypeScript.',
    requirements: [],
    skills: ['react', 'typescript'],
  ),
];
