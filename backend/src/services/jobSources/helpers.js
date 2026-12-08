// Small helpers shared by the job API providers.

const ENTITIES = {
  '&amp;': '&',
  '&lt;': '<',
  '&gt;': '>',
  '&quot;': '"',
  '&#39;': "'",
  '&apos;': "'",
  '&nbsp;': ' ',
};

/** HTML description -> readable plain text (keeps paragraphs and bullets). */
function htmlToText(html = '') {
  return String(html)
    .replace(/<(script|style)[\s\S]*?<\/\1>/gi, '')
    .replace(/<li[^>]*>/gi, '\n• ')
    .replace(/<\/(p|div|h[1-6]|li|ul|ol)>|<br\s*\/?>/gi, '\n')
    .replace(/<[^>]+>/g, '')
    .replace(/&(amp|lt|gt|quot|apos|nbsp|#39);/g, (m) => ENTITIES[m] ?? m)
    .replace(/&#(\d+);/g, (_, n) => String.fromCharCode(Number(n)))
    .replace(/[ \t]+/g, ' ')
    .replace(/\n\s*\n\s*(\n\s*)+/g, '\n\n')
    .trim();
}

/** "full_time" / "Full-time" / "internship"… -> one of our JOB_TYPES. */
function mapJobType(value = '') {
  const v = String(value).toLowerCase();
  if (v.includes('part')) return 'Part-time';
  if (v.includes('intern') || v.includes('stage')) return 'Internship';
  if (v.includes('contract') || v.includes('freelance') || v.includes('temp')) {
    return 'Contract';
  }
  return 'Full-time';
}

const clip = (text, max) => String(text ?? '').trim().slice(0, max);

/** Valid date or "now". */
const toDate = (value) => {
  const d = new Date(value);
  return Number.isNaN(d.getTime()) ? new Date() : d;
};

/** fetch() that returns JSON and fails with a clear message. */
async function fetchJson(url, options = {}) {
  const response = await fetch(url, {
    ...options,
    signal: AbortSignal.timeout(30000),
  });
  if (!response.ok) {
    throw new Error(`HTTP ${response.status} from ${new URL(url).host}`);
  }
  return response.json();
}

module.exports = { htmlToText, mapJobType, clip, toDate, fetchJson };
