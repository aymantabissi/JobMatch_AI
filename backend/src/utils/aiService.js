const fs = require('fs');

// Read at call time (not at load time) so .env / tests can change it
const aiUrl = () => process.env.AI_SERVICE_URL || 'http://127.0.0.1:8000';
const TIMEOUT_MS = 20000; // 20 s max for the CV analysis
const MATCH_TIMEOUT_MS = 8000; // matching must stay fast (job list)

// Error with an HTTP status we can send back to the app
class AiServiceError extends Error {
  constructor(message, status) {
    super(message);
    this.status = status;
  }
}

/**
 * Sends a CV (PDF on disk) to the ai-service and returns the profile
 * fields it found: { headline, phone, location, about, skills, ... }.
 */
async function parseCvFile(filePath, fileName = 'cv.pdf') {
  const buffer = await fs.promises.readFile(filePath);

  const form = new FormData();
  form.append('file', new Blob([buffer], { type: 'application/pdf' }), fileName);

  let response;
  try {
    response = await fetch(`${aiUrl()}/parse-cv`, {
      method: 'POST',
      body: form,
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
  } catch (error) {
    // ai-service stopped, wrong URL or too slow
    throw new AiServiceError("Le service d'analyse de CV est indisponible", 503);
  }

  const data = await response.json().catch(() => ({}));

  if (!response.ok) {
    // FastAPI puts its error message in "detail"
    throw new AiServiceError(data.detail || 'Analyse du CV impossible', 422);
  }

  return data.profile || {};
}

/**
 * Match score of each job for one candidate.
 * Returns { enoughProfile, results: [{ jobId, score, matchedSkills,
 * missingSkills, breakdown }] }.
 */
async function matchJobs(candidate, jobs) {
  let response;
  try {
    response = await fetch(`${aiUrl()}/match`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ candidate, jobs }),
      signal: AbortSignal.timeout(MATCH_TIMEOUT_MS),
    });
  } catch (error) {
    throw new AiServiceError('Le service de matching est indisponible', 503);
  }

  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    throw new AiServiceError('Matching impossible', 502);
  }
  return {
    enoughProfile: data.enoughProfile !== false,
    results: Array.isArray(data.results) ? data.results : [],
  };
}

/**
 * Top jobs for one candidate ("Recommended for you").
 * Returns { enoughProfile, results: [{ jobId, score, matchedSkills,
 * missingSkills, reason }] }.
 */
async function recommendJobs(candidate, jobs, limit = 10) {
  let response;
  try {
    response = await fetch(`${aiUrl()}/recommend`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ candidate, jobs, limit }),
      signal: AbortSignal.timeout(MATCH_TIMEOUT_MS),
    });
  } catch (error) {
    throw new AiServiceError('Le service de recommandation est indisponible', 503);
  }

  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    throw new AiServiceError('Recommandation impossible', 502);
  }
  return {
    enoughProfile: data.enoughProfile !== false,
    results: Array.isArray(data.results) ? data.results : [],
  };
}

module.exports = { parseCvFile, matchJobs, recommendJobs, AiServiceError };
