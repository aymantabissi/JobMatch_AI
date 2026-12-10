"""Career advice for a candidate ("Improve my profile").

1. Profile checklist  -> what is missing in the profile (score 0-100)
2. Market analysis    -> among the jobs that fit the candidate, which skills
                         they ask for most that the candidate does not have
3. What-if simulation -> for each missing skill, the candidate's match
                         scores are computed again as if they had it:
                         "Learn Docker: +9 points on 12 jobs, 3 more strong
                         matches". The advice is measured, not guessed.
"""

from collections import Counter

from app.services.matching_engine import has_enough_profile, match_jobs

RELEVANT_SCORE = 35   # a job "fits" the candidate from this score
MAX_RELEVANT = 60     # analyse at most the 60 best jobs
MIN_RELEVANT = 8      # weak profile: still analyse the 8 best jobs
STRONG_MATCH = 70     # same threshold as the "strong match" badge
MAX_GAPS = 6
MAX_STRENGTHS = 6

# (key, label, points, tip). Points add up to 100.
CHECKLIST = [
    ("headline", "Job title", 15,
     'Add the job you are looking for, e.g. "Flutter Developer".'),
    ("skills", "5 skills or more", 25,
     "List your technical skills: they count for 60% of the match score."),
    ("experience", "Experience", 20,
     "Add an internship, a job or a project with what you did."),
    ("education", "Education", 10, "Add your degree and school."),
    ("about", "About you", 10,
     "Write 2-3 sentences about what you do and what you want."),
    ("location", "City", 10, "Add your city: local jobs score higher."),
    ("cv", "CV uploaded", 10, "Upload your CV so recruiters can read it."),
]


def _profile_checklist(c: dict, has_cv: bool) -> tuple[int, list[dict]]:
    done = {
        "headline": bool(c.get("headline", "").strip()),
        "skills": len(c.get("skills") or []) >= 5,
        "experience": bool(c.get("experience")),
        "education": bool(c.get("education")),
        "about": len(c.get("about", "").strip()) >= 60,
        "location": bool(c.get("location", "").strip()),
        "cv": has_cv,
    }
    items = [
        {"key": key, "label": label, "done": done[key], "points": points, "tip": tip}
        for key, label, points, tip in CHECKLIST
    ]
    score = sum(i["points"] for i in items if i["done"])
    return score, items


def _relevant(results: list[dict]) -> list[dict]:
    """Jobs that fit the candidate, best first."""
    ranked = sorted(results, key=lambda r: r["score"], reverse=True)
    fit = [r for r in ranked if r["score"] >= RELEVANT_SCORE][:MAX_RELEVANT]
    return fit if len(fit) >= MIN_RELEVANT else ranked[:MIN_RELEVANT]


def career_insights(candidate: dict, jobs: list[dict], has_cv: bool = False) -> dict:
    profile_score, checklist = _profile_checklist(candidate, has_cv)
    base = {
        "profileScore": profile_score,
        "checklist": checklist,
        "jobsAnalysed": len(jobs),
    }

    if not has_enough_profile(candidate) or not jobs:
        return {**base, "enoughProfile": has_enough_profile(candidate),
                "relevantJobs": 0, "averageScore": None, "strongMatches": 0,
                "skillGaps": [], "strengths": []}

    results = match_jobs(candidate, jobs)
    relevant = _relevant(results)
    by_id = {j["id"]: j for j in jobs}
    relevant_jobs = [by_id[r["jobId"]] for r in relevant]
    before = {r["jobId"]: r["score"] for r in relevant}
    strong_before = sum(1 for s in before.values() if s >= STRONG_MATCH)

    # Skills the market asks for (count = number of fitting jobs)
    missing = Counter()
    matched = Counter()
    examples: dict[str, list[str]] = {}
    for r in relevant:
        for s in r["missingSkills"]:
            missing[s] += 1
            examples.setdefault(s, [])
            title = by_id[r["jobId"]].get("title", "")
            if title and title not in examples[s] and len(examples[s]) < 3:
                examples[s].append(title)
        for s in r["matchedSkills"]:
            matched[s] += 1

    # What-if: match again with one more skill, measure the gain
    gaps = []
    for skill, count in missing.most_common(MAX_GAPS):
        simulated = {**candidate, "skills": [*(candidate.get("skills") or []), skill]}
        after = {r["jobId"]: r["score"] for r in match_jobs(simulated, relevant_jobs)}
        concerned = [jid for jid in before if skill in
                     next(r for r in relevant if r["jobId"] == jid)["missingSkills"]]
        gain = (sum(after[j] - before[j] for j in concerned) / len(concerned)
                if concerned else 0)
        strong_after = sum(1 for s in after.values() if s >= STRONG_MATCH)
        gaps.append({
            "skill": skill,
            "jobs": count,
            "share": round(100 * count / len(relevant)),
            "averageGain": round(gain),
            "newStrongMatches": max(0, strong_after - strong_before),
            "exampleJobs": examples.get(skill, []),
        })
    # Most useful first: total score points won over all fitting jobs
    # (a skill asked by many jobs beats a big gain on a single one)
    gaps.sort(key=lambda g: (g["jobs"] * g["averageGain"], g["newStrongMatches"]),
              reverse=True)

    return {
        **base,
        "enoughProfile": True,
        "relevantJobs": len(relevant),
        "averageScore": round(sum(before.values()) / len(before)) if before else None,
        "strongMatches": strong_before,
        "skillGaps": gaps,
        "strengths": [{"skill": s, "jobs": n} for s, n in matched.most_common(MAX_STRENGTHS)],
    }
