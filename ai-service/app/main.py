import os
import secrets

from fastapi import Depends, FastAPI, File, Header, HTTPException, UploadFile
from pydantic import BaseModel, Field

from app.services.career_insights import career_insights
from app.services.cv_parser import extract_lines
from app.services.matching_engine import has_enough_profile, match_jobs
from app.services.profile_extractor import extract_profile
from app.services.recommendation_engine import recommend

MAX_CV_SIZE = 5 * 1024 * 1024  # 5 MB, same limit as the backend

app = FastAPI(title="JobMatch AI Service")


def require_api_key(x_api_key: str | None = Header(default=None)):
    """In production (AI_SERVICE_KEY set) only the backend may call us."""
    expected = os.environ.get("AI_SERVICE_KEY")
    if expected and not (x_api_key and secrets.compare_digest(x_api_key, expected)):
        raise HTTPException(401, "Invalid API key")


protected = [Depends(require_api_key)]


@app.get("/health")
def health_check():
    return {"status": "ok", "service": "JobMatch AI"}


@app.post("/parse-cv", dependencies=protected)
def parse_cv(file: UploadFile = File(...)):
    """Read a PDF CV and return the profile fields found in it."""
    data = file.file.read(MAX_CV_SIZE + 1)

    if len(data) > MAX_CV_SIZE:
        raise HTTPException(413, "Le CV ne doit pas dépasser 5 Mo")

    # A real PDF always starts with "%PDF"
    if not data.startswith(b"%PDF"):
        raise HTTPException(400, "Ce fichier n'est pas un PDF valide")

    try:
        lines = extract_lines(data)
    except Exception:
        raise HTTPException(422, "Impossible de lire ce PDF")

    if not lines:
        # Scanned CV = image only, no text inside
        raise HTTPException(422, "Aucun texte trouvé dans ce PDF (CV scanné ?)")

    return {"profile": extract_profile(lines)}


# ---------------------------------------------------------------------------
# Matching
# ---------------------------------------------------------------------------

class ExperienceIn(BaseModel):
    title: str = ""
    company: str = ""
    description: str = ""


class EducationIn(BaseModel):
    school: str = ""
    degree: str = ""


class CandidateIn(BaseModel):
    headline: str = ""
    location: str = ""
    about: str = ""
    skills: list[str] = []
    experience: list[ExperienceIn] = []
    education: list[EducationIn] = []


class JobIn(BaseModel):
    id: str
    title: str = ""
    company: str = ""
    postedDaysAgo: int = 0
    description: str = ""
    requirements: list[str] = []
    skills: list[str] = []
    location: str = ""
    remote: bool = False


class MatchRequest(BaseModel):
    candidate: CandidateIn
    jobs: list[JobIn] = Field(default_factory=list, max_length=300)


@app.post("/match", dependencies=protected)
def match(request: MatchRequest):
    """Match score (0-100) of each job for this candidate, with the reasons."""
    candidate = request.candidate.model_dump()

    if not has_enough_profile(candidate):
        # Empty profile: no score rather than a wrong one
        return {"enoughProfile": False, "results": []}

    jobs = [job.model_dump() for job in request.jobs]
    return {"enoughProfile": True, "results": match_jobs(candidate, jobs)}


# ---------------------------------------------------------------------------
# Recommendations
# ---------------------------------------------------------------------------

class RecommendRequest(BaseModel):
    candidate: CandidateIn
    jobs: list[JobIn] = Field(default_factory=list, max_length=500)
    limit: int = Field(default=10, ge=1, le=50)


@app.post("/recommend", dependencies=protected)
def recommendations(request: RecommendRequest):
    """Top jobs for this candidate, each with a short reason."""
    candidate = request.candidate.model_dump()

    if not has_enough_profile(candidate):
        return {"enoughProfile": False, "results": []}

    jobs = [job.model_dump() for job in request.jobs]
    return {"enoughProfile": True, "results": recommend(candidate, jobs, request.limit)}


# ---------------------------------------------------------------------------
# Career advice ("Improve my profile")
# ---------------------------------------------------------------------------

class InsightsRequest(BaseModel):
    candidate: CandidateIn
    jobs: list[JobIn] = Field(default_factory=list, max_length=300)
    hasCv: bool = False


@app.post("/insights", dependencies=protected)
def insights(request: InsightsRequest):
    """Profile checklist + skills the market asks for, with a what-if
    simulation of the score gain for each missing skill."""
    return career_insights(
        request.candidate.model_dump(),
        [job.model_dump() for job in request.jobs],
        request.hasCv,
    )
