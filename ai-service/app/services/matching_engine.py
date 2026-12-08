"""Match score between a candidate profile and jobs (0-100, explainable).

score = 60% skills + 30% text similarity + 10% location
        (if the job lists no skill: 75% text + 25% location)

- skills   : share of the job's skills the candidate has
- text     : TF-IDF similarity between the profile and the job description
- location : remote job, or same city
"""

import unicodedata

from app.services.skill_extractor import extract_skills
from app.services.text_similarity import similarities

# Cosine similarity between a CV and a job rarely goes above ~0.35, even for
# a very good fit. We map 0 -> 0 and >= TEXT_FULL -> 1.
TEXT_FULL = 0.35

WEIGHTS_WITH_SKILLS = {"skills": 0.60, "text": 0.30, "location": 0.10}
WEIGHTS_NO_SKILLS = {"skills": 0.0, "text": 0.75, "location": 0.25}


def _plain(text: str) -> str:
    text = unicodedata.normalize("NFKD", (text or "").lower())
    return "".join(c for c in text if not unicodedata.combining(c)).strip()


def canonical_skills(values: list[str], extra_text: str = "") -> list[str]:
    """Normalise skills: 'react', 'React.js' -> 'React'. Keeps unknown ones."""
    found: list[str] = []
    seen: set[str] = set()

    def add(skill: str):
        key = skill.lower()
        if key not in seen:
            seen.add(key)
            found.append(skill)

    for value in values or []:
        known = extract_skills(value)
        if known:
            for s in known:
                add(s)
        elif value and value.strip():
            add(value.strip())  # skill not in our dictionary: keep as written

    for s in extract_skills(extra_text):
        add(s)
    return found


def _candidate_text(c: dict) -> str:
    parts = [c.get("headline", ""), c.get("about", ""), " ".join(c.get("skills", []))]
    for e in c.get("experience", []) or []:
        parts += [e.get("title", ""), e.get("description", "")]
    for e in c.get("education", []) or []:
        parts += [e.get("degree", ""), e.get("school", "")]
    return "\n".join(p for p in parts if p)


def _job_text(j: dict) -> str:
    return "\n".join([
        j.get("title", ""),
        j.get("description", ""),
        " ".join(j.get("requirements", []) or []),
        " ".join(j.get("skills", []) or []),
    ])


def _location_score(candidate_location: str, job: dict) -> float:
    if job.get("remote"):
        return 1.0
    cand = _plain(candidate_location).split(",")[0].strip()
    if not cand:
        return 0.5  # unknown: neutral
    return 1.0 if cand in _plain(job.get("location", "")) else 0.0


def match_jobs(candidate: dict, jobs: list[dict]) -> list[dict]:
    """Score every job for this candidate."""
    cand_skills = canonical_skills(candidate.get("skills", []), _candidate_text(candidate))
    cand_keys = {s.lower() for s in cand_skills}

    text_scores = similarities(_candidate_text(candidate), [_job_text(j) for j in jobs])

    results = []
    for job, text_sim in zip(jobs, text_scores):
        # The job's own skills + the skills written in its description
        job_skills = canonical_skills(
            job.get("skills", []) or [],
            "\n".join([job.get("title", ""), job.get("description", ""),
                       " ".join(job.get("requirements", []) or [])]),
        )
        matched = [s for s in job_skills if s.lower() in cand_keys]
        missing = [s for s in job_skills if s.lower() not in cand_keys]

        parts = {
            "skills": len(matched) / len(job_skills) if job_skills else 0.0,
            "text": min(1.0, text_sim / TEXT_FULL),
            "location": _location_score(candidate.get("location", ""), job),
        }
        weights = WEIGHTS_WITH_SKILLS if job_skills else WEIGHTS_NO_SKILLS
        score = sum(parts[k] * w for k, w in weights.items())

        results.append({
            "jobId": job.get("id"),
            "score": round(score * 100),
            "matchedSkills": matched[:15],
            "missingSkills": missing[:15],
            "breakdown": {k: round(v * 100) for k, v in parts.items()},
        })
    return results


def has_enough_profile(candidate: dict) -> bool:
    """No skills and no text at all -> a score would be meaningless."""
    return bool(candidate.get("skills") or _candidate_text(candidate).strip())
