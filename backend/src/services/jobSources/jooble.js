// Jooble REST API — https://jooble.org/api/about
//
// DISABLED until JOOBLE_API_KEY is set in .env.
// - Free plan: 100 requests/day per key. We call it once per sync (4/day).
// - A key works for ONE country (the domain where you asked for it).
//   Morocco support is not confirmed in their docs: ask Jooble support and
//   check their API terms before enabling it.
const { htmlToText, mapJobType, clip, toDate, fetchJson } = require('./helpers');

const name = 'jooble';

const isEnabled = () => Boolean(process.env.JOOBLE_API_KEY);

async function fetchJobs() {
  const base = process.env.JOOBLE_API_URL || 'https://jooble.org/api';

  const data = await fetchJson(`${base}/${process.env.JOOBLE_API_KEY}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      keywords: process.env.JOOBLE_KEYWORDS || 'developer',
      location: process.env.JOOBLE_LOCATION || 'Morocco',
      page: '1',
      ResultOnPage: 50,
    }),
  });

  const jobs = Array.isArray(data.jobs) ? data.jobs : [];

  return jobs
    .filter((j) => j.id && j.title && j.link)
    .map((j) => {
      const location = clip(j.location, 120) || 'Morocco';
      return {
        externalId: String(j.id),
        externalUrl: j.link,
        title: clip(htmlToText(j.title), 200),
        company: clip(j.company, 120) || 'Unknown company',
        companyLogo: '',
        location,
        remote: /remote|t[ée]l[ée]travail/i.test(`${location} ${j.title}`),
        type: mapJobType(j.type),
        salary: clip(j.salary, 80),
        description: clip(htmlToText(j.snippet), 8000) || clip(j.title, 200),
        skills: [],
        postedAt: toDate(j.updated),
      };
    });
}

module.exports = { name, label: 'Jooble', isEnabled, fetchJobs };
