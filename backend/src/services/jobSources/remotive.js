// Remotive public API (remote jobs) — https://github.com/remotive-com/remote-jobs-api
//
// Their terms (we respect them):
// - call it at most ~4 times a day  -> sync every 6 hours (see index.js)
// - link back to the Remotive job URL and mention Remotive as the source
//   -> externalUrl + "via Remotive" badge in the app
// - don't hide their jobs behind a sign-up -> public /jobs page in the app
const { htmlToText, mapJobType, clip, toDate, fetchJson } = require('./helpers');

const name = 'remotive';

const isEnabled = () => process.env.REMOTIVE_ENABLED !== 'false';

async function fetchJobs() {
  const url = new URL(
    process.env.REMOTIVE_API_URL || 'https://remotive.com/api/remote-jobs'
  );
  url.searchParams.set('category', process.env.REMOTIVE_CATEGORY || 'software-dev');
  url.searchParams.set('limit', process.env.REMOTIVE_LIMIT || '100');

  const data = await fetchJson(url);
  const jobs = Array.isArray(data.jobs) ? data.jobs : [];

  return jobs
    .filter((j) => j.id && j.title && j.url)
    .map((j) => ({
      externalId: String(j.id),
      externalUrl: j.url,
      title: clip(j.title, 200),
      company: clip(j.company_name, 120) || 'Unknown company',
      companyLogo: j.company_logo_url || j.company_logo || '',
      location: clip(j.candidate_required_location, 120) || 'Worldwide',
      remote: true,
      type: mapJobType(j.job_type),
      salary: clip(j.salary, 80),
      description: clip(htmlToText(j.description), 8000) || clip(j.title, 200),
      skills: (Array.isArray(j.tags) ? j.tags : [])
        .map((t) => clip(t, 40))
        .filter(Boolean)
        .slice(0, 15),
      postedAt: toDate(j.publication_date),
    }));
}

module.exports = { name, label: 'Remotive', isEnabled, fetchJobs };
