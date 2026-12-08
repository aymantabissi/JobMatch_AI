"""'Recommended for you': the best jobs for a candidate, with a reason.

1. Score every job with the matching engine (skills + text + location).
2. Keep only good matches (>= MIN_SCORE) the candidate has not applied to.
3. Small bonus for recent jobs (a fresh offer is more useful).
4. Diversity: at most MAX_PER_COMPANY jobs from the same company, and no
   duplicates (same title at the same company).
"""

import unicodedata

from app.services.matching_engine import match_jobs

MIN_SCORE = 40          # below this, the job is not worth recommending
MAX_PER_COMPANY = 2
FRESH_DAYS = 7          # jobs younger than this get a bonus
FRESH_BONUS = 5         # max bonus points (for a job posted today)


def _key(text: str) -> str:
    text = unicodedata.normalize("NFKD", (text or "").lower())
    return " ".join("".join(c for c in text if not unicodedata.combining(c)).split())


def _freshness_bonus(days: int) -> float:
    if days is None or days < 0 or days >= FRESH_DAYS:
        return 0.0
    return FRESH_BONUS * (1 - days / FRESH_DAYS)


def _reason(result: dict, job: dict) -> str:
    """Short explanation shown on the card."""
    matched = result["matchedSkills"]
    total = len(matched) + len(result["missingSkills"])
    parts = []

    if total and matched:
        top = ", ".join(matched[:3])
        parts.append(f"You have {len(matched)} of {total} skills ({top})")
    elif result["breakdown"].get("text", 0) >= 50:
        parts.append("Close to your experience")

    if job.get("remote"):
        parts.append("Remote")
    elif result["breakdown"].get("location") == 100:
        parts.append("Near you")

    days = job.get("postedDaysAgo")
    if days is not None and 0 <= days <= 2:
        parts.append("New")

    return " · ".join(parts) or "Matches your profile"


def recommend(candidate: dict, jobs: list[dict], limit: int = 10) -> list[dict]:
    """Best jobs for this candidate, best first."""
    if not jobs:
        return []

    by_id = {job["id"]: job for job in jobs}
    scored = []
    for result in match_jobs(candidate, jobs):
        if result["score"] < MIN_SCORE:
            continue
        job = by_id[result["jobId"]]
        rank = result["score"] + _freshness_bonus(job.get("postedDaysAgo"))
        scored.append((rank, result, job))

    scored.sort(key=lambda item: item[0], reverse=True)

    picked = []
    per_company: dict[str, int] = {}
    seen: set[str] = set()

    for _, result, job in scored:
        company = _key(job.get("company", ""))
        duplicate = f"{_key(job.get('title', ''))}|{company}"
        if duplicate in seen or per_company.get(company, 0) >= MAX_PER_COMPANY:
            continue

        seen.add(duplicate)
        per_company[company] = per_company.get(company, 0) + 1
        picked.append({
            "jobId": result["jobId"],
            "score": result["score"],
            "matchedSkills": result["matchedSkills"],
            "missingSkills": result["missingSkills"],
            "reason": _reason(result, job),
        })
        if len(picked) >= limit:
            break

    return picked
